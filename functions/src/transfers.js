const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { db, documentId, dataObject, pairId, signedIn } = require('./access');
const { privateScope, privateRows, findPrivateRows, rowId, commitId, hash } = require('./private-sync');

const requests = db.collection('contentTransfers');
const grants = db.collection('sharingGrants');
const connections = db.collection('connections');

function visible(plan, uid) {
  const { fingerprint, previousGrants, ...result } = plan;
  return uid === plan.author ? { ...result, previousGrants } : result;
}

function denied() {
  return new HttpsError('permission-denied', 'Transfer unavailable.');
}

async function destination(tx, plan) {
  const scope = privateScope(plan.targetOwner);
  const head = await tx.get(scope.account);
  if (head.get('closing') === true) throw denied();
  const row = rowId('projects', [plan.project]);
  const project = (await privateRows(tx, scope, head, [row])).get(row);
  if (!project?.data || project.data.archived_at || project.data.trashed_at || project.data.deleted_at) {
    throw new HttpsError('failed-precondition', 'The target project is unavailable.');
  }
  if (plan.author !== plan.targetOwner) {
    const [grant, pair] = await tx.getAll(
      grants.doc(plan.destinationGrant), connections.doc(pairId(plan.author, plan.targetOwner)),
    );
    const access = grant.data();
    if (!access?.active || access.recipient !== plan.author || access.owner !== plan.targetOwner ||
        access.kind !== 'project' || access.objectId !== plan.project || !access.rights.create ||
        pair.get('blockedBy')?.length || (pair.get('blockEpoch') ?? 0) !== access.blockEpoch) {
      throw denied();
    }
  }
  return { scope, head, project };
}

async function snapshot(tx, plan) {
  if (plan.kind === 'bundle') return bundleSnapshot(tx, plan);
  const scope = privateScope(plan.author);
  const head = await tx.get(scope.account);
  if (head.get('closing') === true) throw denied();
  const result = await privateRows(tx, scope, head, [rowId('aufgaben', [plan.task])]);
  const root = result.values().next().value;
  if (!root?.data || root.data.trashed_at) {
    throw new HttpsError('failed-precondition', 'The original is unavailable.');
  }
  if (plan.mode === 'transfer') {
    for (const field of ['first_task_id', 'second_task_id']) {
      const dependencies = await findPrivateRows(tx, scope, head, [
        ['table', 'task_value_bundle_versions'], [`data.${field}`, plan.task],
      ]);
      if (dependencies.some((link) => !link.data.valid_to && !link.data.cancelled_at)) {
        throw new HttpsError('failed-precondition', 'An active bundle still needs this source. Copy it instead.');
      }
    }
  }
  const by = (table, field, value) => findPrivateRows(tx, scope, head, [
    ['table', table], [`data.${field}`, value],
  ]);
  const tables = [
    'task_entries', 'task_definition_versions', 'task_type_changes',
    'task_planning_interruptions', 'task_pending_definition_changes',
    'task_correction_operations', 'task_project_assignment_changes',
    'task_card_metric_preferences', 'task_display_group_members',
  ];
  const groups = await Promise.all(tables.map((table) => by(table, 'task_id', plan.task)));
  const rows = [root, ...groups.flat()];
  const entries = groups[0];
  const definition = [...groups[1]].sort((a, b) => b.data.version_number - a.data.version_number)[0];
  if (!definition) throw new HttpsError('failed-precondition', 'No active definition was found.');
  // Avoid one query per historic occurrence. These account-scoped result sets
  // are filtered again by parent identifiers before they can enter the parcel.
  const entryIds = new Set(entries.map((entry) => entry.key[0]));
  const operationIds = new Set(groups[5].map((operation) => operation.key[0]));
  const [values, items] = await Promise.all([
    findPrivateRows(tx, scope, head, [['table', 'task_entry_values']]),
    findPrivateRows(tx, scope, head, [['table', 'task_correction_items']]),
  ]);
  rows.push(...values.filter((value) => entryIds.has(value.data.entry_id)));
  rows.push(...items.filter((item) => operationIds.has(item.data.operation_id)));
  const fingerprint = hash(JSON.stringify(rows.map((item) =>
    [item.table, item.key, item.data, item.operation],
  ).sort((a, b) => JSON.stringify(a[0] + a[1]).localeCompare(JSON.stringify(b[0] + b[1])))));
  const historyIds = new Set(entries.filter((entry) => entry.data.status !== 'pending').map((entry) => entry.key[0]));
  const currentGrants = (await tx.get(grants.where('parties', 'array-contains', plan.author))).docs
    .filter((grant) => grant.get('owner') === plan.author && grant.get('kind') === 'task' &&
      grant.get('objectId') === plan.task && grant.get('active'));
  return { scope, head, root, rows, historyIds, definition, fingerprint, currentGrants };
}

async function bundleSnapshot(tx, plan) {
  const scope = privateScope(plan.author);
  const head = await tx.get(scope.account);
  if (head.get('closing') === true) throw denied();
  const root = (await privateRows(tx, scope, head, [
    rowId('task_value_bundles', [plan.task]),
  ])).values().next().value;
  if (!root?.data || root.data.trashed_at || root.data.is_active === 0) {
    throw new HttpsError('failed-precondition', 'The bundle is unavailable.');
  }
  const versions = await findPrivateRows(tx, scope, head, [
    ['table', 'task_value_bundle_versions'], ['data.bundle_id', plan.task],
  ]);
  const current = [...versions].filter((row) => !row.data.valid_to && !row.data.cancelled_at)
    .sort((a, b) => b.data.version_number - a.data.version_number)[0];
  if (!current) throw new HttpsError('failed-precondition', 'The bundle is inactive.');
  const included = plan.history ? versions : [current];
  const sources = [...new Set(included.flatMap((version) =>
    [version.data.first_task_id, version.data.second_task_id],
  ))];
  const members = [];
  for (const id of sources) {
    if (plan.mode === 'transfer') {
      for (const field of ['first_task_id', 'second_task_id']) {
        const links = await findPrivateRows(tx, scope, head, [
          ['table', 'task_value_bundle_versions'], [`data.${field}`, id],
        ]);
        if (links.some((item) => item.data.bundle_id !== plan.task &&
            !item.data.valid_to && !item.data.cancelled_at)) {
          throw new HttpsError('failed-precondition', 'A source belongs to another active bundle.');
        }
      }
    }
    members.push(await snapshot(tx, { ...plan, kind: 'task', task: id, mode: 'copy' }));
  }
  const ownGrants = (await tx.get(grants.where('parties', 'array-contains', plan.author))).docs
    .filter((record) => record.get('active') && record.get('owner') === plan.author &&
      record.get('kind') === 'bundle' && record.get('objectId') === plan.task);
  const bundleRows = [root, ...versions];
  const fingerprint = hash(JSON.stringify([
    ...bundleRows.map((row) => [row.key, row.data, row.operation]),
    ...members.map((entry) => entry.fingerprint),
  ]));
  return {
    scope, head, root: { ...root, data: { ...root.data, name: current.data.name } },
    members, bundleRows, current, included, fingerprint,
    historyIds: new Set(members.flatMap((member) => [...member.historyIds])),
    rows: [...bundleRows, ...members.flatMap((member) => member.rows)],
    currentGrants: [...new Map([...ownGrants, ...members.flatMap((entry) => entry.currentGrants)]
      .map((record) => [record.id, record])).values()],
  };
}

function parcelSource(snapshot, entries) {
  const included = new Set(entries);
  const corrections = new Map();
  for (const row of snapshot.rows.filter((item) => item.table === 'task_correction_items')) {
    const record = corrections.get(row.data.operation_id) ?? [];
    record.push(row.data.entry_id);
    corrections.set(row.data.operation_id, record);
  }
  const includesCorrection = (id) => corrections.get(id)?.every((entry) => included.has(entry)) === true;
  return snapshot.rows.filter((row) => {
    switch (row.table) {
      case 'aufgaben':
      case 'task_definition_versions':
      case 'task_type_changes':
        return true;
      case 'task_entries': return included.has(row.key[0]);
      case 'task_entry_values': return included.has(row.data.entry_id);
      case 'task_correction_operations': return includesCorrection(row.key[0]);
      case 'task_correction_items': return includesCorrection(row.data.operation_id);
      default: return false;
    }
  });
}

function materialize(rows, ids, projectId, preferences) {
  return rows.map((row) => {
    const data = Object.fromEntries(Object.entries(row.data).map(([field, value]) => {
      if (field === 'project_id') return [field, projectId];
      if ((field === 'before_json' || field === 'after_json' || field === 'previous_types_json') &&
          typeof value === 'string') {
        const replaced = JSON.stringify(JSON.parse(value), (_, token) => ids.get(token) ?? token);
        return [field, replaced];
      }
      if (field === 'id' || field.endsWith('_id')) return [field, ids.get(value) ?? value];
      return [field, value];
    }));
    if (preferences.archive && row.table === 'aufgaben') {
      data.name = `${data.name} (bisheriger Verlauf)`;
      data.is_active = 0;
      data.end_date = preferences.day;
    } else if (preferences.copy && row.table === 'aufgaben') {
      data.start_date = preferences.day;
      if (data.due_date && data.due_date < preferences.day) data.due_date = null;
    }
    if (preferences.currentOnly && row.table === 'task_definition_versions') {
      data.version_number = 1;
      data.previous_version_id = null;
      data.superseded_at = null;
      data.valid_from = preferences.day;
      if (preferences.copy) data.start_date = preferences.day;
    }
    if (row.table === 'task_entries' && preferences.currentOnly) {
      data.task_definition_version_id = preferences.definitionId;
    }
    return {
      ...row, key: row.key.map((key) => ids.get(key) ?? key), data,
      ...(preferences.copy ? { originId: row.originId ?? row.key[0] } : {}),
    };
  });
}

function buildParcel(plan, original) {
  if (original.members) return bundleParcel(plan, original);
  const copy = plan.mode === 'copy';
  const active = original.rows.filter((row) =>
    row.table === 'task_entries' && !original.historyIds.has(row.key[0]),
  ).map((row) => row.key[0]);
  const included = [
    ...(!copy ? active : []),
    ...(plan.history ? original.historyIds : []),
  ];
  let live = parcelSource(original, included);
  if (!plan.history) {
    live = live.filter((row) => row.table !== 'task_type_changes' &&
      (row.table !== 'task_definition_versions' || row === original.definition));
  }
  if (!copy) {
    live.push(...original.rows.filter((row) =>
      ['task_planning_interruptions', 'task_pending_definition_changes'].includes(row.table),
    ));
  }
  const keys = new Map();
  const unique = (key, purpose) => hash(JSON.stringify([plan.id, key, purpose])).slice(0, 40);
  if (copy) {
    for (const row of live) keys.set(row.key[0], unique(row.key[0], 'copy'));
  } else if (!plan.history) {
    keys.set(original.definition.key[0], unique(original.definition.key[0], 'current'));
  }
  const day = new Date().toISOString().slice(0, 10);
  const content = materialize(live, keys, plan.project, {
    copy, day, currentOnly: !plan.history,
    definitionId: keys.get(original.definition.key[0]) ?? original.definition.key[0],
  });
  let archive = [];
  if (!copy && !plan.history && original.historyIds.size) {
    const archiveId = unique(plan.task, 'archive');
    archive = materialize(parcelSource(original, original.historyIds),
      new Map([[plan.task, archiveId]]), null, { archive: true, day });
  }
  return { content, archive, copy };
}

function bundleParcel(plan, original) {
  const parts = original.members.map((member) => buildParcel(
    { ...plan, kind: 'task', task: member.root.key[0] }, member,
  ));
  const copy = plan.mode === 'copy';
  const keys = new Map();
  const day = new Date().toISOString().slice(0, 10);
  if (copy) {
    for (const row of original.bundleRows) {
      keys.set(row.key[0], hash(JSON.stringify([plan.id, row.key[0], 'copy'])).slice(0, 40));
    }
    for (let index = 0; index < parts.length; index++) {
      const source = original.members[index];
      const target = parts[index].content.find((row) => row.table === 'aufgaben');
      keys.set(source.root.key[0], target.key[0]);
    }
  }
  const bundle = materialize([original.bundleRows[0], ...original.included], keys, plan.project, { copy, day });
  if (!plan.history) {
    const definition = bundle[1].data;
    definition.valid_from = day;
    definition.valid_to = null;
    definition.previous_version_id = null;
    definition.version_number = 1;
  }
  return {
    copy,
    content: [...parts.flatMap((part) => part.content), ...bundle],
    archive: parts.flatMap((part) => part.archive),
  };
}

function publish(tx, scope, head, rows) {
  if (!rows.size) return;
  const sequence = (head.get('sequence') ?? 0) + 1;
  for (const [id, row] of rows) tx.set(scope.rows.doc(id), row);
  tx.set(scope.account, { sequence }, { merge: true });
  tx.set(scope.signal, { revision: sequence, sharingRevision: FieldValue.increment(1) }, { merge: true });
  tx.create(scope.commits.doc(commitId(sequence)), { rows: [...rows.keys()] });
}

async function prepare(uid, input, id, preview) {
  const recipient = documentId(input.targetOwner);
  const plan = {
    id, author: uid, targetOwner: recipient, parties: [...new Set([uid, recipient])].sort(),
    task: documentId(input.task), project: documentId(input.project),
    destinationGrant: recipient === uid ? null : documentId(input.destinationGrant),
    mode: input.mode, history: input.history === true,
    kind: input.kind === 'bundle' ? 'bundle' : 'task',
  };
  if (!['copy', 'transfer'].includes(plan.mode)) {
    throw new HttpsError('invalid-argument', 'Choose copy or transfer.');
  }
  return db.runTransaction(async (tx) => {
    const original = await snapshot(tx, plan);
    const target = await destination(tx, plan);
    const overview = {
      title: original.root.data.name, projectTitle: target.project.data.name,
      openEntries: original.rows.filter((row) =>
        row.table === 'task_entries' && row.data.status === 'pending').length,
      oldEntries: plan.history ? original.historyIds.size : 0,
      previousGrants: original.currentGrants.length,
      sources: original.members?.map((member) => member.root.data.name) ?? [],
      fingerprint: original.fingerprint,
    };
    if (preview) return { ...overview, ...plan };
    if (input.fingerprint !== original.fingerprint) {
      throw new HttpsError('aborted', 'The original changed. Review it again.');
    }
    const ref = requests.doc(id);
    const existing = (await tx.get(ref)).data();
    if (existing) {
      if (existing.author !== uid || existing.task !== plan.task ||
          existing.mode !== plan.mode || existing.targetOwner !== plan.targetOwner ||
          existing.project !== plan.project || existing.history !== plan.history) throw denied();
      return visible(existing, uid);
    }
    const prepared = { ...plan, ...overview, state: 'pending', expiresAt: Date.now() + 7 * 86400_000 };
    tx.create(ref, prepared);
    tx.set(db.collection('syncSignals').doc(recipient), {
      sharingRevision: FieldValue.increment(1),
    }, { merge: true });
    return visible(prepared, uid);
  });
}

async function decide(uid, ref, action) {
  return db.runTransaction(async (tx) => {
    const plan = (await tx.get(ref)).data();
    if (!plan?.parties.includes(uid)) throw denied();
    if ((action === 'withdraw' ? plan.author : plan.targetOwner) !== uid) throw denied();
    if (plan.state !== 'pending') return visible(plan, uid);
    if (action !== 'confirm') {
      const state = action === 'decline' ? 'declined' : 'withdrawn';
      tx.update(ref, { state });
      return visible({ ...plan, state }, uid);
    }
    if (plan.expiresAt <= Date.now()) {
      throw new HttpsError('failed-precondition', 'The request has expired.');
    }
    const original = await snapshot(tx, plan);
    const target = await destination(tx, plan);
    if (original.fingerprint !== plan.fingerprint) {
      throw new HttpsError('aborted', 'The original changed. Prepare a new request.');
    }
    const { content, archive, copy } = buildParcel(plan, original);
    const sameOwner = plan.author === plan.targetOwner;
    const destinationRows = new Map(content.map((row) => [rowId(row.table, row.key), {
      ...row, operation: plan.id, projectAssignedAt: Date.now(), creator: row.creator ?? plan.author,
    }]));
    const originalRows = new Map();
    if (!copy) {
      for (const row of original.rows) {
        const id = rowId(row.table, row.key);
        if (sameOwner && destinationRows.has(id)) continue;
        originalRows.set(id, { table: row.table, key: row.key, data: null, operation: plan.id });
      }
      for (const row of archive) originalRows.set(rowId(row.table, row.key), row);
    }
    if (destinationRows.size + originalRows.size + original.currentGrants.length > 420 ||
        Buffer.byteLength(JSON.stringify([...destinationRows.values(), ...originalRows.values()])) > 5_000_000) {
      throw new HttpsError('resource-exhausted', 'This history needs staged transfer. The original is unchanged.');
    }
    const existing = await privateRows(tx, target.scope, target.head, [...destinationRows.keys()]);
    if (!sameOwner && existing.size) {
      throw new HttpsError('already-exists', 'The target already contains this identity.');
    }
    if (sameOwner) {
      publish(tx, original.scope, original.head, new Map([...originalRows, ...destinationRows]));
    } else {
      publish(tx, original.scope, original.head, originalRows);
      publish(tx, target.scope, target.head, destinationRows);
    }
    if (!copy) {
      for (const grant of original.currentGrants) {
        tx.update(grant.ref, { active: false, endedAt: Date.now(), version: FieldValue.increment(1) });
      }
    }
    tx.update(ref, { state: 'complete' });
    return visible({ ...plan, state: 'complete' }, uid);
  });
}

async function transfers(request) {
  const uid = signedIn(request);
  const input = dataObject(request.data);
  if (input.account !== uid) throw denied();
  if (input.action === 'list') {
    let query = requests.where('parties', 'array-contains', uid)
      .orderBy(FieldPath.documentId()).limit(50);
    if (input.after != null) query = query.startAfter(documentId(input.after));
    const page = await query.get();
    return {
      requests: page.docs.map((snap) => visible(snap.data(), uid)),
      after: page.size === 50 ? page.docs.at(-1).id : null,
    };
  }
  const id = documentId(input.id);
  switch (input.action) {
    case 'preview': return prepare(uid, input, id, true);
    case 'propose': return prepare(uid, input, id, false);
    case 'confirm':
    case 'decline':
    case 'withdraw': return decide(uid, requests.doc(id), input.action);
    default: throw new HttpsError('invalid-argument', 'Unknown transfer action.');
  }
}

module.exports = { transfers };
