const test = require('node:test');
const assert = require('node:assert/strict');

const {
  accountEmails,
  selectRoster,
  selectLineup,
  buildAccountDocuments,
  buildCalculatedFixtures,
  buildScenario,
} = require('./fixture_model.js');

function syntheticPlayers() {
  const players = [];
  for (const [categoria, count] of [[1, 5], [2, 9], [3, 12], [4, 7]]) {
    for (let index = 0; index < count; index += 1) {
      players.push({
        id: `c${categoria}-${String(index).padStart(2, '0')}`,
        categoria,
        prezzo: 8 + index,
        rank: count - index,
        isActive: true,
      });
    }
  }
  return players.reverse();
}

function countsByCategory(players) {
  return players.reduce((counts, player) => {
    counts[player.categoria] = (counts[player.categoria] ?? 0) + 1;
    return counts;
  }, {});
}

test('selectRoster deterministically selects the cheapest canonical 3/7/10/5 roster', () => {
  const players = syntheticPlayers();
  const roster = selectRoster(players);

  assert.equal(roster.length, 25);
  assert.equal(new Set(roster.map(({id}) => id)).size, 25);
  assert.deepEqual(countsByCategory(roster), {1: 3, 2: 7, 3: 10, 4: 5});
  assert.ok(roster.reduce((sum, {prezzo}) => sum + prezzo, 0) <= 350);
  assert.deepEqual(roster, selectRoster([...players].reverse()));
});

test('selectRoster breaks price ties by rank then id', () => {
  const players = syntheticPlayers();
  players.push(
    {id: 'tie-z', categoria: 1, prezzo: 1, rank: 2, isActive: true},
    {id: 'tie-b', categoria: 1, prezzo: 1, rank: 1, isActive: true},
    {id: 'tie-a', categoria: 1, prezzo: 1, rank: 1, isActive: true},
  );

  assert.deepEqual(
    selectRoster(players).filter(({categoria}) => categoria === 1).map(({id}) => id),
    ['tie-a', 'tie-b', 'tie-z'],
  );
});

test('selectRoster excludes cheaper players disabled through the isActive schema field', () => {
  const players = syntheticPlayers();
  players.push({
    id: 'inactive-cheapest',
    categoria: 1,
    prezzo: 0,
    rank: 0,
    isActive: false,
  });

  assert.equal(selectRoster(players).some(({id}) => id === 'inactive-cheapest'), false);
});

test('accountEmails cannot be mutated by consumers', () => {
  assert.equal(Object.isFrozen(accountEmails), true);
});

test('selectRoster rejects insufficient, duplicate, malformed, and over-budget inventory', () => {
  assert.throws(
    () => selectRoster(syntheticPlayers().filter(({categoria}) => categoria !== 4)),
    /cannot satisfy 3\/7\/10\/5/i,
  );

  const duplicate = syntheticPlayers();
  duplicate[1] = {...duplicate[1], id: duplicate[0].id};
  assert.throws(() => selectRoster(duplicate), /distinct player ids/i);

  const malformed = syntheticPlayers();
  malformed[0] = {...malformed[0], prezzo: Number.NaN};
  assert.throws(() => selectRoster(malformed), /invalid player inventory/i);

  const expensive = syntheticPlayers().map((player) => ({...player, prezzo: 20}));
  assert.throws(() => selectRoster(expensive), /exceeds 350 credits/i);
});

test('selectLineup returns 11 valid starters and five distinct disjoint bench players', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const byId = new Map(roster.map((player) => [player.id, player]));

  assert.equal(lineup.titolari.length, 11);
  assert.equal(lineup.panchina.length, 5);
  assert.equal(new Set([...lineup.titolari, ...lineup.panchina]).size, 16);
  assert.equal(
    lineup.titolari.filter((id) => byId.get(id).categoria <= 2).length,
    5,
  );
  assert.equal(
    lineup.titolari.filter((id) => byId.get(id).categoria >= 3).length,
    6,
  );
});

test('buildCalculatedFixtures rejects duplicate or overlapping lineup slots', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const accounts = buildAccountDocuments({
    uids: accountEmails.map((_, index) => `uid-${index + 1}`),
    roster,
    lineup,
  });
  const now = new Date('2026-07-18T10:00:00.000Z');

  assert.throws(
    () => buildCalculatedFixtures({
      accounts,
      lineup: {...lineup, titolari: lineup.titolari.map((id, index) => index === 1 ? lineup.titolari[0] : id)},
      now,
    }),
    /distinct.*disjoint/i,
  );
  assert.throws(
    () => buildCalculatedFixtures({
      accounts,
      lineup: {...lineup, panchina: [lineup.titolari[0], ...lineup.panchina.slice(1)]},
      now,
    }),
    /distinct.*disjoint/i,
  );
});

test('buildCalculatedFixtures rejects duplicate UIDs and missing public account fields', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const accounts = buildAccountDocuments({
    uids: accountEmails.map((_, index) => `uid-${index + 1}`),
    roster,
    lineup,
  });
  const now = new Date('2026-07-18T10:00:00.000Z');
  const duplicateUid = accounts.map((account, index) => index === 1
    ? {...account, uid: accounts[0].uid}
    : account);
  const missingTeamName = accounts.map((account, index) => index === 5
    ? {...account, teamName: ''}
    : account);

  assert.throws(
    () => buildCalculatedFixtures({accounts: duplicateUid, lineup, now}),
    /fixture accounts/i,
  );
  assert.throws(
    () => buildCalculatedFixtures({accounts: missingTeamName, lineup, now}),
    /fixture accounts/i,
  );
});

test('buildAccountDocuments encodes the permanent eight-account matrix', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const accounts = buildAccountDocuments({
    uids: accountEmails.map((_, index) => `uid-${index + 1}`),
    roster,
    lineup,
  });

  assert.deepEqual(accounts.map(({email}) => email), accountEmails);
  assert.deepEqual(accounts.map(({hasSeenOnboarding}) => hasSeenOnboarding),
    [false, true, true, true, true, true, true, true]);
  assert.deepEqual(accounts.map(({roster: ids}) => ids.length), [0, 0, 5, 25, 25, 25, 25, 25]);
  assert.deepEqual(accounts.map(({rosterCompletato}) => rosterCompletato),
    [false, false, false, true, true, true, true, true]);
  assert.deepEqual(accounts.map(({currentLineup}) => currentLineup !== null),
    [false, false, false, false, true, true, false, true]);
  assert.deepEqual(accounts.map(({entitlement}) => entitlement?.status ?? null),
    [null, null, null, null, null, 'active', null, null]);
  assert.equal(accounts[2].rosterCompletato, false);
  assert.deepEqual(accounts[2].roster, roster.slice(0, 5).map(({id}) => id));
});

test('buildAccountDocuments rejects non-canonical rosters before emitting accounts', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const uids = accountEmails.map((_, index) => `uid-${index + 1}`);
  const duplicateRoster = roster.map((player, index) => index === 1 ? roster[0] : player);
  const wrongCategories = roster.map((player, index) => index === 0
    ? {...player, categoria: 2}
    : player);
  const overBudget = roster.map((player) => ({...player, prezzo: 20}));

  assert.throws(
    () => buildAccountDocuments({uids, roster: duplicateRoster, lineup}),
    /canonical.*roster/i,
  );
  assert.throws(
    () => buildAccountDocuments({uids, roster: wrongCategories, lineup}),
    /canonical.*roster/i,
  );
  assert.throws(
    () => buildAccountDocuments({uids, roster: overBudget, lineup}),
    /canonical.*roster/i,
  );
});

test('buildAccountDocuments rejects lineup IDs outside the roster and wrong composition', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const uids = accountEmails.map((_, index) => `uid-${index + 1}`);
  const external = {
    ...lineup,
    panchina: ['external-player', ...lineup.panchina.slice(1)],
  };
  const wrongStarters = [
    ...roster.filter(({categoria}) => categoria <= 2).slice(0, 4).map(({id}) => id),
    ...roster.filter(({categoria}) => categoria >= 3).slice(0, 7).map(({id}) => id),
  ];
  const wrongStarterIds = new Set(wrongStarters);
  const wrongComposition = {
    titolari: wrongStarters,
    panchina: roster.filter(({id}) => !wrongStarterIds.has(id)).slice(0, 5).map(({id}) => id),
  };

  assert.throws(
    () => buildAccountDocuments({uids, roster, lineup: external}),
    /lineup.*roster/i,
  );
  assert.throws(
    () => buildAccountDocuments({uids, roster, lineup: wrongComposition}),
    /lineup.*composition/i,
  );
  assert.throws(
    () => buildAccountDocuments({uids: ['', ...uids.slice(1)], roster, lineup}),
    /fixture uid/i,
  );
});

test('buildCalculatedFixtures creates authoritative slots, a substitution, results, and office score', () => {
  const roster = selectRoster(syntheticPlayers());
  const lineup = selectLineup(roster);
  const accounts = buildAccountDocuments({
    uids: accountEmails.map((_, index) => `uid-${index + 1}`),
    roster,
    lineup,
  });
  const now = new Date('2026-07-18T10:00:00.000Z');
  const fixtures = buildCalculatedFixtures({accounts, lineup, now});
  const detailed = fixtures.scores.find(({uid}) => uid === 'uid-6');
  const office = fixtures.scores.find(({uid}) => uid === 'uid-7');

  assert.equal(fixtures.scores.length, 2);
  assert.equal(detailed.dettaglio.length, 11);
  assert.deepEqual(new Set(detailed.dettaglio.map(({titolareId}) => titolareId)),
    new Set(lineup.titolari));
  assert.equal(detailed.dettaglio.filter(({sostituito}) => sostituito).length, 1);
  assert.ok(lineup.panchina.includes(detailed.dettaglio.find(({sostituito}) => sostituito).playerId));
  assert.equal(detailed.punti, detailed.punteggioFinale);
  assert.equal(accounts[5].punteggioTotale, detailed.punteggioFinale);
  assert.deepEqual(office.dettaglio, []);
  assert.equal(office.ufficio, true);
  assert.equal(office.punteggioFinale, 44);
  assert.deepEqual(new Set(fixtures.results.map(({playerId}) => playerId)),
    new Set([...lineup.titolari, ...lineup.panchina]));
  const resultsById = new Map(fixtures.results.map((result) => [result.playerId, result]));
  for (const slot of detailed.dettaglio) {
    assert.equal(resultsById.get(slot.playerId).votoFinale, slot.votoFinale);
  }
  assert.deepEqual(resultsById.get(lineup.titolari[0]), {
    playerId: lineup.titolari[0],
    votoBase: 0,
    bonus: 0,
    malus: 0,
    votoFinale: 0,
    presente: false,
  });
  assert.equal(fixtures.leaderboardEntries.length, 2);
  assert.equal(
    fixtures.calcolatoAt.toISOString(),
    buildScenario('open', now).history.calcolatoAt.toISOString(),
  );
  assert.deepEqual(fixtures.leaderboardEntries.map(({rank}) => rank), [1, 2]);
});

test('buildScenario makes all five calendar states mechanically distinguishable', () => {
  const now = new Date('2026-07-18T10:00:00.000Z');
  const scenarios = Object.fromEntries(
    ['open', 'scheduled', 'deadline-expired', 'closed', 'calculated']
      .map((name) => [name, buildScenario(name, now)]),
  );

  assert.equal(scenarios.open.market.isMercatoAperto, true);
  assert.equal(scenarios.open.target.stato, 'aperta');
  assert.ok(scenarios.open.target.deadline > now);
  assert.equal(scenarios.scheduled.target.stato, 'programmata');
  assert.ok(scenarios.scheduled.target.deadline > now);
  assert.equal(scenarios['deadline-expired'].target.stato, 'aperta');
  assert.ok(scenarios['deadline-expired'].target.deadline < now);
  assert.equal(scenarios.closed.target.stato, 'chiusa');
  assert.ok(scenarios.closed.target.deadline < now);
  assert.equal(scenarios.calculated.history.stato, 'calcolata');
  assert.equal(scenarios.calculated.target.stato, 'programmata');
  for (const scenario of Object.values(scenarios)) {
    assert.equal(
      scenario.target.dataInizio.getTime() - scenario.target.deadline.getTime(),
      15 * 60_000,
    );
    assert.ok(scenario.target.dataFine > scenario.target.dataInizio);
  }
  assert.equal(new Set(Object.values(scenarios).map(({signature}) => signature)).size, 5);
  assert.throws(() => buildScenario('production', now), /unsupported scenario/i);
});

test('date outputs do not alias the input or each other', () => {
  const now = new Date('2026-07-18T10:00:00.000Z');
  const originalNow = now.getTime();
  const scenario = buildScenario('open', now);
  const marketClose = scenario.market.chiusuraAt.getTime();

  scenario.target.deadline.setUTCFullYear(2030);

  assert.equal(now.getTime(), originalNow);
  assert.equal(scenario.market.chiusuraAt.getTime(), marketClose);
  assert.notEqual(scenario.deadline, scenario.target.deadline);
  assert.notEqual(scenario.market.chiusuraAt, scenario.target.deadline);
});
