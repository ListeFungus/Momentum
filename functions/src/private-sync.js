const { createHash } = require('node:crypto');
const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { db, dataObject, documentId, pairId, signedIn } = require('./access');
const rowSchema = require('./personal-row-schema.json');

const format = 26;
const pageSize = 12;
const maxChanges = 120;
const maxPayloadSize = 650_000;

const schemas = {
  projects: ['id'],
  aufgaben: ['id'],
  task_definition_versions: ['id'],
  task_entries: ['id'],
  task_entry_values: ['id'],
  task_value_bundles: ['id'],
  task_value_bundle_versions: ['id'],
  task_card_metric_preferences: ['id'],
  task_pending_definition_changes: ['id'],
  task_project_assignment_changes: ['id'],
  task_correction_operations: ['id'],
  task_correction_items: ['id'],
  task_planning_interruptions: ['id'],
  entity_deletion_markers: ['entity_type', 'entity_id'],
  project_deletion_batches: ['id'],
  project_deletion_batch_items: ['batch_id', 'object_type', 'object_id'],
  card_display_settings: ['id'],
  card_expansion_preferences: ['id'],
  calendar_settings: ['id'],
  task_type_changes: ['id'],
  task_display_groups: ['id'],
  task_display_group_members: ['task_id'],
};

const finalDeletionTables = new Set(['aufgaben', 'projects', 'task_value_bundles']);
const answerFields = new Set([
  'status', 'checkbox_value', 'number_value', 'performed_on', 'performed_on_source',
  'responded_at', 'finalized_at', 'effective_at', 'resolution_origin',
  'applied_missed_policy', 'applied_missed_consequence',
]);

const invalid = () => new HttpsError('invalid-argument', 'Invalid private change.');
const hash = (value) => createHash('sha256').update(value).digest('hex');
const rowId = (table, key) => hash(JSON.stringify([table, key]));
const commitId = (number) => String(number).padStart(16, '0');
const equal = (first, second) => first === second;

function accountScope(request) {
  const uid = signedIn(request);
  const input = dataObject(request.data);
  if (input.account !== uid) throw new HttpsError('permission-denied', 'Account changed.');
  if (input.schema !== format) {
    throw new HttpsError('failed-precondition', 'Update Momentum to sync this account.');
  }
  const account = db.collection('accounts').doc(uid);
  return {
    uid, input, account,
    rows: account.collection('rows'),
    receipts: account.collection('operations'),
    commits: account.collection('changes'),
    signal: db.collection('syncSignals').doc(uid),
  };
}

function validateImage(input, columns, key) {
  if (input === null) return null;
  const image = dataObject(input);
  for (const [field, value] of Object.entries(image)) {
    if (!/^[a-z][a-z0-9_]{0,62}$/.test(field) || field === 'constructor' ||
        (value !== null && typeof value !== 'string' && !Number.isFinite(value))) {
      throw invalid();
    }
  }
  if (columns.some((column, i) => image[column] !== key[i])) throw invalid();
  return Object.fromEntries(Object.entries(image).sort(([first], [second]) =>
    first.localeCompare(second, 'en')));
}

function validateChange(input) {
  const { table, key, before, after } = dataObject(input);
  if (typeof table !== 'string' || !Object.hasOwn(schemas, table) || !Array.isArray(key)) {
    throw invalid();
  }
  const keys = schemas[table];
  if (keys.length !== key.length || key.some((part) =>
    !(Number.isSafeInteger(part) || (typeof part === 'string' && part.length > 0 && part.length <= 512)))) {
    throw invalid();
  }
  return {
    table, key,
    before: validateImage(before, keys, key),
    after: validateImage(after, keys, key),
    id: rowId(table, key),
  };
}

function validateFullRow(table, row) {
  const expected = rowSchema[table];
  if (!row || !expected || Object.keys(row).length !== Object.keys(expected).length) throw invalid();
  for (const [field, kind] of Object.entries(expected)) {
    const value = row[field];
    if (value === null && kind.endsWith('?')) continue;
    const type = kind.replace(/\?$/, '');
    const valid = type === 'string' ? typeof value === 'string'
      : type === 'bool' ? value === 0 || value === 1
      : type === 'double' ? Number.isFinite(value)
      : type === 'int' ? Number.isSafeInteger(value)
      : type === 'dateTime' && (Number.isSafeInteger(value) ||
        (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value)));
    if (!valid) throw invalid();
  }
}
function references(change) {
  const image = change.after;
  if (!image) return [];
  const parents = [];
  if (image.task_id) parents.push(rowId('aufgaben', [image.task_id]));
  if (image.first_task_id) parents.push(rowId('aufgaben', [image.first_task_id]));
  if (image.second_task_id) parents.push(rowId('aufgaben', [image.second_task_id]));
  if (image.bundle_id) parents.push(rowId('task_value_bundles', [image.bundle_id]));
  if (image.entry_id) parents.push(rowId('task_entries', [image.entry_id]));
  if (image.project_id && (change.table === 'aufgaben' || change.table === 'task_value_bundles')) {
    parents.push(rowId('projects', [image.project_id]));
  }
  if (image.group_id) parents.push(rowId('task_display_groups', [image.group_id]));
  return parents;
}

function importsOf(accountSnapshot) {
  return accountSnapshot.get('imports') ?? [];
}

function privateScope(uid) {
  const account = db.collection('accounts').doc(uid);
  return {
    uid, account,
    rows: account.collection('rows'),
    receipts: account.collection('operations'),
    commits: account.collection('changes'),
    signal: db.collection('syncSignals').doc(uid),
  };
}

async function privateRows(tx, scope, head, ids) {
  const resolved = new Map();
  if (!ids.length) return resolved;
  for (const id of importsOf(head)) {
    const staged = scope.account.collection('imports').doc(id).collection('rows');
    const snapshots = await tx.getAll(...ids.map((key) => staged.doc(key)));
    for (const snapshot of snapshots) {
      if (snapshot.exists) resolved.set(snapshot.id, snapshot.data());
    }
  }
  const snapshots = await tx.getAll(...ids.map((key) => scope.rows.doc(key)));
  for (const snapshot of snapshots) {
    if (snapshot.exists) resolved.set(snapshot.id, snapshot.data());
  }
  return resolved;
}

async function findPrivateRows(tx, scope, head, filters) {
  const filtered = (collection) => filters.reduce(
    (query, [field, value]) => query.where(field, Array.isArray(value) ? 'in' : '==', value),
    collection,
  );
  const matching = new Set((await tx.get(filtered(scope.rows))).docs.map((row) => row.id));
  for (const id of importsOf(head)) {
    const staged = scope.account.collection('imports').doc(id).collection('rows');
    for (const record of (await tx.get(filtered(staged))).docs) matching.add(record.id);
  }
  const rows = await privateRows(tx, scope, head, [...matching]);
  function valueOf(record, field) {
    return field.split('.').reduce((value, part) => value?.[part], record);
  }
  return [...rows.values()].filter((row) => row.data && filters.every(
    ([field, value]) => Array.isArray(value) ? value.includes(valueOf(row, field))
      : valueOf(row, field) === value,
  ));
}

async function sharingWatchers(tx, uid, { tasks, projects, bundles }) {
  const active = await tx.get(db.collection('sharingGrants').where('owner', '==', uid)
    .where('active', '==', true));
  const watching = new Set();
  const checked = new Map();
  for (const grant of active.docs.map((snapshot) => snapshot.data())) {
    const allowed = grant.kind === 'task' ? tasks.has(grant.objectId)
      : grant.kind === 'project' ? projects.has(grant.objectId)
      : bundles.has(grant.objectId);
    if (!allowed) continue;
    if (!checked.has(grant.recipient)) {
      checked.set(grant.recipient, await tx.get(db.collection('connections').doc(pairId(uid, grant.recipient))));
    }
    const pair = checked.get(grant.recipient);
    if (!pair.get('blockedBy')?.length && (pair.get('blockEpoch') ?? 0) === grant.blockEpoch) {
      watching.add(grant.recipient);
    }
  }
  return watching;
}

function mergeRow(change, current, operation) {
  if (change.after === null) {
    if (change.table === 'entity_deletion_markers') return current;
    return { data: null, operation, fieldOperations: {} };
  }
  if (current?.data === null && finalDeletionTables.has(change.table)) return current;
  if (current?.data === null && change.before !== null) return current;
  if (!current?.data) {
    if (change.before !== null) return current;
    return { data: change.after, operation, fieldOperations: {} };
  }

  const data = { ...current.data };
  const fieldOperations = { ...current.fieldOperations };
  const previous = change.before ?? {};
  const incoming = change.after;
  const conflicts = [];
  const isAnswer = change.table === 'task_entries';
  let answerApplied;
  let confirmsCheckbox = false;
  const changedAnswer = isAnswer && [...answerFields].some((field) =>
    !equal(previous[field], incoming[field]));
  if (changedAnswer) {
    const sameAnswer = [...answerFields].every((field) =>
      equal(incoming[field], data[field]));
    const causal = [...answerFields].every((field) =>
      equal(previous[field], data[field]));
    const existingOperation = fieldOperations.answer ?? current.operation;
    const priority = (row) => row.resolution_origin === 'manual' ? 2
      : row.status && row.status !== 'pending' ? 1 : 0;
    const given = priority(incoming);
    const existing = priority(data);
    confirmsCheckbox = !causal && previous.status === 'pending' &&
      given === 2 && existing === 2 && incoming.status === 'success' && data.status === 'success' &&
      incoming.checkbox_value === 1 && data.checkbox_value === 1 &&
      incoming.performed_on === data.performed_on;
    const useIncoming = !confirmsCheckbox && (causal || given > existing ||
      (given === existing && operation > existingOperation));
    answerApplied = !confirmsCheckbox && (sameAnswer || useIncoming);
    if (!confirmsCheckbox && !sameAnswer && !causal && given === existing && given === 2) {
      conflicts.push({
        field: 'answer',
        operation: useIncoming ? existingOperation : operation,
        values: Object.fromEntries([...answerFields].map((field) =>
          [field, (useIncoming ? data : incoming)[field] ?? null])),
      });
    }
    if (useIncoming) {
      for (const field of answerFields) {
        if (Object.hasOwn(incoming, field)) data[field] = incoming[field];
      }
      fieldOperations.answer = operation;
    }
  }

  for (const [field, value] of Object.entries(incoming)) {
    if ((isAnswer && answerFields.has(field)) || equal(previous[field], value)) continue;
    if (equal(data[field], previous[field]) ||
        operation > (fieldOperations[field] ?? current.operation)) {
      data[field] = value;
      fieldOperations[field] = operation;
    }
  }
  return { data, operation, fieldOperations, conflicts, answerApplied, confirmsCheckbox };
}

async function submitPrivateChange(request) {
  const scope = accountScope(request);
  const { input, rows, account, receipts, commits, signal, uid } = scope;
  const operation = documentId(input.operation);
  if (!Array.isArray(input.changes) || !input.changes.length ||
      input.changes.length > maxChanges ||
      Buffer.byteLength(JSON.stringify(input.changes)) > maxPayloadSize) {
    throw invalid();
  }
  const changes = input.changes.map(validateChange);
  const signature = hash(JSON.stringify(changes));
  const receipt = receipts.doc(operation);
  const referencesById = new Set(changes.flatMap(references));
  const ids = [...new Set([...changes.map((change) => change.id), ...referencesById])];

  return db.runTransaction(async (tx) => {
    const [existing, head] = await tx.getAll(receipt, account);
    if (existing.exists) {
      if (existing.get('signature') !== signature) {
        throw new HttpsError('already-exists', 'This operation identifier was already used.');
      }
      return { sequence: existing.get('sequence'), denied: existing.get('denied') };
    }
    if (head.get('closing') === true) {
      throw new HttpsError('failed-precondition', 'Account is being closed.');
    }
    const previous = await privateRows(tx, scope, head, ids);
    const next = new Map();
    const denied = new Set();
    const answerDecisions = new Map();
    for (const change of changes) {
      const current = next.get(change.id) ?? previous.get(change.id);
      if (change.table === 'task_entry_values') {
        const linked = (change.after ?? change.before).entry_id;
        const decision = answerDecisions.get(linked);
        if (decision === false) {
          denied.add(change.id);
          continue;
        }
        if (decision === true && change.after) {
          next.set(change.id, {
            data: change.after, operation, fieldOperations: {},
            table: change.table, key: change.key, actor: uid,
          });
          continue;
        }
      }
      const merged = mergeRow(change, current, operation);
      if (merged === current) {
        denied.add(change.id);
        continue;
      }
      const { answerApplied, confirmsCheckbox, ...fields } = merged;
      if (answerApplied !== undefined && change.table === 'task_entries') {
        answerDecisions.set(change.key[0], answerApplied);
      }
      const recordedAt = Date.now();
      next.set(change.id, {
        ...fields, table: change.table, key: change.key, actor: uid,
        creator: current?.creator ?? uid,
        firstSeenAt: current?.firstSeenAt ?? recordedAt,
        projectAssignedAt: current?.data?.project_id === fields.data?.project_id
          ? current?.projectAssignedAt ?? recordedAt : recordedAt,
        noteChangedAt: current?.data?.note === fields.data?.note
          ? current?.noteChangedAt ?? 0 : recordedAt,
        ...(change.table === 'task_entries' ? {
          responseActor: current?.responseActor ??
            (fields.data?.resolution_origin === 'manual' ? uid : null),
          correctedBy: current?.data && current.data.status !== 'pending' &&
            answerApplied === true ? uid : current?.correctedBy ?? null,
          confirmations: confirmsCheckbox
            ? [...new Set([current?.responseActor, ...(current?.confirmations ?? []), uid].filter(Boolean))].sort()
            : answerApplied ? [] : current?.confirmations ?? [],
          sharedCaptureAt: answerApplied ? null : current?.sharedCaptureAt ?? null,
          inputBaseRevision: answerApplied ? null : current?.inputBaseRevision ?? null,
          valueConflictBase: answerApplied ? null : current?.valueConflictBase ?? null,
          valueCaptureAt: answerApplied ? null : current?.valueCaptureAt ?? null,
          firstClosedAt: current?.firstClosedAt ??
            (fields.data?.status && fields.data.status !== 'pending'
              ? (fields.data.responded_at ?? fields.data.finalized_at ?? Math.floor(recordedAt / 1000)) * 1000
              : null),
        } : {}),
      });
    }
    for (const change of changes) {
      for (const parent of references(change)) {
        const existingParent = next.get(parent) ?? previous.get(parent);
        if (!existingParent?.data && next.get(change.id)?.data) {
          throw new HttpsError('failed-precondition', 'A related record is no longer available.');
        }
      }
    }
    const sequence = (head.get('sequence') ?? 0) + 1;
    let watchers = [];
    if (head.get('hasSharing') === true) {
      const tasks = new Set();
      const projects = new Set();
      const bundles = new Set();
      for (const change of changes) {
        const row = change.after ?? change.before;
        if (!row) continue;
        if (change.table === 'projects') projects.add(row.id);
        if (change.table === 'task_value_bundles') bundles.add(row.id);
        if (change.table === 'task_value_bundle_versions') bundles.add(row.bundle_id);
        if (change.table === 'aufgaben') {
          tasks.add(row.id);
          projects.add(change.before?.project_id);
          projects.add(change.after?.project_id);
        }
        if (['task_entries', 'task_definition_versions', 'task_type_changes'].includes(change.table)) {
          tasks.add(row.task_id);
        }
        if (change.table === 'task_entry_values') {
          tasks.add((next.get(rowId('task_entries', [row.entry_id])) ??
            previous.get(rowId('task_entries', [row.entry_id])))?.data?.task_id);
        }
      }
      for (const task of tasks) {
        projects.add((next.get(rowId('aufgaben', [task])) ??
          previous.get(rowId('aufgaben', [task])))?.data?.project_id);
      }
      watchers = await sharingWatchers(tx, uid, { tasks, projects, bundles });
    }
    for (const [id, value] of next) {
      const { conflicts, ...row } = value;
      tx.set(rows.doc(id), row);
      for (const conflict of conflicts ?? []) {
        const conflictId = hash(JSON.stringify([id, conflict.field, conflict.operation]));
        tx.set(account.collection('conflicts').doc(conflictId), { row: id, ...conflict });
      }
    }
    tx.set(account, { sequence }, { merge: true });
    tx.set(signal, { revision: sequence }, { merge: true });
    for (const watcher of watchers) {
      tx.set(db.collection('syncSignals').doc(watcher), {
        sharingRevision: FieldValue.increment(1),
      }, { merge: true });
    }
    tx.create(commits.doc(commitId(sequence)), { rows: [...new Set([...next.keys(), ...denied])] });
    tx.create(receipt, { signature, sequence, denied: denied.size });
    return { sequence, denied: denied.size };
  });
}

async function pullPrivateChanges(request) {
  const scope = accountScope(request);
  const { input, account, commits } = scope;
  const cursor = input.cursor;
  const until = input.until ?? null;
  if (!Number.isSafeInteger(cursor) || cursor < 0 ||
      (until !== null && (!Number.isSafeInteger(until) || until < cursor))) {
    throw new HttpsError('invalid-argument', 'Invalid sync cursor.');
  }
  return db.runTransaction(async (tx) => {
    const head = await tx.get(account);
    const revision = head.get('sequence') ?? 0;
    if (cursor > revision) {
      throw new HttpsError('out-of-range', 'The saved sync position is ahead of the account.');
    }
    if (until !== null && until !== revision) {
      throw new HttpsError('aborted', 'The source changed during this download.');
    }
    const page = await tx.get(commits.orderBy(FieldPath.documentId())
      .startAfter(commitId(cursor)).limit(pageSize));
    const changes = page.docs;
    const importIndex = changes.findIndex((doc) => doc.get('importId'));
    let slice = changes;
    let afterImportRow = null;
    let ids;
    if (importIndex === 0) {
      const importId = changes[0].get('importId');
      const collection = account.collection('imports').doc(importId).collection('rows');
      let query = collection.orderBy(FieldPath.documentId()).limit(100);
      if (input.afterImportRow != null) {
        query = query.startAfter(documentId(input.afterImportRow));
      }
      const imported = await tx.get(query);
      ids = imported.docs.map((doc) => doc.id);
      if (imported.size === 100) {
        afterImportRow = imported.docs.at(-1).id;
        slice = [];
      } else {
        slice = changes.slice(0, 1);
      }
    } else {
      if (importIndex > 0) slice = changes.slice(0, importIndex);
      ids = [...new Set(slice.flatMap((doc) => doc.get('rows')))];
    }
    const found = await privateRows(tx, scope, head, ids);
    return {
      revision,
      cursor: slice.length ? Number(slice.at(-1).id) : cursor,
      afterImportRow,
      ...(input.includeServerTime === true ? { serverTime: Date.now() } : {}),
      rows: [...found.values()].map(({ table, key, data }) => ({ table, key, data })),
    };
  }, { readOnly: true });
}

function importStatus(snapshot) {
  const fields = snapshot.data();
  if (!fields) return { state: 'missing' };
  const { state, uploaded, sourceRows, staged, revision, digest, baseRevision } = fields;
  return { state, uploaded, sourceRows, staged, revision, digest, baseRevision };
}

async function privateImport(request) {
  const scope = accountScope(request);
  const { input, account, commits, signal, uid } = scope;
  const id = documentId(input.importId);
  const ref = account.collection('imports').doc(id);
  if (input.action === 'status') return importStatus(await ref.get());
  return db.runTransaction(async (tx) => {
    const [head, existing] = await tx.getAll(account, ref);
    const current = existing.data();
    const revision = head.get('sequence') ?? 0;
    if (head.get('closing') === true) {
      throw new HttpsError('failed-precondition', 'Account is being closed.');
    }
    if (input.action === 'start') {
      if (current) return importStatus(existing);
      if (!Number.isSafeInteger(input.rows) || input.rows < 0 ||
          input.rows > 1_000_000 || typeof input.digest !== 'string' ||
          !/^[a-f0-9]{64}$/.test(input.digest)) {
        throw invalid();
      }
      const status = {
        state: 'staged',
        baseRevision: revision,
        uploaded: 0,
        staged: 0,
        sourceRows: input.rows,
        digest: input.digest,
        runningDigest: '0'.repeat(64),
      };
      tx.create(ref, status);
      return status;
    }
    if (!current) throw new HttpsError('not-found', 'Import not found.');
    if (input.action === 'cancel') {
      if (current.state === 'staged') tx.update(ref, { state: 'cancelled' });
      return { state: current.state === 'staged' ? 'cancelled' : current.state };
    }
    if (current.state === 'active' && input.action === 'activate') {
      return importStatus(existing);
    }
    if (current.state !== 'staged') {
      throw new HttpsError('failed-precondition', 'Import is no longer being prepared.');
    }
    if (current.baseRevision !== revision) {
      throw new HttpsError('aborted', 'The account changed during import. Prepare a new preview.');
    }
    if (input.action === 'activate') {
      if (current.uploaded !== current.sourceRows || current.digest !== current.runningDigest) {
        throw new HttpsError('failed-precondition', 'Import is incomplete.');
      }
      const sequence = revision + 1;
      tx.update(ref, { state: 'active', revision: sequence });
      tx.set(account, {
        imports: [...importsOf(head), id], sequence,
      }, { merge: true });
      tx.set(signal, { revision: sequence }, { merge: true });
      tx.create(commits.doc(commitId(sequence)), { importId: id });
      return { state: 'active', revision: sequence };
    }
    if (input.action !== 'stage' || !Number.isSafeInteger(input.offset) ||
        input.offset < 0 || typeof input.chunk !== 'string' ||
        Buffer.byteLength(input.chunk) > maxPayloadSize) {
      throw invalid();
    }
    const chunkHash = hash(input.chunk);
    const receipt = ref.collection('pages').doc(commitId(input.offset));
    const oldPage = await tx.get(receipt);
    if (oldPage.exists) {
      if (oldPage.get('hash') !== chunkHash) {
        throw new HttpsError('already-exists', 'This chunk has already been uploaded.');
      }
      return importStatus(existing);
    }
    let chunk;
    try {
      chunk = JSON.parse(input.chunk);
    } catch {
      throw invalid();
    }
    if (!Array.isArray(chunk) || !chunk.length || chunk.length > maxChanges ||
        input.offset !== current.uploaded || input.offset + chunk.length > current.sourceRows) {
      throw invalid();
    }
    const changes = chunk.map(validateChange);
    if (changes.some((change) => change.before !== null || !change.after)) throw invalid();
    const ids = changes.map((change) => change.id);
    if (new Set(ids).size !== ids.length) throw invalid();
    const referencesById = [...new Set(changes.flatMap(references))];
    const needed = [...new Set([...ids, ...referencesById])];
    const stagedRows = ref.collection('rows');
    const known = await privateRows(tx, scope, head, needed);
    const staged = await tx.getAll(...needed.map((key) => stagedRows.doc(key)));
    const queued = new Set(staged.filter((snapshot) => snapshot.exists).map((snapshot) => snapshot.id));
    const inserts = changes.filter((change) => !known.has(change.id) && !queued.has(change.id));
    const incoming = new Set(inserts.map((change) => change.id));
    for (const change of inserts) {
      // Adopt identity by origin key. Existing identities (including
      // tombstones) remain authoritative, even under a different title.
      if (references(change).some((parent) =>
        !known.get(parent)?.data && !queued.has(parent) && !incoming.has(parent))) {
        throw new HttpsError('failed-precondition', 'The backup refers to data that is no longer available.');
      }
      tx.create(stagedRows.doc(change.id), {
        table: change.table, key: change.key, data: change.after,
        actor: uid, operation: id, fieldOperations: {},
      });
    }
    const update = {
      uploaded: current.uploaded + changes.length,
      staged: current.staged + inserts.length,
      runningDigest: hash(current.runningDigest + chunkHash),
    };
    tx.create(receipt, { hash: chunkHash });
    tx.update(ref, update);
    return { state: 'staged', ...update };
  });
}

module.exports = {
  submitPrivateChange, pullPrivateChanges, privateImport,
  privateScope, privateRows, findPrivateRows, rowId, commitId,
  validateChange, validateFullRow, hash, sharingWatchers,
};
