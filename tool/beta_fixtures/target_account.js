'use strict';

const TARGET = Object.freeze({
  projectId: 'fanta-youpong-beta',
  uid: 'beta-test-user-4',
  email: 'test4@test.it',
});

const APPROVED_TOTAL_PRICE = 250;
const EXPECTED_BUDGET_RESIDUO = 100;
const MAX_BUDGET = 350;
const SERVER_TIMESTAMP_FIELDS = Object.freeze([
  'rosterCompletatoAt',
  'createdAt',
  'updatedAt',
]);

const PINNED_ROSTER = Object.freeze([
  ['5bVhHPRb8MENzzmqNFQs', 1, 26],
  ['Lde5fEwVR770xdpSYzQQ', 1, 27],
  ['VdNsQXTBV8kTfeFBOOPI', 1, 27],
  ['c090Pc8UqHXWtk9IO4vG', 2, 16],
  ['F12XBr20BtSUG8lLnm0K', 2, 16],
  ['1HWm0Xm8PxRrs2XA1uWa', 2, 16],
  ['xpL5YIj78zzWXPouXmSC', 2, 16],
  ['53Kd8mwktnmc3uc2wFvp', 2, 17],
  ['SZ1ADZKFafsBzwxCjOfR', 2, 17],
  ['fRxEsgsfHAC8Sbl6OgUS', 2, 17],
  ['4rH6Y1WvCFV8u4WXBOip', 3, 5],
  ['w9bF3i1hPfZ8mxtnjJyy', 3, 5],
  ['w5dxKTEy5F2auZ5qzvwo', 3, 5],
  ['hF4H3f8ObHM6xjBazy4Q', 3, 5],
  ['Ygwsd8RIPdv9ZXNbLQvA', 3, 5],
  ['qFysKzy5q7Jf0wqk7aOT', 3, 5],
  ['jTAmR8AwgEIt18RW2fsi', 3, 5],
  ['RgSD8hTvesTH9aZJ7QjK', 3, 5],
  ['y5PfO95P7gKg33vnCNYF', 3, 5],
  ['uJKJWdLMhueaZUUuAwSv', 3, 5],
  ['pm8zYLozUTTTivpWt8wR', 4, 1],
  ['wYJBeZ0TCXHlKlkjdpU8', 4, 1],
  ['zjfD6XKuWg4MpbwDJsVY', 4, 1],
  ['vSu3915GfXr1UIT24FWj', 4, 1],
  ['55xUfPXf4CiXN7iPw3Ok', 4, 1],
].map(([id, categoria, prezzo]) => Object.freeze({id, categoria, prezzo})));

function buildUserCreateFields() {
  return {
    username: 'Tester 4',
    email: TARGET.email,
    teamName: 'Beta Team 4',
    role: 'user',
    punteggioTotale: 0,
    hasSeenOnboarding: true,
    roster: PINNED_ROSTER.map(({id}) => id),
    budgetResiduo: EXPECTED_BUDGET_RESIDUO,
    rosterCompletato: true,
  };
}

function validatePinnedRoster(playersById) {
  if (!playersById || typeof playersById !== 'object' || Array.isArray(playersById)) {
    throw new Error('Pinned roster validation requires player documents by ID');
  }
  const ids = PINNED_ROSTER.map(({id}) => id);
  if (ids.length !== 25 || new Set(ids).size !== 25) {
    throw new Error('Pinned roster manifest must contain 25 unique IDs');
  }

  const distribution = {1: 0, 2: 0, 3: 0, 4: 0};
  const priceDrifts = [];
  let totalPrice = 0;
  for (const expected of PINNED_ROSTER) {
    const live = playersById[expected.id];
    if (!live) throw new Error(`Pinned roster missing player ${expected.id}`);
    if (live.isActive !== true || live.deleted === true || live.isDeleted === true || live.deletedAt != null) {
      throw new Error(`Pinned roster inactive player ${expected.id}`);
    }
    if (!Number.isInteger(live.categoria) || live.categoria !== expected.categoria) {
      throw new Error(
        `Pinned roster category drift for ${expected.id}: expected ${expected.categoria}, got ${live.categoria}`,
      );
    }
    if (!Number.isInteger(live.prezzo) || live.prezzo <= 0) {
      throw new Error(`Pinned roster invalid price for ${expected.id}`);
    }
    totalPrice += live.prezzo;
    distribution[live.categoria] += 1;
    if (live.prezzo !== expected.prezzo) {
      priceDrifts.push(`${expected.id}: expected ${expected.prezzo}, got ${live.prezzo}`);
    }
  }

  if (totalPrice > MAX_BUDGET) {
    throw new Error(`Pinned roster total ${totalPrice} exceeds ${MAX_BUDGET}`);
  }
  const expectedDistribution = {1: 3, 2: 7, 3: 10, 4: 5};
  if (Object.keys(expectedDistribution).some((category) => (
    distribution[category] !== expectedDistribution[category]
  ))) {
    throw new Error(`Pinned roster distribution drift: ${JSON.stringify(distribution)}`);
  }
  if (priceDrifts.length > 0) {
    throw new Error(`Pinned roster price drift: ${priceDrifts.join('; ')}`);
  }
  if (totalPrice !== APPROVED_TOTAL_PRICE) {
    throw new Error(
      `Pinned roster total drift: expected ${APPROVED_TOTAL_PRICE}, got ${totalPrice}`,
    );
  }
  return {
    validPlayers: 25,
    distinctPlayers: 25,
    distribution,
    totalPrice,
    approvedTotalPrice: APPROVED_TOTAL_PRICE,
    priceDrift: false,
    expectedBudgetResiduo: EXPECTED_BUDGET_RESIDUO,
  };
}

function customClaims(authUser) {
  const raw = authUser?.customAttributes;
  if (raw == null || raw === '') return {};
  if (typeof raw === 'object' && !Array.isArray(raw)) return raw;
  if (typeof raw !== 'string') return {__invalid: true};
  try {
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
      ? parsed
      : {__invalid: true};
  } catch {
    return {__invalid: true};
  }
}

function isExactAuthUser(user) {
  if (!user) return false;
  const providerIds = Array.isArray(user.providerUserInfo)
    ? user.providerUserInfo.map(({providerId}) => providerId)
    : [];
  const hasPasswordProvider = providerIds.includes('password')
    || (typeof user.passwordHash === 'string' && user.passwordHash.length > 0);
  return user.uid === TARGET.uid
    && user.email === TARGET.email
    && user.emailVerified === true
    && user.disabled !== true
    && hasPasswordProvider
    && Object.keys(customClaims(user)).length === 0;
}

function isValidTimestamp(value) {
  return value instanceof Date && !Number.isNaN(value.getTime());
}

function isExactUserDocument(document) {
  if (!document || typeof document !== 'object' || Array.isArray(document)) return false;
  const expected = buildUserCreateFields();
  const expectedKeys = [...Object.keys(expected), ...SERVER_TIMESTAMP_FIELDS].sort();
  if (JSON.stringify(Object.keys(document).sort()) !== JSON.stringify(expectedKeys)) return false;
  for (const [key, value] of Object.entries(expected)) {
    if (Array.isArray(value)) {
      if (!Array.isArray(document[key]) || JSON.stringify(document[key]) !== JSON.stringify(value)) {
        return false;
      }
    } else if (document[key] !== value) return false;
  }
  return SERVER_TIMESTAMP_FIELDS.every((field) => isValidTimestamp(document[field]));
}

function assertStrongPassword(password) {
  const strong = typeof password === 'string'
    && password.length >= 16
    && password.length <= 128
    && /[a-z]/.test(password)
    && /[A-Z]/.test(password)
    && /[0-9]/.test(password)
    && /[^A-Za-z0-9]/.test(password);
  if (!strong) {
    throw new Error(
      'A strong password requires 16-128 characters with upper, lower, digit, and symbol',
    );
  }
  return password;
}

async function readHiddenLine(prompt, {
  input = process.stdin,
  output = process.stderr,
} = {}) {
  if (!input.isTTY || typeof input.setRawMode !== 'function') {
    throw new Error('Interactive TTY required for hidden password input');
  }
  output.write(prompt);
  return new Promise((resolve, reject) => {
    let value = '';
    const previousRaw = input.isRaw === true;
    const cleanup = () => {
      input.removeListener('data', onData);
      input.setRawMode(previousRaw);
      input.pause();
    };
    const onData = (chunk) => {
      for (const character of String(chunk)) {
        if (character === '\u0003') {
          cleanup();
          output.write('\n');
          reject(new Error('Password input cancelled'));
          return;
        }
        if (character === '\r' || character === '\n') {
          cleanup();
          output.write('\n');
          resolve(value);
          return;
        }
        if (character === '\u0008' || character === '\u007f') {
          value = value.slice(0, -1);
        } else if (character >= ' ') value += character;
      }
    };
    input.setEncoding('utf8');
    input.setRawMode(true);
    input.resume();
    input.on('data', onData);
  });
}

async function promptConfirmedPassword(options) {
  const first = await readHiddenLine('Disposable password: ', options);
  const second = await readHiddenLine('Confirm password: ', options);
  if (first !== second) throw new Error('Password confirmation does not match');
  return assertStrongPassword(first);
}

function authState(user) {
  if (!user) return 'absent';
  return isExactAuthUser(user) ? 'exact' : 'conflict';
}

async function readTargetPreflight(adapter) {
  if (!adapter || typeof adapter !== 'object') throw new Error('A Firebase adapter is required');
  const context = await adapter.verifyProjectContext();
  if (context?.projectId !== TARGET.projectId) {
    throw new Error(
      `Firebase project context mismatch: expected ${TARGET.projectId}, got ${context?.projectId ?? 'missing'}`,
    );
  }

  const [uidUser, emailUser, userDocument, lineupDocument, ...playerDocuments] = await Promise.all([
    adapter.findAuthUserByUid(TARGET.uid),
    adapter.findAuthUser(TARGET.email),
    adapter.getDocument(`users/${TARGET.uid}`),
    adapter.getDocument(`users/${TARGET.uid}/lineups/current`),
    ...PINNED_ROSTER.map(({id}) => adapter.getDocument(`players/${id}`)),
  ]);
  const playersById = Object.fromEntries(
    PINNED_ROSTER.map(({id}, index) => [id, playerDocuments[index]]),
  );
  const roster = validatePinnedRoster(playersById);

  if (uidUser && (uidUser.uid !== TARGET.uid || uidUser.email !== TARGET.email)) {
    throw new Error('Auth UID conflict for beta-test-user-4');
  }
  if (emailUser && (emailUser.uid !== TARGET.uid || emailUser.email !== TARGET.email)) {
    throw new Error('Auth email conflict for test4@test.it');
  }
  if (uidUser && !isExactAuthUser(uidUser)) {
    throw new Error('Auth UID conflict: existing account does not match the approved Auth manifest');
  }
  if (emailUser && !isExactAuthUser(emailUser)) {
    throw new Error('Auth email conflict: existing account does not match the approved Auth manifest');
  }
  if (Boolean(uidUser) !== Boolean(emailUser)) {
    throw new Error('Partial state: Auth UID/email lookups disagree');
  }
  if (userDocument && !isExactUserDocument(userDocument)) {
    throw new Error('Firestore conflict: users/beta-test-user-4 does not match the approved manifest');
  }
  if (lineupDocument) {
    throw new Error('Firestore conflict: users/beta-test-user-4/lineups/current must be absent');
  }

  const authExists = Boolean(uidUser && emailUser);
  const firestoreExists = Boolean(userDocument);
  if (authExists !== firestoreExists) {
    throw new Error('Partial state: Auth and Firestore existence do not match');
  }
  const action = authExists ? 'noop' : 'create';
  return {
    projectId: TARGET.projectId,
    scenario: 'seed-account-preflight',
    uid: TARGET.uid,
    email: TARGET.email,
    authUidState: authState(uidUser),
    authEmailState: authState(emailUser),
    firestoreState: userDocument ? 'exact' : 'absent',
    lineupCurrentState: 'absent',
    roster,
    mutationEligibility: true,
    action,
    wouldCreate: action === 'create' ? [
      `Firebase Auth users/${TARGET.uid}`,
      `Firestore users/${TARGET.uid}`,
    ] : [],
    writes: 0,
  };
}

async function rollbackCreatedAuth(adapter, cause) {
  await adapter.deleteAuthUser(TARGET.uid);
  const [byUid, byEmail] = await Promise.all([
    adapter.findAuthUserByUid(TARGET.uid),
    adapter.findAuthUser(TARGET.email),
  ]);
  if (byUid || byEmail) {
    throw new Error(`Firestore failure and Auth rollback could not be verified: ${cause.message}`);
  }
}

async function verifyCreatedPair(adapter) {
  const verified = await readTargetPreflight(adapter);
  if (verified.action !== 'noop') throw new Error('Created account verification did not find an exact pair');
  return verified;
}

async function seedTargetAccount({
  adapter,
  uid,
  dryRun = false,
  projectId = TARGET.projectId,
  passwordProvider = promptConfirmedPassword,
} = {}) {
  if (projectId !== TARGET.projectId) {
    throw new Error(`Beta only: expected Firebase project ${TARGET.projectId}`);
  }
  if (uid !== TARGET.uid) throw new Error(`Unsupported UID: ${uid ?? 'missing'}`);

  const initial = await readTargetPreflight(adapter);
  if (dryRun) return {...initial, scenario: 'seed-account-dry-run'};
  if (initial.action === 'noop') {
    return {...initial, scenario: 'seed-account', action: 'noop'};
  }
  if (typeof passwordProvider !== 'function') throw new Error('Interactive password provider required');
  const password = assertStrongPassword(await passwordProvider());

  const finalPreflight = await readTargetPreflight(adapter);
  if (finalPreflight.action === 'noop') {
    return {...finalPreflight, scenario: 'seed-account', action: 'noop'};
  }

  const created = await adapter.createAuthUser({
    uid: TARGET.uid,
    email: TARGET.email,
    password,
    emailVerified: true,
    disabled: false,
  });
  if (created?.uid !== TARGET.uid || created?.email !== TARGET.email) {
    throw new Error('Auth creation returned a conflicting identity');
  }

  let reconciled = false;
  try {
    await adapter.createDocument(
      `users/${TARGET.uid}`,
      buildUserCreateFields(),
      {exists: false, serverTimestampFields: [...SERVER_TIMESTAMP_FIELDS]},
    );
  } catch (error) {
    const [document, lineup] = await Promise.all([
      adapter.getDocument(`users/${TARGET.uid}`),
      adapter.getDocument(`users/${TARGET.uid}/lineups/current`),
    ]);
    if (isExactUserDocument(document) && !lineup) {
      reconciled = true;
    } else {
      await rollbackCreatedAuth(adapter, error);
      if (document) {
        throw new Error(`Firestore conflicting document; created Auth user rolled back: ${error.message}`);
      }
      throw new Error(`Firestore failure; created Auth user rolled back and deletion verified: ${error.message}`);
    }
  }

  const verified = await verifyCreatedPair(adapter);
  return {
    ...verified,
    scenario: 'seed-account',
    action: reconciled ? 'created-after-reconciliation' : 'created',
    wouldCreate: [],
    writes: 2,
  };
}

function printTargetSummary(summary, output = console.log) {
  output(`project: ${summary.projectId}`);
  output(`scenario: ${summary.scenario}`);
  output(`target: uid=${summary.uid} email=${summary.email}`);
  output(`auth-uid: ${summary.authUidState}`);
  output(`auth-email: ${summary.authEmailState}`);
  output(`firestore-user: ${summary.firestoreState}`);
  output(`lineups-current: ${summary.lineupCurrentState}`);
  output(`roster: valid=${summary.roster.validPlayers}/25 distinct=${summary.roster.distinctPlayers}`);
  output(
    `distribution: 1=${summary.roster.distribution[1]} 2=${summary.roster.distribution[2]} `
    + `3=${summary.roster.distribution[3]} 4=${summary.roster.distribution[4]}`,
  );
  output(
    `price: live=${summary.roster.totalPrice} approved=${summary.roster.approvedTotalPrice} `
    + `drift=${summary.roster.priceDrift}`,
  );
  output(`budgetResiduo: expected=${summary.roster.expectedBudgetResiduo}`);
  output(`mutation-eligibility: ${summary.mutationEligibility ? 'YES' : 'NO'} action=${summary.action}`);
  for (const resource of summary.wouldCreate) output(`would-create: ${resource}`);
  output(summary.writes === 0 ? 'writes: 0 (read-only)' : `writes: ${summary.writes}`);
}

module.exports = {
  TARGET,
  PINNED_ROSTER,
  SERVER_TIMESTAMP_FIELDS,
  buildUserCreateFields,
  validatePinnedRoster,
  isExactAuthUser,
  isExactUserDocument,
  assertStrongPassword,
  promptConfirmedPassword,
  readTargetPreflight,
  seedTargetAccount,
  printTargetSummary,
};
