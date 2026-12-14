import assert from 'node:assert/strict';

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
for (const name of ['auth', 'firestore', 'functions']) {
  assert.ok(emulators[name], `${name} emulator is missing`);
}

console.log('PASS: demo Auth sign-up, Firestore read/write denial, all three emulators running');
