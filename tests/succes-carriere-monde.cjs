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

test('Vrai achat et vraie vente : écrits par la mémoire des joueurs, lus par les succès de recrutement', { timeout: 900000 }, () => {
  const { jouer } = require('./helpers/carriere-monde.cjs');
  const jeu = ouvrir({ testVm: true, rapide: true, hebdomadaire: true });
  try {
    let model = creer(jeu, 1);
    const vm = jeu.bridge.vm;
    model = jouer(jeu, model, 1);
    // Mêmes écritures du grand livre que le jeu (voir tests/devenus-club.cjs).
    vm.run(`(()=>{const c=S.clubs[S.club];const v=c.players[3];c.players.splice(3,1);S.clubs[5].players.push(v);
      S.ledger.unshift({title:'Vente : '+v.name+' (départ le 3 septembre)',amount:250000});
      const a=S.clubs[7].players.pop();c.players.push(a);S.ledger.unshift({title:'Indemnité de transfert : '+a.name+' (arrivée le 3 septembre)',amount:-120000});})()`);
    model = jouer(jeu, model, 1);
    const avant = vm.run('JSON.stringify(S)');
    const l = jeu.call('succes_carriere').succes.liste;
    assert.equal(vm.run('JSON.stringify(S)'), avant, 'lecture seule');
    const par = id => l.find(x => x.id === id);
    assert.equal(par('premiere_recrue').obtenu, true);
    assert.equal(par('premiere_vente').obtenu, true);
    assert.equal(par('belle_vente').obtenu, false, '250 000 € : sous le seuil');
    assert.equal(par('gros_transfert').obtenu, false, '120 000 € : sous le seuil');
    assert.equal(par('cinq_recrues').obtenu, false);
  } finally { jeu.fermer(); }
});
