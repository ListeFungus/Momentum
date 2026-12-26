const { onCall } = require('firebase-functions/v2/https');
const { signedIn } = require('./src/access');
const { profilesAndConnections } = require('./src/connections');
const { submitPrivateChange, pullPrivateChanges, privateImport } = require('./src/private-sync');
const { sharing } = require('./src/sharing');
const { transfers } = require('./src/transfers');
const { activeAccount, accountLifecycle } = require('./src/account-lifecycle');

const region = 'europe-west3';

exports.accountStatus = onCall({ region }, activeAccount((request) => ({
  uid: signedIn(request),
})));
exports.profilesAndConnections = onCall({ region }, activeAccount(profilesAndConnections));
exports.submitPrivateChange = onCall({ region }, activeAccount(submitPrivateChange));
exports.pullPrivateChanges = onCall({ region }, activeAccount(pullPrivateChanges));
exports.privateImport = onCall({ region }, activeAccount(privateImport));
exports.sharing = onCall({ region }, activeAccount(sharing));
exports.transfers = onCall({ region }, activeAccount(transfers));
exports.accountLifecycle = onCall({ region }, accountLifecycle);
