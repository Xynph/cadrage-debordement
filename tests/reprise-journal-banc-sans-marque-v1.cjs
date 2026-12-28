'use strict';
// Journal dont les lignes n'ont pas la marque `banc` (comme un journal d'avant le lot, ou celui que
// match-renvoi-journal-ancien.cjs réduit aux champs d'origine) mais dont les résultats ont été notés en banc v1, sur un
// profil sauvegardé par le moteur actuel. La graine notée départage (native/engine/worker.cjs, resumeJournal) : les
// rencontres déjà au calendrier gardent leur version du banc, toutes les actions sont reprises et les résultats sont
// identiques. Le démarquage (ancien banc pour un journal du jeu de base) reste pour reprise-journal-banc-mele.cjs et
// reprise-journal-banc-non-marque.cjs.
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
const versionsBanc = jeu => JSON.parse(jeu.bridge.vm.run(
  'JSON.stringify(S.worldMode.fixtures.filter(f => f.bancVersion !== undefined).map(f => f.id))'));

test('Lignes sans marque `banc` notées en banc v1 : toutes reprises, rencontres du calendrier en banc v1', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-sans-marque-v1-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  let attendu, marquees, total;
  const jeu = ouvrir(partie);
  try {
    // Lignes sans marque : le carton va à un joueur tiré au hasard, comme avant « attributionMatch » (22/12/2026), qui
    // change le joueur exclu et donc la suite du match.
    jeu.bridge.vm.run('globalThis.nativeAncienAttribution = true');
    // Ni les renvois et cartons des matchs plus réalistes (realismeMatchs, 25/12/2026).
    jeu.bridge.vm.run('globalThis.nativeAncienRealisme = true');
    // Ni les mêlées et touches finies par une pénalité pour soi comptées gagnées (conqueteObtenue, 28/12/2026).
    jeu.bridge.vm.run('globalThis.nativeAncienConqueteObtenue = true');
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    jeu.call('save');
    marquees = versionsBanc(jeu);
    assert.ok(marquees.length > 0, 'rencontres du calendrier en banc v1');
    // Samedi après le match du club et dimanche : les rencontres de l'IA se jouent en banc v1.
    for (let jour = 0; jour < 2; jour++) model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    jeu.regler(model);
    attendu = historique(jeu);
    const source = path.join(partie, 'PrototypeGodot');
    const [entete, ...actions] = fs.readFileSync(path.join(source, FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
    total = actions.length;
    assert.ok(total >= 2 && actions.every(a => a.banc === 1), 'journal du moteur actuel, marqué');
    const copie = path.join(coupure, 'PrototypeGodot');
    fs.mkdirSync(copie, { recursive: true });
    fs.copyFileSync(path.join(source, 'donnees.json'), path.join(copie, 'donnees.json'));
    // Lignes réduites aux champs d’origine, comme match-renvoi-journal-ancien.cjs ; la version du renvoi reste (autre lot).
    const sansMarque = actions.map(({ c, p, k, s, e, w, renvoiScoreVersion }) => ({ c, p, k, s, e, w, renvoiScoreVersion }));
    fs.writeFileSync(path.join(copie, FILE), [entete, ...sansMarque].map(l => JSON.stringify(l)).join('\n') + '\n');
  } finally { jeu.bridge.close(); }

  const relu = ouvrir(coupure);
  try {
    const notice = relu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total], [total, total], notice.text);
    assert.equal(notice.alert, false);
    assert.deepEqual(historique(relu), attendu);
    const gardees = versionsBanc(relu);
    const presentes = JSON.parse(relu.bridge.vm.run('JSON.stringify(S.worldMode.fixtures.map(f => f.id))'));
    const encore = marquees.filter(id => presentes.includes(id));
    assert.ok(encore.length > 0, 'des rencontres marquées sont encore au calendrier');
    assert.deepEqual(encore.filter(id => !gardees.includes(id)), [], 'rencontres du calendrier toujours en banc v1');
    t.diagnostic(`${total}/${total} actions reprises, ${gardees.length} rencontres en banc v1.`);
  } finally { relu.bridge.close(); }
});
