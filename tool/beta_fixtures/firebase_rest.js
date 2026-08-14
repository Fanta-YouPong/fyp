'use strict';

const fs = require('node:fs');
const path = require('node:path');

const betaProjectId = 'fanta-youpong-beta';
const googleTokenEndpoint = 'https://www.googleapis.com/oauth2/v3/token';

function redactSecrets(value, secrets = []) {
  let text = String(value ?? '');
  for (const secret of secrets) {
    if (typeof secret === 'string' && secret.length > 0) {
      text = text.split(secret).join('[REDACTED]');
    }
  }
  return text
    .replace(/\bBearer\s+[^\s,;"']+/gi, 'Bearer [REDACTED]')
    .replace(/(["']?Authorization["']?\s*[:=]\s*)["']?[^"',;\r\n}]+["']?/gi, '$1[REDACTED]')
    .replace(/(["']?(?:refresh_token|access_token)["']?\s*[:=]\s*)["']?[^\s,;}"']+["']?/gi, '$1[REDACTED]');
}

function formatError(error, secrets = []) {
  const message = error instanceof Error ? error.message : error;
  return redactSecrets(message, secrets);
}

function toFirestoreValue(value) {
  if (value === null) return {nullValue: null};
  if (typeof value === 'string') return {stringValue: value};
  if (typeof value === 'boolean') return {booleanValue: value};
  if (typeof value === 'number') {
    if (!Number.isFinite(value)) {
      throw new Error('Firestore numeric values must be finite');
    }
    if (Number.isInteger(value)) {
      if (!Number.isSafeInteger(value)) {
        throw new Error('Firestore integers must be safe integers');
      }
      return {integerValue: String(value)};
    }
    return {doubleValue: value};
  }
  if (value instanceof Date) {
    if (Number.isNaN(value.getTime())) {
      throw new Error('Firestore timestamps must be valid dates');
    }
    return {timestampValue: value.toISOString()};
  }
  if (Array.isArray(value)) {
    return {arrayValue: {values: value.map(toFirestoreValue)}};
  }
  if (value && typeof value === 'object' && Object.getPrototypeOf(value) === Object.prototype) {
    return {mapValue: {fields: toFirestoreFields(value)}};
  }
  throw new Error(`Unsupported Firestore value type: ${typeof value}`);
}

function fromFirestoreValue(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('Unsupported Firestore value');
  }
  if (Object.prototype.hasOwnProperty.call(value, 'nullValue')) return null;
  if (Object.prototype.hasOwnProperty.call(value, 'stringValue')) return value.stringValue;
  if (Object.prototype.hasOwnProperty.call(value, 'booleanValue')) return value.booleanValue;
  if (Object.prototype.hasOwnProperty.call(value, 'integerValue')) {
    const integer = Number(value.integerValue);
    if (!Number.isSafeInteger(integer)) {
      throw new Error('Firestore integer is outside the JavaScript safe range');
    }
    return integer;
  }
  if (Object.prototype.hasOwnProperty.call(value, 'doubleValue')) return Number(value.doubleValue);
  if (Object.prototype.hasOwnProperty.call(value, 'timestampValue')) {
    const timestamp = new Date(value.timestampValue);
    if (Number.isNaN(timestamp.getTime())) throw new Error('Invalid Firestore timestamp');
    return timestamp;
  }
  if (Object.prototype.hasOwnProperty.call(value, 'arrayValue')) {
    return (value.arrayValue?.values ?? []).map(fromFirestoreValue);
  }
  if (Object.prototype.hasOwnProperty.call(value, 'mapValue')) {
    return fromFirestoreFields(value.mapValue?.fields ?? {});
  }
  throw new Error('Unsupported Firestore value');
}

function toFirestoreFields(data) {
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    throw new Error('Firestore document data must be an object');
  }
  return Object.fromEntries(
    Object.entries(data).map(([key, value]) => [key, toFirestoreValue(value)]),
  );
}

function fromFirestoreFields(fields) {
  if (!fields || typeof fields !== 'object' || Array.isArray(fields)) {
    throw new Error('Firestore fields must be an object');
  }
  return Object.fromEntries(
    Object.entries(fields).map(([key, value]) => [key, fromFirestoreValue(value)]),
  );
}

function isPlainObject(value) {
  return Boolean(
    value
    && typeof value === 'object'
    && !Array.isArray(value)
    && Object.getPrototypeOf(value) === Object.prototype,
  );
}

function validateFirestoreWireValue(value, context) {
  if (!isPlainObject(value)) throw new Error(`Invalid backup wire value at ${context}`);
  const keys = Object.keys(value);
  if (keys.length !== 1) throw new Error(`Invalid backup wire value at ${context}`);
  const [kind] = keys;
  const wireValue = value[kind];
  if (kind === 'nullValue') {
    if (wireValue !== null && wireValue !== 'NULL_VALUE') {
      throw new Error(`Invalid backup null at ${context}`);
    }
    return;
  }
  if (kind === 'stringValue') {
    if (typeof wireValue !== 'string') throw new Error(`Invalid backup string at ${context}`);
    return;
  }
  if (kind === 'booleanValue') {
    if (typeof wireValue !== 'boolean') throw new Error(`Invalid backup boolean at ${context}`);
    return;
  }
  if (kind === 'integerValue') {
    if (typeof wireValue !== 'string' || !/^-?\d+$/.test(wireValue)) {
      throw new Error(`Invalid backup integer at ${context}`);
    }
    return;
  }
  if (kind === 'doubleValue') {
    const validSpecial = ['NaN', 'Infinity', '-Infinity'].includes(wireValue);
    if (!(typeof wireValue === 'number' && Number.isFinite(wireValue)) && !validSpecial) {
      throw new Error(`Invalid backup double at ${context}`);
    }
    return;
  }
  if (kind === 'timestampValue') {
    if (
      typeof wireValue !== 'string'
      || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,9})?Z$/.test(wireValue)
      || Number.isNaN(Date.parse(wireValue))
    ) {
      throw new Error(`Invalid backup timestamp at ${context}`);
    }
    return;
  }
  if (kind === 'arrayValue') {
    if (!isPlainObject(wireValue)) throw new Error(`Invalid backup array at ${context}`);
    const arrayKeys = Object.keys(wireValue);
    if (arrayKeys.some((key) => key !== 'values') || (
      wireValue.values !== undefined && !Array.isArray(wireValue.values)
    )) {
      throw new Error(`Invalid backup array at ${context}`);
    }
    (wireValue.values ?? []).forEach((item, index) => (
      validateFirestoreWireValue(item, `${context}[${index}]`)
    ));
    return;
  }
  if (kind === 'mapValue') {
    if (!isPlainObject(wireValue)) throw new Error(`Invalid backup map at ${context}`);
    const mapKeys = Object.keys(wireValue);
    if (mapKeys.some((key) => key !== 'fields')) {
      throw new Error(`Invalid backup map at ${context}`);
    }
    validateFirestoreWireFields(wireValue.fields ?? {}, context);
    return;
  }
  throw new Error(`Unsupported backup wire value at ${context}`);
}

function validateFirestoreWireFields(fields, context = 'document') {
  if (!isPlainObject(fields)) throw new Error(`Invalid backup wire fields at ${context}`);
  for (const [field, value] of Object.entries(fields)) {
    validateFirestoreWireValue(value, `${context}.${field}`);
  }
}

function locateFirebaseToolsModule(moduleName) {
  if (!/^[a-zA-Z0-9_-]+\.js$/.test(moduleName)) {
    throw new Error('Invalid firebase-tools module name');
  }
  const candidates = [];
  try {
    candidates.push(require.resolve(`firebase-tools/lib/${moduleName}`));
  } catch {
    // firebase-tools is commonly installed globally rather than in this project.
  }
  if (process.env.APPDATA) {
    candidates.push(path.join(
      process.env.APPDATA,
      'npm',
      'node_modules',
      'firebase-tools',
      'lib',
      moduleName,
    ));
  }
  if (process.env.npm_config_prefix) {
    candidates.push(path.join(
      process.env.npm_config_prefix,
      'node_modules',
      'firebase-tools',
      'lib',
      moduleName,
    ));
    candidates.push(path.join(
      process.env.npm_config_prefix,
      'lib',
      'node_modules',
      'firebase-tools',
      'lib',
      moduleName,
    ));
  }
  for (const root of (process.env.NODE_PATH ?? '').split(path.delimiter).filter(Boolean)) {
    candidates.push(path.join(root, 'firebase-tools', 'lib', moduleName));
  }
  candidates.push(
    path.join(path.dirname(process.execPath), 'node_modules', 'firebase-tools', 'lib', moduleName),
    path.join('/usr/local/lib/node_modules/firebase-tools/lib', moduleName),
    path.join('/usr/lib/node_modules/firebase-tools/lib', moduleName),
  );

  const modulePath = candidates.find((candidate) => {
    try {
      return fs.statSync(candidate).isFile();
    } catch {
      return false;
    }
  });
  if (!modulePath) {
    throw new Error(`Unable to locate the global firebase-tools ${moduleName} module`);
  }
  return fs.realpathSync(modulePath);
}

function createFirebaseCliAccessTokenProvider({
  fetchImpl = globalThis.fetch,
  authModuleLoader = () => require(locateFirebaseToolsModule('auth.js')),
  apiModuleLoader = () => require(locateFirebaseToolsModule('api.js')),
  clientId,
  clientSecret,
  tokenEndpoint = googleTokenEndpoint,
  now = Date.now,
} = {}) {
  if (typeof fetchImpl !== 'function') throw new Error('A token fetch implementation is required');
  if (typeof authModuleLoader !== 'function') throw new Error('An auth module loader is required');
  if (typeof apiModuleLoader !== 'function') throw new Error('An API module loader is required');
  if (typeof now !== 'function') throw new Error('An OAuth clock is required');

  let cachedToken;
  let refreshAfter = 0;
  return async function provideAccessToken() {
    if (cachedToken && now() < refreshAfter) return {access_token: cachedToken};

    let refreshToken;
    let resolvedClientSecret = clientSecret;
    let accessToken;
    try {
      const auth = authModuleLoader();
      const account = auth?.getGlobalDefaultAccount?.();
      refreshToken = account?.tokens?.refresh_token;
      if (typeof refreshToken !== 'string' || refreshToken.length === 0) {
        throw new Error('No logged-in Firebase CLI account; run firebase login first');
      }

      const api = apiModuleLoader();
      const resolvedClientId = clientId ?? api?.clientId?.();
      resolvedClientSecret = clientSecret ?? api?.clientSecret?.();
      if (typeof resolvedClientId !== 'string' || resolvedClientId.length === 0) {
        throw new Error('Unable to read the Firebase CLI OAuth client ID');
      }
      if (typeof resolvedClientSecret !== 'string' || resolvedClientSecret.length === 0) {
        throw new Error('Unable to read the Firebase CLI OAuth client secret');
      }

      const form = new URLSearchParams({
        refresh_token: refreshToken,
        client_id: resolvedClientId,
        client_secret: resolvedClientSecret,
        grant_type: 'refresh_token',
      });
      const response = await fetchImpl(tokenEndpoint, {
        method: 'POST',
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: form.toString(),
      });
      const responseText = await response.text();
      let responseBody;
      if (responseText.length > 0) {
        try {
          responseBody = JSON.parse(responseText);
        } catch {
          responseBody = responseText;
        }
      }
      if (!response.ok) {
        const detail = responseBody?.error_description
          ?? responseBody?.error?.message
          ?? responseBody?.error
          ?? responseBody
          ?? response.statusText;
        throw new Error(`OAuth token refresh failed (${response.status}): ${detail}`);
      }
      accessToken = responseBody?.access_token;
      if (typeof accessToken !== 'string' || accessToken.length === 0) {
        throw new Error('OAuth token refresh returned no access token');
      }
      const expiresIn = Number(responseBody?.expires_in);
      const lifetimeMs = Number.isFinite(expiresIn) && expiresIn > 0 ? expiresIn * 1000 : 0;
      cachedToken = accessToken;
      refreshAfter = now() + Math.max(0, lifetimeMs - 60_000);
      return {access_token: cachedToken};
    } catch (error) {
      throw new Error(formatError(error, [refreshToken, resolvedClientSecret, accessToken]));
    }
  };
}

function defaultApiKeyProvider() {
  const servicesPath = path.resolve(
    __dirname,
    '..',
    '..',
    'android',
    'app',
    'src',
    'beta',
    'google-services.json',
  );
  const services = JSON.parse(fs.readFileSync(servicesPath, 'utf8'));
  if (services?.project_info?.project_id !== betaProjectId) {
    throw new Error('Beta google-services.json does not match the beta project');
  }
  const apiKey = services?.client?.[0]?.api_key?.[0]?.current_key;
  if (typeof apiKey !== 'string' || apiKey.length === 0) {
    throw new Error('Beta google-services.json does not contain an API key');
  }
  return apiKey;
}

function encodeResourcePath(resourcePath, {allowEmpty = false} = {}) {
  if (allowEmpty && resourcePath === '') return '';
  if (typeof resourcePath !== 'string' || resourcePath.length === 0) {
    throw new Error('Firebase resource path must be a non-empty string');
  }
  const segments = resourcePath.split('/');
  if (segments.some((segment) => segment.length === 0 || segment === '.' || segment === '..')) {
    throw new Error(`Invalid Firebase resource path: ${resourcePath}`);
  }
  return segments.map(encodeURIComponent).join('/');
}

function validateDocumentPath(documentPath) {
  encodeResourcePath(documentPath);
  if (documentPath.split('/').length % 2 !== 0) {
    throw new Error(`Invalid Firestore document path: ${documentPath}`);
  }
}

function validateBackup(backup, projectId) {
  if (
    !isPlainObject(backup)
    || backup.version !== 1
    || backup.projectId !== projectId
    || !Array.isArray(backup.documents)
  ) {
    throw new Error('Invalid or cross-project Firebase document backup');
  }
  const paths = new Set();
  for (const [index, document] of backup.documents.entries()) {
    if (!isPlainObject(document) || typeof document.exists !== 'boolean') {
      throw new Error(`Invalid backup document at index ${index}`);
    }
    validateDocumentPath(document.path);
    if (paths.has(document.path)) {
      throw new Error(`Duplicate backup document path: ${document.path}`);
    }
    paths.add(document.path);
    if (document.exists) {
      if (!Object.prototype.hasOwnProperty.call(document, 'fields')) {
        throw new Error(`Existing backup document has no wire fields: ${document.path}`);
      }
      validateFirestoreWireFields(document.fields, document.path);
    } else if (Object.prototype.hasOwnProperty.call(document, 'fields')) {
      throw new Error(`Missing backup document contains wire fields: ${document.path}`);
    }
  }
}

function normalizeAuthUser(user) {
  if (!user || typeof user !== 'object') return null;
  const uid = user.localId ?? user.uid;
  if (typeof uid !== 'string' || uid.length === 0) {
    throw new Error('Auth response did not contain a UID');
  }
  const normalized = {...user, uid};
  delete normalized.localId;
  return normalized;
}

function normalizeUpsertArguments(input, passwordArgument) {
  const email = typeof input === 'string' ? input : input?.email;
  const password = typeof input === 'string' ? passwordArgument : input?.password;
  const preferredUid = typeof input === 'string' ? undefined : input?.preferredUid;
  if (typeof email !== 'string' || email.length === 0) {
    throw new Error('Auth email is required');
  }
  if (password !== 'tester') {
    throw new Error('Fixture account password must be tester');
  }
  if (
    preferredUid !== undefined
    && (typeof preferredUid !== 'string' || preferredUid.length === 0 || preferredUid.length > 128)
  ) {
    throw new Error('Preferred Auth UID must contain 1 to 128 characters');
  }
  return {email, password, preferredUid};
}

function createFirebaseRest({
  projectId,
  fetchImpl = globalThis.fetch,
  accessTokenProvider,
  apiKeyProvider = defaultApiKeyProvider,
} = {}) {
  if (projectId !== betaProjectId) {
    throw new Error('Firebase fixture adapter is beta only; expected fanta-youpong-beta');
  }
  if (typeof fetchImpl !== 'function') throw new Error('A fetch implementation is required');
  const resolvedAccessTokenProvider = accessTokenProvider
    ?? createFirebaseCliAccessTokenProvider({fetchImpl});
  if (typeof resolvedAccessTokenProvider !== 'function') {
    throw new Error('An access token provider is required');
  }
  if (typeof apiKeyProvider !== 'function') throw new Error('An API key provider is required');

  const authBase = `https://identitytoolkit.googleapis.com/v1/projects/${projectId}`;
  const firestoreDocumentRoot = `projects/${projectId}/databases/(default)/documents`;
  const firestoreBase = `https://firestore.googleapis.com/v1/${firestoreDocumentRoot}`;

  async function request({url, method = 'GET', body, operation, allow404 = false, apiKey = false}) {
    let accessToken;
    let key;
    try {
      const tokenResult = await resolvedAccessTokenProvider();
      accessToken = typeof tokenResult === 'string' ? tokenResult : tokenResult?.access_token;
      if (typeof accessToken !== 'string' || accessToken.length === 0) {
        throw new Error('OAuth access token provider returned no token');
      }
      if (apiKey) {
        key = await apiKeyProvider();
        if (typeof key !== 'string' || key.length === 0) {
          throw new Error('API key provider returned no key');
        }
        url.searchParams.set('key', key);
      }
      const response = await fetchImpl(url, {
        method,
        headers: {
          Authorization: `Bearer ${accessToken}`,
          Accept: 'application/json',
          ...(body === undefined ? {} : {'Content-Type': 'application/json'}),
        },
        ...(body === undefined ? {} : {body: JSON.stringify(body)}),
      });
      const responseText = await response.text();
      let responseBody;
      if (responseText.length > 0) {
        try {
          responseBody = JSON.parse(responseText);
        } catch {
          responseBody = responseText;
        }
      }
      if (response.status === 404 && allow404) return {missing: true};
      if (!response.ok) {
        const detail = responseBody?.error?.message ?? responseBody ?? response.statusText;
        throw new Error(`${operation} failed (${response.status}): ${detail}`);
      }
      return {missing: false, body: responseBody};
    } catch (error) {
      throw new Error(formatError(error, [accessToken, key]));
    }
  }

  async function authRequest(endpoint, body, operation) {
    const url = new URL(`${authBase}/${endpoint}`);
    return (await request({url, method: 'POST', body, operation})).body ?? {};
  }

  async function findAuthUser(email) {
    if (typeof email !== 'string' || email.length === 0) throw new Error('Auth email is required');
    const body = await authRequest(
      'accounts:lookup',
      {email: [email]},
      `Auth lookup ${email}`,
    );
    const user = body.users?.[0];
    return user ? normalizeAuthUser(user) : null;
  }

  async function findAuthUserByUid(uid) {
    if (typeof uid !== 'string' || uid.length === 0) throw new Error('Auth UID is required');
    const body = await authRequest(
      'accounts:lookup',
      {localId: [uid]},
      `Auth UID lookup ${uid}`,
    );
    const user = body.users?.[0];
    return user ? normalizeAuthUser(user) : null;
  }

  async function verifyProjectContext() {
    const response = await request({
      url: new URL(`https://cloudresourcemanager.googleapis.com/v1/projects/${projectId}`),
      operation: `Firebase project context ${projectId}`,
    });
    const actualProjectId = response.body?.projectId;
    if (actualProjectId !== projectId) {
      throw new Error(
        `Firebase project context mismatch: expected ${projectId}, got ${actualProjectId ?? 'missing'}`,
      );
    }
    return {projectId: actualProjectId};
  }

  async function createAuthUser({
    uid, email, password, emailVerified = true, disabled = false,
  } = {}) {
    if (typeof uid !== 'string' || uid.length === 0 || uid.length > 128) {
      throw new Error('Auth UID must contain 1 to 128 characters');
    }
    if (typeof email !== 'string' || email.length === 0) throw new Error('Auth email is required');
    if (typeof password !== 'string' || password.length === 0) {
      throw new Error('Auth password is required');
    }
    if (typeof emailVerified !== 'boolean' || typeof disabled !== 'boolean') {
      throw new Error('Auth verification and disabled flags must be booleans');
    }
    try {
      const response = await authRequest('accounts', {
        localId: uid,
        email,
        password,
        emailVerified,
        disableUser: disabled,
      }, `Auth create ${email}`);
      const user = normalizeAuthUser(response);
      if (user.uid !== uid) throw new Error('Auth create changed the deterministic UID');
      return user;
    } catch (error) {
      throw new Error(formatError(error, [password]));
    }
  }

  async function upsertAuthUser(input, passwordArgument) {
    const {email, password, preferredUid} = normalizeUpsertArguments(input, passwordArgument);
    const existing = await findAuthUser(email);
    if (existing && preferredUid && existing.uid !== preferredUid) {
      throw new Error(`Auth UID does not match the preferred UID for ${email}`);
    }
    const localId = existing?.uid ?? preferredUid;
    const body = {
      ...(localId ? {localId} : {}),
      email,
      password,
      emailVerified: true,
      disableUser: false,
    };
    const response = await authRequest(
      existing ? 'accounts:update' : 'accounts',
      body,
      `Auth upsert ${email}`,
    );
    const user = normalizeAuthUser(response);
    if ((existing && user.uid !== existing.uid) || (preferredUid && user.uid !== preferredUid)) {
      throw new Error(`Auth upsert changed the stable UID for ${email}`);
    }
    return user;
  }

  async function deleteAuthUser(userOrUid) {
    const uid = typeof userOrUid === 'string' ? userOrUid : userOrUid?.uid;
    if (typeof uid !== 'string' || uid.length === 0) throw new Error('Auth UID is required');
    await authRequest('accounts:delete', {localId: uid}, `Auth delete ${uid}`);
    return true;
  }

  async function getDocument(documentPath) {
    validateDocumentPath(documentPath);
    const fields = await getDocumentWire(documentPath);
    return fields === null ? null : fromFirestoreFields(fields);
  }

  async function getDocumentWire(documentPath) {
    validateDocumentPath(documentPath);
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase}/${encodedPath}`),
      operation: `Firestore get ${documentPath}`,
      allow404: true,
    });
    return response.missing ? null : response.body?.fields ?? {};
  }

  async function setDocument(documentPath, data) {
    validateDocumentPath(documentPath);
    const fields = toFirestoreFields(data);
    const responseFields = await setDocumentWire(documentPath, fields);
    return fromFirestoreFields(responseFields);
  }

  async function setDocumentWire(documentPath, fields) {
    validateDocumentPath(documentPath);
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase}/${encodedPath}`),
      method: 'PATCH',
      body: {fields},
      operation: `Firestore set ${documentPath}`,
    });
    return response.body?.fields ?? {};
  }

  async function createDocument(documentPath, data, {
    exists = false,
    serverTimestampFields = [],
  } = {}) {
    validateDocumentPath(documentPath);
    if (exists !== false) throw new Error('Create-only Firestore writes require exists=false');
    if (
      !Array.isArray(serverTimestampFields)
      || new Set(serverTimestampFields).size !== serverTimestampFields.length
      || serverTimestampFields.some((field) => (
        typeof field !== 'string'
        || field.length === 0
        || Object.prototype.hasOwnProperty.call(data, field)
      ))
    ) {
      throw new Error('Invalid Firestore server timestamp fields');
    }
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase.split('/documents')[0]}/documents:commit`),
      method: 'POST',
      body: {
        writes: [{
          update: {
            name: `${firestoreDocumentRoot}/${encodedPath}`,
            fields: toFirestoreFields(data),
          },
          currentDocument: {exists: false},
          updateTransforms: serverTimestampFields.map((fieldPath) => ({
            fieldPath,
            setToServerValue: 'REQUEST_TIME',
          })),
        }],
      },
      operation: `Firestore create ${documentPath}`,
    });
    return {
      commitTime: response.body?.commitTime ?? null,
      writeResult: response.body?.writeResults?.[0] ?? null,
    };
  }

  async function deleteDocument(documentPath) {
    validateDocumentPath(documentPath);
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase}/${encodedPath}`),
      method: 'DELETE',
      operation: `Firestore delete ${documentPath}`,
      allow404: true,
    });
    return !response.missing;
  }

  async function runQuery(parentPath, structuredQuery) {
    const encodedParent = encodeResourcePath(parentPath, {allowEmpty: true});
    if (!structuredQuery || typeof structuredQuery !== 'object' || Array.isArray(structuredQuery)) {
      throw new Error('A structured Firestore query is required');
    }
    const response = await request({
      url: new URL(`${firestoreBase}${encodedParent ? `/${encodedParent}` : ''}:runQuery`),
      method: 'POST',
      body: {structuredQuery},
      operation: `Firestore query ${parentPath || '(root)'}`,
    });
    return (response.body ?? [])
      .filter((row) => row?.document)
      .map(({document}) => {
        const marker = '/documents/';
        const markerIndex = document.name.indexOf(marker);
        if (markerIndex === -1) throw new Error('Firestore query returned an invalid document name');
        return {
          path: document.name.slice(markerIndex + marker.length),
          data: fromFirestoreFields(document.fields ?? {}),
        };
      });
  }

  async function backupDocuments(paths) {
    if (!Array.isArray(paths) || new Set(paths).size !== paths.length) {
      throw new Error('Backup paths must be a distinct array');
    }
    const documents = [];
    for (const documentPath of paths) {
      const fields = await getDocumentWire(documentPath);
      documents.push(fields === null
        ? {path: documentPath, exists: false}
        : {path: documentPath, exists: true, fields});
    }
    return {version: 1, projectId, documents};
  }

  async function restoreDocuments(backup) {
    validateBackup(backup, projectId);
    let restored = 0;
    let removed = 0;
    for (const document of backup.documents) {
      if (document.exists) {
        await setDocumentWire(document.path, document.fields);
        restored += 1;
      } else {
        await deleteDocument(document.path);
        removed += 1;
      }
    }
    return {restored, removed};
  }

  return Object.freeze({
    findAuthUser,
    findAuthUserByUid,
    verifyProjectContext,
    createAuthUser,
    upsertAuthUser,
    deleteAuthUser,
    getDocument,
    createDocument,
    setDocument,
    deleteDocument,
    runQuery,
    backupDocuments,
    validateBackup: (backup) => validateBackup(backup, projectId),
    restoreDocuments,
  });
}

module.exports = {
  createFirebaseRest,
  createFirebaseCliAccessTokenProvider,
  toFirestoreValue,
  fromFirestoreValue,
  toFirestoreFields,
  fromFirestoreFields,
  redactSecrets,
  formatError,
  validateBackup,
};
