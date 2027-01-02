import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { playToken } from './play-auth.mjs';

const origin = 'https://androidpublisher.googleapis.com';
const track = 'internal';

function check(value, message) {
  if (!value) throw new Error(message);
}

function code(value) {
  const number = Number(value);
  check(Number.isSafeInteger(number) && number > 0 && number <= 2100000000,
    'Ungültige Play-Versionsnummer.');
  return number;
}

// The destination is fixed. Never guess a track from a display name or from list order.
export async function internalRelease({ packageName, token, release, request = fetch }) {
  check(/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/.test(packageName)
    && !packageName.startsWith('com.example.'), 'Ungültige Android-Kennung.');
  const base = '/androidpublisher/v3/applications/' + packageName + '/edits';
  async function api(method, suffix, data) {
    const binary = Buffer.isBuffer(data);
    const headers = { Authorization: 'Bearer ' + token };
    if (data) headers['Content-Type'] = binary ? 'application/octet-stream' : 'application/json';
    const result = await request(origin + (binary ? '/upload' : '') + base + suffix, {
      method, headers, body: binary ? data : JSON.stringify(data),
      redirect: 'error', signal: AbortSignal.timeout(binary ? 600000 : 90000),
    });
    if (!result.ok) {
      const problem = await result.json().catch(() => ({}));
      const help = result.status === 403
        ? ' – In der Play Console die App-Berechtigungen des Dienstkontos für Momentum prüfen.' : '';
      throw new Error('Google Play HTTP ' + result.status + ' – ' +
        (problem.error?.message || result.statusText) + help);
    }
    return method === 'DELETE' ? null : result.json();
  }

  const edit = await api('POST', '', {});
  check(edit.id, 'Keine Bearbeitungs-ID von Play erhalten.');
  const path = '/' + encodeURIComponent(edit.id);
  let commitStarted = false;
  try {
    const { tracks } = await api('GET', path + '/tracks');
    const internal = tracks.filter(t => t.track === track);
    const active = internal[0]?.releases;
    check(internal.length === 1 && active?.length === 1 && active[0].status === 'completed'
      && active[0].versionCodes?.length === 1,
      'Kein eindeutiger aktiver interner Test. Zuerst den ersten Release oder offene Entwürfe in der Play Console abschließen.');
    const previous = code(active[0].versionCodes[0]);
    const { bundles = [] } = await api('GET', path + '/bundles');
    const { apks = [] } = await api('GET', path + '/apks');
    const used = tracks.flatMap(t => t.releases?.flatMap(r => r.versionCodes || []) || []);
    const highest = Math.max(...used.map(code), ...[...bundles, ...apks].map(b => code(b.versionCode)));
    if (!release) return { highest, previous };

    const next = code(release.version);
    check(previous === code(release.previous) && next > highest,
      'Der Play-Stand hat sich geändert. Bitte erneut prüfen und bauen.');
    const digest = createHash('sha256').update(release.data).digest('hex');
    check(digest === release.digest, 'Das geprüfte Bundle wurde verändert.');
    const bundle = await api('POST', path + '/bundles?uploadType=media', release.data);
    check(code(bundle.versionCode) === next && bundle.sha256?.toLowerCase() === digest,
      'Play bestätigt eine andere Version oder Prüfsumme.');
    const response = await api('PUT', path + '/tracks/' + track, {
      track, releases: [{ name: 'Momentum ' + next, versionCodes: [String(next)], status: 'completed' }],
    });
    check(response.track === track && response.releases?.length === 1
      && response.releases[0].status === 'completed'
      && response.releases[0].versionCodes?.length === 1
      && code(response.releases[0].versionCodes[0]) === next,
      'Play bestätigt den internen Release nicht.');
    await api('POST', path + ':validate');
    commitStarted = true;
    try {
      const result = await api('POST', path + ':commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW');
      check(result.id === edit.id, 'Unerwartete Antwort beim Abschluss.');
    } catch (error) {
      throw new Error(error.message + ' Bitte zuerst den Status in der Play Console prüfen. Keine automatische Wiederholung.');
    }
    return { track, version: next };
  } finally {
    if (!commitStarted) {
      await api('DELETE', path).catch(() => {
        console.error('Temporäre Play-Bearbeitung konnte nicht verworfen werden. Es wurde kein Release bestätigt.');
      });
    }
  }
}

async function main([action, packageName, file, version, previous, digest]) {
  check(action === 'inspect' || action === 'publish', 'Aktion fehlt.');
  const { packageName: target } = JSON.parse(await readFile(new URL('target.json', import.meta.url), 'utf8'));
  check(packageName === target, 'Play-Ziel wurde geändert.');
  const location = join(process.env.LOCALAPPDATA, 'Momentum', 'Play', 'publisher.json');
  let profile;
  try {
    profile = JSON.parse(await readFile(location, 'utf8'));
  } catch {
    throw new Error('Lokales Play-Profil publisher.json prüfen.');
  }
  const token = await playToken(profile, action);
  const summary = await internalRelease({
    packageName, token,
    release: action === 'publish'
      ? { data: await readFile(file), version, previous, digest } : undefined,
  });
  console.log(JSON.stringify(summary));
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main(process.argv.slice(2)).catch(error => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
