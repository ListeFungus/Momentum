import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { internalRelease } from '../play.mjs';

const data = Buffer.from('local test');
const digest = createHash('sha256').update(data).digest('hex');
const release = { version: 18, previous: 12, digest, data };

function stub({ state = 'completed', track = 'internal', sha256 = digest, fail = '' } = {}) {
  const calls = [];
  const request = async (url, options) => {
    const { method, headers, body } = options;
    assert.equal(headers.Authorization, 'Bearer offline');
    assert.equal(options.redirect, 'error');
    const target = new URL(url);
    assert.equal(target.origin, 'https://androidpublisher.googleapis.com');
    const prefix = '/androidpublisher/v3/applications/invalid.local.test/edits';
    assert.ok(target.pathname.startsWith(Buffer.isBuffer(body) ? '/upload' + prefix : prefix));
    const op = method + ' ' + url.split('/edits')[1];
    calls.push(op);
    if (op === fail) return Response.json({ error: { message: 'Testfehler' } }, { status: 409 });
    switch (op) {
      case 'POST ': return Response.json({ id: 'one' });
      case 'GET /one/tracks':
        return Response.json({ tracks: [
          { track: 'production', releases: [{ status: 'completed', versionCodes: ['14'] }] },
          { track, releases: [{ status: state, versionCodes: ['12'] }] },
        ] });
      case 'GET /one/apks': return Response.json({ apks: [{ versionCode: 16 }] });
      case 'GET /one/bundles': return Response.json({ bundles: [{ versionCode: 17 }] });
      case 'POST /one/bundles?uploadType=media':
        assert.equal(headers['Content-Type'], 'application/octet-stream');
        assert.deepEqual(body, data);
        return Response.json({ versionCode: 18, sha256 });
      case 'PUT /one/tracks/internal':
        assert.deepEqual(JSON.parse(body), { track: 'internal', releases: [
          { name: 'Momentum 18', versionCodes: ['18'], status: 'completed' },
        ] });
        return Response.json(JSON.parse(body));
      case 'POST /one:validate':
      case 'POST /one:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW':
        return Response.json({ id: 'one' });
      case 'DELETE /one': return new Response(null, { status: 204 });
      default: throw new Error('Unerwarteter API-Aufruf ' + op);
    }
  };
  return {
    calls, run: change => internalRelease({ packageName: 'invalid.local.test', token: 'offline', request, release: change }),
  };
}

test('inspection finds the highest code and discards its edit', async () => {
  const api = stub();
  assert.deepEqual(await api.run(), { highest: 17, previous: 12 });
  assert.equal(api.calls.at(-1), 'DELETE /one');
  assert.equal(api.calls.length, 5);
});

test('fehlende Play-Freigabe stoppt vor jedem Upload und benennt die App-Berechtigungen', async () => {
  const calls = [];
  const request = async (url, options) => {
    calls.push([options.method, new URL(url).pathname, options.body]);
    return Response.json({ error: { message: 'The caller does not have permission' } }, { status: 403 });
  };
  await assert.rejects(internalRelease({
    packageName: 'invalid.local.test', token: 'offline', request, release,
  }), /Google Play HTTP 403.*App-Berechtigungen/);
  assert.deepEqual(calls, [['POST', '/androidpublisher/v3/applications/invalid.local.test/edits', '{}']]);
});

test('updates only internal, validates before committing, preserves pending reviews', async () => {
  const api = stub();
  assert.deepEqual(await api.run(release), { track: 'internal', version: 18 });
  assert.deepEqual(api.calls.slice(-3), ['PUT /one/tracks/internal', 'POST /one:validate',
    'POST /one:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW']);
});

for (const [label, config, patch] of [
  ['draft', { state: 'draft' }, {}],
  ['missing internal', { track: 'beta' }, {}],
  ['changed release', {}, { previous: 10 }],
  ['stale version', {}, { version: 17 }],
  ['modified file', {}, { digest: 'bad' }],
  ['incorrect upload hash', { sha256: 'bad' }, {}],
  ['validation error', { fail: 'POST /one:validate' }, {}],
]) {
  test(label + ' stops without committing', async () => {
    const api = stub(config);
    await assert.rejects(api.run({ ...release, ...patch }));
    assert.equal(api.calls.at(-1), 'DELETE /one');
    assert.ok(!api.calls.some(c => c.includes(':commit')));
    if (label !== 'validation error') assert.ok(!api.calls.some(c => c.startsWith('PUT')));
  });
}

test('no automatic retry if the commit status is unclear', async () => {
  const api = stub({ fail: 'POST /one:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW' });
  await assert.rejects(api.run(release), /Play Console/);
  assert.equal(api.calls.filter(c => c.includes(':commit')).length, 1);
  assert.match(api.calls.at(-1), /:commit/);
});

test('debug ID cannot be submitted', async () => {
  await assert.rejects(internalRelease({ packageName: 'com.example.momentum', request: assert.fail }), /Kennung/);
});
