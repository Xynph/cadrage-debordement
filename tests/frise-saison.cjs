'use strict';
// Frise de la saison (bandeau du Bureau) : lecture seule du modèle (native/engine/frise-saison.cjs).
// V/N/D par journée, prochain match, phases de la ligue, fenêtre du mercato, contrats échus au 1er juillet ;
// une carrière rechargée (modèle relu en JSON) redonne la même frise.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const F = require('../native/engine/frise-saison.cjs');

const club = (id, abbr) => ({ id, abbr, name: abbr + ' XV' });
const match = (n, date, dom, ext, extra = {}) => ({ id: 'elite:2026:league:' + n, date, phase: 'league', competitionId: 'elite', competitionRound: n, home: dom, away: ext, played: false, score: null, neutral: false, kickoffLocal: '21:05', ...extra });

function modele(extra = {}) {
  const moi = club(7, 'TRC'), a = club(1, 'BOR'), b = club(2, 'LAR'), c = club(3, 'PAU'), d = club(4, 'TLN');
  return {
    club: moi,
    meta: { mode: 'world', leagueId: 'elite', season: 1, seasonStartYear: 2026, calendarToday: '2027-01-15' },
    calendar: [
      match(0, '2026-09-05', moi, a, { played: true, score: [27, 14] }),   // V à domicile
      match(1, '2026-09-12', b, moi, { played: true, score: [20, 20] }),   // N
      match(2, '2026-09-19', moi, c, { played: true, score: [10, 21] }),   // D
      match(3, '2026-09-26', d, moi, { played: true, score: [12, 30] }),   // V à l'extérieur
      match(4, '2027-01-17', moi, a),
      match(5, '2027-01-24', b, moi),
    ],
    squad: [{ contractEnd: 1 }, { contractEnd: 1 }, { contractEnd: 2 }, { contractEnd: 3 }],
    leagues: [{ id: 'elite', bracket: { seeds: null, stages: [
      { phase: 'barrage', matches: [{ date: '2027-06-05', played: false }, { date: '2027-06-05', played: false }] },
      { phase: 'semi', matches: [{ date: '2027-06-12', played: false }, { date: '2027-06-12', played: false }] },
      { phase: 'final', matches: [{ date: '2027-06-19', played: false }] },
    ] } }],
    mutations: { interclub: { open: false, reopens: '2027-05-01' } },
    ...extra,
  };
}

test('journée jouée : V, N ou D du point de vue du manager, domicile comme extérieur', () => {
  const f = F.build(modele());
  assert.deepEqual(f.journees.map(j => j.etat), ['V', 'N', 'D', 'V', 'prochain', 'avenir']);
  assert.deepEqual(f.journees.map(j => j.n), [1, 2, 3, 4, 5, 6]);
});

test('prochain match : journée, adversaire, lieu, date et heure', () => {
  const p = F.build(modele()).prochain;
  assert.deepEqual(p, { libelle: 'J5', journee: 5, competitionId: 'elite', enLigue: true, adversaire: 'BOR', lieu: 'Domicile', date: '2027-01-17', heure: '21:05' });
});

test('phases : ordre du bracket de la ligue, la première non jouée est « courant » une fois la phase régulière close', () => {
  assert.deepEqual(F.build(modele()).phases.map(p => [p.libelle, p.etat]), [['Barrages', 'avenir'], ['Demi-finales', 'avenir'], ['Finale', 'avenir']]);
  const fini = modele();
  fini.calendar.forEach(f => { f.played = true; f.score = [10, 3]; });
  fini.leagues[0].bracket.stages[0].matches.forEach(m => { m.played = true; });
  assert.deepEqual(F.build(fini).phases.map(p => p.etat), ['joue', 'courant', 'avenir']);
});

test('phases : un club hors des qualifiés réels les voit toutes « hors »', () => {
  const m = modele();
  m.leagues[0].bracket.seeds = [1, 2, 3, 4, 5, 6];
  m.leagues[0].bracket.basis = 'qualified';
  assert.ok(F.build(m).phases.every(p => p.etat === 'hors'));
});

test('phases : une projection du classement du jour n’élimine jamais un club avant l’heure', () => {
  const m = modele();
  m.leagues[0].bracket.seeds = [1, 2, 3, 4, 5, 6];
  m.leagues[0].bracket.basis = 'projected';
  assert.ok(F.build(m).phases.every(p => p.etat !== 'hors'));
});

const coupe = (n, date, phase, extra = {}) => ({ id: 'champions:2026:' + phase + ':' + n, date, phase, competitionId: 'champions', competitionRound: n, label: 'champions · ' + phase, home: club(7, 'TRC'), away: club(9, 'EDI'), played: false, score: null, neutral: false, kickoffLocal: '16:00', ...extra });

test('semaine de coupe : le prochain match dit sa compétition, une pastille cernée de plus, aucune journée cernée', () => {
  const m = modele();
  m.calendar = [...m.calendar.slice(0, 4).map(f => ({ ...f })), coupe(0, '2026-10-18', 'pool'), ...m.calendar.slice(4)];
  const f = F.build(m);
  assert.equal(f.prochain.libelle, 'J1');
  assert.equal(f.prochain.enLigue, false);
  assert.equal(f.prochain.competitionId, 'champions');
  assert.deepEqual(f.autre, { competitionId: 'champions', libelle: 'J1', court: 'J1', date: '2026-10-18', memeLigue: false });
  assert.ok(f.journees.every(j => j.etat !== 'prochain'));
});

test('jamais un code interne de phase à l’écran : libellé du prochain match et phases', () => {
  const codes = ['pool', 'barrage', 'elimination', 'promotion', 'third-place', 'r16', 'round-of-16', 'quarter', 'quarter-final', 'semi', 'semi-final', 'final', 'bronze-final', 'placement', 'access'];
  for (const phase of codes) {
    for (const label of ['champions · ' + phase, undefined]) {
      const m = modele();
      m.calendar = [coupe(0, '2027-03-28', phase, { label })];
      const f = F.build(m);
      assert.ok(f.prochain.libelle, phase + ' : un mot est affiché');
      assert.doesNotMatch(f.prochain.libelle, /^[a-z0-9-]+$/, phase + ' : pas de code interne (« ' + f.prochain.libelle + ' »)');
      assert.doesNotMatch(f.autre.libelle, /^[a-z0-9-]+$/, phase);
    }
  }
  const m = modele();
  m.calendar = [coupe(2, '2027-03-28', 'r16')];
  assert.equal(F.build(m).prochain.libelle, 'Huitième de finale');
  for (const p of F.build(modele()).phases) assert.doesNotMatch(p.libelle, /^[a-z0-9-]+$/);
});

test('phase finale de la ligue : quand le prochain match est un barrage, c’est la pastille « Barrages » qui est cernée', () => {
  const m = modele();
  m.calendar.forEach(f => { f.played = true; f.score = [10, 3]; });
  m.calendar.push(match(26, '2027-06-05', club(7, 'TRC'), club(3, 'PAU'), { phase: 'barrage', competitionId: 'elite', label: 'Élite française · barrage' }));
  const f = F.build(m);
  assert.equal(f.prochain.enLigue, true);
  assert.equal(f.autre, null);
  assert.deepEqual(f.phases.map(p => p.etat), ['prochain', 'avenir', 'avenir']);
});

test('club battu en phase finale : la phase perdue reste jouée, toutes les suivantes passent « hors »', () => {
  const m = modele();
  m.calendar.forEach(f => { f.played = true; f.score = [10, 3]; });
  m.leagues[0].bracket = { basis: 'qualified', seeds: [7, 1, 2, 3, 4, 5], stages: [
    { phase: 'barrage', matches: [{ date: '2027-06-05', played: true }] },
    { phase: 'semi', matches: [{ date: '2027-06-12', played: true }, { date: '2027-06-12', played: true }] },
    { phase: 'final', matches: [{ date: '2027-06-19', played: false }] },
  ] };
  const moi = club(7, 'TRC');
  m.calendar.push(match(26, '2027-06-05', moi, club(3, 'PAU'), { phase: 'barrage', competitionId: 'elite', played: true, score: [24, 20], winner: 7 }));
  m.calendar.push(match(27, '2027-06-12', club(2, 'LAR'), moi, { phase: 'semi', competitionId: 'elite', played: true, score: [30, 29], winner: 2 }));
  assert.deepEqual(F.build(m).phases.map(p => p.etat), ['joue', 'perdu', 'hors']);
  // Tirs au but : score égal, le vainqueur nommé par le moteur fait foi.
  m.calendar[m.calendar.length - 1].score = [22, 22];
  assert.deepEqual(F.build(m).phases.map(p => p.etat), ['joue', 'perdu', 'hors']);
  m.calendar[m.calendar.length - 1].winner = 7;
  assert.deepEqual(F.build(m).phases.map(p => p.etat), ['joue', 'joue', 'courant']);
});

test('match de maintien, petite finale : jamais sans nom d’étape, une pastille cernée de plus', () => {
  for (const phase of ['relegation', 'relegation-playoff', 'maintien', 'third-place', 'promotion', 'access', 'inconnue']) {
    const m = modele();
    m.calendar = [match(0, '2027-05-29', club(7, 'TRC'), club(3, 'PAU'), { phase, competitionId: 'elite', label: 'Élite française · ' + phase })];
    const f = F.build(m);
    assert.ok(f.prochain.libelle && !/^[a-z0-9-]+$/.test(f.prochain.libelle), phase + ' : étape nommée (« ' + f.prochain.libelle + ' »)');
    assert.equal(f.prochain.enLigue, false, phase);
    assert.equal(f.autre.memeLigue, true, phase);
    assert.equal(f.autre.libelle, f.prochain.libelle, phase);
  }
});

test('amical à venir : aucune pastille cernée ; dès que le prochain match est officiel, l’entourage revient', () => {
  const m = modele();
  m.meta.calendarToday = '2027-01-10';
  m.amicaux = [{ id: 'amical:2027-01-12', date: '2027-01-12', played: false, label: 'Amical 1/2' }];
  const f = F.build(m);
  assert.equal(f.amical, true);
  assert.ok(f.journees.every(j => j.etat !== 'prochain'));
  assert.equal(f.prochain.libelle, 'J5', 'le prochain match officiel reste annoncé à gauche');
  m.amicaux[0].played = true;
  assert.equal(F.build(m).amical, false);
  assert.equal(F.build(m).journees.filter(j => j.etat === 'prochain').length, 1);
  m.amicaux[0].played = false;
  m.amicaux[0].date = '2027-01-20';  // après la prochaine rencontre officielle (17/01) : plus le prochain match
  assert.equal(F.build(m).amical, false);
});

test('pastille de coupe : forme courte pour chaque tour, jamais plus de 20 caractères ni un code interne', () => {
  const codes = ['pool', 'barrage', 'elimination', 'promotion', 'third-place', 'r16', 'round-of-16', 'quarter', 'quarter-final', 'semi', 'semi-final', 'final', 'bronze-final', 'placement', 'access', 'relegation', 'maintien'];
  for (const phase of codes) {
    const m = modele();
    m.calendar = [coupe(2, '2027-04-03', phase)];
    const { autre } = F.build(m);
    assert.ok(autre.court.length > 0 && autre.court.length <= 20, phase + ' : « ' + autre.court + ' »');
    assert.doesNotMatch(autre.court, /^[a-z0-9-]+$/, phase);
  }
});

test('barrage d’accession : la compétition se nomme seule, sans étape en double', () => {
  for (const competitionId of ['access', 'access-nationale', 'jlo-d1-d2']) {
    const m = modele();
    m.calendar = [coupe(0, '2027-06-05', 'access', { competitionId, label: 'Barrage d’accession · access' })];
    const f = F.build(m);
    assert.equal(f.autre.competitionId, competitionId);
    assert.equal(f.autre.court, '');
    assert.ok(f.prochain.libelle, 'le côté gauche garde son étape');
  }
});

test('quart, demi ou finale perdus : la phase prend l’aspect d’une défaite, les suivantes sont hors', () => {
  const ordre = ['quarter', 'semi', 'final'];
  for (let perdue = 0; perdue < ordre.length; perdue++) {
    const m = modele();
    m.calendar.forEach(f => { f.played = true; f.score = [10, 3]; });
    m.leagues[0].bracket = { basis: 'qualified', seeds: [7, 1, 2, 3, 4, 5, 6, 8], stages: ordre.map((phase, i) => ({ phase, matches: [{ date: '2027-06-0' + (i + 1), played: i <= perdue }] })) };
    const moi = club(7, 'TRC');
    ordre.slice(0, perdue + 1).forEach((phase, i) => {
      const gagne = i < perdue;
      m.calendar.push(match(30 + i, '2027-06-0' + (i + 1), moi, club(3, 'PAU'), { phase, competitionId: 'elite', played: true, score: gagne ? [20, 10] : [10, 20], winner: gagne ? 7 : 3 }));
    });
    const attendu = ordre.map((_, i) => i < perdue ? 'joue' : i === perdue ? 'perdu' : 'hors');
    assert.deepEqual(F.build(m).phases.map(p => p.etat), attendu, 'perdu en ' + ordre[perdue]);
  }
});

test('contrats : le nombre de joueurs dont le contrat s’achève à la fin de la saison, au 1er juillet', () => {
  assert.deepEqual(F.build(modele()).contrats, { date: '2027-07-01', nombre: 2 });
});

test('mercato : fermé, date de réouverture ; ouvert, date de fin de la période', () => {
  assert.deepEqual(F.build(modele()).mercato, { ouvert: false, date: '2027-05-01' });
  const m = modele({ mutations: { interclub: { open: true, reopens: null } } });
  m.meta.calendarToday = '2027-05-10';
  assert.deepEqual(F.build(m).mercato, { ouvert: true, date: '2027-06-30' });
});

test('hors carrière Monde : rien', () => {
  assert.equal(F.build({ club: { id: 1 }, meta: { mode: 'legacy' } }), null);
  assert.equal(F.build(null), null);
});

test('lecture seule : le modèle n’est pas modifié et la frise survit à un rechargement', () => {
  const m = modele();
  const avant = JSON.stringify(m);
  const f = F.build(m);
  assert.equal(JSON.stringify(m), avant);
  assert.deepEqual(F.build(JSON.parse(avant)), f);
});

test('carrière Monde réelle : frise au début de saison, puis V/N/D du match joué', { timeout: 300000 }, () => {
  const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    let model = creer(jeu, 29);
    assert.ok(model.frise, 'le modèle porte la frise');
    assert.equal(model.frise.journees.length, 30);
    assert.equal(model.frise.journees[0].etat, 'prochain');
    assert.equal(model.frise.prochain.libelle, 'J1');
    assert.equal(model.frise.contrats.nombre, model.squad.filter(p => p.contractEnd === model.meta.season).length);
    assert.ok(model.frise.phases.length >= 2, 'barrages / demi-finales / finale de la ligue');
    model = jouer(jeu, model, 1);
    const own = model.club.id;
    const f = model.calendar.filter(x => x.home.id === own || x.away.id === own).sort((a, b) => a.date < b.date ? -1 : 1)[0];
    assert.equal(f.played, true);
    const [pour, contre] = f.home.id === own ? f.score : [f.score[1], f.score[0]];
    assert.equal(model.frise.journees[0].etat, pour > contre ? 'V' : pour < contre ? 'D' : 'N');
    assert.equal(model.frise.journees[1].etat, 'prochain');
  } finally { jeu.fermer(); }
});

test('carrière Monde réelle avec amicaux programmés : aucune pastille cernée tant qu’un amical reste à jouer', { timeout: 600000 }, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const A = require('./helpers/amicaux.cjs');
  const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-frise-amicaux-'));
  const jeu = A.ouvrir(path.join(racine, 'partie'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [] });
    model = settleClubMeetings(model, jeu.call);
    assert.equal(model.frise.amical, false, 'avant le programme : rien d’amical');
    assert.equal(model.frise.journees.filter(j => j.etat === 'prochain').length, 1);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    assert.ok(model.amicaux.length > 0, 'amicaux programmés');
    assert.equal(model.frise.amical, true);
    assert.equal(model.frise.journees.filter(j => j.etat === 'prochain').length, 0);
    assert.ok(model.frise.prochain.enLigue, 'le prochain match officiel reste annoncé');
  } finally { jeu.fermer(); fs.rmSync(racine, { recursive: true, force: true }); }
});
