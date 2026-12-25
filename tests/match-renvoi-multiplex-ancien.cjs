'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const options = { seed: 7, hebdomadaire: true, testVm: true, leanModel: true, deferredCommits: true };

function tableau(model) {
  const journee = model.live.direct.journee;
  assert.ok(journee?.matchs.length > 0, 'les autres affiches sont visibles');
  return {
    minute: model.live.minute,
    manager: Array.from(model.live.score),
    minuteMontree: journee.minute,
    affiches: journee.matchs.map(m => [m.id, m.home.score, m.away.score]),
  };
}

test('À la reprise d’une ancienne rencontre Monde, les scores du multiplex restent ceux déjà affichés', t => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-multiplex-ancien-'));
  t.after(() => fs.rmSync(dataDir, { recursive: true, force: true }));
  const ancien = M.ouvrir({ ...options, dataDir, matchResume: false });
  let avant;
  try {
    // Produire l'ancien direct et son multiplex avec la probabilité d'origine.
    // Moteur d'avant le lot : aucune rencontre mise au calendrier ni aucun match créé ne porte la version du renvoi.
    ancien.bridge.vm.run('versionRenvoiScoreCreation = undefined');
    // Ni banc de finisseurs (08/12/2026) : le journal écrit alors ses lignes sans la marque `finisseurs`.
    ancien.bridge.vm.run('nativeFinisseursVersion = 0');
    // Ni les matchs plus réalistes (realismeMatchs, 25/12/2026) : à la reprise, les autres affiches suivent les réglages du match en cours.
    ancien.bridge.vm.run('globalThis.nativeAncienRealisme = true');
    let model = M.jouerLeMatch(ancien, M.creer(ancien, 92), { delegue: false });
    while (model.live.direct.journee.minute < 67 && !model.live.finished) {
      model = skipMatchTalk(model, ancien.call);
      if (model.live.paused) model = ancien.call('pause', { paused: false });
      model = ancien.call('tick', { steps: 67 - model.live.direct.journee.minute });
    }
    avant = tableau(ancien.call('save'));
    t.diagnostic(`Minute montrée ${avant.minuteMontree}, manager ${avant.manager.join('–')}, multiplex ${JSON.stringify(avant.affiches)}.`);
    assert.equal(avant.minuteMontree, 67);
    assert.deepEqual(avant.manager, [17, 32]);
    assert.ok(avant.affiches.some(([, domicile, exterieur]) => domicile === 29 && exterieur === 7),
      'une autre affiche est à 29–7 avant la sauvegarde');
  } finally { ancien.bridge.close(); }

  const repris = M.ouvrir({ ...options, dataDir });
  try {
    const model = repris.call('snapshot');
    assert.equal(model.meta.matchResumeNotice?.kind, 'en-match');
    const apres = tableau(model);
    assert.deepEqual(apres, avant);
  } finally { repris.bridge.close(); }
});
