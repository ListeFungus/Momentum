const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { createHash } = require('node:crypto');
const { db, dataObject, documentId, pairId, signedIn } = require('./access');
const {
  privateScope, privateRows, findPrivateRows, rowId, commitId,
  validateChange, validateFullRow, hash, sharingWatchers,
} = require('./private-sync');

const offers = db.collection('sharingInvitations');
const grants = db.collection('sharingGrants');
const profiles = db.collection('profiles');
const pairs = db.collection('connections');
const week = 7 * 86400_000;
const kinds = { task: 'aufgaben', project: 'projects', bundle: 'task_value_bundles' };

function requestScope(request) {
  const uid = signedIn(request);
  const input = dataObject(request.data);
  if (input.account !== uid) throw new HttpsError('permission-denied', 'Account changed.');
  return { uid, input };
}

function unavailable() {
  return new HttpsError('permission-denied', 'Sharing access is unavailable.');
}

function rightsOf(input, kind) {
  const rights = dataObject(input);
  return {
    record: kind !== 'bundle' && rights.record === true,
    correct: kind !== 'bundle' && rights.record === true && rights.correct === true,
    edit: rights.edit === true,
    create: kind === 'project' && rights.create === true,
    removeOwn: kind === 'project' && rights.removeOwn === true,
  };
}

function signal(tx, parties) {
  for (const uid of parties) {
    tx.set(db.collection('syncSignals').doc(uid), {
      sharingRevision: FieldValue.increment(1),
    }, { merge: true });
  }
}

function activeFor(pair, invite) {
  return !pair.get('blockedBy')?.length && (pair.get('blockEpoch') ?? 0) === invite.blockEpoch;
}

function compareId(first, second) {
  return first === second ? 0 : first > second ? 1 : -1;
}

function invitationView(record, uid, pair) {
  if (!activeFor(pair, record)) return null;
  const {
    invitationId, kind, objectId, owner, recipient, title,
    rights, history, expiresAt, version, status, grantId, sourceTitles,
  } = record;
  return {
    invitationId, kind, objectId, owner, recipient, title, rights, history,
    expiresAt, version, grantId: grantId ?? null,
    sourceTitles: sourceTitles ?? [],
    incoming: recipient === uid,
    status: status === 'pending' && expiresAt <= Date.now() ? 'expired' : status,
  };
}

async function findObject(tx, owner, kind, objectId) {
  const scope = privateScope(owner);
  const head = await tx.get(scope.account);
  if (head.get('closing') === true) throw unavailable();
  const objectKey = rowId(kinds[kind], [objectId]);
  const rows = await privateRows(tx, scope, head, [objectKey]);
  const object = rows.get(objectKey);
  if (!object?.data || object.data.trashed_at || object.data.deleted_at) {
    throw new HttpsError('not-found', 'Content unavailable.');
  }
  return { scope, head, object };
}

async function bundleVersion(tx, scope, head, id, date) {
  const versions = await findPrivateRows(tx, scope, head, [
    ['table', 'task_value_bundle_versions'], ['data.bundle_id', id],
  ]);
  return versions.filter(({ data }) =>
    !data.cancelled_at && (date
      ? data.valid_from <= date && (!data.valid_to || date < data.valid_to)
      : !data.valid_to),
  ).sort((first, second) => second.data.version_number - first.data.version_number)[0];
}

async function createInvitation(uid, input) {
  const { kind } = input;
  if (typeof kind !== 'string' || !Object.hasOwn(kinds, kind)) {
    throw new HttpsError('invalid-argument', 'Unknown content type.');
  }
  const objectId = documentId(input.objectId);
  const recipient = documentId(input.recipient);
  if (recipient === uid) throw new HttpsError('invalid-argument', 'Choose another person.');
  const invitationId = documentId(input.invitationId);
  const rights = rightsOf(input.rights, kind);
  const parties = [uid, recipient].sort();
  const ref = offers.doc(invitationId);
  return db.runTransaction(async (tx) => {
    const [existing, pair, target] = await tx.getAll(
      ref, pairs.doc(pairId(uid, recipient)), profiles.doc(recipient),
    );
    if (!target.exists || pair.get('blockedBy')?.length) throw unavailable();
    if (existing.exists) {
      const current = existing.data();
      if (current.owner !== uid || current.recipient !== recipient ||
          current.kind !== kind || current.objectId !== objectId) throw unavailable();
      return { invitation: invitationView(current, uid, pair) };
    }

    const { scope, head, object } = await findObject(tx, uid, kind, objectId);
    let title = object.data.name;
    const sources = [];
    const sourceTitles = [];
    if (kind === 'bundle') {
      const current = await bundleVersion(tx, scope, head, objectId);
      if (!current) throw new HttpsError('failed-precondition', 'The bundle is inactive.');
      title = current.data.name;
      if (input.includeSources === true) {
        for (const id of [current.data.first_task_id, current.data.second_task_id]) {
          const { object: source } = await findObject(tx, uid, 'task', id);
          sources.push(id);
          sourceTitles.push(source.data.name);
        }
      }
    }
    const invite = {
      invitationId, parties, owner: uid, recipient, kind, objectId, title,
      blockEpoch: pair.get('blockEpoch') ?? 0,
      status: 'pending', version: 1, rights, history: input.history === true,
      expiresAt: Date.now() + week,
      sources, sourceTitles,
    };
    tx.create(ref, invite);
    signal(tx, parties);
    return { invitation: invitationView(invite, uid, pair) };
  });
}

async function updateInvitation(uid, input) {
  const ref = offers.doc(documentId(input.invitationId));
  return db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).data();
    if (!current?.parties.includes(uid)) throw unavailable();
    const pair = await tx.get(pairs.doc(pairId(current.owner, current.recipient)));
    if (!activeFor(pair, current)) throw unavailable();
    const response = {
      accept: { by: current.recipient, status: 'accepted' },
      decline: { by: current.recipient, status: 'declined' },
      withdraw: { by: current.owner, status: 'withdrawn' },
      revise: { by: current.owner, status: 'pending' },
    }[input.action];
    if (!response || response.by !== uid) throw unavailable();
    if (input.action !== 'revise' && current.status === response.status) {
      return { invitation: invitationView(current, uid, pair) };
    }
    if (current.status !== 'pending' || current.expiresAt <= Date.now() ||
        input.offerVersion !== current.version) {
      throw new HttpsError('failed-precondition', 'Review the current invitation.');
    }
    const next = { ...current, status: response.status };
    if (input.action === 'revise') {
      next.rights = rightsOf(input.rights, current.kind);
      next.history = input.history === true;
      next.version++;
    }
    if (input.action === 'accept') {
      const { scope, head } = await findObject(tx, current.owner, current.kind, current.objectId);
      if (current.sources?.length) {
        const definition = await bundleVersion(tx, scope, head, current.objectId);
        if (!definition || current.sources[0] !== definition.data.first_task_id ||
            current.sources[1] !== definition.data.second_task_id) {
          throw new HttpsError('failed-precondition', 'The required sources have changed.');
        }
      }
      next.grantId = ref.id;
      const startedAt = Date.now();
      tx.create(grants.doc(next.grantId), {
        ...current,
        grantId: next.grantId,
        startedAt,
        version: 1,
        active: true,
      });
      tx.set(privateScope(current.owner).account, { hasSharing: true }, { merge: true });
      for (let index = 0; index < (current.sources?.length ?? 0); index++) {
        const source = current.sources[index];
        const sourceGrant = pairId(next.grantId, source);
        tx.create(grants.doc(sourceGrant), {
          ...current, kind: 'task', objectId: source, title: current.sourceTitles[index],
          rights: { record: false, correct: false, edit: false, create: false, removeOwn: false },
          sourceTitles: [], sources: [],
          parent: next.grantId, grantId: sourceGrant, startedAt, version: 1, active: true,
        });
      }
    }
    tx.set(ref, next);
    signal(tx, current.parties);
    return { invitation: invitationView(next, uid, pair) };
  });
}

async function feedObjects(tx, scope, head, paths, kind, constraints = []) {
  const table = kinds[kind];
  const ids = [...new Set(paths.filter((path) => path.kind === kind).map((path) => path.objectId))];
  const projects = [...new Set(paths.filter((path) => path.kind === 'project').map((path) => path.objectId))];
  const rows = await privateRows(tx, scope, head, ids.map((id) => rowId(table, [id])));
  while (projects.length) {
    const records = await findPrivateRows(tx, scope, head, [
      ['table', table], ['data.project_id', projects.splice(0, 25)], ...constraints,
    ]);
    for (const record of records) rows.set(rowId(table, record.key), record);
  }
  return [...rows.values()].filter((row) =>
    row.data && !row.data.trashed_at && !row.data.deleted_at,
  );
}

async function sharedDay(uid, input) {
  const day = addDays(input.day, 0);
  return db.runTransaction(async (tx) => {
    const active = await tx.get(grants.where('parties', 'array-contains', uid));
    const paired = new Map();
    const incoming = new Map();
    const outgoing = [];
    for (const grant of active.docs.map((snap) => snap.data()).filter((value) => value.active)) {
      const peer = grant.owner === uid ? grant.recipient : grant.owner;
      if (!paired.has(peer)) paired.set(peer, await tx.get(pairs.doc(pairId(uid, peer))));
      if (!activeFor(paired.get(peer), grant)) continue;
      if (grant.owner === uid) {
        outgoing.push(grant);
      } else {
        const bucket = incoming.get(grant.owner) ?? [];
        bucket.push(grant);
        incoming.set(grant.owner, bucket);
      }
    }

    const results = [];
    for (const [owner, paths] of incoming) {
      const scope = privateScope(owner);
      const [head, profile] = await tx.getAll(scope.account, profiles.doc(owner));
      const projectIds = [...new Set(paths.filter((path) => path.kind === 'project').map((path) => path.objectId))];
      const projectRecords = await privateRows(tx, scope, head, projectIds.map((id) => rowId('projects', [id])));
      const projectViews = new Map([...projectRecords.values()].filter((row) =>
        row.data && !row.data.trashed_at && !row.data.deleted_at,
      ).map((row) => [row.key[0], row.data.name]));
      const visiblePaths = paths.filter((path) => path.kind !== 'project' || projectViews.has(path.objectId));
      const onDay = await findPrivateRows(tx, scope, head, [
        ['table', 'task_entries'], ['data.scheduled_date', day],
      ]);
      const carried = (await findPrivateRows(tx, scope, head, [
        ['table', 'task_entries'], ['data.status', 'pending'],
      ])).filter((entry) => entry.data.scheduled_date < day);
      const candidates = [...onDay, ...carried];
      const taskRows = await privateRows(tx, scope, head, [...new Set(candidates.map((entry) =>
        rowId('aufgaben', [entry.data.task_id]),
      ))]);
      const onDayTasks = new Set(onDay.map((entry) => entry.data.task_id));
      const trackers = await feedObjects(tx, scope, head, visiblePaths, 'task', [
        ['data.value_commitment', 'pure_tracking'],
      ]);
      for (const tracker of trackers) {
        const id = tracker.key[0];
        if (tracker.data.value_commitment !== 'pure_tracking' ||
            tracker.data.start_date > day || onDayTasks.has(id) ||
            !visiblePaths.some((path) => permitsPath(path, tracker, id) && canTrackOn(path, tracker, day))) {
          continue;
        }
        taskRows.set(rowId('aufgaben', [id]), tracker);
        candidates.push(voluntaryEntry(tracker.data, day));
      }
      for (const entry of candidates) {
        const id = entry.data.task_id;
        const task = taskRows.get(rowId('aufgaben', [id]));
        if (!task?.data || task.data.trashed_at || task.data.is_active === 0) continue;
        const permitted = visiblePaths.filter((grant) =>
          permitsPath(grant, task, id) &&
          (entry.virtual ? canTrackOn(grant, task, day) : visibleEntry(grant, task, entry)),
        );
        if (!permitted.length) continue;
        const projectPath = permitted.find((grant) => grant.kind === 'project');
        const recording = permitted.find((grant) => grant.rights.record);
        const correction = permitted.find((grant) => grant.rights.correct);
        results.push({
          owner, person: profile.get('name') ?? 'Person',
          taskId: id, title: task.data.name, taskType: task.data.task_type, mode: task.data.erfassungsmodus,
          project: projectPath?.objectId ?? null,
          projectName: projectPath ? projectViews.get(projectPath.objectId) : null,
          entry: entry.key[0], revision: entry.data.revision, day: entry.data.scheduled_date,
          status: entry.data.status,
          captured: entry.data.status === 'recorded' ||
            (entry.data.checkbox_value != null && ['success', 'failure'].includes(entry.data.status)),
          grantId: permitted[0].grantId,
          recordingPath: recording?.grantId ?? null, recordingVersion: recording?.version ?? null,
          correctionPath: correction?.grantId ?? null, correctionVersion: correction?.version ?? null,
        });
      }
      const bundles = await feedObjects(tx, scope, head, visiblePaths, 'bundle');
      for (const bundle of bundles) {
        const id = bundle.key[0];
        const permitted = visiblePaths.filter((path) =>
          ((path.kind === 'bundle' && path.objectId === id) ||
            (path.kind === 'project' && path.objectId === bundle.data.project_id)) &&
          permitsDay(path, bundle, day),
        );
        if (!permitted.length) continue;
        const version = await bundleVersion(tx, scope, head, id, day);
        if (!version) continue;
        const projectPath = permitted.find((path) => path.kind === 'project');
        results.push({
          kind: 'bundle', owner, person: profile.get('name') ?? 'Person',
          title: version.data.name, bundleId: id, entry: id, day,
          project: projectPath?.objectId ?? null,
          projectName: projectPath ? projectViews.get(projectPath.objectId) : null,
          grantId: permitted[0].grantId,
        });
      }
    }
    results.sort((first, second) => compareId(first.day, second.day) ||
      first.title.localeCompare(second.title, 'de') || compareId(first.entry, second.entry));
    return {
      results,
      outgoing: outgoing.map(({ kind, objectId, recipient }) => ({ kind, objectId, recipient })),
    };
  }, { readOnly: true });
}

async function updateGrant(uid, input) {
  const ref = grants.doc(documentId(input.grantId));
  return db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).data();
    if (!current?.parties.includes(uid) || current.parent) throw unavailable();
    const pair = await tx.get(pairs.doc(pairId(current.owner, current.recipient)));
    if (!activeFor(pair, current)) throw unavailable();
    const recipientAction = input.action === 'leave';
    if (uid !== (recipientAction ? current.recipient : current.owner)) throw unavailable();
    if (!current.active) return { active: false };
    if (input.grantVersion !== current.version) {
      throw new HttpsError('failed-precondition', 'Review the current access.');
    }
    const update = { version: current.version + 1 };
    if (input.action === 'access') {
      update.rights = rightsOf(input.rights, current.kind);
      update.history = input.history === true;
    } else {
      update.active = false;
      update.endedAt = Date.now();
    }
    tx.update(ref, update);
    for (const source of current.sources ?? []) {
      const inherited = input.action === 'access'
        ? { version: update.version, history: update.history }
        : update;
      tx.update(grants.doc(pairId(current.grantId, source)), inherited);
    }
    signal(tx, current.parties);
    return { active: update.active ?? true, version: update.version };
  });
}

async function listSharing(uid, input) {
  const collection = input.action === 'listInvitations' ? offers : grants;
  let query = collection.where('parties', 'array-contains', uid)
    .orderBy(FieldPath.documentId()).limit(50);
  if (input.after != null) query = query.startAfter(documentId(input.after));
  return db.runTransaction(async (tx) => {
    const page = await tx.get(query);
    const visible = [];
    for (const document of page.docs) {
      const record = document.data();
      const pair = await tx.get(pairs.doc(pairId(record.owner, record.recipient)));
      const view = invitationView(record, uid, pair);
      if (!view || record.parent) continue;
      if (collection === grants) {
        visible.push({
          ...view, status: record.active ? 'accepted' : 'ended',
          startedAt: record.startedAt,
        });
      } else {
        visible.push(view);
      }
    }
    return { results: visible, after: page.size === 50 ? page.docs.at(-1).id : null };
  }, { readOnly: true });
}

function permitsPath(grant, object, taskId) {
  return (grant.kind === 'task' && grant.objectId === taskId) ||
    (grant.kind === 'project' && grant.objectId === object.data.project_id);
}

function historyBoundary(grant, object) {
  return grant.kind === 'project'
    ? Math.max(grant.startedAt, object.projectAssignedAt ?? 0)
    : grant.startedAt;
}

function visibleEntry(grant, object, entry) {
  if (grant.history || entry.data.status === 'pending') return true;
  const responseAt = entry.sharedCaptureAt ??
    (entry.data.responded_at ?? entry.data.finalized_at ?? NaN) * 1000;
  if (!Number.isFinite(responseAt) || responseAt < historyBoundary(grant, object)) {
    return false;
  }
  // A later correction must not make an older closed entry visible.
  const firstClosedAt = entry.firstClosedAt ?? responseAt;
  return firstClosedAt >= historyBoundary(grant, object);
}

function stableLocalId(parts) {
  const digest = createHash('sha1')
    .update(Buffer.from('61ca2c0c6894572ea589881d4606177d', 'hex'))
    .update(JSON.stringify(parts))
    .digest().subarray(0, 16);
  digest[6] = (digest[6] & 15) | 80;
  digest[8] = (digest[8] & 63) | 128;
  return digest.toString('hex').replace(/^(........)(....)(....)(....)(............)$/, '$1-$2-$3-$4-$5');
}

function voluntaryEntry(task, day) {
  const now = Math.floor(Date.now() / 1000);
  const id = stableLocalId(['occurrence', task.id, day]);
  return {
    table: 'task_entries', key: [id], virtual: true,
    data: {
      id, task_id: task.id, scheduled_date: day, task_definition_version_id: null,
      planned_start_minute: null, planned_duration_minutes: null, original_scheduled_date: null,
      created_at: now, updated_at: now, revision: 0, status: 'pending', planning_origin: 'planned',
      responded_at: null, finalized_at: null, effective_at: null, performed_on: null,
      performed_on_source: null, resolution_origin: null, applied_missed_policy: null,
      applied_missed_consequence: null, checkbox_value: null, number_value: null, note: '',
    },
  };
}

function canTrackOn(grant, object, day) {
  return grant.rights.record && permitsDay(grant, object, day);
}

function permitsDay(grant, object, day) {
  return grant.history ||
    day >= new Date(historyBoundary(grant, object)).toISOString().slice(0, 10);
}

async function accessPaths(tx, uid, owner, taskId, requiredGrant) {
  if (owner === uid) throw unavailable();
  const pair = await tx.get(pairs.doc(pairId(owner, uid)));
  if (pair.get('blockedBy')?.length) throw unavailable();
  const active = await tx.get(grants.where('parties', 'array-contains', uid));
  const found = active.docs.map((doc) => doc.data()).filter((grant) =>
    grant.owner === owner && grant.recipient === uid && grant.active && activeFor(pair, grant),
  );
  if (!found.some((grant) => grant.grantId === requiredGrant)) throw unavailable();
  const { scope, head, object } = await findObject(tx, owner, 'task', taskId);
  const matching = found.filter((grant) => permitsPath(grant, object, taskId));
  if (!matching.some((grant) => grant.grantId === requiredGrant)) throw unavailable();
  for (const grant of matching.filter((grant) => grant.kind === 'project')) {
    await findObject(tx, owner, 'project', grant.objectId);
  }
  return { scope, head, object, paths: matching };
}

async function readSharedTask(uid, input) {
  const owner = documentId(input.owner);
  const taskId = documentId(input.taskId);
  const grantId = documentId(input.grantId);
  return db.runTransaction(async (tx) => {
    const { scope, head, object, paths } = await accessPaths(tx, uid, owner, taskId, grantId);
    const byTask = (table) => findPrivateRows(tx, scope, head, [
      ['table', table], ['data.task_id', taskId],
    ]);
    const records = await byTask('task_entries');
    const entries = records
      .filter((entry) => paths.some((grant) => visibleEntry(grant, object, entry)))
      .sort((first, second) => compareId(first.key[0], second.key[0]));
    const day = input.day == null ? null : addDays(input.day, 0);
    const after = input.after == null ? '' : documentId(input.after);
    const page = entries.filter((entry) =>
      entry.key[0] > after && entry.data.scheduled_date !== day,
    ).slice(0, 40);
    const cursor = page.length === 40 ? page.at(-1).key[0] : null;
    if (!after && day != null) {
      const focused = entries.filter((entry) => entry.data.scheduled_date === day);
      if (object.data.value_commitment === 'pure_tracking' && day >= object.data.start_date &&
          paths.some((path) => canTrackOn(path, object, day)) &&
          !records.some((entry) => entry.data.scheduled_date === day)) {
        focused.push(voluntaryEntry(object.data, day));
      }
      page.unshift(...focused);
    }
    const values = new Map();
    const visibleValueIds = page.filter((entry) => entry.data.status !== 'pending').map((entry) => entry.key[0]);
    while (visibleValueIds.length) {
      const related = await findPrivateRows(tx, scope, head, [
        ['table', 'task_entry_values'], ['data.entry_id', visibleValueIds.splice(0, 25)],
      ]);
      for (const value of related) values.set(value.data.entry_id, value.data);
    }
    const alternatives = await readValueAlternatives(tx, scope, page);
    const actors = [...new Set(page.flatMap((entry) =>
      [entry.responseActor, entry.correctedBy].filter(Boolean),
    ))];
    const people = actors.length ? await tx.getAll(...actors.map((id) => profiles.doc(id))) : [];
    const labels = new Map(people.map((profile) => [profile.id, profile.get('name') ?? 'Ehemaliges Mitglied']));
    const hasSharedProject = paths.some((grant) => grant.kind === 'project');
    const task = { ...object.data, project_id: hasSharedProject ? object.data.project_id : null };
    return {
      task,
      after: cursor,
      entries: page.map((entry) => {
        const valid = paths.filter((grant) => entry.virtual
          ? canTrackOn(grant, object, entry.data.scheduled_date)
          : visibleEntry(grant, object, entry));
        const recording = valid.find((grant) => grant.rights.record);
        const correction = valid.find((grant) => grant.rights.correct);
        const mayShowNote = valid.some((grant) => grant.history ||
          (entry.noteChangedAt ?? 0) >= historyBoundary(grant, object));
        const pending = entry.data.status === 'pending';
        return {
          record: {
            ...entry.data,
            task_definition_version_id: null,
            note: mayShowNote ? entry.data.note : '',
            ...(pending ? {
              checkbox_value: null, number_value: null,
              responded_at: null, finalized_at: null, performed_on: null,
              effective_at: null, resolution_origin: null,
            } : {}),
          },
          virtual: entry.virtual === true,
          completedBy: pending ? null : entry.responseActor ?? null,
          correctedBy: pending ? null : entry.correctedBy ?? null,
          completionLabel: pending ? null : entry.confirmations?.length > 1 ? 'Beide bestätigt'
            : labels.get(entry.responseActor) ?? null,
          correctionLabel: pending ? null : labels.get(entry.correctedBy) ?? null,
          value: values.get(entry.key[0]) ?? null,
          alternatives: pending ? [] : alternatives.get(entry.key[0]) ?? [],
          canRecord: valid.some((grant) => grant.rights.record),
          canCorrect: valid.some((grant) => grant.rights.correct),
          recordingPath: recording?.grantId ?? null,
          recordingVersion: recording?.version ?? null,
          correctionPath: correction?.grantId ?? null,
          correctionVersion: correction?.version ?? null,
        };
      }),
    };
  }, { readOnly: true });
}

async function readValueAlternatives(tx, scope, entries) {
  const active = new Map(entries.filter((entry) => Number.isSafeInteger(entry.valueConflictBase))
    .map((entry) => [rowId('task_entries', entry.key), entry]));
  const ids = [...active.keys()];
  const byEntry = new Map();
  while (ids.length) {
    const variants = await tx.get(scope.account.collection('conflicts')
      .where('row', 'in', ids.splice(0, 25)));
    for (const doc of variants.docs) {
      const variant = doc.data();
      const entry = active.get(variant.row);
      if (variant.kind !== 'sharedValue' || variant.baseRevision !== entry.valueConflictBase ||
          variant.operation === entry.fieldOperations?.answer) continue;
      const list = byEntry.get(entry.key[0]) ?? [];
      list.push({ id: doc.id, value: variant.values, performedOn: variant.performedOn });
      byEntry.set(entry.key[0], list);
    }
  }
  return byEntry;
}

async function readSharedProject(uid, input) {
  const id = documentId(input.grantId);
  const after = input.after == null ? '' : documentId(input.after);
  return db.runTransaction(async (tx) => {
    const permit = (await tx.get(grants.doc(id))).data();
    if (permit?.kind !== 'project' || permit.recipient !== uid || !permit.active) {
      throw unavailable();
    }
    const pair = await tx.get(pairs.doc(pairId(permit.owner, uid)));
    if (!activeFor(pair, permit)) throw unavailable();
    const { scope, head, object } = await findObject(tx, permit.owner, 'project', permit.objectId);
    const tasks = await findPrivateRows(tx, scope, head, [
      ['table', 'aufgaben'], ['data.project_id', permit.objectId],
    ]);
    const bundles = await findPrivateRows(tx, scope, head, [
      ['table', 'task_value_bundles'], ['data.project_id', permit.objectId],
    ]);
    const page = tasks.filter((task) => !task.data.trashed_at && task.key[0] > after)
      .sort((first, second) => compareId(first.key[0], second.key[0])).slice(0, 40);
    const visibleBundles = [];
    if (!after) {
      for (const bundle of bundles.filter((row) => !row.data.trashed_at).slice(0, 40)) {
        const version = await bundleVersion(tx, scope, head, bundle.key[0]);
        if (version) visibleBundles.push({ id: bundle.key[0], name: version.data.name, type: 'bundle' });
      }
    }
    return {
      name: object.data.name,
      canCreate: permit.rights.create,
      grantVersion: permit.version,
      tasks: [
        ...page.map((task) => ({ id: task.key[0], name: task.data.name, type: task.data.task_type })),
        ...visibleBundles,
      ],
      after: page.length === 40 ? page.at(-1).key[0] : null,
    };
  }, { readOnly: true });
}

async function createProjectContent(uid, input) {
  const grantId = documentId(input.grantId);
  const operation = documentId(input.operation);
  if (!Array.isArray(input.changes) || input.changes.length < 2 ||
      input.changes.length > 3 || Buffer.byteLength(JSON.stringify(input.changes)) > 150_000) {
    throw new HttpsError('invalid-argument', 'Invalid project content.');
  }
  const changes = input.changes.map(validateChange);
  const allowed = new Set(['aufgaben', 'task_definition_versions', 'task_entries']);
  if (new Set(changes.map((change) => change.table)).size !== changes.length ||
      changes.some((change) => !allowed.has(change.table) || change.before || !change.after)) {
    throw new HttpsError('invalid-argument', 'Invalid project content.');
  }
  for (const change of changes) validateFullRow(change.table, change.after);
  const task = changes.find((change) => change.table === 'aufgaben')?.after;
  const definition = changes.find((change) => change.table === 'task_definition_versions')?.after;
  const entry = changes.find((change) => change.table === 'task_entries')?.after;
  if (!task || !definition || definition.task_id !== task.id ||
      definition.version_number !== 1 || task.trashed_at || task.purge_at ||
      !task.name.trim() || !['task', 'habit'].includes(task.task_type) ||
      !['checkbox', 'three_state', 'value'].includes(task.erfassungsmodus) ||
      (entry && (entry.task_id !== task.id || entry.task_definition_version_id !== definition.id ||
        entry.status !== 'pending' || entry.checkbox_value !== null || entry.number_value !== null))) {
    throw new HttpsError('invalid-argument', 'Invalid new project content.');
  }
  return db.runTransaction(async (tx) => {
    const permit = (await tx.get(grants.doc(grantId))).data();
    if (permit?.kind !== 'project' || permit.recipient !== uid || !permit.active ||
        !permit.rights.create || input.grantVersion !== permit.version ||
        task.project_id !== permit.objectId || definition.project_id !== permit.objectId) {
      throw unavailable();
    }
    const pair = await tx.get(pairs.doc(pairId(permit.owner, uid)));
    if (!activeFor(pair, permit)) throw unavailable();
    const { scope, head, object } = await findObject(tx, permit.owner, 'project', permit.objectId);
    if (object.data.archived_at) {
      throw new HttpsError('failed-precondition', 'The project is archived.');
    }
    const receipt = scope.receipts.doc(pairId(uid, operation));
    const saved = await tx.get(receipt);
    const signature = hash(JSON.stringify([grantId, input.grantVersion, changes]));
    if (saved.exists) {
      if (saved.get('signature') !== signature) throw unavailable();
      return saved.get('result');
    }
    const ids = changes.map((change) => change.id);
    if ((await privateRows(tx, scope, head, ids)).size) {
      throw new HttpsError('already-exists', 'A content identifier is already in use.');
    }
    const sequence = (head.get('sequence') ?? 0) + 1;
    const now = Date.now();
    for (const change of changes) {
      tx.create(scope.rows.doc(change.id), {
        data: change.after, table: change.table, key: change.key, operation,
        firstSeenAt: now, projectAssignedAt: now, actor: uid, creator: uid,
      });
    }
    const result = { id: task.id };
    tx.set(scope.account, { sequence }, { merge: true });
    tx.set(scope.signal, { revision: sequence }, { merge: true });
    tx.create(scope.commits.doc(commitId(sequence)), { rows: ids });
    tx.create(receipt, { signature, result });
    signal(tx, permit.parties);
    return result;
  });
}

function addDays(date, shift) {
  const value = new Date(`${date}T00:00:00Z`);
  if (!Number.isFinite(value.valueOf()) || value.toISOString().slice(0, 10) !== date) {
    throw new HttpsError('invalid-argument', 'Invalid calendar day.');
  }
  value.setUTCDate(value.getUTCDate() + shift);
  return value.toISOString().slice(0, 10);
}

async function readSharedBundle(uid, input) {
  const grantId = documentId(input.grantId);
  const bundleId = documentId(input.bundleId);
  const day = addDays(input.day, 0);
  return db.runTransaction(async (tx) => {
    const root = (await tx.get(grants.doc(grantId))).data();
    if (root?.recipient !== uid || !root.active) throw unavailable();
    const pair = await tx.get(pairs.doc(pairId(root.owner, uid)));
    if (!activeFor(pair, root)) throw unavailable();
    const { scope, head, object } = await findObject(tx, root.owner, 'bundle', bundleId);
    if (!(root.kind === 'bundle' && root.objectId === bundleId) &&
        !(root.kind === 'project' && root.objectId === object.data.project_id)) throw unavailable();
    if (root.kind === 'project') await findObject(tx, root.owner, 'project', root.objectId);
    if (!permitsDay(root, object, day)) {
      return { status: 'missingAccess' };
    }
    const version = await bundleVersion(tx, scope, head, bundleId, day);
    if (!version) return { status: 'empty' };
    const grantsForPair = await tx.get(grants.where('parties', 'array-contains', uid));
    const paths = grantsForPair.docs.map((snapshot) => snapshot.data()).filter((grant) =>
      grant.owner === root.owner && grant.recipient === uid && grant.active && activeFor(pair, grant),
    );
    const results = [];
    for (const [source, offset] of [
      [version.data.first_task_id, version.data.first_task_day_offset],
      [version.data.second_task_id, version.data.second_task_day_offset],
    ]) {
      const { object: task } = await findObject(tx, root.owner, 'task', source);
      const eligible = paths.filter((permit) => permitsPath(permit, task, source));
      if (!eligible.length) return { status: 'missingAccess' };
      for (const permit of eligible.filter((item) => item.kind === 'project')) {
        await findObject(tx, root.owner, 'project', permit.objectId);
      }
      const date = addDays(day, offset);
      const [entry] = await findPrivateRows(tx, scope, head, [
        ['table', 'task_entries'], ['data.task_id', source], ['data.scheduled_date', date],
      ]);
      if (!entry || !eligible.some((permit) => visibleEntry(permit, task, entry))) {
        return { status: 'missingAccess' };
      }
      const [value] = await findPrivateRows(tx, scope, head, [
        ['table', 'task_entry_values'], ['data.entry_id', entry.key[0]],
      ]);
      if (!value) {
        results.push(null);
      } else {
        results.push({
          task: { ...task.data, project_id: null },
          entry: { ...entry.data, note: '', task_definition_version_id: null },
          value: value.data,
        });
      }
    }
    if (results.some((source) => source === null)) return { status: 'empty' };
    return {
      status: 'available',
      version: { ...version.data, previous_version_id: null },
      first: results[0],
      second: results[1],
    };
  }, { readOnly: true });
}

const unitFactors = { l: 1000, ml: 1, km: 1000, m: 1, cm: 0.01, h: 3600, min: 60, s: 1 };

function measuredValue(task, raw, entryId, previous, now) {
  const { numberValue, durationSeconds, timeMinutes, dayOffset } = dataObject(raw);
  const type = task.value_type;
  const valid = type === 'time_of_day'
    ? Number.isSafeInteger(timeMinutes) && timeMinutes >= 0 && timeMinutes < 1440 &&
      [0, 1].includes(dayOffset) && numberValue == null && durationSeconds == null
    : Number.isFinite(numberValue) && timeMinutes == null && dayOffset === 0 &&
      (type === 'duration'
        ? Number.isSafeInteger(durationSeconds) && durationSeconds >= 0
        : type === 'number' && durationSeconds == null);
  if (!valid) throw new HttpsError('invalid-argument', 'Invalid recorded value.');
  const id = stableLocalId(['value', entryId]);
  const normalized = numberValue == null ? null : numberValue * (unitFactors[task.value_unit_key] ?? 1);
  if (normalized !== null && !Number.isFinite(normalized)) {
    throw new HttpsError('invalid-argument', 'Invalid normalized value.');
  }
  return {
    id: previous?.id ?? id, entry_id: entryId, value_type: type,
    number_value: numberValue ?? null, normalized_number_value: normalized,
    unit_key: task.value_unit_key, unit_label: task.value_unit_label,
    duration_seconds: durationSeconds ?? null, time_minutes: timeMinutes ?? null,
    day_offset: dayOffset, created_at: previous?.created_at ?? now, updated_at: now,
  };
}

function comparableCaptureTime(value, now) {
  const maximumAge = 24 * 60 * 60 * 1000;
  return Number.isSafeInteger(value) && value >= now - maximumAge && value <= now + 1000
    ? value : null;
}

async function recordSharedAnswer(uid, input) {
  const owner = documentId(input.owner);
  const item = documentId(input.taskId);
  const entryId = documentId(input.entryId);
  const grantId = documentId(input.grantId);
  const operation = documentId(input.operation);
  const checkbox = input.action === 'recordCheckbox';
  const boolean = input.action === 'recordBoolean';
  const value = input.action === 'recordValue';
  if ((checkbox && typeof input.completed !== 'boolean') ||
      (boolean && input.answer !== null && typeof input.answer !== 'boolean') ||
      !Number.isSafeInteger(input.baseRevision) || input.baseRevision < 0) {
    throw new HttpsError('invalid-argument', 'Invalid entry.');
  }
  addDays(input.performedOn, 0);
  return db.runTransaction(async (tx) => {
    const { scope, head, object, paths } = await accessPaths(tx, uid, owner, item, grantId);
    const path = paths.find((grant) => grant.grantId === grantId);
    const key = rowId('task_entries', [entryId]);
    const receipt = scope.receipts.doc(pairId(uid, operation));
    const [existingReceipt, rows] = await Promise.all([
      tx.get(receipt), privateRows(tx, scope, head, [key]),
    ]);
    let entry = rows.get(key);
    if (!entry && value && input.virtual === true && object.data.value_commitment === 'pure_tracking') {
      const day = addDays(input.scheduledDay ?? input.performedOn, 0);
      if (day >= object.data.start_date && canTrackOn(path, object, day)) {
        const virtual = voluntaryEntry(object.data, day);
        const existingDay = await findPrivateRows(tx, scope, head, [
          ['table', 'task_entries'], ['data.task_id', item], ['data.scheduled_date', day],
        ]);
        if (virtual.key[0] === entryId && !existingDay.length) entry = virtual;
      }
    }
    if (!entry?.data || entry.data.task_id !== item || !path.rights.record ||
        path.version !== input.grantVersion) throw unavailable();
    const identity = [grantId, input.grantVersion, item, entryId,
      input.baseRevision, input.action, input.completed, input.answer, input.value, input.performedOn];
    if (input.captureAt != null) identity.push(input.captureAt);
    const signature = JSON.stringify(identity);
    if (existingReceipt.exists) {
      if (existingReceipt.get('signature') !== signature) {
        throw new HttpsError('already-exists', 'This operation identifier was already used.');
      }
      return existingReceipt.get('result');
    }
    if (!visibleEntry(path, object, entry)) throw unavailable();
    const definitionId = entry.data.task_definition_version_id;
    const definition = definitionId
      ? (await privateRows(tx, scope, head, [rowId('task_definition_versions', [definitionId])])).values().next().value
      : null;
    const rules = definition?.data ?? object.data;
    const mode = rules.capture_mode ?? rules.erfassungsmodus;
    if ((checkbox && mode !== 'checkbox') ||
        (boolean && mode !== 'three_state' && !(mode === 'checkbox' && rules.task_type === 'habit')) ||
        (value && mode !== 'value')) throw unavailable();
    const before = entry.data;
    const checkedAlready = before.status === 'success' && before.checkbox_value === 1;
    const alreadyPending = before.status === 'pending' && before.checkbox_value == null;
    if (checkbox && ((!input.completed && alreadyPending) || (input.completed && checkedAlready))) {
      const result = { revision: before.revision, completed: checkedAlready };
      if (input.completed && checkedAlready && entry.responseActor &&
          entry.responseActor !== uid && !entry.confirmations?.includes(uid)) {
        const recipients = await sharingWatchers(tx, owner, {
          tasks: new Set([item]), projects: new Set([object.data.project_id]), bundles: new Set(),
        });
        tx.set(scope.rows.doc(key), {
          ...entry, confirmations: [...new Set([entry.responseActor, uid,
            ...(entry.confirmations ?? [])].filter(Boolean))].sort(),
        });
        signal(tx, [owner, ...recipients]);
      }
      tx.create(receipt, { signature, result });
      return result;
    }
    const automatic = before.resolution_origin === 'automatic';
    const concurrentValue = value && before.revision !== input.baseRevision &&
      entry.inputBaseRevision === input.baseRevision;
    if ((before.revision !== input.baseRevision && !automatic && !concurrentValue) ||
        (before.status !== 'pending' && !automatic && !concurrentValue && !path.rights.correct)) {
      throw new HttpsError('failed-precondition', 'The entry has changed. Load it again.');
    }
    const now = Date.now();
    const seconds = Math.floor(now / 1000);
    const [existingValue] = value ? await findPrivateRows(tx, scope, head, [
      ['table', 'task_entry_values'], ['data.entry_id', entryId],
    ]) : [];
    const measurement = value ? measuredValue(rules, input.value, entryId, existingValue?.data, seconds) : null;
    const sameMeasurement = concurrentValue && existingValue && before.performed_on === input.performedOn &&
      ['number_value', 'duration_seconds', 'time_minutes', 'day_offset', 'unit_key']
        .every((field) => measurement[field] === existingValue.data[field]);
    if (sameMeasurement) {
      const result = { revision: before.revision, completed: true };
      tx.create(receipt, { signature, result });
      return result;
    }
    const recipients = await sharingWatchers(tx, owner, {
      tasks: new Set([item]), projects: new Set([object.data.project_id]), bundles: new Set(),
    });
    const sequence = (head.get('sequence') ?? 0) + 1;
    const publish = (result, changed) => {
      tx.set(scope.account, { sequence }, { merge: true });
      tx.set(scope.signal, { revision: sequence }, { merge: true });
      tx.create(scope.commits.doc(commitId(sequence)), { rows: changed });
      tx.create(receipt, { signature, result });
      signal(tx, [owner, ...recipients]);
      return result;
    };
    const incoming = {
      operation, actor: uid, values: measurement, performedOn: input.performedOn,
      captureAt: value ? comparableCaptureTime(input.captureAt, now) : null, acceptedAt: now,
    };
    const revision = before.revision + 1;
    let selected = incoming;
    if (concurrentValue) {
      if (!existingValue) {
        throw new HttpsError('failed-precondition', 'The previous measurement is unavailable.');
      }
      const current = {
        operation: entry.fieldOperations?.answer ?? entry.operation,
        actor: entry.responseActor ?? entry.actor ?? owner,
        values: existingValue.data, performedOn: before.performed_on,
        captureAt: entry.valueCaptureAt ?? null,
        acceptedAt: entry.sharedCaptureAt ?? (before.finalized_at ?? seconds) * 1000,
      };
      const conflicts = scope.account.collection('conflicts');
      const previousVariants = await tx.get(conflicts.where('row', '==', key));
      const candidates = new Map(previousVariants.docs.map((doc) => doc.data())
        .filter((variant) => variant.kind === 'sharedValue' && variant.baseRevision === input.baseRevision)
        .map((variant) => [variant.operation, {
          ...variant, acceptedAt: variant.acceptedAt ?? (variant.values.updated_at ?? seconds) * 1000,
        }]));
      candidates.set(current.operation, current);
      candidates.set(incoming.operation, incoming);
      const useClock = [...candidates.values()].every((candidate) =>
        Number.isSafeInteger(candidate.captureAt) && Number.isSafeInteger(candidate.acceptedAt),
      );
      selected = [...candidates.values()].reduce((winner, candidate) => {
        const timeOrder = useClock
          ? Math.floor(candidate.captureAt / 1000) - Math.floor(winner.captureAt / 1000) : 0;
        return (timeOrder || compareId(candidate.operation, winner.operation)) > 0 ? candidate : winner;
      });
      for (const variant of [current, incoming]) {
        if (variant.operation === selected.operation) continue;
        tx.set(conflicts.doc(hash(JSON.stringify([key, variant.operation]))), {
          ...variant, row: key, field: 'answer', kind: 'sharedValue', baseRevision: input.baseRevision,
        });
      }
      if (selected.operation === current.operation) {
        tx.set(scope.rows.doc(key), {
          ...entry, data: { ...before, revision }, valueConflictBase: input.baseRevision,
        });
        return publish({ revision, completed: true, conflict: true }, [key]);
      }
    }
    const answered = value || (checkbox ? input.completed : input.answer !== null);
    const yes = checkbox ? input.completed : input.answer;
    const success = checkbox ? input.completed : yes === (rules.success_value === 1);
    const data = {
      ...before, updated_at: seconds, revision,
      status: !answered ? 'pending' : value ? 'recorded' : success ? 'success' : 'failure',
      checkbox_value: value || !answered ? null : yes ? 1 : 0,
      number_value: selected.values?.number_value ?? null,
      performed_on: answered ? selected.performedOn : null,
      performed_on_source: answered ? 'user' : null,
      responded_at: answered ? Math.floor((selected.captureAt ?? selected.acceptedAt) / 1000) : null,
      finalized_at: answered ? Math.floor(selected.acceptedAt / 1000) : null,
      effective_at: answered ? Math.floor(selected.acceptedAt / 1000) : null,
      resolution_origin: answered ? 'manual' : null,
      applied_missed_policy: null, applied_missed_consequence: null,
    };
    const result = { revision, completed: answered, ...(concurrentValue ? { conflict: true } : {}) };
    const { virtual, ...existing } = entry;
    tx.set(scope.rows.doc(key), {
      ...existing, data, actor: selected.actor,
      firstClosedAt: entry.firstClosedAt ?? (answered ? now : null),
      sharedCaptureAt: answered ? selected.acceptedAt : null,
      responseActor: concurrentValue ? selected.actor : entry.responseActor ?? uid,
      correctedBy: concurrentValue ? entry.correctedBy ?? null : before.status === 'pending' ? null : uid,
      confirmations: [],
      fieldOperations: { ...entry.fieldOperations, answer: selected.operation },
      operation: selected.operation, inputBaseRevision: input.baseRevision,
      valueConflictBase: concurrentValue ? input.baseRevision : null,
      valueCaptureAt: selected.captureAt,
    });
    const changed = [key];
    if (selected.values) {
      const valueKey = rowId('task_entry_values', [selected.values.id]);
      tx.set(scope.rows.doc(valueKey), {
        table: 'task_entry_values', key: [selected.values.id], data: selected.values,
        actor: selected.actor, operation: selected.operation,
      });
      changed.push(valueKey);
    }
    return publish(result, changed);
  });
}

async function sharing(request) {
  const { input, uid } = requestScope(request);
  switch (input.action) {
    case 'invite': return createInvitation(uid, input);
    case 'accept':
    case 'decline':
    case 'withdraw':
    case 'revise': return updateInvitation(uid, input);
    case 'access':
    case 'revoke':
    case 'leave': return updateGrant(uid, input);
    case 'listInvitations':
    case 'listGrants': return listSharing(uid, input);
    case 'readTask': return readSharedTask(uid, input);
    case 'readProject': return readSharedProject(uid, input);
    case 'readBundle': return readSharedBundle(uid, input);
    case 'day': return sharedDay(uid, input);
    case 'createProjectContent': return createProjectContent(uid, input);
    case 'recordCheckbox':
    case 'recordBoolean':
    case 'recordValue': return recordSharedAnswer(uid, input);
    default: throw new HttpsError('invalid-argument', 'Unknown sharing action.');
  }
}

module.exports = { sharing };
