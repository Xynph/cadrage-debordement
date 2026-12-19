'use strict';
// Commande de lecture `succes_carriere` (model.succes) sur une vraie carrière Monde : tout à faux au jour 1,
// S inchangé, coût faible.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Carrière neuve : succès tous à faux, état S inchangé, réponse rapide', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, hebdomadaire: true });
  try {
    creer(jeu, 30);
    const avant = jeu.bridge.vm.run('JSON.stringify(S)');
    const t = process.hrtime.bigint();
    const model = jeu.call('succes_carriere');
    const ms = Number(process.hrtime.bigint() - t) / 1e6;
    assert.equal(jeu.bridge.vm.run('JSON.stringify(S)'), avant, 'lecture seule');
    const s = model.succes;
    assert.ok(s.total >= 30 && s.total <= 50);
    assert.equal(s.obtenus, 0);
    assert.equal(s.groupes.length, 5);
    assert.ok(s.liste.every(x => x.obtenu === false));
    assert.ok(ms < 3000, 'durée ' + ms);
    assert.equal(jeu.call('snapshot').succes, undefined, 'absent du modèle ordinaire');
  } finally { jeu.fermer(); }
});
