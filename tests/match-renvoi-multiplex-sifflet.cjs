'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const options = { seed: 7, hebdomadaire: true, testVm: true, leanModel: true, deferredCommits: true };

// Ancien direct (sans version de renvoi) joué jusqu'au coup de sifflet, sauvegardé avant la validation.
function enregistrer(dossier) {
  const jeu = M.ouvrir({ ...options, dataDir: dossier, matchResume: false });
  try {
    // Moteur d'avant le lot : aucune rencontre mise au calendrier ni aucun match créé ne porte la version du renvoi.
    jeu.bridge.vm.run('versionRenvoiScoreCreation = undefined');
    let model = M.jouerLeMatch(jeu, M.creer(jeu, 92), { delegue: false });
    for (let n = 0; n < 400 && !model.live.finished; n++) {
      model = skipMatchTalk(model, jeu.call);
      if (model.live.paused) model = jeu.call('pause', { paused: false });
      model = jeu.call('tick', { steps: 10 });
    }
    assert.ok(model.live.finished);
    jeu.call('save');
  } finally { jeu.bridge.close(); }
}

// Réouverture puis validation : résultats officiels des autres rencontres de la journée du manager.
function valider(dossier, temoin) {
  const jeu = M.ouvrir({ ...options, dataDir: dossier });
  try {
    const vm = jeu.bridge.vm;
    let model = jeu.call('snapshot');
    assert.equal(model.live?.finished, true, 'le direct terminé est rouvert');
    assert.equal(vm.run('S.live.renvoiScoreVersion'), undefined);
    const affiches = JSON.parse(vm.run(`JSON.stringify((() => {
      const own = CDWorldCareer.userFixture(S);
      return CDWorldCareer.fixtures(S).filter(f => f.competitionId === own.competitionId && f.id !== own.id).map(f => f.id);
    })())`));
    // Le témoin utilise la probabilité d'avant le lot, sur la même sauvegarde.
    if (temoin) vm.run("if (typeof RENVOIS_SCORE !== 'undefined') RENVOIS_SCORE.reprise = 0");
    // Le débrief passé valide la journée (calendrier hebdomadaire) ; sinon validation explicite.
    model = skipMatchTalk(model, jeu.call);
    if (vm.run('!!S.live')) skipMatchTalk(jeu.call('finish_round'), jeu.call);
    const resultats = JSON.parse(vm.run(`JSON.stringify(S.history.filter(r => ${JSON.stringify(affiches)}.includes(r.fixtureId)))`));
    assert.equal(resultats.length, affiches.length);
    return { resultats, graine: vm.seed() };
  } finally { jeu.bridge.close(); }
}

test('Un ancien direct terminé, rouvert avant la validation, clôt sa journée avec l’ancien renvoi', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-sifflet-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const profil = path.join(racine, 'profil'), copie = path.join(racine, 'temoin');
  enregistrer(profil);
  fs.cpSync(profil, copie, { recursive: true });
  const attendu = valider(copie, true);
  const obtenu = valider(profil, false);
  assert.deepEqual(obtenu.resultats.map(r => [r.fixtureId, r.score]), attendu.resultats.map(r => [r.fixtureId, r.score]));
  assert.deepEqual(obtenu.resultats, attendu.resultats);
  assert.equal(obtenu.graine, attendu.graine);
  t.diagnostic(`Affiches : ${obtenu.resultats.map(r => r.score.join('–')).join(', ')}.`);
});
