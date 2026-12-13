'use strict';
// Liste du marché du modèle rendu à l'interface : la demande de salaire de chaque joueur est calculée une fois par passe
// (recrueMemoAvec, club-budget.cjs) et non une fois par lecture de la ligne (jusqu'à dix fois : frais, vedette, rôle, négociation).
// Les trois listes du modèle (marché, recrutement du manager, vivier des régens) lisent le même joueur ; mesuré au début de la carrière : 616 calculs de base pour 90 lignes avec la passe, 1 207 sans.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('marché : une demande de salaire de base par joueur et par passe', { timeout: 300000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 7 });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const run = src => jeu.bridge.vm.run(src);
    run('globalThis.__calculs=0;{const o=salaryDemandBreakdownRecrue;salaryDemandBreakdownRecrue=function(...a){globalThis.__calculs++;return o.apply(this,a);};}');
    const model = jeu.regler(jeu.call('snapshot'));
    const lignes = (model.market || []).length;
    assert.ok(lignes > 50, 'le marché du modèle complet a des lignes : ' + lignes);
    const calculs = run('globalThis.__calculs');
    assert.ok(calculs > 0, 'le compteur voit les calculs');
    assert.ok(calculs <= lignes * 10, `calculs de base ${calculs} pour ${lignes} lignes (attendu ≤ 10 par ligne)`);
  } finally { jeu.fermer(); }
});
