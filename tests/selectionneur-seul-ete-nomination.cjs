'use strict';
// Sélectionneur issu d'un club, nommé en plein été (lot B, 07/12/2026 ; décision de Léo du 05/12 : « il les joue »).
//   1. Club 102 créé au 13/07 (marqueur « ouverture », sélections au 17/08), avance au 15/07, prend la sélection des USA :
//      la carrière internationale est retirée au 15/07 (même graine), les rencontres du 04/07 et du 11/07 sont identiques à
//      celles de la création, le match des USA du 18/07 est à jouer (feuille confiée au staff, apparitions) ; mandat et
//      courrier de nomination datés du 15/07 ; date des sélections = date du jeu, marqueur « avant-saison ».
//   2. Double poste (club + sélection) : aucune reconstruction, sélections au 17/08, marqueur inchangé.
//   3. Poste pris le 17/08 ou après : comportement inchangé (aucune avant-saison, mandat daté du jour).
//   4. Ancienne partie (avant-saison sans marqueur) : nomination comme avant, sélections au 17/08.
//   5. Sélectionneur seul avec un départ choisi (« start », API) : comme avant le lot A (ni avant-saison ni marqueur ;
//      « veille » : départ à la veille de la 1re journée ; « club » : sélections au 17/08, match du 18/07 non sauté en silence).
//   6. Nomination au 15/07, deux jours joués, coupure brutale : la reprise rejoue le journal à l’identique.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');

const FIXTURES = model => model.international.editions.flatMap(edition => edition.fixtures || []);
const USA = fixture => fixture.homeId === 'USA' || fixture.awayId === 'USA';
const etat = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national)'));
const marqueur = jeu => jeu.bridge.vm.run('S.preseason?S.preseason.calendrierInternational??null:"absent"');
const initial = (date, seed) => require('../native/engine/international-career.cjs')
  .createInternationalCareer(competitions, callups, { players: {}, nations: {} }).initial(date, seed);

function avancer(jeu, model, jusque) {
  for (let n = 0; n < 40 && model.meta.calendarToday < jusque; n++) {
    const r = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
    assert.equal(r.ok, true, model.meta.calendarToday + ' : ' + r.error);
    model = jeu.regler(r.model);
  }
  return model;
}
const club = jeu => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));

test('club au 13/07, nommé sélectionneur des USA le 15/07 : carrière internationale au jour du jeu, match du 18/07 joué', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = club(jeu);
    assert.equal(model.meta.calendarToday, '2026-07-13');
    assert.equal(marqueur(jeu), 'ouverture', 'club neuf : marqueur « ouverture »');
    const avant = etat(jeu);
    assert.equal(avant.career.date, '2026-08-17', 'club : sélections à l’ouverture');
    model = avancer(jeu, model, '2026-07-15');
    assert.equal(model.meta.calendarToday, '2026-07-15');
    assert.equal(etat(jeu).career.date, '2026-08-17', 'elles n’avancent pas pendant l’avant-saison du club');

    model = jeu.call('national_take_job', { role: 'nation', nation: 'USA', confirmed: true });
    assert.equal(model.international.role, 'nation');
    assert.equal(model.meta.calendarToday, '2026-07-15', 'la date du jeu ne bouge pas');
    const apres = etat(jeu);
    assert.equal(apres.career.date, '2026-07-15', 'date des sélections = date du jeu');
    assert.equal(marqueur(jeu), 'avant-saison');
    assert.equal(apres.role.since, '2026-07-15', 'mandat daté du 15/07');
    assert.deepEqual(apres.role.history, [{ club: true, nation: null, since: '2026-07-15' }]);
    const nomination = apres.mail.find(mail => mail.id.startsWith('national-job/'));
    assert.equal(nomination?.date, '2026-07-15', 'courrier de nomination daté du 15/07');
    assert.equal(nomination.id, 'national-job/2026-07-15/0/USA');
    assert.ok(apres.mail.every(mail => mail.date <= '2026-07-15'), 'aucun courrier daté après le jour');

    // Rencontres d'avant le 15/07 : mêmes tirages qu'à la création (initial au 13/07 et au 17/08, même graine).
    const seed = apres.career.seed;
    assert.equal(seed, avant.career.seed, 'même graine');
    const tirage = initial('2026-07-15', seed);
    assert.deepEqual(apres.career.results, tirage.results, 'résultats = initial(15/07, graine)');
    assert.equal(apres.career.historyBefore, '2026-07-15', 'historique jusqu’au 15/07');
    assert.deepEqual(apres.career.rankings, tirage.rankings);
    const usa = FIXTURES(model).filter(USA);
    const creation = initial('2026-07-13', seed), ouverture = initial('2026-08-17', seed);
    const resultat = (state, id) => Object.values(state.results).map(year => year?.[id]).find(Boolean) ?? null;
    for (const jour of ['2026-07-04', '2026-07-11']) {
      const f = usa.find(row => row.date === jour);
      assert.ok(f?.result, 'USA ' + jour + ' : tirée');
      assert.deepEqual(resultat(apres.career, f.id), resultat(creation, f.id), 'USA ' + jour + ' : identique à la création');
      assert.deepEqual(resultat(apres.career, f.id), resultat(ouverture, f.id), 'USA ' + jour + ' : identique au club');
    }
    assert.equal(apres.career.appearances.length, 0, 'historique sans apparition');
    const match = usa.find(row => row.date === '2026-07-18');
    assert.ok(match && match.result === null, 'le match des USA du 18/07 attend son tour');

    // Continuer : arrêt le 18/07 ; la feuille se confie au staff, le match se joue.
    const suite = jeu.brut('advance_until_event', { fromDate: '2026-07-15' });
    assert.equal(suite.ok, true, suite.error);
    model = suite.model;
    assert.equal(model.meta.calendarToday, '2026-07-18');
    assert.equal(etat(jeu).career.date, '2026-07-18');
    assert.equal(model.international.currentManagedFixture?.id, match.id);
    assert.equal(model.meta.calendarCadence?.canAdvance, false, 'jour de match : pas de jour suivant');
    assert.equal(jeu.brut('advance_day', { fromDate: '2026-07-18' }).ok, false, 'on ne saute pas le match du 18/07');
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    assert.equal(model.international.feuille.mode, 'vides', 'la feuille se confie au staff dès le 18/07');
    assert.equal(model.international.feuille.complete, true);
    model = jeu.call('national_play_match', { fromDate: '2026-07-18', fixtureId: match.id });
    assert.ok(FIXTURES(model).find(f => f.id === match.id).result, 'résultat du 18/07 enregistré');
    assert.ok(etat(jeu).career.appearances.length > 0, 'apparitions enregistrées');
    const lendemain = jeu.brut('advance_day', { fromDate: '2026-07-18' });
    assert.equal(lendemain.ok, true, lendemain.error);
    assert.equal(lendemain.model.meta.calendarToday, '2026-07-19');
    assert.equal(etat(jeu).career.date, '2026-07-19', 'les sélections suivent le jour du jeu');
  } finally { jeu.fermer(); }
});

test('double poste au 15/07 : aucune reconstruction, sélections au 17/08', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = avancer(jeu, club(jeu), '2026-07-15');
    const avant = etat(jeu);
    model = jeu.call('national_take_job', { role: 'dual', nation: 'USA', confirmed: true });
    assert.equal(model.international.role, 'dual');
    const apres = etat(jeu);
    assert.equal(apres.career.date, '2026-08-17', 'date des sélections inchangée');
    assert.deepEqual(apres.career, avant.career, 'carrière internationale inchangée');
    assert.equal(apres.role.since, '2026-08-17');
    assert.equal(marqueur(jeu), 'ouverture');
    avancer(jeu, model, '2026-07-17');
    assert.equal(etat(jeu).career.date, '2026-08-17', 'elles n’avancent pas pendant l’avant-saison');
  } finally { jeu.fermer(); }
});

test('poste pris le 17/08 : comportement inchangé', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = jeu.regler(jeu.call('preseason_advance', { fromDate: club(jeu).meta.calendarToday, until: 'saison' }));
    assert.equal(model.meta.calendarToday, '2026-08-17');
    assert.equal(jeu.bridge.vm.run('S.preseason===undefined'), true);
    const avant = etat(jeu);
    model = jeu.call('national_take_job', { role: 'nation', nation: 'USA', confirmed: true });
    const apres = etat(jeu);
    assert.equal(apres.career.date, '2026-08-17');
    assert.equal(apres.career.seed, avant.career.seed);
    assert.deepEqual(apres.career.results, avant.career.results, 'aucun nouveau tirage');
    assert.equal(apres.role.since, '2026-08-17');
    assert.deepEqual(apres.role.history, [{ club: true, nation: null, since: '2026-08-17' }]);
  } finally { jeu.fermer(); }
});

test('ancienne partie sans marqueur : nomination comme avant, sélections au 17/08', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = club(jeu);
    jeu.bridge.vm.run('delete S.preseason.calendrierInternational');
    model = avancer(jeu, model, '2026-07-15');
    const avant = etat(jeu);
    model = jeu.call('national_take_job', { role: 'nation', nation: 'USA', confirmed: true });
    const apres = etat(jeu);
    assert.equal(apres.career.date, '2026-08-17');
    assert.deepEqual(apres.career, avant.career, 'aucune reconstruction');
    assert.equal(apres.role.since, '2026-08-17');
    assert.equal(marqueur(jeu), null);
    assert.equal(model.meta.calendarToday, '2026-07-15');
  } finally { jeu.fermer(); }
});

test('sélectionneur seul avec un départ choisi : comme avant le lot A', { timeout: 900000 }, () => {
  for (const [start, attendu] of [['veille', '2026-09-05'], ['club', '2026-08-17']]) {
    const jeu = M.ouvrir({ seed: 4242, testVm: true });
    try {
      const r = jeu.brut('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'USA', start });
      assert.equal(r.ok, true, start + ' : ' + r.error);
      assert.equal(r.model.meta.calendarToday, attendu, start + ' : date de départ d’avant le lot A');
      assert.equal(marqueur(jeu), 'absent', start + ' : ni avant-saison ni marqueur');
      assert.equal(etat(jeu).career.date, attendu, start + ' : sélections à la date du jeu');
    } finally { jeu.fermer(); }
  }
});

test('nomination au 15/07 puis coupure brutale : reprise identique (journal rejoué, même graine)', { timeout: 900000 }, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), crypto = require('node:crypto');
  const sha = text => crypto.createHash('sha256').update(text).digest('hex');
  const ouvrir = dataDir => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, journal: true, deferredCommits: true, savePolicy: 'mois' });
  const empreinte = jeu => ({ etat: jeu.call('export', { proof: true }).meta.exportRoundTripSha256,
    national: sha(jeu.bridge.vm.run('JSON.stringify(S.national)')), avantSaison: jeu.bridge.vm.run('JSON.stringify(S.preseason??null)') });
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ete-nomination-'));
  const partie = path.join(base, 'partie'), coupure = path.join(base, 'coupure');
  try {
    const jeu = ouvrir(partie);
    let avant;
    try {
      let model = avancer(jeu, club(jeu), '2026-07-15');
      model = jeu.call('national_take_job', { role: 'nation', nation: 'USA', confirmed: true });
      model = avancer(jeu, model, '2026-07-17');
      assert.equal(etat(jeu).career.date, '2026-07-17');
      fs.cpSync(partie, coupure, { recursive: true });
      fs.rmSync(path.join(coupure, 'PrototypeGodot', 'profil.lock'), { force: true });
      avant = empreinte(jeu);
    } finally { jeu.bridge.close(); }
    const reprise = ouvrir(coupure);
    try {
      const model = reprise.call('snapshot');
      assert.ok(model.meta.autosave.notice?.replayed >= 2 && model.meta.autosave.notice.replayed === model.meta.autosave.notice.total, 'le journal est rejoué en entier');
      assert.equal(model.meta.autosave.notice?.alert, false, 'chaque ligne rejouée retrouve la graine notée');
      assert.deepEqual(empreinte(reprise), avant, 'état et sélections identiques');
      assert.equal(model.meta.calendarToday, '2026-07-17');
      assert.equal(etat(reprise).career.date, '2026-07-17');
    } finally { reprise.bridge.close(); }
  } finally { fs.rmSync(base, { recursive: true, force: true }); }
});
