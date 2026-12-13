'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const ouvrir = dataDir => M.ouvrir({
  dataDir, journal: true, savePolicy: 'mois', seed: 4242, testVm: true, leanModel: true, deferredCommits: true,
});
const historique = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.history)'));
// Effets des rencontres rejouées (blessures, fatigue, forme des effectifs) : empreinte des clubs.
const clubs = jeu => require('node:crypto').createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S.clubs)')).digest('hex');

// Réglage sous lequel la clôture crée chaque affiche de la compétition du direct (CDMultiplex.official), selon la ligne
// rejouée : neuve (version 1) ou écrite avant le lot / par main (sans version), avec ou sans déroulé gardé. Il suit la
// ligne, pas le direct : chaque affiche prend ensuite la marque de sa propre rencontre (world-career.cjs).
function versionsDeCloture(jeu) {
  return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const own = CDWorldCareer.userFixture(S);
    const f = CDWorldCareer.fixtures(S).find(x => x.competitionId === own.competitionId && x.id !== own.id && !S.history.some(r => r.fixtureId === x.id));
    const garde = S.worldMode.multiplex;
    const vue = (ligne, deroule) => {
      let v = 'non jouée';
      if (deroule) S.worldMode.multiplex = { key: [S.season, S.round, S.club, own.id].join('|'), results: { [f.id]: { temoin: true } } };
      else delete S.worldMode.multiplex;
      avecVersionRenvoiScore(ligne, () => CDMultiplex.official(S, f, () => { v = versionRenvoiScoreCreation ?? null; return {}; }));
      return v;
    };
    const direct = S.live.renvoiScoreVersion, r = {
      neuveDirect: vue(1, false), neuveDeroule: vue(1, true), ancienneDirect: vue(undefined, false), ancienneDeroule: vue(undefined, true),
    };
    delete S.live.renvoiScoreVersion; r.neuveAncienDirect = vue(1, false); S.live.renvoiScoreVersion = direct;
    if (garde === undefined) delete S.worldMode.multiplex; else S.worldMode.multiplex = garde;
    return r;
  })())`));
}

// Match délégué avec le lot (direct gardé en version 1 jusqu'à la clôture), sauvegarde ; puis la clôture du dimanche
// jouée par main (aucun supplément au renvoi, lignes du journal sans version), coupure avant la sauvegarde complète.
function clotureParMain(partie, coupure) {
  const jeu = ouvrir(partie);
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    assert.equal(jeu.bridge.vm.run('S.live?.renvoiScoreVersion'), 1, 'direct du lot gardé jusqu’à la clôture');
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  const source = path.join(partie, 'PrototypeGodot'), copie = path.join(coupure, 'PrototypeGodot');
  fs.mkdirSync(copie, { recursive: true });
  fs.copyFileSync(path.join(source, 'donnees.json'), path.join(copie, 'donnees.json'));

  // Carrière rouverte (aucun déroulé en mémoire) : réglage des affiches de la journée selon la ligne qui la clôt.
  const main = ouvrir(partie);
  try {
    let model = main.call('snapshot');
    assert.deepEqual(versionsDeCloture(main), {
      neuveDirect: 1, neuveDeroule: 1, neuveAncienDirect: 1, ancienneDirect: null, ancienneDeroule: null,
    });

    // Moteur de main : pas de supplément au renvoi après des points, même pour un direct marqué.
    main.bridge.vm.run('RENVOIS_SCORE.reprise = 0');
    for (let jour = 0; jour < 2; jour++) model = main.call('advance_day', { fromDate: model.meta.calendarToday });
    main.regler(model);
    const attendu = historique(main);
    assert.ok(attendu.length > 66, 'la journée est close');

    const [entete, ...actions] = fs.readFileSync(path.join(source, FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
    assert.ok(actions.length >= 2);
    const deMain = actions.map(({ renvoiScoreVersion, ...a }) => a);
    fs.writeFileSync(path.join(copie, FILE), [entete, ...deMain].map(l => JSON.stringify(l)).join('\n') + '\n');
    return { attendu, total: actions.length, empreinte: clubs(main), graine: main.bridge.vm.seed() };
  } finally { main.bridge.close(); }
}

test('Une clôture écrite par main se rejoue avec l’ancien renvoi, même si le direct conservé porte la version 1', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-main-direct-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const coupure = path.join(racine, 'coupure');
  const { attendu, total, empreinte, graine } = clotureParMain(path.join(racine, 'partie'), coupure);
  const relu = ouvrir(coupure);
  try {
    const notice = relu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total], [total, total], notice.text);
    const obtenu = historique(relu);
    assert.deepEqual(obtenu.slice(66).map(r => [r.fixtureId, r.score]), attendu.slice(66).map(r => [r.fixtureId, r.score]));
    assert.deepEqual(obtenu, attendu);
    assert.equal(relu.bridge.vm.seed(), graine);
    assert.equal(clubs(relu), empreinte, 'effets des rencontres rejouées identiques à main');
    t.diagnostic(`${notice.replayed}/${notice.total} actions de main reprises, ${obtenu.length} résultats identiques.`);
  } finally { relu.bridge.close(); }
});
