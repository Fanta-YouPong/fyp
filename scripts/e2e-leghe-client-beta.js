#!/usr/bin/env node
"use strict";

/**
 * E2E delle LEGHE PRIVATE dal punto di vista del CLIENT, contro la beta reale.
 *
 * NON e' una seconda copia dell'E2E di gestfyp. Quello prova che il backend
 * deployato si comporti come il suo codice; questo prova una cosa diversa e
 * che nessun test di gestfyp puo' provare: che i PAYLOAD che manda
 * `LeaguesService` siano quelli che le callable accettano, e che le CHIAVI che
 * i modelli Dart leggono esistano davvero nei documenti che il backend scrive.
 *
 * E' il difetto piu' silenzioso di un'integrazione client/server: un campo
 * letto con il nome sbagliato non esplode — restituisce il valore di default,
 * e la schermata mostra zeri credibili. Un test con un fake non lo trova mai,
 * perche' il fake e' scritto dalla stessa mano che ha sbagliato il nome.
 *
 * Ogni asserzione qui sotto cita la riga di Dart che consuma quel campo.
 *
 * SICUREZZA
 * - Guardia sul progetto: rifiuta qualunque chiave che non sia della beta.
 * - Account SINTETICI col prefisso `fyp-cli-e2e-`, creati e distrutti qui.
 *   Nessun account di tester reale viene letto, scritto o abilitato.
 * - `config/season` viene fotografato PRIMA e ripristinato campo per campo:
 *   si tocca solo `currentSeasonId`, e `deadlineMinutes` resta quello che era.
 * - GUARDIA H2H: prima di pubblicare una fantagiornata sintetica si verifica
 *   che nessuna lega VERA sia ammissibile e non avviata. Il trigger passa in
 *   rassegna tutte le leghe headToHead, e una lega di tester verrebbe
 *   congelata sul calendario di una giornata numero 9101 — senza annullamento
 *   possibile.
 *
 * USO (dalla root del repo fyp):
 *   export GOOGLE_APPLICATION_CREDENTIALS=<chiave-beta.json>
 *   export FYP_BETA_API_KEY=<web api key beta>
 *   export NODE_PATH=<worktree gestfyp>/functions/node_modules
 *   node scripts/e2e-leghe-client-beta.js
 *
 * Scrive i payload REALI in `build/e2e-leghe-client-beta.json`: sono quelli
 * che alimentano i test di contratto, invece di payload inventati a memoria.
 */

const admin = require("firebase-admin");
const fs = require("node:fs");
const path = require("node:path");

const PROGETTO = "fanta-youpong-beta";
const REGION = "us-east1";
const API_KEY = process.env.FYP_BETA_API_KEY;
const BASE = `https://${REGION}-${PROGETTO}.cloudfunctions.net`;

const chiave = JSON.parse(
    fs.readFileSync(process.env.GOOGLE_APPLICATION_CREDENTIALS, "utf8"));
if (chiave.project_id !== PROGETTO) {
  throw new Error(`chiave del progetto ${chiave.project_id}, non ${PROGETTO}`);
}
if (!API_KEY) throw new Error("FYP_BETA_API_KEY mancante");

admin.initializeApp({
  credential: admin.credential.applicationDefault(),
  projectId: PROGETTO,
});
const db = admin.firestore();
const auth = admin.auth();

/** Prefisso degli account sintetici: distinto da quello di gestfyp. */
const PREFISSO = "fyp-cli-e2e-";

const UID = {
  // Lega a punti: creazione, rinomina a 40, cessione, scioglimento.
  p1: `${PREFISSO}p1`,
  p2: `${PREFISSO}p2`,
  p3: `${PREFISSO}p3`,
  // Head-to-head: quattro partecipanti, che e' il minimo disputabile.
  h1: `${PREFISSO}h1`,
  h2: `${PREFISSO}h2`,
  h3: `${PREFISSO}h3`,
  h4: `${PREFISSO}h4`,
  // Quinto: prova che dopo l'avvio non si entra piu'.
  h5: `${PREFISSO}h5`,
  // Successione: o1 proprietario, o2 il piu' anziano fra i rimasti.
  o1: `${PREFISSO}o1`,
  o2: `${PREFISSO}o2`,
  // Proprietario SOLO: la sua lega non ha nessuno a cui passare.
  s1: `${PREFISSO}s1`,
};

/**
 * Fantagiornate sintetiche.
 *
 * Senza `dataInizio` restano fuori dalla scansione dell'orchestratore, che
 * ordina per quel campo: non vengono aperte, non ne vengono eseguite le fasi,
 * non alterano il conteggio delle giornate calcolate della beta.
 *
 * Il `numero` e' fuori scala apposta: il calendario si aggancia in ordine di
 * numero, e partire da 9101 garantisce che vengano dopo qualunque giornata
 * vera senza doverle contare.
 *
 * Quattro giornate: tre chiudono il ciclo (N−1 con quattro partecipanti) e la
 * quarta prova che il girone RICOMINCI identico.
 */
const GIORNATE = [
  {gid: `${PREFISSO}g1`, numero: 9101},
  {gid: `${PREFISSO}g2`, numero: 9102},
  {gid: `${PREFISSO}g3`, numero: 9103},
  {gid: `${PREFISSO}g4`, numero: 9104},
];

let ok = 0;
let ko = 0;
const fallimenti = [];
/** Payload reali, per i test di contratto. */
const registrati = {};

/**
 * Registra l'esito di un controllo.
 * @param {boolean} cond Condizione attesa vera.
 * @param {string} nome Descrizione.
 * @param {*} [extra] Dettaglio da stampare quando fallisce.
 */
function check(cond, nome, extra) {
  if (cond) {
    ok++;
    console.log(`  OK   ${nome}`);
  } else {
    ko++;
    fallimenti.push(nome);
    console.log(`  ERR  ${nome}${extra === undefined ? "" :
      ` -> ${JSON.stringify(extra)}`}`);
  }
}

let seq = 0;
/**
 * `clientRequestId` con la STESSA forma di quello del client: 24 caratteri
 * dell'alfabeto `[a-z0-9]`, generati per tentativo.
 * `LeaguesService.nuovoClientRequestId()`.
 * @return {string} Identificativo.
 */
function req() {
  seq += 1;
  const coda = String(seq).padStart(6, "0");
  return `clie2e${Date.now().toString(36)}${coda}`.slice(0, 24);
}

/**
 * Attende.
 * @param {number} ms Millisecondi.
 * @return {Promise<void>} Nulla.
 */
function attendi(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

/**
 * Token di ID per un uid sintetico.
 * @param {string} uid Utente.
 * @return {Promise<string>} idToken.
 */
async function idToken(uid) {
  const custom = await auth.createCustomToken(uid);
  const res = await fetch(
      "https://identitytoolkit.googleapis.com/v1/accounts:" +
      `signInWithCustomToken?key=${API_KEY}`,
      {
        method: "POST",
        headers: {"Content-Type": "application/json"},
        body: JSON.stringify({token: custom, returnSecureToken: true}),
      });
  const body = await res.json();
  if (!body.idToken) throw new Error(`signIn fallito: ${JSON.stringify(body)}`);
  return body.idToken;
}

const token = {};

/**
 * Invoca una callable come [chi], con il protocollo delle callable v1 —
 * lo stesso che usa `cloud_functions` dal client.
 * @param {string} chi Chiave di UID.
 * @param {string} nome Nome della callable.
 * @param {Object} data Payload.
 * @return {Promise<{ok: boolean, result: *, code: ?string, reason: ?string}>}
 *   Esito normalizzato.
 */
async function chiama(chi, nome, data) {
  if (!token[chi]) token[chi] = await idToken(UID[chi]);
  const res = await fetch(`${BASE}/${nome}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${token[chi]}`,
    },
    body: JSON.stringify({data}),
  });
  const body = await res.json().catch(() => ({}));
  if (res.ok && body.result !== undefined) {
    return {ok: true, result: body.result, code: null, reason: null};
  }
  const err = body.error || {};
  const dettagli = err.details || {};
  return {
    ok: false,
    result: null,
    code: err.status || err.code || String(res.status),
    reason: dettagli.codice || dettagli.reason || null,
    messaggio: err.message || null,
  };
}

/**
 * Crea gli account sintetici, con `entitlement` attivo SOLO su di essi.
 * @return {Promise<void>} Nulla.
 */
async function seed() {
  for (const uid of Object.values(UID)) {
    try {
      await auth.deleteUser(uid);
    } catch (e) { /* non esisteva */ }
    await auth.createUser({
      uid,
      email: `${uid}@fyp-e2e.invalid`,
      password: `E2e-${uid}-2026!`,
      displayName: uid,
    });
    await db.collection("users").doc(uid).set({
      username: uid.toUpperCase(),
      teamName: `${uid} TT`,
      email: `${uid}@fyp-e2e.invalid`,
      role: "user",
      leaguesCount: 0,
      hasSeenOnboarding: true,
      notificationsEnabled: false,
      createdAt: new Date(),
      entitlement: {status: "active"},
    });
  }
}

/**
 * Rimuove tutto cio' che questo script ha creato.
 * @return {Promise<void>} Nulla.
 */
async function pulisci() {
  const leghe = await db.collection("leagues").get();
  for (const d of leghe.docs) {
    const l = d.data();
    if (typeof l.ownerUid === "string" && l.ownerUid.startsWith(PREFISSO)) {
      await db.recursiveDelete(d.ref);
    }
  }
  const inviti = await db.collection("leagueInvites").get();
  for (const d of inviti.docs) {
    const i = d.data();
    if (typeof i.createdBy === "string" && i.createdBy.startsWith(PREFISSO)) {
      await d.ref.delete();
    }
  }
  const idem = await db.collection("leagueIdempotency").get();
  for (const d of idem.docs) {
    const v = d.data();
    if (typeof v.uid === "string" && v.uid.startsWith(PREFISSO)) {
      await d.ref.delete();
    }
  }
  const entries = await db.collection("classifiche").doc("generale")
      .collection("entries").get();
  for (const d of entries.docs) {
    if (d.id.startsWith(PREFISSO)) await d.ref.delete();
  }
  for (const g of GIORNATE) {
    await db.recursiveDelete(db.collection("classifiche").doc(g.gid));
    await db.collection("fantagiornate").doc(g.gid).delete();
  }
  for (const uid of Object.values(UID)) {
    await db.recursiveDelete(db.collection("users").doc(uid));
    try {
      await auth.deleteUser(uid);
    } catch (e) { /* gia' cancellato */ }
  }
}

/**
 * GUARDIA: nessuna lega VERA deve partire per colpa di questa prova.
 * @return {Promise<Array<Object>>} Le leghe a rischio (vuoto = si puo' fare).
 */
async function legheChePartirebbero() {
  const snap = await db.collection("leagues")
      .where("mode", "==", "headToHead").get();
  const rischio = [];
  for (const d of snap.docs) {
    const l = d.data();
    if (typeof l.ownerUid === "string" && l.ownerUid.startsWith(PREFISSO)) {
      continue;
    }
    if (l.status !== "forming" || l.competitionStartedAt) continue;
    const n = (await d.ref.collection("members").count().get()).data().count;
    if (n >= 4 && n % 2 === 0) {
      rischio.push({leagueId: d.id, name: l.name, membri: n});
    }
  }
  return rischio;
}

/**
 * Scrive una fantagiornata sintetica nello stato indicato.
 * @param {{gid: string, numero: number}} g Giornata.
 * @param {string} stato Stato.
 * @return {Promise<void>} Nulla.
 */
async function scriviGiornata(g, stato) {
  await db.collection("fantagiornate").doc(g.gid).set({
    numero: g.numero, tipo: "campionato", stato,
  });
}

/**
 * Punteggi fantasy di giornata: la STESSA fonte che usa la competizione
 * (`classifiche/{gid}/entries/{uid}.punti`).
 * @param {{gid: string}} g Giornata.
 * @param {Object<string, number>} punti uid -> punti.
 * @return {Promise<void>} Nulla.
 */
async function scriviPunteggi(g, punti) {
  for (const [uid, p] of Object.entries(punti)) {
    await db.collection("classifiche").doc(g.gid).collection("entries")
        .doc(uid).set({
          uid, username: uid.toUpperCase(), teamName: `${uid} TT`, punti: p,
        });
  }
}

/**
 * Pubblica la giornata e attende la materializzazione.
 * @param {{gid: string, numero: number}} g Giornata.
 * @param {string} leagueId Lega da osservare.
 * @param {number} attese Quante giornate deve avere alla fine.
 * @return {Promise<boolean>} True se e' arrivata.
 */
async function pubblicaEAttendi(g, leagueId, attese) {
  await scriviGiornata(g, "calcolata");
  const col = db.collection("leagues").doc(leagueId).collection("h2hGiornate");
  for (let i = 0; i < 40; i++) {
    await attendi(3000);
    const snap = await col.get();
    if (snap.size >= attese) return true;
  }
  return false;
}

/**
 * I tre documenti della competizione, letti come li legge il client.
 * @param {string} leagueId Lega.
 * @return {Promise<Object>} Calendario, classifica, giornate.
 */
async function competizione(leagueId) {
  const ref = db.collection("leagues").doc(leagueId);
  const [cal, cla, gio] = await Promise.all([
    ref.collection("h2h").doc("calendario").get(),
    ref.collection("h2h").doc("classifica").get(),
    // ORDINE PER `indice`, come `h2hGiornateStream`: gli id sono le
    // fantagiornate reali, e una lega che parte a stagione avviata ha `g07`
    // come propria PRIMA giornata.
    ref.collection("h2hGiornate").orderBy("indice").get(),
  ]);
  return {
    calendario: cal.exists ? cal.data() : null,
    classifica: cla.exists ? cla.data() : null,
    giornate: gio.docs.map((d) => ({id: d.id, ...d.data()})),
  };
}

/**
 * Lo specchio `users/{uid}/leagues/{leagueId}`: e' l'elenco «Le mie leghe».
 * @param {string} uid Utente.
 * @return {Promise<Array<Object>>} Righe dello specchio.
 */
async function mieLeghe(uid) {
  const snap = await db.collection("users").doc(uid)
      .collection("leagues").get();
  return snap.docs.map((d) => ({id: d.id, ...d.data()}));
}

/**
 * `users/{uid}.leaguesCount`, il contatore server-owned del limite di cinque.
 * @param {string} uid Utente.
 * @return {Promise<number>} Conteggio.
 */
async function conteggio(uid) {
  const d = await db.collection("users").doc(uid).get();
  return (d.data() || {}).leaguesCount || 0;
}

/**
 * Crea una lega H2H con i partecipanti indicati (il primo e' proprietario).
 * @param {string} nome Nome.
 * @param {Array<string>} chiavi Chiavi di UID.
 * @return {Promise<?string>} leagueId.
 */
async function creaLegaH2H(nome, chiavi) {
  const creata = await chiama(chiavi[0], "createLeague", {
    name: nome, mode: "headToHead", clientRequestId: req(),
  });
  if (!creata.ok) return null;
  const leagueId = creata.result.leagueId;
  const inv = await chiama(chiavi[0], "createLeagueInvite", {
    leagueId, clientRequestId: req(),
  });
  for (const chi of chiavi.slice(1)) {
    await chiama(chi, "joinLeague", {
      inviteId: inv.result.inviteId, clientRequestId: req(),
    });
  }
  return leagueId;
}

// --- LE PROVE --------------------------------------------------------------

/**
 * Lega a punti: creazione, nome a 40, cessione, scioglimento.
 * @return {Promise<void>} Nulla.
 */
async function provaPoints() {
  console.log("\n== 1. lega a punti: creazione e nome a 40 caratteri");

  const nome40 = "L".repeat(40);
  const creata = await chiama("p1", "createLeague", {
    name: "Lega client E2E", mode: "points", clientRequestId: req(),
  });
  check(creata.ok && typeof creata.result.leagueId === "string",
      "createLeague accetta il payload del client", creata);
  const leagueId = creata.ok ? creata.result.leagueId : null;
  if (!leagueId) return;

  // IL CONFINE DEL NOME. Il client si e' allineato a `NOME_MAX = 40`: se il
  // server ne accettasse meno, l'utente vedrebbe un rifiuto dopo aver atteso
  // la callable — che e' esattamente cio' che l'allineamento doveva togliere.
  const r40 = await chiama("p1", "renameLeague", {
    leagueId, name: nome40,
  });
  check(r40.ok && r40.result.name === nome40,
      "renameLeague ACCETTA 40 caratteri (kNomeLegaMaxLunghezza)", r40);
  registrati.rename40 = r40.result;

  const r41 = await chiama("p1", "renameLeague", {
    leagueId, name: "L".repeat(41),
  });
  check(!r41.ok && r41.reason === "NAME_INVALID",
      "renameLeague RIFIUTA 41 caratteri con NAME_INVALID", r41);

  // Normalizzazione: il limite si applica al nome ripulito, e il client fa lo
  // stesso in `normalizzaNomeLega`.
  const rSpazi = await chiama("p1", "renameLeague", {
    leagueId, name: "  Lega   client   E2E  ",
  });
  check(rSpazi.ok && rSpazi.result.name === "Lega client E2E",
      "renameLeague normalizza spazi ai bordi e interni", rSpazi);

  console.log("\n== 2. inviti e ingresso");
  const inv = await chiama("p1", "createLeagueInvite", {
    leagueId, clientRequestId: req(),
  });
  check(inv.ok && typeof inv.result.inviteId === "string",
      "createLeagueInvite risponde con il token", inv);
  registrati.invito = inv.result;

  for (const chi of ["p2", "p3"]) {
    const j = await chiama(chi, "joinLeague", {
      inviteId: inv.result.inviteId, clientRequestId: req(),
    });
    check(j.ok, `joinLeague: ${chi} entra`, j);
  }

  const elenco = await chiama("p1", "listLeagueInvites", {leagueId});
  check(elenco.ok && elenco.result.invites.length >= 1,
      "listLeagueInvites elenca gli inviti attivi", elenco);
  registrati.elencoInviti = elenco.result;

  console.log("\n== 3. trasferimento della proprieta'");

  // OWNER-ONLY: un membro semplice non deve poterla chiamare.
  const daMembro = await chiama("p2", "transferLeagueOwnership", {
    leagueId, uid: UID.p3, clientRequestId: req(),
  });
  check(!daMembro.ok && daMembro.reason === "NOT_AUTHORIZED",
      "transferLeagueOwnership rifiuta chi non e' proprietario", daMembro);

  const aSeStesso = await chiama("p1", "transferLeagueOwnership", {
    leagueId, uid: UID.p1, clientRequestId: req(),
  });
  check(!aSeStesso.ok && aSeStesso.reason === "TRANSFER_TO_SELF",
      "transferLeagueOwnership rifiuta la cessione a se stessi", aSeStesso);

  const nonMembro = await chiama("p1", "transferLeagueOwnership", {
    leagueId, uid: `${PREFISSO}inesistente`, clientRequestId: req(),
  });
  check(!nonMembro.ok && nonMembro.reason === "NOT_MEMBER",
      "un uid che non esiste riceve NOT_MEMBER, non un codice a parte",
      nonMembro);

  const chiaveCessione = req();
  const ceduta = await chiama("p1", "transferLeagueOwnership", {
    leagueId, uid: UID.p2, clientRequestId: chiaveCessione,
  });
  check(ceduta.ok, "transferLeagueOwnership cede la lega", ceduta);
  registrati.trasferimento = ceduta.result;

  // I QUATTRO CAMPI che `LeagueTransferResult.fromCallable` legge.
  check(ceduta.ok &&
    ceduta.result.leagueId === leagueId &&
    ceduta.result.precedenteProprietario === UID.p1 &&
    ceduta.result.nuovoProprietario === UID.p2 &&
    ceduta.result.idempotente === false,
  "la risposta porta i campi che il modello Dart legge", ceduta.result);

  // IDEMPOTENZA. Senza registro, questo ritentativo arriverebbe da chi non e'
  // piu' proprietario e riceverebbe `NOT_AUTHORIZED` — cioe' un errore che
  // descrive esattamente il successo appena ottenuto.
  const ripetuta = await chiama("p1", "transferLeagueOwnership", {
    leagueId, uid: UID.p2, clientRequestId: chiaveCessione,
  });
  check(ripetuta.ok && ripetuta.result.idempotente === true,
      "lo stesso clientRequestId ripete l'esito invece di rifiutare",
      ripetuta);

  // Una chiave GIA' SPESA per un'altra operazione viene rifiutata.
  //
  // LA CHIAVE DEL REGISTRO E' `uid_clientRequestId`, e va spesa DALLO STESSO
  // UTENTE che poi la riusa: due utenti diversi con lo stesso identificativo
  // hanno due chiavi diverse, e il server fa bene a lasciar passare il
  // secondo. Il primo giro di questa prova sbagliava proprio qui — spendeva
  // con `p3` e riusava con `p2` — e il "fallimento" che registrava era il
  // server che si comportava correttamente. La cessione passava davvero, e
  // da li' in poi tutta la sezione misurava una lega con il proprietario
  // sbagliato.
  const chiaveSpesa = req();
  const spesa = await chiama("p2", "createLeague", {
    name: "Lega usa e getta", mode: "points", clientRequestId: chiaveSpesa,
  });
  check(spesa.ok, "p2 spende una chiave su createLeague", spesa);
  const riuso = await chiama("p2", "transferLeagueOwnership", {
    leagueId, uid: UID.p1, clientRequestId: chiaveSpesa,
  });
  check(!riuso.ok && riuso.reason === "REQUEST_ID_INVALID",
      "la stessa chiave, dallo stesso utente, non vale per un'altra " +
      "operazione (REQUEST_ID_INVALID)", riuso);

  // E soprattutto: il rifiuto NON deve aver mosso niente. Un successo finto
  // e' peggio di un errore, e questa e' la riga che lo distingue.
  const dopoRiuso = (await db.collection("leagues").doc(leagueId).get())
      .data();
  check(dopoRiuso.ownerUid === UID.p2,
      "il riuso della chiave non ha toccato un solo documento",
      dopoRiuso.ownerUid);

  // PERMESSI: il vecchio proprietario resta MEMBRO e non amministra piu'.
  const membri = await db.collection("leagues").doc(leagueId)
      .collection("members").get();
  const ruoli = Object.fromEntries(
      membri.docs.map((d) => [d.id, d.data().role]));
  check(ruoli[UID.p2] === "owner" && ruoli[UID.p1] === "member",
      "il nuovo proprietario e' owner, il vecchio resta member", ruoli);

  const legaDopo = (await db.collection("leagues").doc(leagueId).get()).data();
  check(legaDopo.ownerUid === UID.p2,
      "anche `ownerUid` del documento lega e' cambiato", legaDopo.ownerUid);

  const vecchioProva = await chiama("p1", "createLeagueInvite", {
    leagueId, clientRequestId: req(),
  });
  check(!vecchioProva.ok && vecchioProva.reason === "NOT_AUTHORIZED",
      "il vecchio proprietario non amministra piu'", vecchioProva);

  const nuovoProva = await chiama("p2", "createLeagueInvite", {
    leagueId, clientRequestId: req(),
  });
  check(nuovoProva.ok, "il nuovo proprietario amministra", nuovoProva);

  // Il limite di cinque NON si muove: nessuno entra e nessuno esce.
  check(await conteggio(UID.p1) === (await mieLeghe(UID.p1)).length,
      "leaguesCount resta coerente con gli specchi dopo la cessione");

  console.log("\n== 4. scioglimento");

  // Il non-proprietario e' `p3`, che non lo e' mai stato: usare il vecchio
  // proprietario renderebbe questa prova dipendente dall'esito di quella
  // precedente, ed e' esattamente cosi' che un guasto si maschera da guasto
  // diverso.
  const daNonProprietario = await chiama("p3", "dissolveLeague", {leagueId});
  check(!daNonProprietario.ok &&
    daNonProprietario.reason === "NOT_AUTHORIZED",
  "dissolveLeague e' owner-only", daNonProprietario);

  // GUARDIA: da qui in poi si assume che il proprietario sia `p2`. Se non lo
  // e', le prove successive misurerebbero un'altra cosa e lo direbbero come
  // se fosse un difetto dello scioglimento.
  const proprietarioOra = (await db.collection("leagues").doc(leagueId).get())
      .data().ownerUid;
  check(proprietarioOra === UID.p2,
      "la lega e' ancora di p2 quando comincia la prova dello scioglimento",
      proprietarioOra);

  const primaSpecchi = (await mieLeghe(UID.p3)).map((l) => l.leagueId);
  const primaConteggio = await conteggio(UID.p3);
  check(primaSpecchi.includes(leagueId),
      "prima dello scioglimento la lega e' fra le attive di p3");

  const sciolta = await chiama("p2", "dissolveLeague", {leagueId});
  check(sciolta.ok, "dissolveLeague scioglie", sciolta);
  registrati.scioglimento = sciolta.result;

  // I SEI CAMPI che `LeagueDissolveResult.fromCallable` legge.
  check(sciolta.ok &&
    sciolta.result.leagueId === leagueId &&
    sciolta.result.status === "archived" &&
    typeof sciolta.result.memberCount === "number" &&
    typeof sciolta.result.postiLiberati === "number" &&
    sciolta.result.giaSciolta === false &&
    typeof sciolta.result.invitiRevocati === "number",
  "la risposta porta i campi che il modello Dart legge", sciolta.result);

  const doc = (await db.collection("leagues").doc(leagueId).get()).data();
  check(doc.status === "archived" && !!doc.dissolvedAt &&
    doc.dissolvedBy === UID.p2,
  "il documento porta status archiviato, dissolvedAt e dissolvedBy",
  {status: doc.status, dissolvedBy: doc.dissolvedBy});

  // `League.sciolta` contro `League.archiviataDallaConsole`: e' `dissolvedAt`
  // a distinguere le due origini dello stesso `status`.
  check(doc.dissolvedAt !== null && doc.dissolvedAt !== undefined,
      "dissolvedAt distingue lo scioglimento dall'archiviazione della console");

  const dopoSpecchi = (await mieLeghe(UID.p3)).map((l) => l.leagueId);
  check(!dopoSpecchi.includes(leagueId),
      "la lega sparisce da «Le mie leghe» di TUTTI i membri", dopoSpecchi);
  const dopoConteggio = await conteggio(UID.p3);
  check(dopoConteggio === primaConteggio - 1,
      "il posto nel limite di cinque e' liberato SUBITO",
      {prima: primaConteggio, dopo: dopoConteggio});

  const invitiDopo = await db.collection("leagueInvites")
      .where("leagueId", "==", leagueId).get();
  const attivi = invitiDopo.docs.filter((d) => d.data().status === "active");
  check(attivi.length === 0,
      "tutti gli inviti attivi sono revocati", attivi.map((d) => d.id));

  const ripetuto = await chiama("p2", "dissolveLeague", {leagueId});
  check(ripetuto.ok && ripetuto.result.giaSciolta === true &&
    ripetuto.result.postiLiberati === 0,
  "sciogliere due volte risponde giaSciolta, senza un secondo decremento",
  ripetuto);

  const uscita = await chiama("p3", "leaveLeague", {leagueId});
  check(!uscita.ok && uscita.reason === "LEAGUE_DISSOLVED",
      "da una lega sciolta non si esce (LEAGUE_DISSOLVED)", uscita);

  const cessioneDopo = await chiama("p2", "transferLeagueOwnership", {
    leagueId, uid: UID.p3, clientRequestId: req(),
  });
  check(!cessioneDopo.ok &&
    (cessioneDopo.reason === "LEAGUE_DISSOLVED" ||
     cessioneDopo.reason === "LEAGUE_UNAVAILABLE"),
  "una lega sciolta non si cede piu'", cessioneDopo);

  // STORICO CONSERVATO: il documento lega e le membership restano.
  const membriDopo = await db.collection("leagues").doc(leagueId)
      .collection("members").get();
  check(membriDopo.size > 0,
      "lo storico resta: le membership non vengono cancellate");
}

/**
 * Head-to-head: calendario, giornate, classifica, porta chiusa.
 * @return {Promise<void>} Nulla.
 */
async function provaH2H() {
  console.log("\n== 5. head-to-head: guardia sull'ambiente");
  const rischio = await legheChePartirebbero();
  check(rischio.length === 0,
      "nessuna lega VERA verrebbe avviata da questa prova", rischio);
  if (rischio.length > 0) {
    console.log("  ferma qui: pubblicare una giornata congelerebbe " +
      "quelle leghe, e non esiste annullamento.");
    return;
  }

  const leagueId = await creaLegaH2H("Sfide client E2E",
      ["h1", "h2", "h3", "h4"]);
  check(!!leagueId, "creata una lega H2H con quattro partecipanti");
  if (!leagueId) return;

  const primaDellAvvio = (await db.collection("leagues").doc(leagueId).get())
      .data();
  check(primaDellAvvio.status === "forming" &&
    !primaDellAvvio.competitionStartedAt,
  "prima dell'avvio: forming e competitionStartedAt assente",
  {status: primaDellAvvio.status});

  // PRIMA dell'avvio si entra: il quinto arriva e viene accolto (poi esce, o
  // il numero resterebbe dispari e la lega non partirebbe).
  const invito = await chiama("h1", "createLeagueInvite", {
    leagueId, clientRequestId: req(),
  });
  const quintoPrima = await chiama("h5", "joinLeague", {
    inviteId: invito.result.inviteId, clientRequestId: req(),
  });
  check(quintoPrima.ok, "prima dell'avvio si entra", quintoPrima);
  const uscita = await chiama("h5", "leaveLeague", {leagueId});
  check(uscita.ok, "e si esce, per tornare a un numero pari", uscita);

  console.log("\n== 6. la prima giornata avvia la competizione");
  await scriviPunteggi(GIORNATE[0], {
    [UID.h1]: 84.5, [UID.h2]: 66, [UID.h3]: 66, [UID.h4]: 71,
  });
  const arrivata = await pubblicaEAttendi(GIORNATE[0], leagueId, 1);
  check(arrivata, "il trigger materializza la prima giornata");
  if (!arrivata) return;

  const dopoAvvio = (await db.collection("leagues").doc(leagueId).get())
      .data();
  check(dopoAvvio.status === "active" && !!dopoAvvio.competitionStartedAt,
      "all'avvio: status active e competitionStartedAt valorizzato",
      {status: dopoAvvio.status});

  let c = await competizione(leagueId);
  registrati.calendario = c.calendario;

  // LE CHIAVI DEL CALENDARIO, una per una, come le legge `H2HCalendario`.
  check(c.calendario !== null, "il calendario esiste");
  check(Array.isArray(c.calendario.membri) &&
    c.calendario.membri.length === 4,
  "`membri`: l'ordine congelato, quattro uid", c.calendario.membri);
  check(c.calendario.turniPerCiclo === 3,
      "`turniPerCiclo`: N−1 con quattro partecipanti",
      c.calendario.turniPerCiclo);
  check(Array.isArray(c.calendario.turni) && c.calendario.turni.length === 3 &&
    c.calendario.turni.every((t) =>
      typeof t.turno === "number" && Array.isArray(t.incontri) &&
      t.incontri.every((i) =>
        typeof i.casa === "string" && typeof i.trasferta === "string")),
  "`turni[].turno` e `turni[].incontri[].casa/trasferta`",
  c.calendario.turni);
  check(typeof c.calendario.giornataInizialeId === "string" &&
    c.calendario.giornataInizialeId === GIORNATE[0].gid,
  "`giornataInizialeId`: la fantagiornata REALE",
  c.calendario.giornataInizialeId);
  check(typeof c.calendario.numeroIniziale === "number",
      "`numeroIniziale`", c.calendario.numeroIniziale);
  check(typeof c.calendario.seasonId === "string",
      "`seasonId`", c.calendario.seasonId);

  // NESSUN NOME nel calendario: e' l'obbligo di cancellazione dell'account.
  const testoCalendario = JSON.stringify(c.calendario);
  check(!testoCalendario.includes("username") &&
    !testoCalendario.includes("teamName"),
  "nel calendario non ci sono nomi, solo uid");

  // LE CHIAVI DELLA GIORNATA, come le legge `H2HGiornata`/`H2HRisultato`.
  const g1 = c.giornate[0];
  registrati.giornata = g1;
  check(g1.id === GIORNATE[0].gid,
      "l'id del documento e' la fantagiornata REALE", g1.id);
  check(typeof g1.numero === "number" && typeof g1.indice === "number" &&
    typeof g1.ciclo === "number" && typeof g1.turno === "number",
  "`numero`, `indice`, `ciclo`, `turno`",
  {numero: g1.numero, indice: g1.indice, ciclo: g1.ciclo, turno: g1.turno});
  check(g1.indice === 1 && g1.ciclo === 1 && g1.turno === 1,
      "la prima giornata della lega e' indice 1, ciclo 1, turno 1");
  check(Array.isArray(g1.risultati) && g1.risultati.length === 2,
      "`risultati`: due scontri con quattro partecipanti");

  const unRisultato = g1.risultati[0];
  check(["casa", "trasferta", "pareggio"].includes(unRisultato.esito) &&
    typeof unRisultato.puntiCasa === "number" &&
    typeof unRisultato.puntiTrasferta === "number" &&
    typeof unRisultato.puntiH2HCasa === "number" &&
    typeof unRisultato.puntiH2HTrasferta === "number" &&
    typeof unRisultato.casaSenzaPunteggio === "boolean" &&
    typeof unRisultato.trasfertaSenzaPunteggio === "boolean",
  "`esito`, `puntiCasa/Trasferta`, `puntiH2HCasa/Trasferta`, " +
    "`casaSenzaPunteggio`, `trasfertaSenzaPunteggio`", unRisultato);

  // 3/1/0: i punti arrivano dal SERVER, e il client non li moltiplica.
  const vinta = g1.risultati.find((r) => r.esito !== "pareggio");
  const pari = g1.risultati.find((r) => r.esito === "pareggio");
  check(!!vinta && (vinta.puntiH2HCasa === 3 || vinta.puntiH2HTrasferta === 3),
      "una vittoria vale 3", vinta);
  check(!!pari && pari.puntiH2HCasa === 1 && pari.puntiH2HTrasferta === 1,
      "un pareggio vale 1 per parte", pari);

  // LE CHIAVI DELLA CLASSIFICA, come le legge `H2HVoceClassifica`.
  registrati.classifica = c.classifica;
  check(c.classifica !== null && Array.isArray(c.classifica.voci) &&
    c.classifica.voci.length === 4,
  "la classifica esiste, con una voce per partecipante");
  const voce = c.classifica.voci[0];
  check(typeof voce.rank === "number" && typeof voce.uid === "string" &&
    typeof voce.punti === "number" && typeof voce.giocate === "number" &&
    typeof voce.vittorie === "number" && typeof voce.pareggi === "number" &&
    typeof voce.sconfitte === "number" &&
    typeof voce.fantasyFatti === "number" &&
    typeof voce.fantasySubiti === "number",
  "`rank`, `uid`, `punti`, `giocate`, `vittorie`, `pareggi`, `sconfitte`, " +
    "`fantasyFatti`, `fantasySubiti`", voce);
  check(typeof c.classifica.giornateCalcolate === "number" &&
    typeof c.classifica.turniPerCiclo === "number" &&
    typeof c.classifica.ultimaGiornataId === "string" &&
    typeof c.classifica.ultimoTurno === "number" &&
    typeof c.classifica.ultimoCiclo === "number",
  "`giornateCalcolate`, `turniPerCiclo`, `ultimaGiornataId`, " +
    "`ultimoTurno`, `ultimoCiclo`",
  {g: c.classifica.giornateCalcolate, t: c.classifica.ultimoTurno});

  // DENSE RANK: i due che hanno pareggiato condividono la posizione.
  const perRank = {};
  for (const v of c.classifica.voci) {
    perRank[v.rank] = (perRank[v.rank] || 0) + 1;
  }
  check(Object.values(perRank).some((n) => n > 1),
      "due voci a pari punti condividono il rank (dense)", perRank);
  const ranks = c.classifica.voci.map((v) => v.rank);
  check(Math.max(...ranks) < c.classifica.voci.length,
      "il rank massimo e' minore del numero di voci: e' denso", ranks);

  // Nessun nome nella classifica.
  check(!JSON.stringify(c.classifica).includes("username"),
      "nella classifica non ci sono nomi, solo uid");

  console.log("\n== 7. porta chiusa dopo l'avvio");
  const dopoAvvioJoin = await chiama("h5", "joinLeague", {
    inviteId: invito.result.inviteId, clientRequestId: req(),
  });
  check(!dopoAvvioJoin.ok &&
    dopoAvvioJoin.reason === "JOIN_CLOSED_AFTER_START",
  "joinLeague rifiuta con JOIN_CLOSED_AFTER_START", dopoAvvioJoin);
  registrati.joinChiuso = {
    code: dopoAvvioJoin.code, reason: dopoAvvioJoin.reason,
  };

  // Chi e' GIA' membro continua a entrare: riaprire un vecchio link deve
  // riportare nella lega.
  const giaDentro = await chiama("h2", "joinLeague", {
    inviteId: invito.result.inviteId, clientRequestId: req(),
  });
  check(giaDentro.ok && giaDentro.result.alreadyMember === true,
      "chi e' gia' membro riceve alreadyMember, non un rifiuto", giaDentro);

  // L'ANTEPRIMA lo dice a modo suo: `viewerState` resta `leagueUnavailable`.
  const anteprima = await chiama("h5", "resolveLeagueInvite", {
    inviteId: invito.result.inviteId,
  });
  check(anteprima.ok && anteprima.result.viewerState === "leagueUnavailable",
      "resolveLeagueInvite risponde leagueUnavailable su una lega avviata",
      anteprima.ok ? anteprima.result.viewerState : anteprima);
  registrati.anteprimaAvviata = anteprima.ok ? anteprima.result : null;

  console.log("\n== 8. il ciclo si ripete identico");
  // Le giornate 2 e 3 chiudono il ciclo, la quarta lo ricomincia.
  for (let i = 1; i < 4; i++) {
    await scriviPunteggi(GIORNATE[i], {
      [UID.h1]: 80 + i, [UID.h2]: 70 + i, [UID.h3]: 60 + i, [UID.h4]: 50 + i,
    });
    const arrivo = await pubblicaEAttendi(GIORNATE[i], leagueId, i + 1);
    check(arrivo, `il trigger materializza la giornata ${i + 1}`);
    if (!arrivo) return;
  }

  c = await competizione(leagueId);
  check(c.giornate.length === 4, "quattro giornate agganciate",
      c.giornate.length);

  const g4 = c.giornate[3];
  check(g4.indice === 4 && g4.ciclo === 2 && g4.turno === 1,
      "la quarta giornata e' il turno 1 del SECONDO ciclo",
      {indice: g4.indice, ciclo: g4.ciclo, turno: g4.turno});

  // GLI STESSI ACCOPPIAMENTI, e gli stessi LATI: non e' un girone di ritorno.
  const coppia = (r) => `${r.casa}|${r.trasferta}`;
  const primo = c.giornate[0].risultati.map(coppia).sort();
  const quarto = g4.risultati.map(coppia).sort();
  check(JSON.stringify(primo) === JSON.stringify(quarto),
      "il secondo ciclo rigioca gli stessi accoppiamenti, stessi lati",
      {primo, quarto});

  // LA PROIEZIONE DEL CLIENT deve combaciare con il calendario congelato.
  // E' l'aritmetica di `proiettaProssimoTurno`, rifatta qui sui dati veri: se
  // divergesse, la schermata annuncerebbe un avversario sbagliato.
  const calcolate = c.classifica.giornateCalcolate;
  const indice = calcolate + 1;
  const turnoAtteso = ((indice - 1) % c.calendario.turniPerCiclo) + 1;
  const cicloAtteso = Math.floor((indice - 1) / c.calendario.turniPerCiclo) + 1;
  check(calcolate === 4, "giornateCalcolate e' 4", calcolate);
  check(turnoAtteso === 2 && cicloAtteso === 2,
      "la proiezione del client da' turno 2 del ciclo 2",
      {turnoAtteso, cicloAtteso});
  const turnoDelCalendario = c.calendario.turni
      .find((t) => t.turno === turnoAtteso);
  check(!!turnoDelCalendario && turnoDelCalendario.incontri.length === 2,
      "e gli incontri li prende dal calendario congelato, non li inventa",
      turnoDelCalendario);

  registrati.calendarioFinale = c.calendario;
  registrati.classificaFinale = c.classifica;
  registrati.giornateFinali = c.giornate;

  console.log("\n== 9. scioglimento di una lega avviata");
  // Consentito in qualsiasi momento: una lega che il proprietario non vuole
  // piu' e che nessuno puo' chiudere e' un posto occupato per sempre.
  const sciolta = await chiama("h1", "dissolveLeague", {leagueId});
  check(sciolta.ok, "dissolveLeague scioglie anche a competizione avviata",
      sciolta);
  const storico = await competizione(leagueId);
  check(storico.calendario !== null && storico.classifica !== null &&
    storico.giornate.length === 4,
  "lo storico della competizione resta dov'era");
}

/**
 * Successione automatica alla cancellazione dell'account del proprietario.
 * @return {Promise<void>} Nulla.
 */
async function provaSuccessione() {
  console.log("\n== 10. cancellazione del proprietario");

  const conErede = await chiama("o1", "createLeague", {
    name: "Lega con erede", mode: "points", clientRequestId: req(),
  });
  check(conErede.ok, "creata la lega che avra' un erede", conErede);
  if (!conErede.ok) return;
  const legaConErede = conErede.result.leagueId;
  const inv = await chiama("o1", "createLeagueInvite", {
    leagueId: legaConErede, clientRequestId: req(),
  });
  await chiama("o2", "joinLeague", {
    inviteId: inv.result.inviteId, clientRequestId: req(),
  });

  const daSolo = await chiama("s1", "createLeague", {
    name: "Lega senza eredi", mode: "points", clientRequestId: req(),
  });
  check(daSolo.ok, "creata la lega di un proprietario SOLO", daSolo);
  const legaSola = daSolo.ok ? daSolo.result.leagueId : null;

  // Il trigger `cleanupUserData` si arma sulla cancellazione dell'account.
  await auth.deleteUser(UID.o1);
  await auth.deleteUser(UID.s1);

  let erede = null;
  let statoSola = null;
  for (let i = 0; i < 40; i++) {
    await attendi(3000);
    const l = (await db.collection("leagues").doc(legaConErede).get()).data();
    erede = l.ownerUid;
    if (legaSola) {
      const s = (await db.collection("leagues").doc(legaSola).get()).data();
      statoSola = s.dissolvedAt ? "sciolta" : s.status;
    }
    if (erede === UID.o2 && statoSola === "sciolta") break;
  }

  check(erede === UID.o2,
      "restando dei membri, la proprieta' passa al piu' anziano", erede);
  const membroErede = await db.collection("leagues").doc(legaConErede)
      .collection("members").doc(UID.o2).get();
  check(membroErede.exists && membroErede.data().role === "owner",
      "l'erede ha davvero il ruolo owner nella membership",
      membroErede.exists ? membroErede.data().role : null);

  // IL CLIENT LO VEDE: e' lo specchio a portare il ruolo nuovo, ed e' la
  // sorgente di «Le mie leghe».
  const specchioErede = (await mieLeghe(UID.o2))
      .find((l) => l.leagueId === legaConErede);
  check(!!specchioErede && specchioErede.role === "owner",
      "lo specchio `users/{uid}/leagues/{id}` porta il ruolo nuovo",
      specchioErede);

  // Del vecchio proprietario non resta il nome.
  const vecchio = await db.collection("leagues").doc(legaConErede)
      .collection("members").doc(UID.o1).get();
  check(!vecchio.exists,
      "la membership del proprietario cancellato non c'e' piu'");

  check(statoSola === "sciolta",
      "senza superstiti la lega si SCIOGLIE, non resta orfana", statoSola);
}

/**
 * Fotografa e riscrive `config/season`, preservando gli altri campi.
 * @return {Promise<?Object>} Lo stato precedente, per il ripristino.
 */
async function stagioneApplica() {
  const ref = db.collection("config").doc("season");
  const prima = await ref.get();
  const dati = prima.exists ? prima.data() : null;
  console.log(`  config/season prima: ${JSON.stringify(dati)}`);
  // SI TOCCA UN CAMPO SOLO. `deadlineMinutes` e tutto il resto restano dove
  // sono: un `set()` senza merge li cancellerebbe, e il ripristino non
  // saprebbe piu' cosa rimettere.
  await ref.set({currentSeasonId: "2026-27"}, {merge: true});
  return dati;
}

/**
 * Rimette `config/season` come stava, campo per campo.
 * @param {?Object} prima Stato fotografato.
 * @return {Promise<void>} Nulla.
 */
async function stagioneRipristina(prima) {
  const ref = db.collection("config").doc("season");
  if (prima === null) {
    await ref.delete();
    console.log("  config/season non esisteva: ricancellato");
    return;
  }
  const aveva = Object.prototype.hasOwnProperty
      .call(prima, "currentSeasonId");
  if (aveva) {
    await ref.set({currentSeasonId: prima.currentSeasonId}, {merge: true});
  } else {
    await ref.update({
      currentSeasonId: admin.firestore.FieldValue.delete(),
    });
  }
  // RILETTURA DAL REMOTO, non dalla memoria: il ripristino si verifica
  // leggendo, o si sta solo dichiarando di averlo fatto.
  const dopo = (await ref.get()).data();
  const uguali = JSON.stringify(dopo) === JSON.stringify(prima);
  check(uguali, "config/season ripristinato campo per campo",
      {prima, dopo});
}

/**
 * FIXTURE PER LA REVISIONE SUL DISPOSITIVO.
 *
 * L'E2E pulisce dietro di se', ed e' giusto: una prova che lascia residui non
 * e' una prova. Ma la revisione fisica ha bisogno del contrario — dati vivi,
 * su cui aprire l'app e guardare — e ha bisogno che siano gli STESSI dati che
 * l'E2E ha verificato, o si guarderebbero due cose diverse.
 *
 * `h1` esce con due leghe: una head-to-head con il calendario congelato,
 * quattro giornate giocate e la classifica, e una a punti con tre membri e
 * due inviti attivi, su cui provare rinomina, cessione e scioglimento.
 *
 * Accesso sul dispositivo: `fyp-cli-e2e-h1@fyp-e2e.invalid`, password
 * `E2e-fyp-cli-e2e-h1-2026!`.
 *
 * @return {Promise<void>} Nulla.
 */
async function fixtureRevisione() {
  console.log("\n== fixture per la revisione sul dispositivo");

  const rischio = await legheChePartirebbero();
  check(rischio.length === 0,
      "nessuna lega VERA verrebbe avviata dalla fixture", rischio);
  if (rischio.length > 0) return;

  // LEGA A PUNTI, di cui h1 e' proprietario: e' quella su cui si provano
  // rinomina, inviti attivi, cessione e scioglimento.
  const punti = await chiama("h1", "createLeague", {
    name: "Amici del ping pong", mode: "points", clientRequestId: req(),
  });
  check(punti.ok, "fixture: lega a punti creata", punti);
  if (punti.ok) {
    const inv = await chiama("h1", "createLeagueInvite", {
      leagueId: punti.result.leagueId, clientRequestId: req(),
    });
    for (const chi of ["h2", "h3"]) {
      await chiama(chi, "joinLeague", {
        inviteId: inv.result.inviteId, clientRequestId: req(),
      });
    }
    // Un SECONDO invito attivo: l'elenco con due righe e' quello che va
    // guardato, non quello con una.
    await chiama("h1", "createLeagueInvite", {
      leagueId: punti.result.leagueId, clientRequestId: req(),
    });
    // Punteggi nella classifica generale, o la lega a punti mostrerebbe tre
    // «—» e la schermata non direbbe niente.
    const generale = {};
    generale[UID.h1] = 312.5;
    generale[UID.h2] = 280;
    generale[UID.h3] = 280;
    for (const [uid, p] of Object.entries(generale)) {
      await db.collection("classifiche").doc("generale").collection("entries")
          .doc(uid).set({
            uid, username: uid.toUpperCase(), teamName: `${uid} TT`, punti: p,
          });
    }
    console.log(`  lega a punti: ${punti.result.leagueId}`);
  }

  // LEGA HEAD-TO-HEAD, avviata e con quattro giornate giocate: la quarta e'
  // il turno 1 del secondo ciclo, cosi' il calendario mostra la ripetizione.
  const h2hId = await creaLegaH2H("Sfide fra amici", ["h1", "h2", "h3", "h4"]);
  check(!!h2hId, "fixture: lega head-to-head creata");
  if (!h2hId) return;

  for (let i = 0; i < GIORNATE.length; i++) {
    const p = {};
    p[UID.h1] = 84.5 - i;
    p[UID.h2] = 66 + i;
    p[UID.h3] = 66;
    p[UID.h4] = 71 + 2 * i;
    await scriviPunteggi(GIORNATE[i], p);
    const arrivo = await pubblicaEAttendi(GIORNATE[i], h2hId, i + 1);
    check(arrivo, `fixture: giornata ${i + 1} materializzata`);
    if (!arrivo) return;
  }

  const c = await competizione(h2hId);
  check(c.calendario !== null && c.giornate.length === 4 &&
    c.classifica !== null,
  "fixture: calendario, quattro giornate e classifica pronti");
  console.log(`  lega head-to-head: ${h2hId}`);
  console.log("\n  ACCESSO SUL DISPOSITIVO:");
  console.log("    fyp-cli-e2e-h1@fyp-e2e.invalid / E2e-fyp-cli-e2e-h1-2026!");
}

/**
 * Entrata.
 * @return {Promise<void>} Nulla.
 */
async function main() {
  console.log(`E2E client leghe private su ${PROGETTO}`);
  const fase = process.env.FYP_E2E_FASE || "prova";
  console.log(`fase: ${fase}`);

  // Lo stato precedente di `config/season` si scrive su file appena lo si
  // tocca. La fixture della revisione e il suo smontaggio sono due esecuzioni
  // separate, e fra le due non c'e' nessuna memoria: ricordarselo non e'
  // possibile, e indovinarlo sarebbe peggio che non ripristinare affatto.
  const memoria = path.join(process.cwd(), "build",
      "e2e-leghe-client-beta-stagione.json");

  if (fase === "pulizia") {
    let prima;
    if (fs.existsSync(memoria)) {
      prima = JSON.parse(fs.readFileSync(memoria, "utf8")).stagione;
      await stagioneRipristina(prima === undefined ? null : prima);
    } else {
      console.log("  nessuna memoria della stagione: non la si tocca");
    }
    await pulisci();
    check(true, "fixture della revisione smontata");
    const residuiOra = (await db.collection("leagues").get()).docs
        .filter((d) => (d.data().ownerUid || "").startsWith(PREFISSO));
    check(residuiOra.length === 0, "nessuna lega sintetica residua",
        residuiOra.map((d) => d.id));
    console.log(`\nESITO: ${ok} ok, ${ko} ko`);
    process.exit(ko > 0 ? 1 : 0);
  }

  let stagionePrima = null;
  try {
    console.log("\n== 0. preparazione");
    await pulisci();
    await seed();
    stagionePrima = await stagioneApplica();
    fs.mkdirSync(path.dirname(memoria), {recursive: true});
    fs.writeFileSync(memoria,
        JSON.stringify({stagione: stagionePrima}, null, 2));
    check(true, "account sintetici creati e stagione impostata a 2026-27");

    if (fase === "fixture") {
      // Si semina e si LASCIA in piedi, per la revisione sul dispositivo. Lo
      // smontaggio e' un'esecuzione a parte: `FYP_E2E_FASE=pulizia`.
      await fixtureRevisione();
      console.log(`\nESITO: ${ok} ok, ${ko} ko`);
      console.log("la fixture resta in piedi: smontala con " +
        "FYP_E2E_FASE=pulizia");
      process.exit(ko > 0 ? 1 : 0);
    }

    await provaPoints();
    await provaH2H();
    await provaSuccessione();
  } catch (e) {
    ko++;
    fallimenti.push(`eccezione: ${e && e.message}`);
    console.error(e);
  } finally {
    console.log("\n== ripristino");
    try {
      await stagioneRipristina(stagionePrima);
    } catch (e) {
      console.error("ripristino stagione fallito:", e);
    }
    try {
      await pulisci();
      check(true, "account, leghe, inviti e giornate sintetiche rimossi");
    } catch (e) {
      console.error("pulizia fallita:", e);
    }
    // RILETTURA DAL REMOTO: nessun residuo con il prefisso.
    const residuiLeghe = (await db.collection("leagues").get()).docs
        .filter((d) => (d.data().ownerUid || "").startsWith(PREFISSO));
    check(residuiLeghe.length === 0, "nessuna lega sintetica residua",
        residuiLeghe.map((d) => d.id));
    for (const g of GIORNATE) {
      const d = await db.collection("fantagiornate").doc(g.gid).get();
      check(!d.exists, `fantagiornata ${g.gid} rimossa`);
    }
  }

  const out = path.join(process.cwd(), "build",
      "e2e-leghe-client-beta.json");
  fs.mkdirSync(path.dirname(out), {recursive: true});
  fs.writeFileSync(out, JSON.stringify(registrati, null, 2));
  console.log(`\npayload registrati in ${out}`);

  console.log(`\nESITO: ${ok} ok, ${ko} ko`);
  if (ko > 0) {
    console.log("falliti:");
    for (const f of fallimenti) console.log(`  - ${f}`);
  }
  process.exit(ko > 0 ? 1 : 0);
}

main();
