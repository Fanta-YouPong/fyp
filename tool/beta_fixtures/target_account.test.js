'use strict';

const assert = require('node:assert/strict');
const {EventEmitter} = require('node:events');
const test = require('node:test');

const APPROVED = Object.freeze([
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
]);

const targetModule = () => require('./target_account');

function livePlayers(overrides = {}) {
  return Object.fromEntries(APPROVED.map(([id, categoria, prezzo]) => [id, {
    id,
    nome: `Synthetic ${id}`,
    categoria,
    prezzo,
    rank: 1,
    isActive: true,
    ...overrides[id],
  }]));
}

function exactAuth() {
  return {
    uid: 'beta-test-user-4',
    email: 'test4@test.it',
    emailVerified: true,
    disabled: false,
    providerUserInfo: [{providerId: 'password', email: 'test4@test.it'}],
  };
}

function exactUserDocument() {
  const at = new Date('2026-08-14T12:00:00Z');
  return {
    username: 'Tester 4',
    email: 'test4@test.it',
    teamName: 'Beta Team 4',
    role: 'user',
    punteggioTotale: 0,
    hasSeenOnboarding: true,
    roster: APPROVED.map(([id]) => id),
    budgetResiduo: 100,
    rosterCompletato: true,
    rosterCompletatoAt: at,
    createdAt: at,
    updatedAt: at,
  };
}

function fakeAdapter({
  projectContext = 'fanta-youpong-beta',
  uidUser = null,
  emailUser = null,
  userDocument = null,
  lineupDocument = null,
  players = livePlayers(),
  createDocumentFailure = null,
  ambiguousDocument = null,
} = {}) {
  const events = [];
  let authByUid = uidUser;
  let authByEmail = emailUser;
  let userDoc = userDocument;
  let lineupDoc = lineupDocument;
  let createdAuth = false;
  return {
    events,
    read() { return {authByUid, authByEmail, userDoc, lineupDoc, createdAuth}; },
    adapter: {
      async verifyProjectContext() {
        events.push('verify-project');
        return {projectId: projectContext};
      },
      async findAuthUserByUid(uid) {
        events.push(`find-uid:${uid}`);
        return authByUid;
      },
      async findAuthUser(email) {
        events.push(`find-email:${email}`);
        return authByEmail;
      },
      async getDocument(path) {
        events.push(`get:${path}`);
        if (path === 'users/beta-test-user-4') return userDoc;
        if (path === 'users/beta-test-user-4/lineups/current') return lineupDoc;
        if (path.startsWith('players/')) return players[path.slice('players/'.length)] ?? null;
        throw new Error(`Unexpected document path ${path}`);
      },
      async createAuthUser(input) {
        events.push('create-auth');
        assert.equal(input.uid, 'beta-test-user-4');
        assert.equal(input.email, 'test4@test.it');
        assert.equal(input.emailVerified, true);
        assert.equal(input.disabled, false);
        authByUid = exactAuth();
        authByEmail = authByUid;
        createdAuth = true;
        return authByUid;
      },
      async createDocument(path, fields, options) {
        events.push(`create-document:${path}`);
        assert.equal(options.exists, false);
        assert.deepEqual(options.serverTimestampFields,
          ['rosterCompletatoAt', 'createdAt', 'updatedAt']);
        if (ambiguousDocument) userDoc = ambiguousDocument;
        if (createDocumentFailure) throw createDocumentFailure;
        userDoc = {
          ...fields,
          rosterCompletatoAt: new Date('2026-08-14T12:00:00Z'),
          createdAt: new Date('2026-08-14T12:00:00Z'),
          updatedAt: new Date('2026-08-14T12:00:00Z'),
        };
        return userDoc;
      },
      async deleteAuthUser(uid) {
        events.push(`delete-auth:${typeof uid === 'string' ? uid : uid.uid}`);
        authByUid = null;
        authByEmail = null;
        return true;
      },
    },
  };
}

test('manifest pins the exact approved identity, document, and 25-player roster', () => {
  const {TARGET, PINNED_ROSTER, buildUserCreateFields} = targetModule();
  assert.deepEqual(TARGET, {
    projectId: 'fanta-youpong-beta',
    uid: 'beta-test-user-4',
    email: 'test4@test.it',
  });
  assert.deepEqual(PINNED_ROSTER.map(({id, categoria, prezzo}) => [id, categoria, prezzo]), APPROVED);
  assert.deepEqual(buildUserCreateFields(), {
    username: 'Tester 4',
    email: 'test4@test.it',
    teamName: 'Beta Team 4',
    role: 'user',
    punteggioTotale: 0,
    hasSeenOnboarding: true,
    roster: APPROVED.map(([id]) => id),
    budgetResiduo: 100,
    rosterCompletato: true,
  });
});

test('pinned roster contains 25 unique IDs and validates 3/7/10/5 at cost 250', () => {
  const {PINNED_ROSTER, validatePinnedRoster} = targetModule();
  assert.equal(new Set(PINNED_ROSTER.map(({id}) => id)).size, 25);
  assert.deepEqual(validatePinnedRoster(livePlayers()), {
    validPlayers: 25,
    distinctPlayers: 25,
    distribution: {1: 3, 2: 7, 3: 10, 4: 5},
    totalPrice: 250,
    approvedTotalPrice: 250,
    priceDrift: false,
    expectedBudgetResiduo: 100,
  });
});

test('pinned roster rejects a missing player', () => {
  const {validatePinnedRoster} = targetModule();
  const players = livePlayers();
  delete players[APPROVED[0][0]];
  assert.throws(() => validatePinnedRoster(players), /missing player/i);
});

test('pinned roster rejects an inactive player', () => {
  const {validatePinnedRoster} = targetModule();
  const id = APPROVED[0][0];
  assert.throws(() => validatePinnedRoster(livePlayers({[id]: {isActive: false}})), /inactive player/i);
});

test('pinned roster rejects category drift', () => {
  const {validatePinnedRoster} = targetModule();
  const id = APPROVED[0][0];
  assert.throws(() => validatePinnedRoster(livePlayers({[id]: {categoria: 2}})), /category drift/i);
});

test('pinned roster rejects price drift even when the new total remains under budget', () => {
  const {validatePinnedRoster} = targetModule();
  const id = APPROVED[0][0];
  assert.throws(() => validatePinnedRoster(livePlayers({[id]: {prezzo: 25}})), /price drift/i);
});

test('pinned roster rejects a live total above 350 before writes', () => {
  const {validatePinnedRoster} = targetModule();
  const id = APPROVED[0][0];
  assert.throws(() => validatePinnedRoster(livePlayers({[id]: {prezzo: 200}})), /exceeds 350/i);
});

test('wrong project fails before touching an adapter', async () => {
  const {seedTargetAccount} = targetModule();
  let touched = false;
  await assert.rejects(seedTargetAccount({
    projectId: 'fanta-youpong',
    uid: 'beta-test-user-4',
    dryRun: true,
    adapter: new Proxy({}, {get() { touched = true; }}),
  }), /beta only/i);
  assert.equal(touched, false);
});

test('authenticated project-context mismatch hard fails', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({projectContext: 'fanta-youpong'});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /project context/i);
  assert.deepEqual(fake.events, ['verify-project']);
});

test('unsupported UID fails before touching an adapter', async () => {
  const {seedTargetAccount} = targetModule();
  let touched = false;
  await assert.rejects(seedTargetAccount({
    adapter: new Proxy({}, {get() { touched = true; }}),
    uid: 'beta-test-user-5',
    dryRun: true,
  }), /unsupported UID/i);
  assert.equal(touched, false);
});

test('dry-run performs reads only and never requests a password', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter();
  let prompts = 0;
  const summary = await seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: true,
    passwordProvider: async () => { prompts += 1; throw new Error('must not prompt'); },
  });
  assert.equal(prompts, 0);
  assert.equal(summary.mutationEligibility, true);
  assert.equal(summary.action, 'create');
  assert.equal(summary.writes, 0);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
  assert.deepEqual(summary.wouldCreate, [
    'Firebase Auth users/beta-test-user-4',
    'Firestore users/beta-test-user-4',
  ]);
});

test('Auth UID conflict hard fails without mutation', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({uidUser: {...exactAuth(), email: 'other@test.it'}});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /Auth UID conflict/i);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
});

test('Auth email conflict hard fails without mutation', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({emailUser: {...exactAuth(), uid: 'other-uid'}});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /Auth email conflict/i);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
});

test('Firestore conflict hard fails without mutation', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({userDocument: {...exactUserDocument(), teamName: 'Wrong'}});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /Firestore conflict/i);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
});

test('partial Auth-only state hard fails without modifying the account', async () => {
  const {seedTargetAccount} = targetModule();
  const auth = exactAuth();
  const fake = fakeAdapter({uidUser: auth, emailUser: auth});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /partial state/i);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
});

test('partial Firestore-only state hard fails without mutation', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({userDocument: exactUserDocument()});
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /partial state/i);
  assert.equal(fake.events.some((event) => /create|delete/.test(event)), false);
});

test('an existing current lineup makes an otherwise exact pair conflicting', async () => {
  const {seedTargetAccount} = targetModule();
  const auth = exactAuth();
  const fake = fakeAdapter({
    uidUser: auth,
    emailUser: auth,
    userDocument: exactUserDocument(),
    lineupDocument: {titolari: [], panchina: []},
  });
  await assert.rejects(seedTargetAccount({adapter: fake.adapter, uid: 'beta-test-user-4', dryRun: true}), /lineups\/current/i);
});

test('exact existing pair is an idempotent no-op without password prompt or reset', async () => {
  const {seedTargetAccount} = targetModule();
  const auth = exactAuth();
  const fake = fakeAdapter({uidUser: auth, emailUser: auth, userDocument: exactUserDocument()});
  let prompts = 0;
  const summary = await seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => { prompts += 1; return 'Unused-Strong-Password-7!'; },
  });
  assert.equal(summary.action, 'noop');
  assert.equal(summary.writes, 0);
  assert.equal(prompts, 0);
  assert.equal(fake.events.includes('create-auth'), false);
  assert.equal(fake.events.some((event) => event.startsWith('create-document:')), false);
});

test('Firestore failure rolls back only Auth created by this invocation and verifies deletion', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({createDocumentFailure: new Error('definitive Firestore failure')});
  await assert.rejects(seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => 'Strong-Disposable-Password-7!',
  }), /Firestore failure.*rolled back/i);
  assert.equal(fake.events.includes('delete-auth:beta-test-user-4'), true);
  assert.equal(fake.read().authByUid, null);
});

test('ambiguous Firestore response reconciles an exact document as success', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter({
    createDocumentFailure: new Error('connection reset'),
    ambiguousDocument: exactUserDocument(),
  });
  const summary = await seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => 'Strong-Disposable-Password-7!',
  });
  assert.equal(summary.action, 'created-after-reconciliation');
  assert.equal(fake.events.some((event) => event.startsWith('delete-auth:')), false);
});

test('rollback path never deletes an Auth account that pre-existed the invocation', async () => {
  const {seedTargetAccount} = targetModule();
  const auth = exactAuth();
  const fake = fakeAdapter({uidUser: auth, emailUser: auth});
  await assert.rejects(seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => 'Strong-Disposable-Password-7!',
  }), /partial state/i);
  assert.equal(fake.events.some((event) => event.startsWith('delete-auth:')), false);
});

test('password policy rejects weak values before Auth or Firestore writes', async () => {
  const {seedTargetAccount} = targetModule();
  const fake = fakeAdapter();
  await assert.rejects(seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => 'too-short',
  }), /strong password/i);
  assert.equal(fake.events.includes('create-auth'), false);
  assert.equal(fake.events.some((event) => event.startsWith('create-document:')), false);
});

test('interactive password input is hidden and requires confirmation', async () => {
  const {promptConfirmedPassword} = targetModule();
  const secret = 'Never-Logged-Password-7!';
  const input = new EventEmitter();
  input.isTTY = true;
  input.isRaw = false;
  input.setEncoding = () => {};
  input.setRawMode = (enabled) => { input.isRaw = enabled; };
  input.resume = () => {};
  input.pause = () => {};
  const outputText = [];
  const output = {
    write(text) {
      outputText.push(text);
      if (text === 'Disposable password: ' || text === 'Confirm password: ') {
        setImmediate(() => input.emit('data', `${secret}\r`));
      }
    },
  };

  assert.equal(await promptConfirmedPassword({input, output}), secret);
  assert.doesNotMatch(outputText.join(''), new RegExp(secret));
  assert.equal(input.isRaw, false);
});

test('password never appears in summary logs', async () => {
  const {seedTargetAccount, printTargetSummary} = targetModule();
  const secret = 'Strong-Disposable-Password-7!';
  const fake = fakeAdapter();
  const summary = await seedTargetAccount({
    adapter: fake.adapter,
    uid: 'beta-test-user-4',
    dryRun: false,
    passwordProvider: async () => secret,
  });
  const lines = [];
  printTargetSummary(summary, (line) => lines.push(line));
  assert.doesNotMatch(lines.join('\n'), new RegExp(secret.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
  assert.doesNotMatch(JSON.stringify(summary), new RegExp(secret.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
});
