'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

// Avec ces tirages naturels, appliquer le bonus à l'ancien direct change le score final.
const options = { seed: 7, hebdomadaire: true, testVm: true, leanModel: true, deferredCommits: true };

function enregistrer(dossier) {
  const jeu = M.ouvrir({ ...options, dataDir: dossier, matchResume: false });
  try {
    M.jouerLeMatch(jeu, M.creer(jeu, 92), { delegue: false });
    // Les directs antérieurs au lot n'ont pas de version de renvoi.
    jeu.bridge.vm.run('delete S.live.renvoiScoreVersion');
    jeu.call('tick', { steps: 12 });
    assert.ok(jeu.bridge.vm.run('S.live.minute > 0 && !S.live.finished'));
    jeu.call('save');
  } finally { jeu.bridge.close(); }
}

function terminer(dossier, temoin) {
  const jeu = M.ouvrir({ ...options, dataDir: dossier });
  try {
    const vm = jeu.bridge.vm;
    const model = jeu.call('snapshot');
    assert.equal(model.meta.matchResumeNotice?.kind, 'en-match');
    assert.equal(model.live.paused, true);
    assert.equal(vm.run('S.live.renvoiScoreVersion'), undefined);
    const nombreRenvois = "S.live.restartLog.filter(r => r.cause === 'score').length";
    const depart = {
      minute: model.live.minute, score: Array.from(model.live.score),
      graine: vm.seed(), renvois: vm.run(nombreRenvois),
    };
    // Le témoin utilise la probabilité d'avant le lot, sur la même sauvegarde et avec les mêmes tirages.
    if (temoin) vm.run("if (typeof RENVOIS_SCORE !== 'undefined') RENVOIS_SCORE.reprise = 0");
    jeu.call('delegate');
    assert.ok(vm.run('S.live.finished'));
    assert.ok(vm.run(nombreRenvois) > depart.renvois, 'un renvoi après points a été joué après la reprise');
    return { depart, rencontre: JSON.parse(vm.run('JSON.stringify(S.live)')), graine: vm.seed() };
  } finally { jeu.bridge.close(); }
}

test('Un direct Monde sauvé avant le nouveau renvoi se rejoue à l’identique jusqu’au coup de sifflet final', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-direct-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const profil = path.join(racine, 'profil');
  const copie = path.join(racine, 'temoin');
  enregistrer(profil);
  fs.cpSync(profil, copie, { recursive: true });
  const attendu = terminer(copie, true);
  const obtenu = terminer(profil, false);
  assert.deepEqual(obtenu.depart, attendu.depart);
  assert.deepEqual(obtenu.rencontre.score, attendu.rencontre.score);
  assert.deepEqual(obtenu.rencontre, attendu.rencontre);
  assert.equal(obtenu.graine, attendu.graine);
  t.diagnostic(`Reprise à la ${obtenu.depart.minute}e (${obtenu.depart.score.join('–')}), score final ${obtenu.rencontre.score.join('–')}, ${obtenu.rencontre.events.length} événements, ${obtenu.rencontre.restartLog.filter(r => r.cause === 'score').length} renvois après points.`);
});
