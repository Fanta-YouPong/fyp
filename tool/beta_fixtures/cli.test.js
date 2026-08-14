'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');

const {
  DRY_RUN_PATH_TEMPLATES,
  PROJECT_ID,
  createFileStateStore,
  runCli,
  seedFixtures,
} = require('./cli');

test('file state saves through a same-directory temporary file and atomic rename', async () => {
  const directory = await fs.promises.mkdtemp(path.join(os.tmpdir(), 'beta-fixture-state-'));
  const statePath = path.join(directory, 'nested', 'backup.json');
  const temporaryPath = `${statePath}.${process.pid}.tmp`;
  const originalRename = fs.promises.rename;
  const renames = [];
  fs.promises.rename = async (source, destination) => {
    renames.push([source, destination]);
    return originalRename(source, destination);
  };
  try {
    const store = createFileStateStore(statePath);
    const state = {version: 1, projectId: PROJECT_ID, backup: null, manifest: {}};
    await store.save(state);

    assert.deepEqual(renames, [[temporaryPath, statePath]]);
    assert.deepEqual(await store.load(), state);
    assert.equal(fs.existsSync(temporaryPath), false);
    await store.clear();
    assert.equal(await store.load(), null);
    await store.clear();
  } finally {
    fs.promises.rename = originalRename;
    await fs.promises.rm(directory, {recursive: true, force: true});
  }
});

function syntheticPlayers() {
  return [[1, 5], [2, 9], [3, 12], [4, 7]].flatMap(([categoria, count]) => (
    Array.from({length: count}, (_, index) => ({
      id: `c${categoria}-${String(index).padStart(2, '0')}`,
      categoria,
      prezzo: 5 + index,
      rank: index,
      isActive: true,
    }))
  ));
}

function fakeAdapter({players = syntheticPlayers()} = {}) {
  const events = [];
  const auth = new Map();
  const documents = new Map();
  let uidSequence = 0;
  return {
    events,
    auth,
    documents,
    adapter: {
      async runQuery() {
        events.push('query');
        return players.map((data) => ({path: `players/${data.id}`, data}));
      },
      async findAuthUser(email) {
        events.push(`find:${email}`);
        return auth.get(email) ?? null;
      },
      async deleteAuthUser(userOrUid) {
        const uid = typeof userOrUid === 'string' ? userOrUid : userOrUid.uid;
        events.push(`delete-auth:${uid}`);
        const entry = [...auth.entries()].find(([, user]) => user.uid === uid);
        if (entry) auth.delete(entry[0]);
        return Boolean(entry);
      },
      async getDocument(path) {
        events.push(`get:${path}`);
        return documents.get(path) ?? null;
      },
      async upsertAuthUser({email, password, preferredUid}) {
        assert.equal(password, 'tester');
        events.push(`auth:${email}`);
        const user = auth.get(email) ?? {uid: preferredUid ?? `fixture-${++uidSequence}`, email};
        auth.set(email, user);
        return user;
      },
      async backupDocuments(paths) {
        events.push('backup');
        return {
          version: 1,
          projectId: PROJECT_ID,
          documents: paths.map((path) => documents.has(path)
            ? {path, exists: true, fields: documents.get(path)}
            : {path, exists: false}),
        };
      },
      async setDocument(path, data) {
        events.push(`write:${path}`);
        documents.set(path, data);
      },
      async deleteDocument(path) {
        events.push(`delete:${path}`);
        documents.delete(path);
      },
      async restoreDocuments(backup) {
        events.push('restore');
        for (const document of backup.documents) {
          if (document.exists) documents.set(document.path, structuredClone(document.fields));
          else documents.delete(document.path);
        }
        return {
          restored: backup.documents.filter(({exists}) => exists).length,
          removed: backup.documents.filter(({exists}) => !exists).length,
        };
      },
    },
  };
}

function memoryStateStore(initialValue = null) {
  let value = initialValue;
  return {
    async load() { return value; },
    async save(next) { value = structuredClone(next); },
    async clear() { value = null; },
    read() { return value; },
  };
}

async function seededFixture() {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  await seedFixtures({
    adapter: fake.adapter,
    stateStore,
    clock: () => new Date('2026-07-18T12:00:00Z'),
  });
  fake.events.length = 0;
  return {fake, stateStore};
}

test('seed --dry-run is offline and lists exactly the eight accounts and allowed path templates', async () => {
  let adapterCalls = 0;
  const output = [];
  const summary = await runCli(['seed', '--dry-run'], {
    adapterFactory: () => { adapterCalls += 1; throw new Error('must stay offline'); },
    output: (line) => output.push(line),
  });

  assert.equal(adapterCalls, 0);
  assert.deepEqual(summary.accounts.map(({email}) => email),
    Array.from({length: 8}, (_, index) => `test${index + 1}@test.it`));
  assert.deepEqual(summary.pathTemplates, DRY_RUN_PATH_TEMPLATES);
  assert.equal(summary.projectId, PROJECT_ID);
  assert.equal(summary.dryRunWrites, 0);
  assert.doesNotMatch(output.join('\n'), /tester|token|password/i);
});

test('CLI rejects duplicate commands and flags before creating an adapter', async () => {
  for (const args of [
    ['seed', 'seed'],
    ['seed', '--dry-run', '--dry-run'],
  ]) {
    let adapterCalls = 0;
    await assert.rejects(runCli(args, {
      adapterFactory: () => { adapterCalls += 1; return fakeAdapter().adapter; },
      stateStore: memoryStateStore(),
      output: () => {},
    }), /usage/i);
    assert.equal(adapterCalls, 0);
  }
});

test('targeted dry-run command performs live reads without password prompt or writes', async () => {
  const {PINNED_ROSTER} = require('./target_account');
  const events = [];
  const players = Object.fromEntries(PINNED_ROSTER.map((player) => [player.id, {
    ...player,
    nome: `Synthetic ${player.id}`,
    rank: 1,
    isActive: true,
  }]));
  const adapter = {
    async verifyProjectContext() { events.push('verify-project'); return {projectId: PROJECT_ID}; },
    async findAuthUserByUid() { events.push('find-uid'); return null; },
    async findAuthUser() { events.push('find-email'); return null; },
    async getDocument(documentPath) {
      events.push(`get:${documentPath}`);
      if (documentPath.startsWith('players/')) return players[documentPath.slice(8)];
      return null;
    },
    async createAuthUser() { events.push('WRITE-AUTH'); },
    async createDocument() { events.push('WRITE-FIRESTORE'); },
    async deleteAuthUser() { events.push('DELETE-AUTH'); },
  };
  let prompts = 0;
  const output = [];

  const summary = await runCli(['seed-account', 'beta-test-user-4', '--dry-run'], {
    adapterFactory: () => adapter,
    passwordProvider: async () => { prompts += 1; throw new Error('must not prompt'); },
    output: (line) => output.push(line),
  });

  assert.equal(summary.action, 'create');
  assert.equal(summary.writes, 0);
  assert.equal(prompts, 0);
  assert.equal(events.some((event) => event.startsWith('WRITE') || event.startsWith('DELETE')), false);
  assert.match(output.join('\n'), /mutation-eligibility: YES/);
  assert.doesNotMatch(output.join('\n'), /password|token/i);
});

test('targeted command accepts no project override or unsupported UID', async () => {
  for (const args of [
    ['seed-account', 'beta-test-user-4', '--project', 'fanta-youpong-beta'],
    ['seed-account', 'beta-test-user-5', '--dry-run'],
  ]) {
    let adapterCalls = 0;
    await assert.rejects(runCli(args, {
      adapterFactory: () => { adapterCalls += 1; return {}; },
      output: () => {},
    }), /usage|unsupported UID/i);
    assert.equal(adapterCalls, 0);
  }
});

test('invalid player inventory fails before auth, backup, state, or Firestore writes', async () => {
  const fake = fakeAdapter({players: syntheticPlayers().filter(({categoria}) => categoria !== 4)});
  const stateStore = memoryStateStore();

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore, clock: () => new Date('2026-07-18T12:00:00Z')}),
    /cannot satisfy/i,
  );
  assert.deepEqual(fake.events, ['query']);
  assert.equal(stateStore.read(), null);
});

test('queried player document paths override stale embedded IDs', async () => {
  const fake = fakeAdapter();
  const originalQuery = fake.adapter.runQuery;
  fake.adapter.runQuery = async (...args) => {
    const rows = await originalQuery(...args);
    rows[0].data.id = 'stale-embedded-id';
    return rows;
  };

  await seedFixtures({adapter: fake.adapter, stateStore: memoryStateStore()});

  const roster = fake.documents.get('users/beta-test-user-4').roster;
  assert.equal(roster.includes('c1-00'), true);
  assert.equal(roster.includes('stale-embedded-id'), false);
});

test('real seed saves a lossless backup before the first Firestore mutation', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  const summary = await seedFixtures({
    adapter: fake.adapter,
    stateStore,
    clock: () => new Date('2026-07-18T12:00:00Z'),
  });

  const firstMutation = fake.events.findIndex((event) => event.startsWith('write:') || event.startsWith('delete:'));
  assert.ok(fake.events.indexOf('backup') >= 0);
  assert.ok(fake.events.indexOf('backup') < firstMutation);
  assert.equal(stateStore.read().backup.projectId, PROJECT_ID);
  assert.equal(stateStore.read().backup.documents.some(({path}) => path === 'config/market'), true);
  assert.equal(stateStore.read().manifest.createdAuthUsers.length, 8);
  assert.equal(summary.accounts.length, 8);
});

test('seed writes the approved account matrix and calculated fixture paths only', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  await seedFixtures({adapter: fake.adapter, stateStore, clock: () => new Date('2026-07-18T12:00:00Z')});

  const accounts = [...fake.auth.values()];
  const users = accounts.map(({uid}) => fake.documents.get(`users/${uid}`));
  assert.equal(users[0].hasSeenOnboarding, false);
  assert.equal(users[1].roster.length, 0);
  assert.equal(users[2].roster.length, 5);
  assert.deepEqual(users.slice(3).map(({roster}) => roster.length), [25, 25, 25, 25, 25]);
  assert.deepEqual(accounts.map(({uid}) => fake.documents.has(`users/${uid}/lineups/current`)),
    [false, false, false, false, true, true, false, true]);
  assert.equal(fake.documents.has(`users/${accounts[5].uid}/lineups/beta-test-history`), true);
  assert.equal(fake.documents.get(`users/${accounts[5].uid}/scores/beta-test-history`).dettaglio.length, 11);
  assert.equal(fake.documents.get(`users/${accounts[6].uid}/scores/beta-test-history`).ufficio, true);
  assert.equal([...fake.documents.keys()].filter((path) => path.startsWith('fantagiornate/beta-test-history/results/')).length, 16);
  assert.equal(fake.documents.has('config/market'), false);
  assert.equal(fake.documents.has('fantagiornate/beta-test-history'), false);
  assert.equal(fake.documents.has('fantagiornate/beta-test-target'), false);
});

test('rerun reuses UIDs and reconciles only manifest-owned fixture paths', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  const options = {adapter: fake.adapter, stateStore, clock: () => new Date('2026-07-18T12:00:00Z')};
  const first = await seedFixtures(options);
  const unrelatedPath = 'users/personal-user';
  fake.documents.set(unrelatedPath, {keep: true});
  fake.events.length = 0;
  const second = await seedFixtures(options);

  assert.deepEqual(second.accounts.map(({uid}) => uid), first.accounts.map(({uid}) => uid));
  assert.deepEqual(fake.documents.get(unrelatedPath), {keep: true});
  assert.equal(fake.events.some((event) => event === `write:${unrelatedPath}` || event === `delete:${unrelatedPath}`), false);
  assert.deepEqual(stateStore.read().manifest.createdAuthUsers.map(({uid}) => uid),
    first.accounts.map(({uid}) => uid));
});

test('project guard fails before touching an injected adapter', async () => {
  let touched = false;
  await assert.rejects(seedFixtures({
    projectId: 'fanta-youpong',
    adapter: new Proxy({}, {get() { touched = true; }}),
    stateStore: memoryStateStore(),
  }), /beta only/i);
  assert.equal(touched, false);
});

test('an existing fixture email may never be redirected to a different UID', async () => {
  const fake = fakeAdapter();
  fake.auth.set('test1@test.it', {email: 'test1@test.it', uid: 'beta-test-user-1'});
  const originalUpsert = fake.adapter.upsertAuthUser;
  fake.adapter.upsertAuthUser = async (input) => {
    if (input.email === 'test1@test.it') return {email: input.email, uid: 'changed-uid'};
    return originalUpsert(input);
  };

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore: memoryStateStore()}),
    /stable UID/i,
  );
  assert.equal(fake.events.some((event) => event === 'backup' || event.startsWith('write:')), false);
});

test('each newly created Auth user is recorded even when a later Auth upsert fails', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  const originalUpsert = fake.adapter.upsertAuthUser;
  fake.adapter.upsertAuthUser = async (input) => {
    if (input.email === 'test2@test.it') throw new Error('injected Auth failure');
    return originalUpsert(input);
  };

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore}),
    /injected Auth failure/,
  );
  assert.deepEqual(stateStore.read().manifest.createdAuthUsers, [
    {email: 'test1@test.it', uid: 'beta-test-user-1'},
  ]);
  assert.equal(fake.events.some((event) => event === 'backup' || event.startsWith('write:')), false);

  fake.events.length = 0;
  await runCli(['restore'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  });
  assert.deepEqual(fake.events, [
    'find:test1@test.it',
    'delete-auth:beta-test-user-1',
    'find:test2@test.it',
  ]);
  assert.equal(fake.auth.size, 0);
  assert.equal(stateStore.read(), null);
});

test('Auth ownership intent survives a lost create response and the next run resumes it', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore();
  const originalUpsert = fake.adapter.upsertAuthUser;
  let loseResponse = true;
  fake.adapter.upsertAuthUser = async (input) => {
    if (loseResponse && input.email === 'test1@test.it') {
      const user = {email: input.email, uid: input.preferredUid ?? 'remote-random'};
      fake.events.push(`auth:${input.email}`);
      fake.auth.set(input.email, user);
      loseResponse = false;
      throw new Error('lost Auth create response');
    }
    return originalUpsert(input);
  };

  await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), /lost Auth create response/i);
  assert.deepEqual(stateStore.read()?.manifest.pendingAuthUsers, [
    {email: 'test1@test.it', uid: 'beta-test-user-1'},
  ]);

  const resumed = await seedFixtures({adapter: fake.adapter, stateStore});
  assert.equal(resumed.accounts[0].uid, 'beta-test-user-1');
  assert.equal(fake.auth.get('test1@test.it').uid, 'beta-test-user-1');
});

test('poisoned manifest paths are rejected before any adapter call or mutation', async () => {
  const fake = fakeAdapter();
  const recordedAccounts = Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `beta-test-user-${index + 1}`,
  }));
  const stateStore = memoryStateStore({
    version: 1,
    projectId: PROJECT_ID,
    backup: {version: 1, projectId: PROJECT_ID, documents: []},
    manifest: {
      accounts: recordedAccounts,
      createdAuthUsers: recordedAccounts,
      fixturePaths: ['users/personal-user'],
    },
  });

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore}),
    /unowned fixture manifest path/i,
  );
  assert.deepEqual(fake.events, []);
  assert.equal(fake.documents.size, 0);
  assert.equal(fake.auth.size, 0);
});

test('created Auth records cannot widen the fixture path allowlist', async () => {
  const fake = fakeAdapter();
  const accounts = Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `beta-test-user-${index + 1}`,
  }));
  const stateStore = memoryStateStore({
    version: 1,
    projectId: PROJECT_ID,
    backup: null,
    manifest: {
      accounts,
      createdAuthUsers: [{email: 'test1@test.it', uid: 'personal-user'}],
      fixturePaths: ['users/personal-user'],
    },
  });

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore}),
    /created Auth users/i,
  );
  assert.deepEqual(fake.events, []);
  assert.equal(fake.auth.size, 0);
});

test('unknown created Auth emails and invalid UIDs are rejected before adapter calls', async (t) => {
  for (const [name, createdAuthUsers] of [
    ['unknown email', [{email: 'personal@test.it', uid: 'fixture-1'}]],
    ['invalid UID', [{email: 'test1@test.it', uid: 'fixture/1'}]],
  ]) {
    await t.test(name, async () => {
      const fake = fakeAdapter();
      const stateStore = memoryStateStore({
        version: 1,
        projectId: PROJECT_ID,
        backup: null,
        manifest: {createdAuthUsers, fixturePaths: []},
      });
      await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), /created Auth users/i);
      assert.deepEqual(fake.events, []);
    });
  }
});

test('duplicate and unrecorded-UID fixture paths are rejected before adapter calls', async (t) => {
  const accounts = Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `beta-test-user-${index + 1}`,
  }));
  for (const [name, fixturePaths, message] of [
    ['duplicate', ['users/beta-test-user-1', 'users/beta-test-user-1'], /fixture manifest paths/i],
    ['unrecorded UID', ['classifiche/generale/entries/personal-user'], /unowned fixture manifest path/i],
  ]) {
    await t.test(name, async () => {
      const fake = fakeAdapter();
      const stateStore = memoryStateStore({
        version: 1,
        projectId: PROJECT_ID,
        backup: null,
        manifest: {accounts, createdAuthUsers: [], fixturePaths},
      });
      await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), message);
      assert.deepEqual(fake.events, []);
    });
  }
});

test('fixture paths require a complete eight-account manifest before adapter calls', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore({
    version: 1,
    projectId: PROJECT_ID,
    backup: null,
    manifest: {
      createdAuthUsers: [{email: 'test1@test.it', uid: 'beta-test-user-1'}],
      fixturePaths: ['users/beta-test-user-1'],
    },
  });

  await assert.rejects(
    seedFixtures({adapter: fake.adapter, stateStore}),
    /complete fixture accounts/i,
  );
  assert.deepEqual(fake.events, []);
  assert.equal(fake.auth.size, 0);
});

test('cross-project loaded state is rejected before the player query', async () => {
  const fake = fakeAdapter();
  const stateStore = memoryStateStore({
    version: 1,
    projectId: 'fanta-youpong',
    backup: null,
    manifest: {createdAuthUsers: [], fixturePaths: []},
  });
  await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), /cross-project/i);
  assert.deepEqual(fake.events, []);
});

test('loaded backup wire fields and exists consistency are validated before adapter calls', async () => {
  const accounts = Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `beta-test-user-${index + 1}`,
  }));
  for (const badDocument of [
    {
      path: 'users/beta-test-user-1',
      exists: true,
      fields: {updatedAt: {timestampValue: 'not-a-time'}},
    },
    {
      path: 'users/beta-test-user-1',
      exists: false,
      fields: {},
    },
  ]) {
    const fake = fakeAdapter();
    const stateStore = memoryStateStore({
      version: 1,
      projectId: PROJECT_ID,
      backup: {
        version: 1,
        projectId: PROJECT_ID,
        documents: [
          {path: 'config/market', exists: false},
          badDocument,
        ],
      },
      manifest: {
        accounts,
        createdAuthUsers: [],
        fixturePaths: ['users/beta-test-user-1'],
      },
    });

    await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), /backup|timestamp/i);
    assert.deepEqual(fake.events, []);
    assert.equal(fake.auth.size, 0);
    assert.equal(fake.documents.size, 0);
  }
});

test('a previous non-deterministic email-to-UID mapping is rejected before Firestore mutations', async () => {
  const fake = fakeAdapter();
  const accounts = Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `previous-user-${index + 1}`,
  }));
  for (let index = 0; index < 8; index += 1) {
    const email = `test${index + 1}@test.it`;
    fake.auth.set(email, {email, uid: `beta-test-user-${index + 1}`});
  }
  const stateStore = memoryStateStore({
    version: 1,
    projectId: PROJECT_ID,
    backup: {version: 1, projectId: PROJECT_ID, documents: []},
    manifest: {
      accounts,
      createdAuthUsers: [],
      pendingAuthUsers: [],
      fixturePaths: ['users/previous-user-1'],
    },
  });

  await assert.rejects(seedFixtures({adapter: fake.adapter, stateStore}), /deterministic fixture account UID/i);
  assert.equal(fake.events.some((event) => (
    event === 'backup'
    || event.startsWith('auth:')
    || event.startsWith('write:')
    || event.startsWith('delete:')
  )), false);
});

test('scenario grammar accepts exactly the five supported names and rejects everything else before adapter creation', async () => {
  for (const args of [
    ['scenario'],
    ['scenario', 'production'],
    ['scenario', 'open', '--dry-run'],
    ['status', 'extra'],
    ['restore', '--dry-run'],
  ]) {
    let adapterCalls = 0;
    await assert.rejects(runCli(args, {
      adapterFactory: () => { adapterCalls += 1; return fakeAdapter().adapter; },
      stateStore: memoryStateStore(),
      output: () => {},
    }), /usage/i);
    assert.equal(adapterCalls, 0);
  }
});

test('each scenario writes only market, target, and history with the required useful states', async () => {
  const expected = {
    open: {market: true, target: 'aperta', deadline: 'future'},
    scheduled: {market: false, target: 'programmata', deadline: 'future'},
    'deadline-expired': {market: false, target: 'aperta', deadline: 'past'},
    closed: {market: false, target: 'chiusa', deadline: 'past'},
    calculated: {market: false, target: 'programmata', deadline: 'future'},
  };
  for (const [name, wanted] of Object.entries(expected)) {
    const {fake, stateStore} = await seededFixture();
    const unrelated = {keep: true};
    const output = [];
    fake.documents.set('users/personal-user', unrelated);
    const now = new Date('2026-07-19T10:00:00Z');
    await runCli(['scenario', name], {
      adapterFactory: () => fake.adapter,
      stateStore,
      clock: () => now,
      output: (line) => output.push(line),
    });

    assert.deepEqual(fake.events.filter((event) => event.startsWith('write:')), [
      'write:config/market',
      'write:fantagiornate/beta-test-target',
      'write:fantagiornate/beta-test-history',
    ]);
    assert.equal(fake.events.some((event) => event.startsWith('delete:')), false);
    assert.equal(fake.documents.get('config/market').isMercatoAperto, wanted.market);
    assert.equal(fake.documents.get('fantagiornate/beta-test-target').stato, wanted.target);
    assert.equal(fake.documents.get('fantagiornate/beta-test-history').stato, 'calcolata');
    assert.equal(
      fake.documents.get('fantagiornate/beta-test-target').deadline > now,
      wanted.deadline === 'future',
    );
    assert.equal(fake.documents.get('users/personal-user'), unrelated);
    assert.doesNotMatch(output.join('\n'), /undefined|tester|password|token/i);
  }
});

test('scenario captures a fresh clock on every invocation', async () => {
  const {fake, stateStore} = await seededFixture();
  const times = [
    new Date('2026-07-19T10:00:00Z'),
    new Date('2026-07-20T10:00:00Z'),
  ];
  let clockCalls = 0;
  const options = {
    adapterFactory: () => fake.adapter,
    stateStore,
    clock: () => times[clockCalls++],
    output: () => {},
  };
  await runCli(['scenario', 'open'], options);
  const firstDeadline = fake.documents.get('fantagiornate/beta-test-target').deadline;
  await runCli(['scenario', 'open'], options);
  const secondDeadline = fake.documents.get('fantagiornate/beta-test-target').deadline;

  assert.equal(clockCalls, 2);
  assert.equal(secondDeadline.getTime() - firstDeadline.getTime(), 24 * 60 * 60_000);
});

test('scenario rejects missing, incomplete, or unbacked state before adapter mutations', async () => {
  const {stateStore: seededState} = await seededFixture();
  const states = [
    null,
    {...seededState.read(), backup: null},
    {
      ...seededState.read(),
      backup: {
        ...seededState.read().backup,
        documents: seededState.read().backup.documents.filter(({path}) => path !== 'config/market'),
      },
    },
  ];
  for (const state of states) {
    const fake = fakeAdapter();
    await assert.rejects(runCli(['scenario', 'open'], {
      adapterFactory: () => fake.adapter,
      stateStore: memoryStateStore(state),
      output: () => {},
    }), /seed|complete|backup/i);
    assert.equal(fake.events.some((event) => /^(write|delete|auth|restore)/.test(event)), false);
  }
});

test('status is read-only and reports effective market plus exactly the validated account matrix', async () => {
  const {fake, stateStore} = await seededFixture();
  const now = new Date('2026-07-19T10:00:00Z');
  fake.documents.set('config/market', {
    isMercatoAperto: true,
    chiusuraAt: new Date('2026-07-19T09:59:00Z'),
  });
  fake.documents.set('fantagiornate/beta-test-target', {
    stato: 'aperta',
    deadline: new Date('2026-07-19T11:00:00Z'),
  });
  fake.documents.set('fantagiornate/beta-test-history', {stato: 'calcolata'});
  const output = [];
  const summary = await runCli(['status'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    clock: () => now,
    output: (line) => output.push(line),
  });

  assert.equal(summary.market.flag, true);
  assert.equal(summary.market.effective, false);
  assert.deepEqual(fake.events, [
    'get:config/market',
    'get:fantagiornate/beta-test-target',
    'get:fantagiornate/beta-test-history',
  ]);
  assert.deepEqual(summary.accounts, Array.from({length: 8}, (_, index) => ({
    email: `test${index + 1}@test.it`,
    uid: `beta-test-user-${index + 1}`,
  })));
  assert.doesNotMatch(output.join('\n'), /tester|password|token/i);
});

test('status treats an open flag without a close time as effectively open like the app', async () => {
  const {fake, stateStore} = await seededFixture();
  fake.documents.set('config/market', {isMercatoAperto: true});
  const summary = await runCli(['status'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  });
  assert.equal(summary.market.effective, true);
  assert.equal(summary.market.chiusura, null);
});

test('restore replays only the validated backup, removes owned fixtures and fixture Auth users, and preserves unrelated data', async () => {
  const {fake, stateStore} = await seededFixture();
  const state = stateStore.read();
  const marketBackup = state.backup.documents.find(({path}) => path === 'config/market');
  marketBackup.exists = true;
  marketBackup.fields = {isMercatoAperto: {booleanValue: false}, legacy: {stringValue: 'keep'}};
  const reused = state.manifest.createdAuthUsers.pop();
  fake.auth.set(reused.email, reused);
  for (const account of state.manifest.createdAuthUsers) fake.auth.set(account.email, account);
  fake.documents.set('config/market', {isMercatoAperto: true});
  fake.documents.set('users/personal-user', {keep: true});
  await runCli(['restore'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  });

  assert.deepEqual(fake.documents.get('config/market'), marketBackup.fields);
  assert.deepEqual(fake.documents.get('users/personal-user'), {keep: true});
  assert.equal(fake.auth.has(reused.email), true);
  assert.equal(stateStore.read(), null);
  assert.deepEqual(
    fake.events.filter((event) => event.startsWith('delete-auth:')),
    state.manifest.createdAuthUsers.map(({uid}) => `delete-auth:${uid}`),
  );
});

test('restore keeps state after a partial failure and safely resumes with already-missing fixture users', async () => {
  const {fake, stateStore} = await seededFixture();
  const state = stateStore.read();
  for (const account of state.manifest.createdAuthUsers) fake.auth.set(account.email, account);
  const originalDelete = fake.adapter.deleteAuthUser;
  let failed = false;
  fake.adapter.deleteAuthUser = async (user) => {
    if (!failed && user.uid === 'beta-test-user-2') {
      failed = true;
      throw new Error('injected delete failure');
    }
    return originalDelete(user);
  };

  await assert.rejects(runCli(['restore'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  }), /injected delete failure/i);
  assert.notEqual(stateStore.read(), null);

  await runCli(['restore'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  });
  assert.equal(stateStore.read(), null);
  assert.equal(fake.auth.size, 0);
});

test('restore rejects a complete manifest that binds a fixture email to a personal UID before adapter calls', async () => {
  const {fake, stateStore} = await seededFixture();
  const state = stateStore.read();
  state.manifest.accounts[0].uid = 'personal-user';
  state.manifest.createdAuthUsers[0].uid = 'personal-user';
  state.manifest.fixturePaths = state.manifest.fixturePaths.map((documentPath) => (
    documentPath.replace('beta-test-user-1', 'personal-user')
  ));
  state.backup.documents = state.backup.documents.map((document) => ({
    ...document,
    path: document.path.replace('beta-test-user-1', 'personal-user'),
  }));
  fake.documents.set('users/personal-user', {keep: true});

  await assert.rejects(runCli(['restore'], {
    adapterFactory: () => fake.adapter,
    stateStore,
    output: () => {},
  }), /deterministic|fixture account/i);
  assert.deepEqual(fake.events, []);
  assert.deepEqual(fake.documents.get('users/personal-user'), {keep: true});
  assert.notEqual(stateStore.read(), null);
});
