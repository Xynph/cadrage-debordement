'use strict';
// Renvoi disputé après des points : un journal dont la première ligne n'a pas de version a été écrit avant le lot (ou
// par main), donc sur une carrière d'avant le lot. Repris sur une sauvegarde dont le calendrier porte la version, il
// retire la marque : l'état rejoué est celui de main (reprise-journal-barrage-japon). Un journal du lot la garde.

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
const profil = dir => path.join(dir, 'PrototypeGodot');
const marques = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify({
  total: S.worldMode.fixtures.length,
  marquees: S.worldMode.fixtures.filter(f => f.renvoiScoreVersion !== undefined).length,
  direct: S.live?.renvoiScoreVersion ?? null })`));

test('Un journal sans version retire la marque du renvoi ; un journal du lot la garde', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-demarque-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), copies = { lot: path.join(racine, 'lot'), main: path.join(racine, 'main') };

  let jeu = ouvrir(partie);
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    jeu.call('save');
    const m = marques(jeu);
    assert.ok(m.total > 0 && m.marquees === m.total, 'carrière du lot : tout le calendrier porte la version');
  } finally { jeu.bridge.close(); }
  for (const dir of Object.values(copies)) {
    fs.mkdirSync(profil(dir), { recursive: true });
    fs.copyFileSync(path.join(profil(partie), 'donnees.json'), path.join(profil(dir), 'donnees.json'));
  }

  jeu = ouvrir(partie);
  let total;
  try {
    let model = jeu.call('snapshot');
    model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    jeu.regler(model);
    const [entete, ...actions] = fs.readFileSync(path.join(profil(partie), FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
    total = actions.length;
    assert.ok(total >= 1 && actions.every(a => a.renvoiScoreVersion === 1), 'lignes du lot notées en version 1');
    const ecrire = (dir, lignes) => fs.writeFileSync(path.join(profil(dir), FILE), [entete, ...lignes].map(l => JSON.stringify(l)).join('\n') + '\n');
    ecrire(copies.lot, actions);
    ecrire(copies.main, actions.map(({ renvoiScoreVersion, ...a }) => a));
  } finally { jeu.bridge.close(); }

  for (const [nom, dir] of Object.entries(copies)) {
    for (const passage of [1, 2]) {
      const relu = ouvrir(dir);
      try {
        const notice = relu.call('snapshot').meta.autosave.notice;
        if (passage === 1) assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [total, total, false], notice?.text);
        const m = marques(relu);
        if (nom === 'lot') assert.ok(m.marquees > 0 && m.marquees === m.total, `${nom} : le calendrier garde la version (${JSON.stringify(m)})`);
        else assert.deepEqual([m.marquees, m.direct], [0, null], `${nom} : aucune rencontre marquée`);
        t.diagnostic(`${nom}, ouverture ${passage} : ${m.marquees}/${m.total} rencontres marquées.`);
      } finally { relu.bridge.close(); }
    }
  }
});
