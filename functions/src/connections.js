const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { HttpsError } = require('firebase-functions/v2/https');
const { PNG } = require('pngjs');
const { app, db, dataObject, documentId, pairId, signedIn } = require('./access');
const { createHash } = require('node:crypto');

const profiles = db.collection('profiles');
const handles = db.collection('handles');
const connections = db.collection('connections');
const lookupLimits = db.collection('profileLookupLimits');
const weekMs = 7 * 24 * 60 * 60 * 1000;
const bucket = () => getStorage(app).bucket('demo-momentum.appspot.com');
const avatarFile = (uid, version) => bucket().file(`avatars/${uid}/${version}.png`);

function normalizedHandle(value) {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', 'Enter a complete username.');
  }
  const handle = value.trim().replace(/^@/, '').toLowerCase();
  if (!/^[a-z0-9](?:[a-z0-9._]{1,22})[a-z0-9]$/.test(handle)) {
    throw new HttpsError('invalid-argument', 'Invalid username.');
  }
  return handle;
}

function publicProfile(snapshot) {
  if (!snapshot.exists) return null;
  const { handle, name, avatarVersion } = snapshot.data();
  return { uid: snapshot.id, handle, name, avatarVersion: avatarVersion ?? null };
}

async function saveProfile(uid, data) {
  const handle = normalizedHandle(data.handle);
  const name = typeof data.name === 'string' ? data.name.trim() : '';
  if (!name || name.length > 80 || /[\p{Cc}]/u.test(name)) {
    throw new HttpsError('invalid-argument', 'Invalid display name.');
  }
  const ref = profiles.doc(uid);
  await db.runTransaction(async (tx) => {
    const [previous, reservation] = await tx.getAll(ref, handles.doc(handle));
    if (reservation.exists && reservation.get('uid') !== uid) {
      throw new HttpsError('already-exists', 'That username is already taken.');
    }
    const oldHandle = previous.get('handle');
    if (oldHandle && oldHandle !== handle) tx.delete(handles.doc(oldHandle));
    tx.set(handles.doc(handle), { uid });
    tx.set(ref, { handle, name }, { merge: true });
  });
  return { profile: publicProfile(await ref.get()) };
}

async function exactLookup(uid, data) {
  const handle = normalizedHandle(data.handle);
  const rate = lookupLimits.doc(uid);
  const now = Date.now();
  await db.runTransaction(async (tx) => {
    const current = (await tx.get(rate)).data();
    const valid = current && current.until > now;
    if (valid && current.count >= 20) {
      throw new HttpsError('resource-exhausted', 'Too many searches. Try again later.');
    }
    tx.set(rate, valid
      ? { until: current.until, count: current.count + 1 }
      : { until: now + 60_000, count: 1 });
  });
  const profile = await db.runTransaction(async (tx) => {
    const match = await tx.get(handles.doc(handle));
    if (!match.exists) return null;
    const target = documentId(match.get('uid'));
    const [record, pair] = await tx.getAll(
      profiles.doc(target),
      connections.doc(pairId(uid, target)),
    );
    if (pair.get('blockedBy')?.length) return null;
    return publicProfile(record);
  }, { readOnly: true });
  return { profile };
}

function connectionView(record, uid, otherProfile, now) {
  const blocked = record.blockedBy.length > 0;
  if (blocked && !record.blockedBy.includes(uid)) return null;
  const state = record.state === 'pending' && record.expiresAt <= now
    ? 'expired'
    : record.state;
  return {
    uid: record.members.find((member) => member !== uid),
    profile: blocked ? null : otherProfile,
    invitationId: record.invitationId ?? null,
    state: blocked ? 'blocked' : state,
    incoming: record.sender !== uid,
    expiresAt: record.expiresAt ?? null,
  };
}

async function listConnections(uid, { after }) {
  let query = connections.where('members', 'array-contains', uid)
    .orderBy(FieldPath.documentId()).limit(50);
  if (after !== null && after !== undefined) query = query.startAfter(documentId(after));
  return db.runTransaction(async (tx) => {
    const page = await tx.get(query);
    if (page.empty) return { connections: [], after: null };
    const records = page.docs.map((snapshot) => snapshot.data());
    const visible = records.filter((record) => !record.blockedBy.length);
    const people = visible.length
      ? await tx.getAll(...visible.map((row) =>
          profiles.doc(row.members.find((member) => member !== uid))))
      : [];
    const byId = new Map(people.map((snapshot) => [snapshot.id, publicProfile(snapshot)]));
    const now = Date.now();
    return {
      connections: records.map((record) => connectionView(
        record, uid, byId.get(record.members.find((member) => member !== uid)) ?? null, now,
      )).filter(Boolean),
      after: page.size === 50 ? page.docs.at(-1).id : null,
    };
  }, { readOnly: true });
}

const responseStates = { accept: 'accepted', decline: 'declined', withdraw: 'withdrawn' };

async function changeConnection(uid, data) {
  const target = documentId(data.target);
  if (target === uid) {
    throw new HttpsError('invalid-argument', 'Choose another person.');
  }
  const ref = connections.doc(pairId(uid, target));
  const now = Date.now();
  const invitationRef = ['invite', 'accept', 'decline', 'withdraw'].includes(data.action)
    ? ref.collection('invitations').doc(documentId(data.invitationId))
    : null;
  return db.runTransaction(async (tx) => {
    const [pair, targetProfile, senderProfile] = await tx.getAll(
      ref, profiles.doc(target), profiles.doc(uid),
    );
    const current = pair.data() ?? {
      members: [uid, target].sort(),
      blockedBy: [],
      state: 'none',
    };
    const invitation = invitationRef ? await tx.get(invitationRef) : null;
    const action = data.action;
    if (action === 'block' || action === 'unblock') {
      const blockedBy = new Set(current.blockedBy);
      if (action === 'block') {
        blockedBy.add(uid);
      } else {
        blockedBy.delete(uid);
      }
      const next = {
        members: current.members,
        blockedBy: [...blockedBy],
        state: 'removed',
        blockEpoch: (current.blockEpoch ?? 0) +
          (action === 'block' && !current.blockedBy.includes(uid) ? 1 : 0),
      };
      if (!pair.exists && !targetProfile.exists) {
        throw new HttpsError('not-found', 'Person unavailable.');
      }
      tx.set(ref, next);
      if (action === 'block') {
        for (const member of current.members) {
          tx.set(db.collection('syncSignals').doc(member), {
            sharingRevision: FieldValue.increment(1),
          }, { merge: true });
        }
      }
      return { connection: connectionView(next, uid, publicProfile(targetProfile), now) };
    }
    if (current.blockedBy.length || !targetProfile.exists || !senderProfile.exists) {
      throw new HttpsError('not-found', 'Person unavailable.');
    }
    const view = (record) => ({ connection: connectionView(
      record, uid, publicProfile(targetProfile), now,
    ) });
    if (action === 'invite') {
      if (invitation.exists) {
        if (invitation.get('sender') !== uid) {
          throw new HttpsError('permission-denied', 'Invitation unavailable.');
        }
        return view(current);
      }
      if (current.state === 'accepted' ||
          (current.state === 'pending' && current.expiresAt > now)) {
        return view(current);
      }
      const next = {
        members: current.members,
        blockedBy: [],
        sender: uid,
        state: 'pending',
        invitationId: invitation.id,
        expiresAt: now + weekMs,
        blockEpoch: current.blockEpoch ?? 0,
      };
      tx.create(invitationRef, { sender: uid });
      tx.set(ref, next);
      return view(next);
    }
    if (action === 'remove') {
      if (current.state !== 'accepted') return view(current);
      const next = { ...current, state: 'removed' };
      tx.set(ref, next);
      return view(next);
    }
    const state = responseStates[action];
    if (!invitation.exists || current.invitationId !== invitation.id ||
        (action === 'withdraw' ? current.sender !== uid : current.sender === uid)) {
      throw new HttpsError('permission-denied', 'Invitation unavailable.');
    }
    if (current.state === state) return view(current);
    if (current.state !== 'pending' || current.expiresAt <= now) {
      throw new HttpsError('failed-precondition', 'Invitation is no longer pending.');
    }
    const next = { ...current, state };
    tx.set(ref, next);
    return view(next);
  });
}

function sanitizedAvatar(encoded) {
  if (typeof encoded !== 'string' || encoded.length > 110_000 ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded)) {
    throw new HttpsError('invalid-argument', 'Invalid avatar.');
  }
  const png = Buffer.from(encoded, 'base64');
  const pngSignature = '89504e470d0a1a0a';
  if (png.length < 33 || png.subarray(0, 8).toString('hex') !== pngSignature ||
      png.toString('ascii', 12, 16) !== 'IHDR' ||
      png.readUInt32BE(16) > 128 || png.readUInt32BE(20) > 128) {
    throw new HttpsError('invalid-argument', 'Use a PNG up to 128 by 128 pixels.');
  }
  try {
    return PNG.sync.write(PNG.sync.read(png), { colorType: 6 });
  } catch {
    throw new HttpsError('invalid-argument', 'Invalid avatar.');
  }
}

async function setAvatar(uid, data) {
  if (process.env.FUNCTIONS_EMULATOR !== 'true' || process.env.GCLOUD_PROJECT !== 'demo-momentum') {
    throw new HttpsError('failed-precondition', 'Avatar storage is configured for the demo emulator.');
  }
  const ref = profiles.doc(uid);
  if (!(await ref.get()).exists) {
    throw new HttpsError('failed-precondition', 'Save the profile first.');
  }
  const png = data.png === null ? null : sanitizedAvatar(data.png);
  const version = png ? createHash('sha256').update(png).digest('hex') : null;
  if (version) {
    await avatarFile(uid, version).save(png, {
      resumable: false,
      metadata: { contentType: 'image/png', cacheControl: 'private, no-store' },
    });
  }
  // Old versions are inaccessible via the callable once the pointer changes.
  // Their deletion must account for parallel uploads of the same image.
  await ref.update({ avatarVersion: version });
  return { profile: publicProfile(await ref.get()) };
}

async function getAvatar(uid, data) {
  if (process.env.FUNCTIONS_EMULATOR !== 'true' || process.env.GCLOUD_PROJECT !== 'demo-momentum') {
    throw new HttpsError('failed-precondition', 'Avatar storage is configured for the demo emulator.');
  }
  const target = documentId(data.target);
  const profile = target === uid
    ? publicProfile(await profiles.doc(uid).get())
    : data.handle
      ? (await exactLookup(uid, data)).profile
      : await db.runTransaction(async (tx) => {
          const [record, pair] = await tx.getAll(
            profiles.doc(target), connections.doc(pairId(uid, target)),
          );
          const current = pair.data();
          return current && !current.blockedBy.length &&
            (current.state === 'accepted' ||
              (current.state === 'pending' && current.expiresAt > Date.now()))
            ? publicProfile(record)
            : null;
        }, { readOnly: true });
  if (profile?.uid !== target || !profile.avatarVersion ||
      profile.avatarVersion !== data.version) {
    return { png: null };
  }
  const [png] = await avatarFile(target, profile.avatarVersion).download();
  return { png: png.toString('base64') };
}

async function profilesAndConnections(request) {
  const uid = signedIn(request);
  const data = dataObject(request.data);
  if (data.account !== uid) throw new HttpsError('permission-denied', 'Account changed.');
  switch (data.action) {
    case 'profile': return { profile: publicProfile(await profiles.doc(uid).get()) };
    case 'saveProfile': return saveProfile(uid, data);
    case 'find': return exactLookup(uid, data);
    case 'list': return listConnections(uid, data);
    case 'setAvatar': return setAvatar(uid, data);
    case 'getAvatar': return getAvatar(uid, data);
    case 'invite':
    case 'accept':
    case 'decline':
    case 'withdraw':
    case 'remove':
    case 'block':
    case 'unblock':
      return changeConnection(uid, data);
    default: throw new HttpsError('invalid-argument', 'Unknown action.');
  }
}

module.exports = { connections, profilesAndConnections };
