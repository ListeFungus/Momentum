import assert from 'node:assert/strict';
import { test } from 'node:test';
import { playToken, publisher } from '../play-auth.mjs';

const profile = { type: 'firebase_cli_impersonation', serviceAccount: publisher };

test('Play-Anmeldung fordert nur befristeten Zugriff auf das getestete Dienstkonto an', async () => {
  const calls = [];
  const connect = async () => ({
    post: async (...args) => {
      calls.push(args);
      return { status: 200, body: { accessToken: 'offline-example', expireTime: '2030-01-01T10:00:00Z' } };
    },
  });
  for (const action of ['inspect', 'publish']) {
    assert.equal(await playToken(profile, action, connect), 'offline-example');
  }
  assert.equal(calls.length, 2);
  assert.deepEqual(calls.map(call => call[1].lifetime), ['300s', '1800s']);
  for (const [url, body, config] of calls) {
    assert.equal(url, '/projects/-/serviceAccounts/momentum-play-internal@momentum-dev-79fbc.iam.gserviceaccount.com:generateAccessToken');
    assert.deepEqual(body.scope, ['https://www.googleapis.com/auth/androidpublisher']);
    assert.equal(config.headers['x-goog-user-project'], 'momentum-dev-79fbc');
    assert.equal(config.redirect, 'error');
    assert.equal(config.skipLog.resBody, true);
  }
});

test('Unbekannte Aktionen und abweichende Dienstkonten stoppen vor der Anmeldung', async () => {
  let called = false;
  const connect = () => { called = true; };
  await assert.rejects(playToken(profile, 'production', connect), /Aktion/);
  for (const invalid of [
    {}, null, { ...profile, serviceAccount: 'other@example.invalid' },
    { ...profile, private_key: 'unwanted' },
  ]) await assert.rejects(playToken(invalid, 'inspect', connect), /Profil/);
  assert.equal(called, false);
});

test('Fehler bei Firebase oder IAM zeigen keine Zugangsdaten an', async () => {
  const error = async () => { throw new Error('test-secret'); };
  await assert.rejects(playToken(profile, 'inspect', error), /Firebase-CLI/);
  for (const post of [
    error, async () => ({ status: 403, body: { error: 'test-secret' } }),
    async () => ({ status: 200, body: { accessToken: 'test-secret' } }),
  ]) {
    await assert.rejects(playToken(profile, 'inspect', async () => ({ post })), failure => {
      assert.doesNotMatch(failure.message, /test-secret/);
      assert.match(failure.message, /Google|Cloud/);
      return true;
    });
  }
});
