'use strict';
// Projection minimale des simulations (option projectionMinimale du pont de test) : trois semaines de carrière Monde jouées
// avec et sans elle donnent la même carrière au bit près (état S, graine du hasard), alors que le modèle rendu n'a plus ni
// liste du marché ni domaines lourds que le harnais ne lit pas. Elle ne change rien au jeu réel (option réservée à testVm).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function jouer(options, semaines) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 7, ...options });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const resume = { marche: model.market?.length ?? null, domaines: Object.keys(model.clubLife || {}).length };
    for (let i = 0; i < semaines; i++) model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
    const run = src => jeu.bridge.vm.run(src);
    return { resume, etat: run('JSON.stringify(S)'), graine: jeu.bridge.vm.seed(), semaine: run('S.round') };
  } finally { jeu.fermer(); }
}

test('projection minimale : même carrière au bit près, modèle allégé', { timeout: 900000 }, () => {
  const complete = jouer({}, 3), minimale = jouer({ projectionMinimale: true }, 3);
  assert.equal(minimale.graine, complete.graine, 'même graine du hasard');
  assert.equal(minimale.semaine, complete.semaine);
  assert.ok(minimale.etat === complete.etat, 'état S identique');
  assert.ok(complete.resume.marche > 0, 'modèle complet : liste du marché');
  assert.equal(minimale.resume.marche, 0, 'projection minimale : pas de liste du marché');
  assert.ok(minimale.resume.domaines < complete.resume.domaines, 'projection minimale : moins de domaines');
});
