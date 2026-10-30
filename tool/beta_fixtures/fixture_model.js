'use strict';

const accountEmails = Object.freeze(Array.from(
  {length: 8},
  (_, index) => `test${index + 1}@test.it`,
));

const categoryLimits = new Map([[1, 3], [2, 7], [3, 10], [4, 5]]);
const rosterBudget = 350;
const starterVotes = Object.freeze([7, 6.5, 7, 6, 6.5, 7, 6, 6.5, 7, 6, 6.5]);
const calculatedFixtureTotal = starterVotes.reduce((sum, vote) => sum + vote, 0);
const historyCalculatedOffsetMinutes = -9_840;

function validatePlayerInventory(players) {
  if (!Array.isArray(players)) {
    throw new Error('Invalid player inventory: expected an array');
  }

  const ids = new Set();
  for (const player of players) {
    if (
      player === null
      || typeof player !== 'object'
      || typeof player.id !== 'string'
      || player.id.length === 0
      || !categoryLimits.has(player.categoria)
      || !Number.isFinite(player.prezzo)
      || player.prezzo < 0
      || !Number.isFinite(player.rank)
    ) {
      throw new Error('Invalid player inventory: malformed player');
    }
    if (ids.has(player.id)) {
      throw new Error('Player inventory must contain distinct player IDs');
    }
    ids.add(player.id);
  }
}

function selectRoster(players) {
  validatePlayerInventory(players);
  const ordered = players
    .filter((player) => player.isActive !== false)
    .slice()
    .sort((left, right) => (
      left.prezzo - right.prezzo
      || left.rank - right.rank
      || (left.id < right.id ? -1 : left.id > right.id ? 1 : 0)
    ));
  const roster = [...categoryLimits].flatMap(([category, count]) => (
    ordered.filter((player) => player.categoria === category).slice(0, count)
  ));

  if (roster.length !== 25 || new Set(roster.map(({id}) => id)).size !== 25) {
    throw new Error('Active player inventory cannot satisfy 3/7/10/5');
  }
  if (roster.reduce((sum, {prezzo}) => sum + prezzo, 0) > rosterBudget) {
    throw new Error('Cheapest valid beta roster exceeds 350 credits');
  }
  return roster;
}

function selectLineup(roster) {
  if (!Array.isArray(roster) || new Set(roster.map(({id}) => id)).size !== roster.length) {
    throw new Error('Selected roster cannot produce an 11+5 lineup');
  }

  const titolari = [
    ...roster.filter(({categoria}) => categoria === 1 || categoria === 2).slice(0, 5),
    ...roster.filter(({categoria}) => categoria === 3 || categoria === 4).slice(0, 6),
  ];
  const starterIds = new Set(titolari.map(({id}) => id));
  const panchina = roster.filter(({id}) => !starterIds.has(id)).slice(0, 5);

  if (titolari.length !== 11 || panchina.length !== 5) {
    throw new Error('Selected roster cannot produce an 11+5 lineup');
  }
  return {
    titolari: titolari.map(({id}) => id),
    panchina: panchina.map(({id}) => id),
  };
}

function cloneLineup(lineup) {
  return {
    titolari: [...lineup.titolari],
    panchina: [...lineup.panchina],
  };
}

function validateLineup(lineup) {
  if (
    !lineup
    || !Array.isArray(lineup.titolari)
    || !Array.isArray(lineup.panchina)
    || lineup.titolari.length !== 11
    || lineup.panchina.length !== 5
    || [...lineup.titolari, ...lineup.panchina].some(
      (id) => typeof id !== 'string' || id.length === 0,
    )
    || new Set([...lineup.titolari, ...lineup.panchina]).size !== 16
  ) {
    throw new Error('Lineup slots must be distinct and disjoint (11+5)');
  }
}

function validateCanonicalRoster(roster) {
  const counts = new Map([...categoryLimits].map(([category]) => [category, 0]));
  let totalPrice = 0;
  const ids = new Set();
  if (!Array.isArray(roster) || roster.length !== 25) {
    throw new Error('Canonical roster must contain exactly 25 players');
  }
  for (const player of roster) {
    if (
      player === null
      || typeof player !== 'object'
      || typeof player.id !== 'string'
      || player.id.length === 0
      || ids.has(player.id)
      || !categoryLimits.has(player.categoria)
      || !Number.isFinite(player.prezzo)
      || player.prezzo < 0
      || player.isActive === false
    ) {
      throw new Error('Canonical roster contains invalid or duplicate players');
    }
    ids.add(player.id);
    counts.set(player.categoria, counts.get(player.categoria) + 1);
    totalPrice += player.prezzo;
  }
  if (
    [...categoryLimits].some(([category, limit]) => counts.get(category) !== limit)
    || totalPrice > rosterBudget
  ) {
    throw new Error('Canonical roster must satisfy 3/7/10/5 within 350 credits');
  }
}

function validateLineupAgainstRoster(lineup, roster) {
  validateLineup(lineup);
  const playersById = new Map(roster.map((player) => [player.id, player]));
  const lineupIds = [...lineup.titolari, ...lineup.panchina];
  if (lineupIds.some((id) => !playersById.has(id))) {
    throw new Error('Lineup players must all belong to the canonical roster');
  }
  const category12 = lineup.titolari.filter(
    (id) => playersById.get(id).categoria === 1 || playersById.get(id).categoria === 2,
  ).length;
  if (category12 !== 5) {
    throw new Error('Lineup composition must contain 5 category-1/2 and 6 category-3/4 starters');
  }
}

function historicalCalculatedAt(now) {
  return new Date(now.getTime() + historyCalculatedOffsetMinutes * 60_000);
}

function buildAccountDocuments({uids, roster, lineup}) {
  if (
    !Array.isArray(uids)
    || uids.length !== 8
    || new Set(uids).size !== 8
    || uids.some((uid) => typeof uid !== 'string' || uid.trim().length === 0)
  ) {
    throw new Error('Exactly eight distinct fixture UIDs required');
  }
  validateCanonicalRoster(roster);
  validateLineupAgainstRoster(lineup, roster);

  return uids.map((uid, index) => ({
    uid,
    email: accountEmails[index],
    username: `Tester ${index + 1}`,
    teamName: `Beta Team ${index + 1}`,
    role: 'user',
    ...(index === 5 ? {entitlement: {status: 'active'}} : {}),
    punteggioTotale: index === 5 ? calculatedFixtureTotal : index === 6 ? 44 : 0,
    hasSeenOnboarding: index !== 0,
    roster: index < 2
      ? []
      : (index === 2 ? roster.slice(0, 5) : roster).map(({id}) => id),
    rosterCompletato: index >= 3,
    currentLineup: [4, 5, 7].includes(index) ? cloneLineup(lineup) : null,
    historical: index === 5,
    officeScore: index === 6,
  }));
}

function buildCalculatedFixtures({accounts, lineup, now}) {
  if (
    !Array.isArray(accounts)
    || accounts.length !== 8
    || new Set(accounts.map((account) => account?.uid)).size !== 8
    || accounts.some((account) => (
      account === null
      || typeof account !== 'object'
      || typeof account.uid !== 'string'
      || account.uid.trim().length === 0
      || typeof account.username !== 'string'
      || account.username.trim().length === 0
      || typeof account.teamName !== 'string'
      || account.teamName.trim().length === 0
    ))
  ) {
    throw new Error('Exactly eight fixture accounts required');
  }
  if (!(now instanceof Date) || Number.isNaN(now.getTime())) {
    throw new Error('A valid calculation time is required');
  }
  validateLineup(lineup);

  const substitutionId = lineup.panchina[0];
  const dettaglio = lineup.titolari.map((titolareId, index) => ({
    playerId: index === 0 ? substitutionId : titolareId,
    titolareId,
    votoFinale: starterVotes[index],
    sostituito: index === 0,
    votoPolitico: false,
    override: false,
  }));
  const punteggioFinale = dettaglio.reduce((sum, {votoFinale}) => sum + votoFinale, 0);
  const calculatedAccount = accounts[5];
  const officeAccount = accounts[6];
  const calculationTime = historicalCalculatedAt(now);
  const scores = [
    {
      uid: calculatedAccount.uid,
      giornataId: 'beta-test-history',
      punti: punteggioFinale,
      punteggioFinale,
      dettaglio,
      ufficio: false,
      calcolatoAt: new Date(calculationTime),
    },
    {
      uid: officeAccount.uid,
      giornataId: 'beta-test-history',
      punti: 44,
      punteggioFinale: 44,
      dettaglio: [],
      ufficio: true,
      calcolatoAt: new Date(calculationTime),
    },
  ];
  const votedPlayers = [...lineup.titolari, ...lineup.panchina];
  const absentIds = new Set(
    dettaglio.filter(({sostituito}) => sostituito).map(({titolareId}) => titolareId),
  );
  const slotsByPlayer = new Map(dettaglio.map((slot) => [slot.playerId, slot]));
  const results = votedPlayers.map((playerId) => {
    const presente = !absentIds.has(playerId);
    const votoFinale = presente ? (slotsByPlayer.get(playerId)?.votoFinale ?? 6) : 0;
    return {
      playerId,
      votoBase: presente ? 6 : 0,
      bonus: presente ? votoFinale - 6 : 0,
      malus: 0,
      votoFinale,
      presente,
    };
  });
  const rankedScores = [...scores].sort((left, right) => (
    right.punteggioFinale - left.punteggioFinale
    || (left.uid < right.uid ? -1 : left.uid > right.uid ? 1 : 0)
  ));
  let previousPoints;
  let denseRank = 0;
  const leaderboardEntries = rankedScores.map((score) => {
    if (score.punteggioFinale !== previousPoints) {
      denseRank += 1;
      previousPoints = score.punteggioFinale;
    }
    const account = accounts.find(({uid}) => uid === score.uid);
    return {
      uid: score.uid,
      rank: denseRank,
      punti: score.punteggioFinale,
      username: account.username,
      teamName: account.teamName,
    };
  });

  return {
    calcolatoAt: new Date(calculationTime),
    historicalLineup: cloneLineup(lineup),
    scores,
    results,
    leaderboardEntries,
  };
}

function buildScenario(name, now) {
  if (!(now instanceof Date) || Number.isNaN(now.getTime())) {
    throw new Error('A valid scenario time is required');
  }
  const minutes = (value) => new Date(now.getTime() + value * 60_000);
  const definitions = {
    open: {marketOpen: true, stato: 'aperta', deadlineMinutes: 120},
    scheduled: {marketOpen: false, stato: 'programmata', deadlineMinutes: 120},
    'deadline-expired': {marketOpen: false, stato: 'aperta', deadlineMinutes: -5},
    closed: {marketOpen: false, stato: 'chiusa', deadlineMinutes: -30},
    calculated: {marketOpen: false, stato: 'programmata', deadlineMinutes: 1_440},
  };
  const definition = definitions[name];
  if (!definition) {
    throw new Error(`Unsupported scenario: ${name}`);
  }

  const deadline = minutes(definition.deadlineMinutes);
  const dataInizio = minutes(definition.deadlineMinutes + 15);
  const target = {
    id: 'beta-test-target',
    numero: 1002,
    tipo: 'campionato',
    stato: definition.stato,
    dataInizio,
    dataFine: minutes(definition.deadlineMinutes + 195),
    deadline: new Date(deadline),
  };
  const history = {
    id: 'beta-test-history',
    numero: 1001,
    tipo: 'campionato',
    stato: 'calcolata',
    dataInizio: minutes(-10_080),
    dataFine: minutes(-9_900),
    deadline: minutes(-10_140),
    calcolatoAt: historicalCalculatedAt(now),
  };
  const market = {
    isMercatoAperto: definition.marketOpen,
    chiusuraAt: new Date(deadline),
    // ATTENZIONE: `riaperturaTesto` e' un'ETICHETTA DI STATO, non la
    // descrizione di una riapertura. Il client non deve mai mostrarla come
    // tale: "Il mercato riaprira' con Mercato beta aperto" non ha senso.
    riaperturaTesto: definition.marketOpen
      ? 'Mercato beta aperto'
      : 'Mercato beta chiuso',
    // Descrizione della PROSSIMA riapertura, l'unico campo che la UI cita nei
    // messaggi di mercato chiuso. Se manca, il client usa un testo neutro
    // invece di inventare un mese.
    riaperturaSessione: 'la sessione di riparazione di gennaio',
  };

  return {
    name,
    signature: `${name}:${definition.stato}:${definition.deadlineMinutes}`,
    marketOpen: definition.marketOpen,
    stato: definition.stato,
    deadline: new Date(deadline),
    market,
    target,
    history,
  };
}

module.exports = {
  accountEmails,
  selectRoster,
  selectLineup,
  buildAccountDocuments,
  buildCalculatedFixtures,
  buildScenario,
};
