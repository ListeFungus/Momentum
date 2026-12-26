import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createHash } from 'node:crypto';

const require = createRequire(new URL('../functions/package.json', import.meta.url));
const { PNG } = require('pngjs');

const projectId = process.env.GCLOUD_PROJECT;
assert.equal(projectId, 'demo-momentum', 'Tests must use the isolated demo project');
assert.ok(process.env.FIREBASE_AUTH_EMULATOR_HOST);
assert.ok(process.env.FIRESTORE_EMULATOR_HOST);

const authBase = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`;
const firestoreBase = `http://${process.env.FIRESTORE_EMULATOR_HOST}`;
const documentUrl = `${firestoreBase}/v1/projects/${projectId}/databases/(default)/documents/probe/blocked`;

const signup = await fetch(`${authBase}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`, {
  method: 'POST',
  headers: { 'content-type': 'application/json' },
  body: JSON.stringify({
    email: `smoke-${Date.now()}@example.test`,
    password: 'emulator-only-password',
    returnSecureToken: true,
  }),
});
if (signup.status !== 200) {
  throw new Error(`Auth emulator sign-up failed (${signup.status}): ${await signup.text()}`);
}
const { idToken } = await signup.json();
assert.ok(idToken, 'Auth emulator did not return an ID token');

for (const [action, options] of [
  ['read', { method: 'GET' }],
  ['write', {
    method: 'PATCH',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ fields: { value: { stringValue: 'blocked' } } }),
  }],
]) {
  const response = await fetch(documentUrl, {
    ...options,
    headers: { ...options.headers, authorization: `Bearer ${idToken}` },
  });
  if (response.status !== 403) {
    throw new Error(`Authenticated ${action} must be denied (${response.status}): ${await response.text()}`);
  }
}

const hub = await fetch('http://127.0.0.1:4400/emulators');
assert.equal(hub.status, 200);
const emulators = await hub.json();
for (const name of ['auth', 'firestore', 'functions', 'storage']) {
  assert.ok(emulators[name], `${name} emulator is missing`);
}

const authApi = `${authBase}/identitytoolkit.googleapis.com/v1`;
const runId = Date.now().toString(36);
const password = 'emulator-only-password';
const json = { 'content-type': 'application/json' };
let measuredTraffic;

async function post(url, data, token) {
  const headers = token ? { ...json, authorization: `Bearer ${token}` } : json;
  const body = JSON.stringify(data);
  const response = await fetch(url, { method: 'POST', headers, body });
  const result = await response.text();
  if (measuredTraffic) {
    measuredTraffic.calls++;
    measuredTraffic.requestBytes += Buffer.byteLength(body);
    measuredTraffic.responseBytes += Buffer.byteLength(result);
  }
  return { status: response.status, body: JSON.parse(result) };
}

async function account(label) {
  const email = `${label}-${runId}@example.test`;
  const result = await post(`${authApi}/accounts:signUp?key=demo-key`, {
    email, password, returnSecureToken: true,
  });
  assert.equal(result.status, 200);
  const mail = await post(`${authApi}/accounts:sendOobCode?key=demo-key`, {
    requestType: 'VERIFY_EMAIL', idToken: result.body.idToken,
  });
  assert.equal(mail.status, 200);
  const response = await fetch(`${authBase}/emulator/v1/projects/${projectId}/oobCodes`);
  assert.equal(response.status, 200);
  const { oobCodes } = await response.json();
  const link = oobCodes.find((entry) => entry.email === email && entry.requestType === 'VERIFY_EMAIL');
  assert.ok(link?.oobCode);
  const verify = await post(`${authApi}/accounts:update?key=demo-key`, { oobCode: link.oobCode });
  assert.equal(verify.status, 200);
  const session = await post(`${authApi}/accounts:signInWithPassword?key=demo-key`, {
    email, password, returnSecureToken: true,
  });
  assert.equal(session.status, 200);
  return { uid: session.body.localId, token: session.body.idToken, email };
}

async function call(name, who, data, expected = 200) {
  const { host, port } = emulators.functions;
  const result = await post(
    `http://${host}:${port}/${projectId}/europe-west3/${name}`,
    { data }, who?.token,
  );
  assert.equal(result.status, expected, `${name} ${data.action ?? ''}: ${JSON.stringify(result.body.error)}`);
  return result.body.result;
}

const contacts = (who, action, data = {}, expected) =>
  call('profilesAndConnections', who, { account: who.uid, action, ...data }, expected);

await call('accountStatus', null, {}, 401);
await call('accountStatus', { token: idToken }, {}, 403);
const [max, anna, guest] = await Promise.all(['max', 'anna', 'gast'].map(account));
assert.deepEqual(await call('accountStatus', max, {}), { uid: max.uid });

const annaHandle = `anna.${runId}`;
await contacts(max, 'saveProfile', { handle: `max.${runId}`, name: 'Max' });
await contacts(anna, 'saveProfile', { handle: annaHandle, name: 'Anna' });
await contacts(guest, 'saveProfile', { handle: `gast.${runId}`, name: 'Gast' });
await contacts(guest, 'saveProfile', { handle: annaHandle.toUpperCase(), name: 'Gast' }, 409);

const lookup = await contacts(max, 'find', { handle: `@${annaHandle.toUpperCase()}` });
assert.deepEqual(lookup.profile, { uid: anna.uid, handle: annaHandle, name: 'Anna', avatarVersion: null });
assert.equal((await contacts(max, 'find', { handle: `leer.${runId}` })).profile, null);
assert.deepEqual((await contacts(guest, 'list')).connections, []);

const invitationId = `first-${runId}`;
const outgoing = { target: anna.uid, invitationId };
const incoming = { target: max.uid, invitationId };
await contacts(max, 'invite', outgoing);
assert.equal((await contacts(anna, 'list')).connections[0].incoming, true);
await contacts(guest, 'accept', incoming, 403);
await contacts(max, 'accept', outgoing, 403);
assert.equal((await contacts(anna, 'decline', incoming)).connection.state, 'declined');
await contacts(anna, 'accept', incoming, 400);
await contacts(max, 'invite', outgoing);
assert.equal((await contacts(anna, 'list')).connections[0].state, 'declined');

const nextInvitation = `second-${runId}`;
await contacts(max, 'invite', { target: anna.uid, invitationId: nextInvitation });
const accepted = { target: max.uid, invitationId: nextInvitation };
assert.equal((await contacts(anna, 'accept', accepted)).connection.state, 'accepted');
assert.equal((await contacts(anna, 'accept', accepted)).connection.state, 'accepted');

const photo = new PNG({ width: 1, height: 1 });
photo.data.set([0, 100, 100, 255]);
const png = PNG.sync.write(photo).toString('base64');
const profile = (await contacts(anna, 'setAvatar', { png })).profile;
const avatar = { target: anna.uid, version: profile.avatarVersion };
assert.equal((await contacts(max, 'getAvatar', avatar)).png, png);
assert.equal((await contacts(guest, 'getAvatar', avatar)).png, null);
const storage = emulators.storage;
const objectPath = encodeURIComponent(`avatars/${anna.uid}/${profile.avatarVersion}.png`);
const direct = await fetch(
  `http://${storage.host}:${storage.port}/v0/b/${projectId}.appspot.com/o/${objectPath}?alt=media`,
  { headers: { authorization: `Firebase ${max.token}` } },
);
assert.equal(direct.status, 403);

await contacts(anna, 'block', { target: max.uid });
assert.equal((await contacts(max, 'find', { handle: annaHandle })).profile, null);
assert.equal((await contacts(max, 'getAvatar', avatar)).png, null);
assert.deepEqual((await contacts(max, 'list')).connections, []);
await contacts(max, 'invite', { target: anna.uid, invitationId: `blocked-${runId}` }, 404);

const privateScope = { account: max.uid, schema: 26 };
const otherSession = await post(`${authApi}/accounts:signInWithPassword?key=demo-key`, {
  email: max.email, password, returnSecureToken: true,
});
assert.equal(otherSession.status, 200);
const deviceB = { uid: max.uid, token: otherSession.body.idToken };
const project = { id: 'privat', name: 'Privater Projektname' };
const task = { id: 'einkauf', name: 'Einkaufen', project_id: project.id, erfassungsmodus: 'checkbox' };
const entry = {
  id: 'einkauf-erster-tag', task_id: task.id, status: 'pending',
  scheduled_date: '2026-12-15', revision: 0, note: 'Privater Eintrag',
};
const row = (table, before, after) => ({ table, key: [(after ?? before).id], before, after });
const create = {
  ...privateScope, operation: `create-${runId}`,
  changes: [row('projects', null, project), row('aufgaben', null, task), row('task_entries', null, entry)],
};
const submit = (who, input, expected) => call('submitPrivateChange', who, input, expected);
const pull = (who, input, expected) => call('pullPrivateChanges', who, input, expected);
assert.deepEqual(await submit(max, create), { sequence: 1, denied: 0 });
const firstPull = await pull(deviceB, { ...privateScope, cursor: 0 });
assert.equal(firstPull.revision, 1);
assert.equal(firstPull.rows.find((record) => record.table === 'aufgaben').data.name, 'Einkaufen');
await pull(guest, { ...privateScope, cursor: 0 }, 403);
assert.deepEqual(await pull(guest, { account: guest.uid, schema: 26, cursor: 0 }), {
  revision: 0, cursor: 0, rows: [], afterImportRow: null,
});
const complete = {
  ...privateScope,
  operation: `complete-${runId}`,
  changes: [row('task_entries', entry, {
    ...entry, status: 'success', checkbox_value: 1, resolution_origin: 'manual',
  })],
};
assert.deepEqual(await submit(deviceB, complete), { sequence: 2, denied: 0 });
assert.deepEqual(await submit(deviceB, complete), { sequence: 2, denied: 0 });
const completed = await pull(max, { ...privateScope, cursor: firstPull.cursor });
assert.equal(completed.rows.length, 1);
assert.equal(completed.rows[0].data.status, 'success');

const signalUrl = `${firestoreBase}/v1/projects/${projectId}/databases/(default)/documents/syncSignals/${max.uid}`;
for (const [who, status] of [[max, 200], [guest, 403]]) {
  const response = await fetch(signalUrl, { headers: { authorization: `Bearer ${who.token}` } });
  assert.equal(response.status, status);
}
const directWrite = await fetch(signalUrl, {
  method: 'PATCH',
  headers: { ...json, authorization: `Bearer ${max.token}` },
  body: JSON.stringify({ fields: { revision: { integerValue: '8' } } }),
});
assert.equal(directWrite.status, 403);

const sha = (text) => createHash('sha256').update(text).digest('hex');
const importId = `import-${runId}`;
const secondTask = { ...task, id: 'separater-einkauf', project_id: null };
const chunk = JSON.stringify([row('aufgaben', null, secondTask)]);
const digest = sha('0'.repeat(64) + sha(chunk));
const importStep = (action, data = {}, expected) => call(
  'privateImport', max, { ...privateScope, action, importId, ...data }, expected,
);
await importStep('start', { rows: 1, digest });
await importStep('activate', {}, 400);
await importStep('stage', { offset: 0, chunk });
await importStep('stage', { offset: 0, chunk });
assert.deepEqual((await pull(deviceB, { ...privateScope, cursor: 2 })).rows, []);
assert.equal((await importStep('activate')).state, 'active');
assert.equal((await importStep('activate')).state, 'active');
const afterImport = await pull(deviceB, { ...privateScope, cursor: 2 });
assert.equal(afterImport.cursor, 3);
assert.equal(afterImport.rows[0].data.id, secondTask.id);
assert.equal(afterImport.rows[0].data.name, task.name);

await contacts(anna, 'unblock', { target: max.uid });
const sharing = (who, action, data = {}, expected) =>
  call('sharing', who, { action, account: who.uid, ...data }, expected);
const shareId = `share-${runId}`;
const access = { owner: max.uid, taskId: task.id, grantId: shareId };
const nextEntry = { ...entry, id: 'einkauf-zweiter-tag', scheduled_date: '2026-12-16' };
await submit(max, {
  ...privateScope, operation: `schedule-${runId}`,
  changes: [row('task_entries', null, nextEntry)],
});
const draft = await sharing(max, 'invite', {
  kind: 'task', objectId: task.id, recipient: anna.uid, invitationId: shareId,
  rights: { record: true, correct: true }, history: false,
});
assert.equal(draft.invitation.status, 'pending');
assert.ok(!JSON.stringify(draft).includes(project.name));
await sharing(anna, 'readTask', access, 403);
await sharing(guest, 'accept', { invitationId: shareId, offerVersion: 1 }, 403);
const acceptance = { invitationId: shareId, offerVersion: 1 };
assert.equal((await sharing(anna, 'accept', acceptance)).invitation.status, 'accepted');
assert.equal((await sharing(anna, 'accept', acceptance)).invitation.grantId, shareId);
const shared = await sharing(anna, 'readTask', access);
assert.equal(shared.task.project_id, null);
assert.equal(shared.entries.length, 1);
assert.equal(shared.entries[0].record.id, nextEntry.id);
assert.equal(shared.entries[0].record.note, '');
const sharedChange = {
  ...access, entryId: nextEntry.id, operation: `shared-check-${runId}`,
  baseRevision: 0, grantVersion: 1, completed: true, performedOn: nextEntry.scheduled_date,
};
assert.deepEqual(await sharing(anna, 'recordCheckbox', sharedChange), { revision: 1, completed: true });
assert.deepEqual(await sharing(anna, 'recordCheckbox', sharedChange), { revision: 1, completed: true });
const ownerRead = await pull(max, { ...privateScope, cursor: 4 });
assert.equal(ownerRead.rows[0].data.status, 'success');
await sharing(max, 'revoke', { grantId: shareId, grantVersion: 1 });
await sharing(anna, 'readTask', access, 403);
await sharing(anna, 'recordCheckbox', sharedChange, 403);

const renewed = `renewed-${runId}`;
await sharing(max, 'invite', {
  kind: 'task', objectId: task.id, recipient: anna.uid, invitationId: renewed,
  rights: { record: true, correct: true }, history: false,
});
await sharing(anna, 'accept', { invitationId: renewed, offerVersion: 1 });
await sharing(anna, 'recordCheckbox', sharedChange, 403);
const afterRejoin = await sharing(anna, 'readTask', { ...access, grantId: renewed });
assert.ok(!afterRejoin.entries.some((item) => item.record.id === nextEntry.id));
await sharing(max, 'revoke', { grantId: renewed, grantVersion: 1 });

const historicView = `historic-view-${runId}`;
const currentProject = `current-project-${runId}`;
await sharing(max, 'invite', {
  kind: 'task', objectId: task.id, recipient: anna.uid, invitationId: historicView,
  rights: { record: false }, history: true,
});
await sharing(max, 'invite', {
  kind: 'project', objectId: project.id, recipient: anna.uid, invitationId: currentProject,
  rights: { record: true, correct: true }, history: false,
});
for (const invitationId of [historicView, currentProject]) {
  await sharing(anna, 'accept', { invitationId, offerVersion: 1 });
}
const oldAnswer = (await sharing(anna, 'readTask', { ...access, grantId: historicView }))
  .entries.find((item) => item.record.id === entry.id);
assert.equal(oldAnswer.record.status, 'success');
assert.equal(oldAnswer.correctionPath, null);
for (const grantId of [historicView, currentProject]) {
  await sharing(anna, 'recordCheckbox', {
    ...access, grantId, entryId: entry.id, grantVersion: 1, baseRevision: 0,
    operation: `invalid-combined-${grantId}`, completed: false, performedOn: entry.scheduled_date,
  }, 403);
}
await sharing(max, 'revoke', { grantId: historicView, grantVersion: 1 });
const stillShared = await sharing(anna, 'readTask', { ...access, grantId: currentProject });
assert.ok(!stillShared.entries.some((item) => item.record.id === entry.id));
await sharing(max, 'revoke', { grantId: currentProject, grantVersion: 1 });

const projectShare = `project-${runId}`;
await sharing(max, 'invite', {
  kind: 'project', objectId: project.id, recipient: guest.uid, invitationId: projectShare,
  rights: { record: true, correct: true, create: true }, history: true,
});
await sharing(guest, 'accept', { invitationId: projectShare, offerVersion: 1 });
assert.equal((await sharing(guest, 'readProject', { grantId: projectShare })).tasks[0].name, task.name);

const rowSchema = require('./src/personal-row-schema.json');
const defaultRow = (table, data) => ({
  ...Object.fromEntries(Object.entries(rowSchema[table]).map(([field, type]) =>
    [field, type.endsWith('?') ? null : type === 'string' ? '' : 0],
  )),
  ...data,
});
const guestTask = defaultRow('aufgaben', {
  id: 'guest-project-entry', name: 'Beitrag', project_id: project.id,
  task_type: 'task', erfassungsmodus: 'checkbox', recurrence: 'none',
  start_date: '2026-12-15', is_active: 1,
});
const guestVersion = defaultRow('task_definition_versions', {
  id: 'guest-project-entry-definition', task_id: guestTask.id, name: guestTask.name,
  project_id: project.id, version_number: 1, start_date: '2026-12-15',
  valid_from: '2026-12-15', task_type: 'task', capture_mode: 'checkbox',
});
const contribution = {
  grantId: projectShare, grantVersion: 1, operation: `contribute-${runId}`,
  changes: [
    row('aufgaben', null, guestTask), row('task_definition_versions', null, guestVersion),
  ],
};
await sharing(anna, 'createProjectContent', contribution, 403);
assert.deepEqual(await sharing(guest, 'createProjectContent', contribution), { id: guestTask.id });
assert.deepEqual(await sharing(guest, 'createProjectContent', contribution), { id: guestTask.id });

const tracker = defaultRow('aufgaben', {
  id: 'morgens-aufgewacht', name: 'Aufgewacht', project_id: project.id,
  task_type: 'habit', erfassungsmodus: 'value', value_commitment: 'pure_tracking',
  value_type: 'time_of_day', start_date: '2026-12-15', is_active: 1,
});
const privateSource = {
  ...tracker, id: 'privater-schlafbeginn', name: 'Privater Schlafbeginn', project_id: null,
};
const bundle = { id: 'schlafdauer', project_id: project.id };
const bundleDefinition = {
  id: 'schlafdauer-version', bundle_id: bundle.id, version_number: 1,
  name: 'Schlafdauer', valid_from: '2026-12-15',
  first_task_id: privateSource.id, first_task_day_offset: -1,
  second_task_id: tracker.id, second_task_day_offset: 0,
};
const monday = {
  id: 'montags-privat', task_id: privateSource.id, status: 'recorded',
  scheduled_date: '2026-12-14', revision: 1,
};
await submit(max, {
  ...privateScope, operation: `tracker-bundle-${runId}`,
  changes: [
    row('aufgaben', null, privateSource), row('aufgaben', null, tracker),
    row('task_entries', null, monday), row('task_value_bundles', null, bundle),
    row('task_value_bundle_versions', null, bundleDefinition),
  ],
});
const trackerShare = `tracker-${runId}`;
await sharing(max, 'invite', {
  kind: 'task', objectId: tracker.id, recipient: guest.uid, invitationId: trackerShare,
  rights: { record: true }, history: true,
});
await sharing(guest, 'accept', { invitationId: trackerShare, offerVersion: 1 });
const feed = await sharing(guest, 'day', { day: '2026-12-15' });
const tracked = feed.results.filter((item) => item.taskId === tracker.id);
assert.equal(tracked.length, 1, 'Two grant paths must not produce duplicate tracker rows');
assert.equal(tracked[0].status, 'pending');
const trackerDetails = await sharing(guest, 'readTask', {
  owner: max.uid, taskId: tracker.id, grantId: tracked[0].grantId, day: '2026-12-15',
});
assert.equal(trackerDetails.entries[0].record.id, tracked[0].entry);
const trackerRecord = {
  owner: max.uid, taskId: tracker.id, entryId: tracked[0].entry,
  grantId: tracked[0].recordingPath, grantVersion: tracked[0].recordingVersion,
  operation: `tracker-response-${runId}`, baseRevision: 0,
  virtual: true, scheduledDay: '2026-12-15', performedOn: '2026-12-16',
  value: { timeMinutes: 420, dayOffset: 0 },
};
assert.deepEqual(await sharing(guest, 'recordValue', trackerRecord), { revision: 1, completed: true });
assert.deepEqual(await sharing(guest, 'recordValue', trackerRecord), { revision: 1, completed: true });
const captured = await sharing(guest, 'readTask', {
  owner: max.uid, taskId: tracker.id, grantId: tracked[0].grantId, day: '2026-12-15',
});
assert.equal(captured.entries[0].record.scheduled_date, '2026-12-15');
assert.equal(captured.entries[0].record.performed_on, '2026-12-16');
assert.ok(feed.results.some((item) => item.bundleId === bundle.id && item.title === 'Schlafdauer'));
assert.ok(!JSON.stringify(feed).includes(privateSource.id));
assert.deepEqual(await sharing(guest, 'readBundle', {
  grantId: projectShare, bundleId: bundle.id, day: '2026-12-15',
}), { status: 'missingAccess' });
await sharing(guest, 'leave', { grantId: trackerShare, grantVersion: 1 });

const guestScope = { account: guest.uid, schema: 26 };
const transfers = (who, action, data = {}, expected) =>
  call('transfers', who, { action, account: who.uid, ...data }, expected);
for (const [mode, history] of [
  ['copy', false], ['copy', true], ['transfer', false], ['transfer', true],
]) {
  const id = `${mode}-${Number(history)}-${runId}`;
  const original = { id: `orig-${id}`, name: `Privat ${id}`, project_id: null };
  const definition = { id: `def-${id}`, task_id: original.id, version_number: 1, name: original.name };
  const done = { id: `done-${id}`, task_id: original.id, status: 'success', task_definition_version_id: definition.id };
  const pending = { id: `pending-${id}`, task_id: original.id, status: 'pending', task_definition_version_id: definition.id };
  await submit(guest, {
    ...guestScope, operation: `make-${id}`,
    changes: [row('aufgaben', null, original), row('task_definition_versions', null, definition),
      row('task_entries', null, done), row('task_entries', null, pending)],
  });
  const options = {
    id, targetOwner: max.uid, destinationGrant: projectShare, project: project.id,
    task: original.id, mode, history,
  };
  const preview = await transfers(guest, 'preview', options);
  assert.equal(preview.oldEntries, history ? 1 : 0);
  await transfers(guest, 'propose', { ...options, fingerprint: preview.fingerprint });
  await transfers(anna, 'confirm', { id }, 403);
  assert.equal((await transfers(max, 'confirm', { id })).state, 'complete');
  assert.equal((await transfers(max, 'confirm', { id })).state, 'complete');
}

const changed = { id: 'vor-bestaetigung', name: 'Ursprünglicher Name', project_id: null };
const changedDefinition = {
  id: 'vor-bestaetigung-definition', task_id: changed.id, version_number: 1,
  name: changed.name,
};
await submit(guest, {
  ...guestScope, operation: `original-${runId}`,
  changes: [
    row('aufgaben', null, changed), row('task_definition_versions', null, changedDefinition),
  ],
});
const proposal = {
  id: `revised-${runId}`, targetOwner: max.uid, destinationGrant: projectShare,
  project: project.id, task: changed.id, mode: 'transfer', history: true,
};
const beforeChange = await transfers(guest, 'preview', proposal);
await transfers(guest, 'propose', { ...proposal, fingerprint: beforeChange.fingerprint });
await submit(guest, {
  ...guestScope, operation: `changed-${runId}`,
  changes: [row('aufgaben', changed, { ...changed, name: 'Geänderter Name' })],
});
await transfers(max, 'confirm', { id: proposal.id }, 409);
assert.ok((await pull(guest, { ...guestScope, cursor: 0 })).rows
  .some((item) => item.data?.id === changed.id && item.data.name === 'Geänderter Name'));

assert.ok((await sharing(guest, 'day', { day: '2026-12-16' })).results.some((item) => item.title === task.name));
await sharing(guest, 'leave', { grantId: projectShare, grantVersion: 1 });
await sharing(guest, 'readProject', { grantId: projectShare }, 403);
const ownerData = await pull(max, { ...privateScope, cursor: 5 });
assert.ok(ownerData.rows.some((item) => item.table === 'aufgaben' && item.data?.id === guestTask.id));
await call('accountLifecycle', guest, { action: 'preview', account: guest.uid });
assert.deepEqual(await call('accountLifecycle', guest, {
  action: 'delete', account: guest.uid, confirmed: true,
}), { deleted: true });
assert.ok((await pull(max, { ...privateScope, cursor: 5 })).rows.some((item) => item.data?.id === guestTask.id));

const deleted = await submit(max, {
  ...privateScope, operation: `delete-previous-import-${runId}`,
  changes: [row('aufgaben', secondTask, null)],
});
const oldBackup = (action, data = {}) => call('privateImport', max, {
  ...privateScope, action, importId: `old-backup-${runId}`, ...data,
});
await oldBackup('start', { rows: 1, digest });
assert.equal((await oldBackup('stage', { offset: 0, chunk })).staged, 0);
assert.equal((await oldBackup('activate')).state, 'active');
assert.deepEqual((await pull(max, { ...privateScope, cursor: deleted.sequence })).rows, []);
await sharing(anna, 'readTask', access, 403);

const answerOrder = ['automatic-first', 'manual-first'];
for (const order of answerOrder) {
  const pending = {
    ...entry, id: `no-${order}`,
    scheduled_date: order === 'automatic-first' ? '2026-10-25' : '2026-10-26',
    checkbox_value: null, resolution_origin: null, performed_on: null,
  };
  const base = await submit(max, {
    ...privateScope, operation: `no-create-${order}-${runId}`,
    changes: [row('task_entries', null, pending)],
  });
  const automatic = {
    ...pending, revision: 1, status: 'failure', resolution_origin: 'automatic',
    applied_missed_consequence: 'failure', finalized_at: 1792893600,
  };
  const manual = {
    ...pending, revision: 1, status: 'failure', resolution_origin: 'manual',
    checkbox_value: 0, performed_on: pending.scheduled_date,
    performed_on_source: 'user', responded_at: 1792888200,
    applied_missed_consequence: null, applied_missed_policy: null,
  };
  const uploads = [
    () => submit(max, {
      ...privateScope, operation: `zz-auto-${order}-${runId}`,
      changes: [row('task_entries', pending, automatic)],
    }),
    () => submit(deviceB, {
      ...privateScope, operation: `aa-manual-${order}-${runId}`,
      changes: [row('task_entries', pending, manual)],
    }),
  ];
  if (order === 'manual-first') uploads.reverse();
  for (const upload of uploads) await upload();
  await pull(max, { ...privateScope, cursor: base.sequence, until: base.sequence }, 409);
  const merged = await pull(max, { ...privateScope, cursor: base.sequence });
  const result = merged.rows.find((item) => item.key[0] === pending.id).data;
  assert.equal(result.resolution_origin, 'manual');
  assert.equal(result.checkbox_value, 0);
  assert.equal(result.performed_on, pending.scheduled_date);
  assert.equal(result.responded_at, manual.responded_at);
  assert.equal(result.applied_missed_consequence, null);
}
await pull(max, { ...privateScope, cursor: 9_999_999 }, 400);

const parallelGrant = `parallel-${runId}`;
await sharing(max, 'invite', {
  kind: 'task', objectId: task.id, recipient: anna.uid, invitationId: parallelGrant,
  rights: { record: true, correct: true }, history: true,
});
await sharing(anna, 'accept', { invitationId: parallelGrant, offerVersion: 1 });
for (const order of ['owner-first', 'shared-first']) {
  const pending = {
    ...entry, id: `check-${order}`,
    scheduled_date: order === 'owner-first' ? '2026-12-17' : '2026-12-18',
  };
  await submit(max, {
    ...privateScope, operation: `check-create-${order}-${runId}`,
    changes: [row('task_entries', null, pending)],
  });
  const answer = {
    ...pending, revision: 1, status: 'success', checkbox_value: 1, resolution_origin: 'manual',
    performed_on: pending.scheduled_date, performed_on_source: 'user', responded_at: 1797500000,
  };
  const sharedAnswer = {
    owner: max.uid, taskId: task.id, entryId: pending.id, grantId: parallelGrant,
    grantVersion: 1, baseRevision: 0, operation: `anna-check-${order}-${runId}`,
    completed: true, performedOn: pending.scheduled_date,
  };
  const uploads = [
    () => submit(max, {
      ...privateScope, operation: `max-check-${order}-${runId}`,
      changes: [row('task_entries', pending, answer)],
    }),
    () => sharing(anna, 'recordCheckbox', sharedAnswer),
  ];
  if (order === 'shared-first') uploads.reverse();
  for (const upload of uploads) await upload();
  await sharing(anna, 'recordCheckbox', {
    ...sharedAnswer, operation: `stale-undo-${order}-${runId}`, completed: false,
  }, 400);
  const detail = await sharing(anna, 'readTask', {
    owner: max.uid, taskId: task.id, grantId: parallelGrant, day: pending.scheduled_date,
  });
  const actual = detail.entries.filter((item) => item.record.id === pending.id);
  assert.equal(actual.length, 1);
  assert.equal(actual[0].record.status, 'success');
  assert.equal(actual[0].record.revision, 1);
  assert.equal(actual[0].completionLabel, 'Beide bestätigt');
}

const finn = await account('finn');
await contacts(finn, 'saveProfile', { handle: `finn.${runId}`, name: 'Finn' });
const valueGrants = new Map();
for (const who of [anna, finn]) {
  const invitationId = `value-${who.uid}-${runId}`;
  await sharing(max, 'invite', {
    kind: 'task', objectId: tracker.id, recipient: who.uid, invitationId,
    rights: { record: true, correct: true }, history: true,
  });
  await sharing(who, 'accept', { invitationId, offerVersion: 1 });
  valueGrants.set(who.uid, invitationId);
}
const firstValueTime = Date.now() - 15_000;
const implausibleDeviceTime = firstValueTime + 3_600_000;
let candidateDay = 19;
for (const order of ['value-a-first', 'value-b-first', 'clock-a-first', 'clock-b-first']) {
  const pending = {
    ...entry, task_id: tracker.id, id: order,
    scheduled_date: `2026-12-${candidateDay++}`,
  };
  await submit(max, {
    ...privateScope, operation: `value-create-${order}-${runId}`,
    changes: [row('task_entries', null, pending)],
  });
  const answer = (who, minutes, operation, baseRevision = 0, captureAt) => sharing(who, 'recordValue', {
    owner: max.uid, taskId: tracker.id, entryId: pending.id, grantId: valueGrants.get(who.uid),
    grantVersion: 1, baseRevision, operation, performedOn: pending.scheduled_date,
    value: { timeMinutes: minutes, dayOffset: 0 },
    captureAt,
  });
  const calibrated = order.startsWith('clock');
  const uploads = [
    () => answer(anna, 420, `aa-${order}-${runId}`, 0,
      calibrated ? firstValueTime + 10_000 : implausibleDeviceTime),
    () => answer(finn, 465, `zz-${order}-${runId}`, 0, firstValueTime),
  ];
  if (order.endsWith('b-first')) uploads.reverse();
  for (const upload of uploads) {
    const receipt = await upload();
    assert.deepEqual(await upload(), receipt);
  }
  const details = async () => (await sharing(anna, 'readTask', {
    owner: max.uid, taskId: tracker.id, grantId: valueGrants.get(anna.uid), day: pending.scheduled_date,
  })).entries.find((item) => item.record.id === pending.id);
  let current = await details();
  assert.equal(current.record.revision, 2);
  assert.equal(current.value.time_minutes, calibrated ? 420 : 465);
  assert.equal(current.completionLabel, calibrated ? 'Anna' : 'Finn');
  assert.equal(current.alternatives.length, 1);
  assert.equal(current.alternatives[0].value.time_minutes, calibrated ? 465 : 420);
  if (order === 'clock-b-first') {
    await answer(anna, 510, `mm-${order}-${runId}`);
    current = await details();
    assert.equal(current.record.revision, 3);
    assert.equal(current.value.time_minutes, 465);
    assert.equal(current.completionLabel, 'Finn');
    assert.deepEqual(current.alternatives.map((item) => item.value.time_minutes).sort(), [420, 510]);
  }
  const alternative = current.alternatives[0].value.time_minutes;
  const acceptedAlternative = await answer(anna, alternative, `resolved-${order}-${runId}`, current.record.revision);
  assert.equal(acceptedAlternative.revision, current.record.revision + 1);
  const corrected = await details();
  assert.equal(corrected.value.time_minutes, alternative);
  assert.equal(corrected.correctionLabel, 'Anna');
  assert.deepEqual(corrected.alternatives, []);
}

console.log('PASS: Auth, Connections, Storage, Wiederanlauf, Erstübernahme, Freigabe und Wiedereintritt, konkurrierende Haken und Messwerte, Projektbeitrag, vier Übernahmewege und Kontolöschung.');

if (process.argv.includes('--measure')) {
  const host = await account('leistung');
  await contacts(host, 'saveProfile', { handle: `leistung.${runId}`, name: 'Leistungstest' });
  const hostScope = { account: host.uid, schema: 26 };
  const day = new Date().toISOString().slice(0, 10);
  const project = { id: 'leistung-projekt', name: 'Leistungsdaten' };
  const tasks = Array.from({ length: 1_000 }, (_, i) => ({
    id: `inhalt-${i}`, name: `Inhalt ${i + 1}`, project_id: project.id,
    task_type: i < 10 ? 'habit' : 'task', erfassungsmodus: 'checkbox',
  }));
  const entryOf = (task, date) => ({
    id: `${task.id}-${date}`, task_id: task.id, scheduled_date: date,
    status: date === day ? 'pending' : 'success', revision: 0,
  });
  const history = [];
  for (let shift = 1; shift < 180; shift++) {
    const date = new Date(`${day}T00:00:00Z`);
    date.setUTCDate(date.getUTCDate() - shift);
    for (const task of tasks.slice(0, 10)) history.push(entryOf(task, date.toISOString().slice(0, 10)));
  }
  const allRows = [
    row('projects', null, project),
    ...tasks.map((task) => row('aufgaben', null, task)),
    ...[...tasks.map((task) => entryOf(task, day)), ...history].map((entry) => row('task_entries', null, entry)),
  ];
  const chunks = [];
  let digest = '0'.repeat(64);
  for (let offset = 0; offset < allRows.length; offset += 100) {
    const chunk = JSON.stringify(allRows.slice(offset, offset + 100));
    digest = sha(digest + sha(chunk));
    chunks.push({ offset, chunk });
  }
  const receiver = anna;
  const invite = `belastung-${runId}`;
  const newTraffic = () => ({ calls: 0, requestBytes: 0, responseBytes: 0 });
  measuredTraffic = newTraffic();
  const start = performance.now();
  const importId = `messung-${runId}`;
  const load = (action, data = {}) => call('privateImport', host, { ...hostScope, action, importId, ...data });
  await load('start', { rows: allRows.length, digest });
  for (const chunk of chunks) await load('stage', chunk);
  await load('activate');
  const upload = { ...measuredTraffic, milliseconds: Math.round(performance.now() - start) };
  measuredTraffic = null;
  await sharing(host, 'invite', {
    kind: 'project', objectId: project.id, recipient: receiver.uid,
    invitationId: invite, rights: { record: true }, history: true,
  });
  await sharing(receiver, 'accept', { invitationId: invite, offerVersion: 1 });
  measuredTraffic = newTraffic();
  const timings = [];
  for (let i = 0; i < 10; i++) {
    const before = performance.now();
    const visible = await sharing(receiver, 'day', { day });
    timings.push(Math.round(performance.now() - before));
    assert.equal(visible.results.length, 1000);
  }
  const navigationReads = { ...measuredTraffic, milliseconds: timings };
  measuredTraffic = newTraffic();
  const markStart = performance.now();
  const entry = entryOf(tasks[10], day);
  await sharing(receiver, 'recordCheckbox', {
    owner: host.uid, taskId: entry.task_id, entryId: entry.id, grantId: invite,
    grantVersion: 1, operation: `measurement-check-${runId}`,
    baseRevision: 0, completed: true, performedOn: day,
  });
  const mark = { ...measuredTraffic, milliseconds: Math.round(performance.now() - markStart) };
  measuredTraffic = null;
  console.log(`K27 emulator measurement ${JSON.stringify({
    items: tasks.length, days: 180, entries: history.length + tasks.length,
    upload, navigationReads, mark,
  })}`);
}
