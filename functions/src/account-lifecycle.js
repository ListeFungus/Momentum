const { getAuth } = require('firebase-admin/auth');
const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { HttpsError } = require('firebase-functions/v2/https');
const { app, db, signedIn, dataObject } = require('./access');
const { privateScope, findPrivateRows } = require('./private-sync');

const closures = db.collection('closedAccounts');

function activeAccount(handler) {
  return async (request) => {
    const uid = signedIn(request);
    if ((await closures.doc(uid).get()).exists) {
      throw new HttpsError('failed-precondition', 'The account is no longer active.');
    }
    return handler(request);
  };
}

async function consequences(uid) {
  return db.runTransaction(async (tx) => {
    const scope = privateScope(uid);
    const head = await tx.get(scope.account);
    const projects = await findPrivateRows(tx, scope, head, [['table', 'projects']]);
    const shares = await tx.get(db.collection('sharingGrants').where('parties', 'array-contains', uid));
    return {
      projects: projects.length,
      outgoing: shares.docs.filter((grant) => grant.get('active') && grant.get('owner') === uid).length,
      incoming: shares.docs.filter((grant) => grant.get('active') && grant.get('recipient') === uid).length,
    };
  }, { readOnly: true });
}

async function clearRelationships(uid, collection, members) {
  let last;
  for (;;) {
    let query = db.collection(collection).where(members, 'array-contains', uid)
      .orderBy(FieldPath.documentId()).limit(100);
    if (last) query = query.startAfter(last.id);
    const page = await query.get();
    if (page.empty) return;
    const batch = db.batch();
    const related = new Set();
    for (const record of page.docs) {
      for (const other of record.get(members)) {
        if (other !== uid) related.add(other);
      }
      batch.delete(record.ref);
    }
    for (const other of related) {
      batch.set(db.collection('syncSignals').doc(other), {
        sharingRevision: FieldValue.increment(1),
      }, { merge: true });
    }
    await batch.commit();
    last = page.docs.at(-1);
  }
}

async function deleteAccount(uid, request) {
  const authTime = request.auth.token.auth_time;
  if (!Number.isFinite(authTime) || Date.now() / 1000 - authTime > 300) {
    throw new HttpsError('failed-precondition', 'Sign in again before deleting the account.');
  }
  const scope = privateScope(uid);
  await db.runTransaction(async (tx) => {
    tx.set(closures.doc(uid), { closedAt: FieldValue.serverTimestamp() });
    tx.set(scope.account, { closing: true }, { merge: true });
  });
  await clearRelationships(uid, 'sharingGrants', 'parties');
  await clearRelationships(uid, 'sharingInvitations', 'parties');
  await clearRelationships(uid, 'contentTransfers', 'parties');
  await clearRelationships(uid, 'connections', 'members');
  await db.runTransaction(async (tx) => {
    const profile = db.collection('profiles').doc(uid);
    const known = await tx.get(profile);
    const handle = known.get('handle');
    if (handle) tx.delete(db.collection('handles').doc(handle));
    tx.delete(profile);
    tx.delete(db.collection('profileLookupLimits').doc(uid));
    tx.delete(scope.signal);
  });
  await getStorage(app).bucket('demo-momentum.appspot.com').deleteFiles({ prefix: `avatars/${uid}/` });
  await db.recursiveDelete(scope.account);
  await getAuth(app).deleteUser(uid);
  return { deleted: true };
}

async function accountLifecycle(request) {
  const uid = signedIn(request);
  const input = dataObject(request.data);
  if (input.account !== uid) throw new HttpsError('permission-denied', 'Account changed.');
  if (input.action === 'preview') return consequences(uid);
  if (input.action === 'delete' && input.confirmed === true) return deleteAccount(uid, request);
  throw new HttpsError('invalid-argument', 'Unknown account action.');
}

module.exports = { activeAccount, accountLifecycle };
