'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const {
  createFirebaseRest,
  createFirebaseCliAccessTokenProvider,
  formatError,
  fromFirestoreFields,
  fromFirestoreValue,
  toFirestoreFields,
  toFirestoreValue,
} = require('./firebase_rest');

const projectId = 'fanta-youpong-beta';

function jsonResponse(status, body) {
  return {
    ok: status >= 200 && status < 300,
    status,
    statusText: status === 404 ? 'Not Found' : status >= 400 ? 'Failure' : 'OK',
    async text() {
      return body === undefined ? '' : JSON.stringify(body);
    },
  };
}

function createMockClient(handler) {
  const calls = [];
  let tokenCalls = 0;
  let apiKeyCalls = 0;
  const client = createFirebaseRest({
    projectId,
    fetchImpl: async (url, init) => {
      const call = {
        url: new URL(url),
        init,
        body: init.body ? JSON.parse(init.body) : undefined,
      };
      calls.push(call);
      return handler(call, calls.length - 1);
    },
    accessTokenProvider: async () => {
      tokenCalls += 1;
      return {access_token: 'access-secret'};
    },
    apiKeyProvider: () => {
      apiKeyCalls += 1;
      return 'api-key';
    },
  });
  return {
    client,
    calls,
    get tokenCalls() { return tokenCalls; },
    get apiKeyCalls() { return apiKeyCalls; },
  };
}

test('rejects non-beta projects before credentials or network are touched', () => {
  let touched = false;
  assert.throws(() => createFirebaseRest({
    projectId: 'fanta-youpong',
    fetchImpl: async () => { touched = true; },
    accessTokenProvider: async () => { touched = true; },
    apiKeyProvider: () => { touched = true; },
  }), /beta only/i);
  assert.equal(touched, false);
});

test('Firebase CLI OAuth refresh stays in memory and never calls persistence paths', async () => {
  const writes = [];
  const fetchCalls = [];
  const provider = createFirebaseCliAccessTokenProvider({
    authModuleLoader: () => ({
      getGlobalDefaultAccount: () => ({tokens: {refresh_token: 'refresh-secret'}}),
      getAccessToken: () => { throw new Error('must not call firebase-tools getAccessToken'); },
      configstore: {set: (...args) => writes.push(args)},
    }),
    apiModuleLoader: () => ({
      clientId: () => 'firebase-cli-client-id',
      clientSecret: () => 'firebase-cli-client-secret',
    }),
    fetchImpl: async (url, init) => {
      fetchCalls.push({url, init, params: new URLSearchParams(init.body)});
      return jsonResponse(200, {
        access_token: 'memory-only-access',
        expires_in: 3600,
        token_type: 'Bearer',
      });
    },
    now: () => 1_000,
  });

  assert.deepEqual(await provider(), {access_token: 'memory-only-access'});
  assert.deepEqual(await provider(), {access_token: 'memory-only-access'});
  assert.equal(fetchCalls.length, 1);
  assert.equal(fetchCalls[0].url, 'https://www.googleapis.com/oauth2/v3/token');
  assert.equal(fetchCalls[0].init.method, 'POST');
  assert.equal(fetchCalls[0].init.headers['Content-Type'], 'application/x-www-form-urlencoded');
  assert.equal(fetchCalls[0].params.get('refresh_token'), 'refresh-secret');
  assert.equal(fetchCalls[0].params.get('client_id'), 'firebase-cli-client-id');
  assert.equal(fetchCalls[0].params.get('client_secret'), 'firebase-cli-client-secret');
  assert.equal(fetchCalls[0].params.get('grant_type'), 'refresh_token');
  assert.equal(writes.length, 0);
});

test('memory-only OAuth refresh redacts token endpoint failures', async () => {
  const provider = createFirebaseCliAccessTokenProvider({
    authModuleLoader: () => ({
      getGlobalDefaultAccount: () => ({tokens: {refresh_token: 'refresh-secret'}}),
      getAccessToken: () => { throw new Error('must not call firebase-tools getAccessToken'); },
    }),
    apiModuleLoader: () => ({
      clientId: () => 'firebase-cli-client-id',
      clientSecret: () => 'firebase-cli-client-secret',
    }),
    fetchImpl: async () => jsonResponse(400, {
      error: 'invalid_grant',
      error_description: 'Authorization: Bearer access-secret refresh_token=refresh-secret access_token=access-secret firebase-cli-client-secret',
    }),
  });

  await assert.rejects(provider(), (error) => {
    assert.match(error.message, /OAuth token refresh failed \(400\)/i);
    assert.doesNotMatch(
      error.message,
      /refresh-secret|access-secret|firebase-cli-client-secret|Bearer\s+\S+/i,
    );
    return true;
  });
});

test('Firestore values round-trip every supported scalar and nested type', () => {
  const timestamp = new Date('2026-07-18T12:34:56.789Z');
  const sample = {
    string: 'hello',
    boolean: true,
    integer: 42,
    double: 4.25,
    nil: null,
    timestamp,
    array: ['x', false, 7, null],
    map: {nested: 9.5, when: timestamp},
  };

  const encoded = toFirestoreFields(sample);

  assert.deepEqual(fromFirestoreFields(encoded), sample);
  assert.deepEqual(encoded.integer, {integerValue: '42'});
  assert.deepEqual(encoded.double, {doubleValue: 4.25});
  assert.deepEqual(encoded.timestamp, {timestampValue: timestamp.toISOString()});
  assert.deepEqual(toFirestoreValue(null), {nullValue: null});
  assert.equal(fromFirestoreValue({nullValue: null}), null);
});

test('Firestore conversion rejects unsupported and malformed values', () => {
  assert.throws(() => toFirestoreValue(undefined), /unsupported Firestore value/i);
  assert.throws(() => toFirestoreValue(Number.NaN), /finite/i);
  assert.throws(
    () => toFirestoreValue(Number.MAX_SAFE_INTEGER + 1),
    /safe integer/i,
  );
  assert.throws(() => fromFirestoreValue({bytesValue: 'abc'}), /unsupported Firestore value/i);
});

test('findAuthUser queries by email and normalizes the stable UID', async () => {
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts:lookup`);
    assert.deepEqual(call.body, {email: ['test1@test.it']});
    return jsonResponse(200, {users: [{localId: 'stable-uid', email: 'test1@test.it'}]});
  });

  const user = await mock.client.findAuthUser('test1@test.it');

  assert.deepEqual(user, {uid: 'stable-uid', email: 'test1@test.it'});
  assert.equal(mock.calls[0].init.headers.Authorization, 'Bearer access-secret');
  assert.equal(mock.tokenCalls, 1);
  assert.equal(mock.apiKeyCalls, 0);
});

test('findAuthUserByUid uses a project-scoped read-only lookup', async () => {
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts:lookup`);
    assert.deepEqual(call.body, {localId: ['beta-test-user-4']});
    return jsonResponse(200, {
      users: [{localId: 'beta-test-user-4', email: 'test4@test.it'}],
    });
  });

  assert.deepEqual(await mock.client.findAuthUserByUid('beta-test-user-4'), {
    uid: 'beta-test-user-4',
    email: 'test4@test.it',
  });
});

test('verifyProjectContext rejects a mismatched authenticated project response', async () => {
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}`);
    return jsonResponse(200, {projectId: 'fanta-youpong'});
  });

  await assert.rejects(mock.client.verifyProjectContext(), /project context/i);
});

test('createAuthUser creates only the requested deterministic identity', async () => {
  const password = 'Strong-Disposable-Password-7!';
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts`);
    assert.deepEqual(call.body, {
      localId: 'beta-test-user-4',
      email: 'test4@test.it',
      password,
      emailVerified: true,
      disableUser: false,
    });
    return jsonResponse(200, {localId: 'beta-test-user-4', email: 'test4@test.it'});
  });

  const result = await mock.client.createAuthUser({
    uid: 'beta-test-user-4',
    email: 'test4@test.it',
    password,
    emailVerified: true,
    disabled: false,
  });
  assert.deepEqual(result, {uid: 'beta-test-user-4', email: 'test4@test.it'});
});

test('createDocument uses exists=false and server REQUEST_TIME transforms', async () => {
  const mock = createMockClient((call) => {
    assert.ok(call.url.pathname.endsWith('/documents:commit'));
    assert.equal(call.init.method, 'POST');
    assert.deepEqual(call.body, {
      writes: [{
        update: {
          name: `projects/${projectId}/databases/(default)/documents/users/beta-test-user-4`,
          fields: {email: {stringValue: 'test4@test.it'}},
        },
        currentDocument: {exists: false},
        updateTransforms: [
          {fieldPath: 'rosterCompletatoAt', setToServerValue: 'REQUEST_TIME'},
          {fieldPath: 'createdAt', setToServerValue: 'REQUEST_TIME'},
          {fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME'},
        ],
      }],
    });
    return jsonResponse(200, {writeResults: [{}], commitTime: '2026-08-14T12:00:00Z'});
  });

  await mock.client.createDocument(
    'users/beta-test-user-4',
    {email: 'test4@test.it'},
    {
      exists: false,
      serverTimestampFields: ['rosterCompletatoAt', 'createdAt', 'updatedAt'],
    },
  );
});

test('findAuthUser returns null when the query has no match', async () => {
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts:lookup`);
    assert.deepEqual(call.body, {email: ['missing@test.it']});
    return jsonResponse(200, {});
  });
  assert.equal(await mock.client.findAuthUser('missing@test.it'), null);
});

test('project-scoped Auth admin requests use OAuth only and never request an API key', async () => {
  const responses = [
    {users: []},
    {users: []},
    {localId: 'created-uid', email: 'create@test.it'},
    {users: [{localId: 'updated-uid', email: 'update@test.it'}]},
    {localId: 'updated-uid', email: 'update@test.it'},
    {},
  ];
  const mock = createMockClient((call, index) => {
    assert.equal(call.url.searchParams.has('key'), false);
    assert.equal(call.init.headers.Authorization, 'Bearer access-secret');
    return jsonResponse(200, responses[index]);
  });

  assert.equal(await mock.client.findAuthUser('lookup@test.it'), null);
  await mock.client.upsertAuthUser({email: 'create@test.it', password: 'tester'});
  await mock.client.upsertAuthUser({email: 'update@test.it', password: 'tester'});
  await mock.client.deleteAuthUser('updated-uid');

  assert.deepEqual(
    mock.calls.map((call) => call.url.pathname),
    [
      `/v1/projects/${projectId}/accounts:lookup`,
      `/v1/projects/${projectId}/accounts:lookup`,
      `/v1/projects/${projectId}/accounts`,
      `/v1/projects/${projectId}/accounts:lookup`,
      `/v1/projects/${projectId}/accounts:update`,
      `/v1/projects/${projectId}/accounts:delete`,
    ],
  );
  assert.equal(mock.apiKeyCalls, 0);
});

test('upsertAuthUser creates a missing user with password tester', async () => {
  const mock = createMockClient((call, index) => {
    if (index === 0) return jsonResponse(200, {users: []});
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts`);
    assert.deepEqual(call.body, {
      email: 'test2@test.it',
      password: 'tester',
      emailVerified: true,
      disableUser: false,
    });
    return jsonResponse(200, {localId: 'created-uid', email: 'test2@test.it'});
  });

  const user = await mock.client.upsertAuthUser({email: 'test2@test.it', password: 'tester'});

  assert.equal(user.uid, 'created-uid');
});

test('upsertAuthUser creates a missing user with a validated preferred UID', async () => {
  const mock = createMockClient((call, index) => {
    if (index === 0) return jsonResponse(200, {users: []});
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts`);
    assert.deepEqual(call.body, {
      localId: 'beta-test-user-2',
      email: 'test2@test.it',
      password: 'tester',
      emailVerified: true,
      disableUser: false,
    });
    return jsonResponse(200, {localId: 'beta-test-user-2', email: 'test2@test.it'});
  });

  const user = await mock.client.upsertAuthUser({
    email: 'test2@test.it',
    password: 'tester',
    preferredUid: 'beta-test-user-2',
  });

  assert.equal(user.uid, 'beta-test-user-2');
});

test('upsertAuthUser reuses the UID and resets the existing password', async () => {
  const mock = createMockClient((call, index) => {
    if (index === 0) {
      return jsonResponse(200, {
        users: [{localId: 'existing-uid', email: 'test3@test.it'}],
      });
    }
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts:update`);
    assert.deepEqual(call.body, {
      localId: 'existing-uid',
      email: 'test3@test.it',
      password: 'tester',
      emailVerified: true,
      disableUser: false,
    });
    return jsonResponse(200, {localId: 'existing-uid', email: 'test3@test.it'});
  });

  const user = await mock.client.upsertAuthUser('test3@test.it', 'tester');

  assert.equal(user.uid, 'existing-uid');
});

test('upsertAuthUser rejects any password other than tester before network', async () => {
  const mock = createMockClient(() => {
    throw new Error('fetch must not run');
  });
  await assert.rejects(
    mock.client.upsertAuthUser({email: 'test4@test.it', password: 'wrong'}),
    /password must be tester/i,
  );
  assert.equal(mock.calls.length, 0);
  assert.equal(mock.tokenCalls, 0);
});

test('deleteAuthUser targets the project-scoped delete endpoint', async () => {
  const mock = createMockClient((call) => {
    assert.equal(call.url.pathname, `/v1/projects/${projectId}/accounts:delete`);
    assert.deepEqual(call.body, {localId: 'delete-uid'});
    return jsonResponse(200, {});
  });
  await mock.client.deleteAuthUser({uid: 'delete-uid'});
  assert.equal(mock.calls.length, 1);
});

test('Firestore get, set, and delete use typed document payloads', async () => {
  const mock = createMockClient((call, index) => {
    const suffix = `/documents/users/test%20uid`;
    assert.ok(call.url.pathname.endsWith(suffix));
    if (index === 0) {
      return jsonResponse(200, {
        name: `projects/${projectId}/databases/(default)/documents/users/test uid`,
        fields: {enabled: {booleanValue: true}},
        createTime: '2026-01-01T00:00:00.000Z',
        updateTime: '2026-01-02T00:00:00.000Z',
      });
    }
    if (index === 1) {
      assert.equal(call.init.method, 'PATCH');
      assert.deepEqual(call.body, {fields: {score: {integerValue: '7'}}});
      return jsonResponse(200, {fields: {score: {integerValue: '7'}}});
    }
    assert.equal(call.init.method, 'DELETE');
    return jsonResponse(200, {});
  });

  assert.deepEqual(await mock.client.getDocument('users/test uid'), {enabled: true});
  assert.deepEqual(await mock.client.setDocument('users/test uid', {score: 7}), {score: 7});
  await mock.client.deleteDocument('users/test uid');
});

test('getDocument returns null and deleteDocument tolerates missing documents', async () => {
  const mock = createMockClient(() => jsonResponse(404, {error: {message: 'missing'}}));
  assert.equal(await mock.client.getDocument('users/missing'), null);
  assert.equal(await mock.client.deleteDocument('users/missing'), false);
});

test('runQuery preserves literal resource paths and ignores non-document rows', async () => {
  const mock = createMockClient((call) => {
    assert.ok(call.url.pathname.endsWith('/documents/users:runQuery'));
    assert.deepEqual(call.body, {structuredQuery: {from: [{collectionId: 'scores'}]}});
    return jsonResponse(200, [
      {document: {
        name: 'projects/p/databases/(default)/documents/users/raw%id/scores/literal%2Fid',
        fields: {x: {doubleValue: 1.5}},
      }},
      {readTime: '2026-01-01T00:00:00Z'},
    ]);
  });

  assert.deepEqual(await mock.client.runQuery('users', {
    from: [{collectionId: 'scores'}],
  }), [{path: 'users/raw%id/scores/literal%2Fid', data: {x: 1.5}}]);
});

test('backupDocuments records lossless wire fields and explicit missing markers', async () => {
  const preciseTimestamp = '2026-07-18T12:34:56.123456789Z';
  const mock = createMockClient((call) => (
    call.url.pathname.endsWith('/documents/config/market')
      ? jsonResponse(200, {fields: {
        open: {booleanValue: true},
        updatedAt: {timestampValue: preciseTimestamp},
      }})
      : jsonResponse(404, {error: {message: 'missing'}})
  ));

  const backup = await mock.client.backupDocuments(['config/market', 'users/new']);

  assert.deepEqual(backup, {
    version: 1,
    projectId,
    documents: [
      {path: 'config/market', exists: true, fields: {
        open: {booleanValue: true},
        updatedAt: {timestampValue: preciseTimestamp},
      }},
      {path: 'users/new', exists: false},
    ],
  });
});

test('backup JSON round-trip restores timestamp nanoseconds verbatim', async () => {
  const preciseTimestamp = '2026-07-18T12:34:56.123456789Z';
  const mock = createMockClient((call, index) => {
    if (index === 0) {
      return jsonResponse(200, {fields: {
        updatedAt: {timestampValue: preciseTimestamp},
      }});
    }
    assert.equal(call.init.method, 'PATCH');
    assert.deepEqual(call.body, {fields: {
      updatedAt: {timestampValue: preciseTimestamp},
    }});
    return jsonResponse(200, call.body);
  });

  const backup = await mock.client.backupDocuments(['config/market']);
  const persisted = JSON.parse(JSON.stringify(backup));
  await mock.client.restoreDocuments(persisted);

  assert.equal(mock.calls.length, 2);
});

test('restoreDocuments sets existing backups and deletes missing backups', async () => {
  const mock = createMockClient((call) => {
    if (call.init.method === 'PATCH') {
      assert.ok(call.url.pathname.endsWith('/documents/config/market'));
      return jsonResponse(200, call.body);
    }
    assert.ok(call.url.pathname.endsWith('/documents/users/new'));
    return jsonResponse(404, {error: {message: 'already missing'}});
  });

  const result = await mock.client.restoreDocuments({
    version: 1,
    projectId,
    documents: [
      {path: 'config/market', exists: true, fields: {open: {booleanValue: false}}},
      {path: 'users/new', exists: false},
    ],
  });

  assert.deepEqual(result, {restored: 1, removed: 1});
});

test('restoreDocuments validates every manifest entry before the first mutation', async () => {
  const corruptBackups = [
    {
      version: 1,
      projectId,
      documents: [
        {path: 'config/market', exists: true, fields: {open: {booleanValue: false}}},
        {path: 'users/later', exists: 'false'},
      ],
    },
    {
      version: 1,
      projectId,
      documents: [
        {path: 'config/market', exists: true, fields: {open: {booleanValue: false}}},
        {path: 'users', exists: false},
      ],
    },
    {
      version: 1,
      projectId,
      documents: [
        {path: 'config/market', exists: true, fields: {open: {booleanValue: false}}},
        {path: 'config/market', exists: false},
      ],
    },
    {
      version: 1,
      projectId,
      documents: [
        {path: 'config/market', exists: true, fields: {open: {booleanValue: false}}},
        {path: 'users/later', exists: true, fields: {bad: {timestampValue: 'not-a-time'}}},
      ],
    },
  ];

  for (const backup of corruptBackups) {
    const mock = createMockClient(() => {
      throw new Error('fetch must not run for an invalid manifest');
    });
    await assert.rejects(mock.client.restoreDocuments(backup), /backup|path|timestamp/i);
    assert.equal(mock.calls.length, 0);
    assert.equal(mock.tokenCalls, 0);
  }
});

test('request errors redact authorization and token-shaped secrets', async () => {
  const mock = createMockClient(() => jsonResponse(500, {
    error: {
      message: 'Authorization: Bearer access-secret refresh_token=refresh-secret access_token=access-secret',
    },
  }));

  await assert.rejects(mock.client.getDocument('users/u1'), (error) => {
    assert.match(error.message, /Firestore get users\/u1 failed/i);
    assert.doesNotMatch(error.message, /access-secret|refresh-secret|Bearer\s+\S+/i);
    assert.doesNotMatch(error.stack, /access-secret|refresh-secret/i);
    return true;
  });
});

test('formatError redacts quoted authorization and OAuth token fields', () => {
  const formatted = formatError(new Error(
    '{"Authorization":"Basic authorization-secret",'
    + '"refresh_token":"refresh-secret","access_token":"access-secret"}',
  ));

  assert.doesNotMatch(formatted, /authorization-secret|refresh-secret|access-secret/i);
});

test('.state fixture backups are ignored by Git', () => {
  const gitignore = fs.readFileSync(path.join(__dirname, '..', '..', '.gitignore'), 'utf8');
  assert.match(gitignore, /^tool\/beta_fixtures\/\.state\/$/m);
});
