import { createRequire } from 'node:module';
import { join } from 'node:path';

const project = 'momentum-dev-79fbc';
export const publisher = 'momentum-play-internal@' + project + '.iam.gserviceaccount.com';
const scope = 'https://www.googleapis.com/auth/androidpublisher';
const require = createRequire(import.meta.url);

// Use the existing Windows npm installation and its signed-in account. Keep
// Firebase CLI internals here so a CLI update cannot change the Play target.
async function firebaseClient() {
  const lib = join(process.env.APPDATA, 'npm', 'node_modules', 'firebase-tools', 'lib');
  const cli = name => require(join(lib, name));
  const api = cli('api');
  if (process.env.FIREBASE_TOKEN || api.googleOrigin() !== 'https://www.googleapis.com'
      || api.authOrigin() !== 'https://accounts.google.com') {
    throw new Error('Unerwartete Firebase-Anmeldekonfiguration.');
  }
  const auth = cli('auth');
  const account = auth.selectAccount(undefined, process.cwd());
  if (!account) throw new Error('Firebase-Login fehlt.');
  const options = { project, nonInteractive: true };
  auth.setActiveAccount(options, account);
  await cli('requireAuth').requireAuth(options, true);
  const { Client } = cli('apiv2');
  return new Client({ urlPrefix: 'https://iamcredentials.googleapis.com', apiVersion: 'v1' });
}

export async function playToken(profile, action, connect = firebaseClient) {
  if (!['inspect', 'publish'].includes(action)) throw new Error('Unbekannte Play-Aktion.');
  if (profile?.type === 'firebase_cli_impersonation') {
    if (profile.serviceAccount !== publisher || Object.keys(profile).length !== 2) {
      throw new Error('Lokales Play-Profil prüfen. Nur das Momentum-Dienstkonto ist zulässig.');
    }
    let client;
    try {
      client = await connect();
    } catch {
      throw new Error('Firebase-CLI prüfen. Im Windows-Profil mit „firebase login“ anmelden.');
    }
    let response;
    try {
      response = await client.post('/projects/-/serviceAccounts/' + publisher + ':generateAccessToken', {
        scope: [scope], lifetime: action === 'inspect' ? '300s' : '1800s',
      }, {
        headers: { 'x-goog-user-project': project }, redirect: 'error',
        skipLog: { body: true, resBody: true }, resolveOnHTTPError: true,
      });
    } catch {
      throw new Error('Google-Anmeldung fehlgeschlagen. Firebase-Login und Verbindung prüfen.');
    }
    if (response.status === 403) {
      throw new Error('Cloud-Zugriff fehlt. Firebase-Konto und Token-Berechtigung am Play-Dienstkonto prüfen.');
    }
    if (response.status !== 200 || !response.body?.accessToken || !response.body.expireTime) {
      throw new Error('Google hat keinen nutzbaren Zugang für das Play-Dienstkonto zurückgegeben.');
    }
    return response.body.accessToken;
  }

  // Existing installations using a service-account key keep working.
  if (profile?.type !== 'service_account' || !profile.private_key || !profile.client_email) {
    throw new Error('Lokales Play-Profil publisher.json prüfen.');
  }
  const { JWT } = await import('google-auth-library');
  const auth = new JWT({
    email: profile.client_email, key: profile.private_key, scopes: [scope],
  });
  const result = await auth.authorize().catch(() => {
    throw new Error('Google-Anmeldung fehlgeschlagen. Dienstkonto, Uhrzeit und Netzwerk prüfen.');
  });
  if (!result.access_token) throw new Error('Keine Google-Anmeldung.');
  return result.access_token;
}
