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

function enregistrerAncienneJournee(partie, coupure) {
  const jeu = ouvrir(partie);
  try {
    // Témoin d'avant le lot : aucune rencontre mise au calendrier ni aucun match créé ne porte la version du renvoi.
    jeu.bridge.vm.run('versionRenvoiScoreCreation = undefined');
    // Ni la durée des blessures d'aujourd'hui (22/12/2026) : elle change les rendez-vous de la reprise, donc le nombre d'actions notées.
    jeu.bridge.vm.run('globalThis.nativeAncienBlessuresReelles = true');
    // Ni le carton donné au fautif nommé (attributionMatch, 22/12/2026) : il change le joueur exclu, donc la suite du match.
    jeu.bridge.vm.run('globalThis.nativeAncienAttribution = true');
    // Ni les matchs plus réalistes (realismeMatchs, 25/12/2026) : renvois et cartons d'avant.
    jeu.bridge.vm.run('globalThis.nativeAncienRealisme = true');
    // Ni les mêlées et touches finies par une pénalité pour soi comptées gagnées (conqueteObtenue, 28/12/2026).
    jeu.bridge.vm.run('globalThis.nativeAncienConqueteObtenue = true');
    // Ni le moral qui suit les résultats (moralResultats, 26/12/2026) : il change les matchs, donc le nombre d'actions notées.
    jeu.bridge.vm.run('globalThis.nativeAncienMoralResultats = true');
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    assert.equal(jeu.bridge.vm.run('S.history.length'), 66);
    jeu.call('save');

    // Samedi après le match du club, dimanche de clôture, puis les rendez-vous
    // de la reprise et les décisions de préparation de la semaine suivante.
    for (let jour = 0; jour < 2; jour++) {
      model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    model = jeu.regler(model);
    const source = path.join(partie, 'PrototypeGodot');
    const lireJournal = () => fs.readFileSync(path.join(source, FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
    const dejaNotees = lireJournal().length - 1;
    for (let i = dejaNotees; i < 7; i++) {
      const attaque = model.tactics.attacks.find(a => a.id !== model.tactics.attack);
      model = jeu.call('set_tactics', { attack: attaque.id, defense: model.tactics.defense });
    }
    const attendu = historique(jeu);
    assert.equal(attendu.length, 88);

    // Disque à l'instant de la coupure. Seuls le profil et les champs du journal
    // effectivement écrits avant le lot sont remis au moteur actuel.
    const copie = path.join(coupure, 'PrototypeGodot');
    fs.mkdirSync(copie, { recursive: true });
    fs.copyFileSync(path.join(source, 'donnees.json'), path.join(copie, 'donnees.json'));
    const [entete, ...actions] = lireJournal();
    assert.equal(actions.length, 7);
    const anciennes = actions.map(({ c, p, k, s, e, w }) => ({ c, p, k, s, e, w }));
    fs.writeFileSync(path.join(copie, FILE), [entete, ...anciennes].map(l => JSON.stringify(l)).join('\n') + '\n');
    return attendu;
  } finally { jeu.bridge.close(); }
}

test('Un journal Monde antérieur au renvoi conserve les sept actions et les résultats de la journée', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-journal-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const coupure = path.join(racine, 'coupure');
  const attendu = enregistrerAncienneJournee(path.join(racine, 'partie'), coupure);
  const relu = ouvrir(coupure);
  try {
    const notice = relu.call('snapshot').meta.autosave.notice;
    const obtenu = historique(relu);
    assert.deepEqual([notice.replayed, notice.total, obtenu.length], [7, 7, 88], notice.text);
    assert.equal(notice.alert, false);
    assert.deepEqual(obtenu, attendu);
    assert.ok(!fs.readdirSync(path.join(coupure, 'PrototypeGodot')).some(f => f.startsWith('journal-non-rejoue-')));
    t.diagnostic('7/7 actions reprises, 88 résultats identiques au témoin avant le lot.');
  } finally { relu.bridge.close(); }
});
