'use strict';
// Banc v1 (Règle 3 : huit remplacements définitifs) sur une carrière NEUVE : toutes ses rencontres portent la version
// du banc dès la création ; son premier match se joue en banc v1, et la carrière la garde après sauvegarde,
// rechargement et rejeu de son journal (lignes marquées `banc`), match suivant compris.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const ouvrir = dataDir => M.ouvrir({ dataDir, journal: true, savePolicy: 'mois', hebdomadaire: true, testVm: true, leanModel: true });
const marques = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ total: S.worldMode.fixtures.length,
  marquees: S.worldMode.fixtures.filter(f => f.bancVersion === 1).length, direct: S.live ? S.live.bancVersion ?? 0 : null })`));
const lignes = dir => fs.readFileSync(path.join(profil(dir), FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l))
  .filter(l => typeof l.c === 'string');

test('Carrière neuve : Règle 3 dès le premier match, gardée après sauvegarde, rechargement et rejeu du journal', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-carriere-neuve-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  let jeu = ouvrir(partie), graine, notees, depart;
  try {
    let model = M.creer(jeu, 102);
    jeu.call('save');
    depart = marques(jeu);
    assert.ok(depart.total > 0 && depart.marquees === depart.total, 'tout le calendrier neuf en banc v1 : ' + JSON.stringify(depart));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    assert.equal(marques(jeu).direct, 1, 'premier match en banc v1');
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    jeu.regler(jeu.call('finish_round'));
    graine = jeu.bridge.vm.seed();
    notees = lignes(partie);
    assert.ok(notees.length >= 1 && notees.every(l => l.banc === 1), 'lignes du journal marquées `banc`');
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), f), path.join(profil(reprise), f));
  } finally { jeu.bridge.close(); }

  jeu = ouvrir(reprise);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.equal(jeu.bridge.vm.seed(), graine, 'rejeu à l’identique');
    const relu = marques(jeu);
    assert.ok(relu.marquees > 0 && relu.marquees === relu.total, 'calendrier rechargé en banc v1 : ' + JSON.stringify(relu));
    M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, jeu.call('snapshot')), { delegue: false });
    assert.equal(marques(jeu).direct, 1, 'match suivant en banc v1');
    t.diagnostic(`Rencontres en Règle 3 : ${depart.marquees}/${depart.total} à la création, ${relu.marquees}/${relu.total} après rejeu de ${notees.length} lignes ; graine ${graine}.`);
  } finally { jeu.bridge.close(); }
});
