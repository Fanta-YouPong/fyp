'use strict';

const fs = require('node:fs');
const path = require('node:path');

const {
  accountEmails,
  buildAccountDocuments,
  buildCalculatedFixtures,
  selectLineup,
  selectRoster,
} = require('./fixture_model');
const {createFirebaseRest, validateBackup} = require('./firebase_rest');

const PROJECT_ID = 'fanta-youpong-beta';
const PASSWORD = 'tester';
const FIXTURE_AUTH_USERS = Object.freeze(accountEmails.map((email, index) => Object.freeze({
  email,
  uid: `beta-test-user-${index + 1}`,
})));
const STATE_PATH = path.join(__dirname, '.state', 'backup.json');
const GLOBAL_BACKUP_PATHS = Object.freeze([
  'config/market',
  'fantagiornate/beta-test-target',
  'fantagiornate/beta-test-history',
]);
const DRY_RUN_PATH_TEMPLATES = Object.freeze([
  ...GLOBAL_BACKUP_PATHS,
  'users/{uid}',
  'users/{uid}/lineups/current',
  'users/{uid}/lineups/beta-test-history',
  'users/{uid}/scores/beta-test-history',
  'fantagiornate/beta-test-history/results/{pid}',
  'classifiche/generale/entries/{uid}',
  'classifiche/beta-test-history/entries/{uid}',
]);

function assertBeta(projectId) {
  if (projectId !== PROJECT_ID) {
    throw new Error(`Beta only: expected Firebase project ${PROJECT_ID}`);
  }
}

function createFileStateStore(statePath = STATE_PATH) {
  return Object.freeze({
    async load() {
      try {
        return JSON.parse(await fs.promises.readFile(statePath, 'utf8'));
      } catch (error) {
        if (error.code === 'ENOENT') return null;
        throw error;
      }
    },
    async save(state) {
      await fs.promises.mkdir(path.dirname(statePath), {recursive: true});
      const temporaryPath = `${statePath}.${process.pid}.tmp`;
      await fs.promises.writeFile(temporaryPath, `${JSON.stringify(state, null, 2)}\n`, {
        encoding: 'utf8',
        mode: 0o600,
      });
      await fs.promises.rename(temporaryPath, statePath);
    },
  });
}

function nowFrom(clock) {
  const value = typeof clock === 'function' ? clock() : clock?.now?.() ?? new Date();
  const result = value instanceof Date ? new Date(value) : new Date(value);
  if (Number.isNaN(result.getTime())) throw new Error('Fixture clock returned an invalid date');
  return result;
}

function dryRunSummary() {
  return {
    projectId: PROJECT_ID,
    scenario: 'permanent-accounts',
    accounts: accountEmails.map((email) => ({email})),
    pathTemplates: [...DRY_RUN_PATH_TEMPLATES],
    dryRunWrites: 0,
  };
}

function playerInventoryQuery() {
  return {
    from: [{collectionId: 'players'}],
    where: {
      fieldFilter: {
        field: {fieldPath: 'isActive'},
        op: 'EQUAL',
        value: {booleanValue: true},
      },
    },
  };
}

function normalizePlayers(rows) {
  if (!Array.isArray(rows)) throw new Error('Player query returned an invalid response');
  return rows.map(({path: documentPath, data}) => ({
    ...data,
    id: documentPath?.split('/').at(-1),
  }));
}

function accountCandidatePaths(uid) {
  return [
    `users/${uid}`,
    `users/${uid}/lineups/current`,
    `users/${uid}/lineups/beta-test-history`,
    `users/${uid}/scores/beta-test-history`,
    `classifiche/generale/entries/${uid}`,
    `classifiche/beta-test-history/entries/${uid}`,
  ];
}

function isPlainObject(value) {
  return Boolean(
    value
    && typeof value === 'object'
    && !Array.isArray(value)
    && Object.getPrototypeOf(value) === Object.prototype,
  );
}

function isValidPathSegment(value) {
  return typeof value === 'string'
    && value.length > 0
    && value !== '.'
    && value !== '..'
    && !value.includes('/');
}

function validateAccountRecords(records, {complete = false, label}) {
  if (!Array.isArray(records) || (complete && records.length !== accountEmails.length)) {
    throw new Error(`Invalid fixture state ${label}`);
  }
  const emails = new Set();
  const uids = new Set();
  for (const record of records) {
    if (
      !isPlainObject(record)
      || !accountEmails.includes(record.email)
      || !isValidPathSegment(record.uid)
      || emails.has(record.email)
      || uids.has(record.uid)
    ) {
      throw new Error(`Invalid fixture state ${label}`);
    }
    emails.add(record.email);
    uids.add(record.uid);
  }
  if (complete && accountEmails.some((email) => !emails.has(email))) {
    throw new Error(`Invalid fixture state ${label}`);
  }
  return records.map(({uid}) => uid);
}

function isOwnedFixturePath(documentPath, fixtureUids) {
  if (typeof documentPath !== 'string') return false;
  if (/^fantagiornate\/beta-test-history\/results\/[^/]+$/.test(documentPath)) {
    return isValidPathSegment(documentPath.split('/').at(-1));
  }
  return fixtureUids.some((uid) => accountCandidatePaths(uid).includes(documentPath));
}

function validateLoadedState(state) {
  if (state === null) return;
  if (
    !isPlainObject(state)
    || state.version !== 1
    || state.projectId !== PROJECT_ID
    || !isPlainObject(state.manifest)
  ) {
    throw new Error('Invalid or cross-project fixture state');
  }

  const createdUids = validateAccountRecords(
    state.manifest.createdAuthUsers,
    {label: 'created Auth users'},
  );
  const pendingAuthUsers = state.manifest.pendingAuthUsers ?? [];
  validateAccountRecords(pendingAuthUsers, {label: 'pending Auth users'});
  const desiredUidByEmail = new Map(FIXTURE_AUTH_USERS.map(({email, uid}) => [email, uid]));
  for (const {email, uid} of pendingAuthUsers) {
    if (desiredUidByEmail.get(email) !== uid) {
      throw new Error('Invalid fixture state pending Auth users');
    }
  }
  const recordedAccounts = state.manifest.accounts ?? [];
  const recordedUids = validateAccountRecords(recordedAccounts, {
    complete: recordedAccounts.length > 0,
    label: 'accounts',
  });
  const fixturePaths = state.manifest.fixturePaths;
  if (!Array.isArray(fixturePaths) || new Set(fixturePaths).size !== fixturePaths.length) {
    throw new Error('Invalid fixture manifest paths');
  }
  const hasCompleteAccounts = recordedAccounts.length === accountEmails.length;
  if ((fixturePaths.length > 0 || state.backup !== null) && !hasCompleteAccounts) {
    throw new Error('Fixture paths require complete fixture accounts');
  }
  if (hasCompleteAccounts) {
    const accountUidByEmail = new Map(
      recordedAccounts.map(({email, uid}) => [email, uid]),
    );
    for (const {email, uid} of state.manifest.createdAuthUsers) {
      if (accountUidByEmail.get(email) !== uid) {
        throw new Error('Invalid fixture state created Auth users');
      }
    }
  }
  const fixtureUids = hasCompleteAccounts ? recordedUids : createdUids;
  for (const documentPath of fixturePaths) {
    if (!isOwnedFixturePath(documentPath, fixtureUids)) {
      throw new Error(`Unowned fixture manifest path: ${documentPath}`);
    }
  }

  if (state.backup !== null) {
    validateBackup(state.backup, PROJECT_ID);
    for (const document of state.backup.documents) {
      if (!GLOBAL_BACKUP_PATHS.includes(document.path)
          && !isOwnedFixturePath(document.path, fixtureUids)) {
        throw new Error('Invalid fixture state backup document');
      }
    }
  }
}

function userDocument(account) {
  const {currentLineup, historical, officeScore, ...document} = account;
  return document;
}

function desiredDocuments(accounts, calculated) {
  const desired = new Map();
  for (const account of accounts) {
    desired.set(`users/${account.uid}`, userDocument(account));
    if (account.currentLineup) {
      desired.set(`users/${account.uid}/lineups/current`, account.currentLineup);
    }
  }

  const historicalAccount = accounts.find(({historical}) => historical);
  desired.set(
    `users/${historicalAccount.uid}/lineups/beta-test-history`,
    calculated.historicalLineup,
  );
  for (const score of calculated.scores) {
    desired.set(`users/${score.uid}/scores/beta-test-history`, score);
  }
  for (const result of calculated.results) {
    desired.set(`fantagiornate/beta-test-history/results/${result.playerId}`, result);
  }
  for (const entry of calculated.leaderboardEntries) {
    desired.set(`classifiche/generale/entries/${entry.uid}`, entry);
    desired.set(`classifiche/beta-test-history/entries/${entry.uid}`, entry);
  }
  return desired;
}

function mergeBackup(existingBackup, additionalBackup) {
  if (!existingBackup) return additionalBackup;
  if (
    existingBackup.version !== 1
    || existingBackup.projectId !== PROJECT_ID
    || !Array.isArray(existingBackup.documents)
  ) {
    throw new Error('Invalid or cross-project fixture state backup');
  }
  const documents = [...existingBackup.documents];
  const paths = new Set(documents.map(({path: documentPath}) => documentPath));
  for (const document of additionalBackup?.documents ?? []) {
    if (!paths.has(document.path)) {
      documents.push(document);
      paths.add(document.path);
    }
  }
  return {version: 1, projectId: PROJECT_ID, documents};
}

async function seedFixtures({
  adapter,
  clock = () => new Date(),
  stateStore = createFileStateStore(),
  dryRun = false,
  projectId = PROJECT_ID,
} = {}) {
  assertBeta(projectId);
  if (dryRun) return dryRunSummary();
  if (!adapter || typeof adapter !== 'object') throw new Error('A Firebase adapter is required');
  if (!stateStore || typeof stateStore.load !== 'function' || typeof stateStore.save !== 'function') {
    throw new Error('A fixture state store is required');
  }

  const previousState = await stateStore.load();
  validateLoadedState(previousState);

  // All pure invariants are checked before any Auth or Firestore mutation.
  const playerRows = await adapter.runQuery('', playerInventoryQuery());
  const roster = selectRoster(normalizePlayers(playerRows));
  const lineup = selectLineup(roster);
  const seedTime = nowFrom(clock);
  const preflightAccounts = buildAccountDocuments({
    uids: accountEmails.map((_, index) => `preflight-${index + 1}`),
    roster,
    lineup,
  });
  buildCalculatedFixtures({accounts: preflightAccounts, lineup, now: seedTime});

  const previousCreated = new Map(
    (previousState?.manifest?.createdAuthUsers ?? []).map((user) => [user.email, user]),
  );
  const pendingAuthUsers = new Map(
    (previousState?.manifest?.pendingAuthUsers ?? []).map((user) => [user.email, user]),
  );
  const createdAuthUsers = new Map(previousCreated);
  const authUsers = [];
  const previousAccountUidByEmail = new Map(
    (previousState?.manifest?.accounts ?? []).map(({email, uid}) => [email, uid]),
  );
  const saveAuthProgress = () => stateStore.save({
    version: 1,
    projectId: PROJECT_ID,
    backup: previousState?.backup ?? null,
    manifest: {
      accounts: [...(previousState?.manifest?.accounts ?? [])],
      createdAuthUsers: [...createdAuthUsers.values()],
      pendingAuthUsers: [...pendingAuthUsers.values()],
      fixturePaths: [...(previousState?.manifest?.fixturePaths ?? [])],
    },
  });
  for (const {email, uid: preferredUid} of FIXTURE_AUTH_USERS) {
    const existing = await adapter.findAuthUser(email);
    const previousUid = previousAccountUidByEmail.get(email);
    const resolvedUid = existing?.uid ?? preferredUid;
    if (previousUid && previousUid !== resolvedUid) {
      throw new Error(`Auth UID does not match the previous fixture UID for ${email}`);
    }
    if (existing && existing.uid !== preferredUid) {
      throw new Error(`Auth UID does not match the deterministic fixture UID for ${email}`);
    }
    if (!existing) {
      pendingAuthUsers.set(email, {email, uid: preferredUid});
      await saveAuthProgress();
    } else if (pendingAuthUsers.has(email)) {
      createdAuthUsers.set(email, {email, uid: preferredUid});
      pendingAuthUsers.delete(email);
      await saveAuthProgress();
    }
    const user = await adapter.upsertAuthUser({
      email,
      password: PASSWORD,
      preferredUid,
    });
    if (user.uid !== preferredUid) {
      throw new Error(`Auth upsert changed the stable UID for ${email}`);
    }
    if (!existing) {
      createdAuthUsers.set(email, {email, uid: preferredUid});
      pendingAuthUsers.delete(email);
      await saveAuthProgress();
    }
    authUsers.push({email, uid: user.uid});
  }

  const accounts = buildAccountDocuments({
    uids: authUsers.map(({uid}) => uid),
    roster,
    lineup,
  });
  const calculated = buildCalculatedFixtures({accounts, lineup, now: seedTime});
  const desired = desiredDocuments(accounts, calculated);
  const candidatePaths = new Set([
    ...GLOBAL_BACKUP_PATHS,
    ...accounts.flatMap(({uid}) => accountCandidatePaths(uid)),
    ...desired.keys(),
    ...(previousState?.manifest?.fixturePaths ?? []),
  ]);

  const alreadyBackedUp = new Set(
    (previousState?.backup?.documents ?? []).map(({path: documentPath}) => documentPath),
  );
  const pathsToBackup = [...candidatePaths].filter((documentPath) => !alreadyBackedUp.has(documentPath));
  const additionalBackup = pathsToBackup.length > 0
    ? await adapter.backupDocuments(pathsToBackup)
    : {version: 1, projectId: PROJECT_ID, documents: []};
  const backup = mergeBackup(previousState?.backup, additionalBackup);
  const fixturePaths = [...new Set([
    ...(previousState?.manifest?.fixturePaths ?? []),
    ...accounts.flatMap(({uid}) => accountCandidatePaths(uid)),
    ...desired.keys(),
  ])];
  const state = {
    version: 1,
    projectId: PROJECT_ID,
    backup,
    manifest: {
      accounts: authUsers,
      createdAuthUsers: [...createdAuthUsers.values()],
      pendingAuthUsers: [...pendingAuthUsers.values()],
      fixturePaths,
    },
  };

  // The durable, raw-wire backup and manifest always precede the first Firestore mutation.
  await stateStore.save(state);

  for (const documentPath of fixturePaths) {
    if (!desired.has(documentPath)) await adapter.deleteDocument(documentPath);
  }
  for (const [documentPath, document] of desired) {
    await adapter.setDocument(documentPath, document);
  }

  return {
    projectId: PROJECT_ID,
    scenario: 'permanent-accounts',
    accounts: authUsers,
    rosterPlayers: roster.length,
    lineupStarters: lineup.titolari.length,
    lineupBench: lineup.panchina.length,
    calculatedResults: calculated.results.length,
    firestoreWrites: desired.size,
  };
}

function printSummary(summary, output) {
  output(`project: ${summary.projectId}`);
  output(`scenario: ${summary.scenario}`);
  for (const account of summary.accounts) {
    output(`account: ${account.email}${account.uid ? ` uid=${account.uid}` : ''}`);
  }
  if (summary.pathTemplates) {
    for (const documentPath of summary.pathTemplates) output(`path: ${documentPath}`);
  }
  if (summary.dryRunWrites === 0) output('writes: 0 (offline dry run)');
  else output(`counts: roster=${summary.rosterPlayers} starters=${summary.lineupStarters} bench=${summary.lineupBench} results=${summary.calculatedResults}`);
}

async function runCli(args, {
  adapterFactory = () => createFirebaseRest({projectId: PROJECT_ID}),
  clock = () => new Date(),
  stateStore = createFileStateStore(),
  output = console.log,
} = {}) {
  const validArgs = Array.isArray(args)
    && (args.length === 1 || (args.length === 2 && args[1] === '--dry-run'))
    && args[0] === 'seed';
  if (!validArgs) {
    throw new Error('Usage: node tool/beta_fixtures/cli.js seed [--dry-run]');
  }
  const dryRun = args.includes('--dry-run');
  const summary = dryRun
    ? await seedFixtures({dryRun: true, projectId: PROJECT_ID})
    : await seedFixtures({
      adapter: adapterFactory(),
      clock,
      stateStore,
      projectId: PROJECT_ID,
    });
  printSummary(summary, output);
  return summary;
}

async function main(args = process.argv.slice(2)) {
  try {
    await runCli(args);
  } catch (error) {
    console.error(`beta fixtures: ${error.message}`);
    process.exitCode = 1;
  }
}

if (require.main === module) {
  void main();
}

module.exports = {
  DRY_RUN_PATH_TEMPLATES,
  PROJECT_ID,
  createFileStateStore,
  main,
  runCli,
  seedFixtures,
};
