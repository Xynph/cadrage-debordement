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

// Comme une version des contrats inconnue : une ligne à la version de renvoi inconnue arrête la reprise
// à cette ligne, les décisions valides qui la précèdent restent reprises.
test('Une version de renvoi inconnue dans le journal garde les décisions valides qui la précèdent', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-journal-version-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  const jeu = ouvrir(partie);
  let attendu;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    jeu.call('save');
    for (let jour = 0; jour < 2; jour++) model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    model = jeu.regler(model);
    const source = path.join(partie, 'PrototypeGodot');
    const lire = () => fs.readFileSync(path.join(source, FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
    for (let i = lire().length - 1; i < 8; i++) {
      const attaque = model.tactics.attacks.find(a => a.id !== model.tactics.attack);
      model = jeu.call('set_tactics', { attack: attaque.id, defense: model.tactics.defense });
    }
    const [entete, ...actions] = lire();
    assert.equal(actions.length, 8);
    assert.equal(actions[7].renvoiScoreVersion, 1);
    const copie = path.join(coupure, 'PrototypeGodot');
    fs.mkdirSync(copie, { recursive: true });
    fs.copyFileSync(path.join(source, 'donnees.json'), path.join(copie, 'donnees.json'));
    const lignes = [entete, ...actions.slice(0, 7), { ...actions[7], renvoiScoreVersion: 2 }];
    fs.writeFileSync(path.join(copie, FILE), lignes.map(l => JSON.stringify(l)).join('\n') + '\n');
    attendu = { date: model.meta.calendarToday, resultats: jeu.bridge.vm.run('S.history.length') };
  } finally { jeu.bridge.close(); }

  const relu = ouvrir(coupure);
  try {
    const model = relu.call('snapshot'), notice = model.meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total], [7, 8], notice.text);
    assert.match(notice.text, /version du renvoi après des points invalide/u);
    assert.deepEqual({ date: model.meta.calendarToday, resultats: relu.bridge.vm.run('S.history.length') }, attendu);
    assert.ok(fs.readdirSync(path.join(coupure, 'PrototypeGodot')).some(f => f.startsWith('journal-non-rejoue-')), 'journal d’origine conservé');
    t.diagnostic(`${notice.replayed}/${notice.total} décisions reprises, ${attendu.resultats} résultats au ${attendu.date}.`);
  } finally { relu.bridge.close(); }
});
