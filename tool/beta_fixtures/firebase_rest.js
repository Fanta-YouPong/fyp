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
    return Number.isInteger(value)
      ? {integerValue: String(value)}
      : {doubleValue: value};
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
  if (typeof email !== 'string' || email.length === 0) {
    throw new Error('Auth email is required');
  }
  if (password !== 'tester') {
    throw new Error('Fixture account password must be tester');
  }
  return {email, password};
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
  const firestoreBase = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;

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
    return (await request({url, method: 'POST', body, operation, apiKey: true})).body ?? {};
  }

  async function findAuthUser(email) {
    if (typeof email !== 'string' || email.length === 0) throw new Error('Auth email is required');
    const body = await authRequest(
      'accounts:query',
      {expression: [{email}], limit: '1'},
      `Auth lookup ${email}`,
    );
    const user = body.userInfo?.[0];
    return user ? normalizeAuthUser(user) : null;
  }

  async function upsertAuthUser(input, passwordArgument) {
    const {email, password} = normalizeUpsertArguments(input, passwordArgument);
    const existing = await findAuthUser(email);
    const body = {
      ...(existing ? {localId: existing.uid} : {}),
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
    if (existing && user.uid !== existing.uid) {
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
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase}/${encodedPath}`),
      operation: `Firestore get ${documentPath}`,
      allow404: true,
    });
    return response.missing ? null : fromFirestoreFields(response.body?.fields ?? {});
  }

  async function setDocument(documentPath, data) {
    const encodedPath = encodeResourcePath(documentPath);
    const response = await request({
      url: new URL(`${firestoreBase}/${encodedPath}`),
      method: 'PATCH',
      body: {fields: toFirestoreFields(data)},
      operation: `Firestore set ${documentPath}`,
    });
    return fromFirestoreFields(response.body?.fields ?? {});
  }

  async function deleteDocument(documentPath) {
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
          path: document.name.slice(markerIndex + marker.length)
            .split('/')
            .map(decodeURIComponent)
            .join('/'),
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
      const data = await getDocument(documentPath);
      documents.push(data === null
        ? {path: documentPath, exists: false}
        : {path: documentPath, exists: true, data});
    }
    return {version: 1, projectId, documents};
  }

  async function restoreDocuments(backup) {
    if (
      backup?.version !== 1
      || backup?.projectId !== projectId
      || !Array.isArray(backup?.documents)
    ) {
      throw new Error('Invalid or cross-project Firebase document backup');
    }
    let restored = 0;
    let removed = 0;
    for (const document of backup.documents) {
      if (document?.exists === true) {
        await setDocument(document.path, document.data);
        restored += 1;
      } else if (document?.exists === false) {
        await deleteDocument(document.path);
        removed += 1;
      } else {
        throw new Error('Backup document is missing an explicit exists marker');
      }
    }
    return {restored, removed};
  }

  return Object.freeze({
    findAuthUser,
    upsertAuthUser,
    deleteAuthUser,
    getDocument,
    setDocument,
    deleteDocument,
    runQuery,
    backupDocuments,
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
};
