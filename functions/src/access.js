const { createHash } = require('node:crypto');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');

const app = initializeApp();
const db = getFirestore(app);

function documentId(value) {
  if (typeof value !== 'string' || !/^[a-zA-Z0-9_-]{1,128}$/.test(value)) {
    throw new HttpsError('invalid-argument', 'Invalid identifier.');
  }
  return value;
}

function signedIn(request) {
  if (process.env.FUNCTIONS_EMULATOR !== 'true' ||
      process.env.GCLOUD_PROJECT !== 'demo-momentum') {
    throw new HttpsError('failed-precondition', 'This backend is configured for the local demo project.');
  }
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to continue.');
  }
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError('permission-denied', 'Confirm your email first.');
  }
  return documentId(request.auth.uid);
}

function pairId(first, second) {
  return createHash('sha256')
    .update(JSON.stringify([first, second].sort()))
    .digest('hex');
}

function dataObject(data) {
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'Invalid request.');
  }
  return data;
}

module.exports = { app, db, dataObject, documentId, pairId, signedIn };
