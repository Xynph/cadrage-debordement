'use strict';
// Fin de préparation (Léo, 29/12/2026, marque de journal `moralPreparation`), carrière Monde : le moral du manager repart du
// niveau de reprise, plus la moitié de ce qu'il avait gagné ou perdu pendant la préparation (frein de la montée près de 100
// compris). Un ancien journal repart du seul niveau de reprise.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: 7 });
after(() => jeu.fermer());
const run = code => jeu.bridge.vm.run(code);

// Joue la préparation en tenant le moral à `moral` avant chaque jour, et relève la remise à niveau de la clôture :
// {avant, apres, reprise}. Le moral est lu au moment du courrier « Fin de la préparation », écrit juste après elle :
// un résultat de la même commande peut encore bouger le moral ensuite.
function finDePreparation(moral, ancien) {
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'premiers-clubs' }));
  run(`globalThis.__fin=null;globalThis.__news??=news;news=function(t){
    if(String(t).startsWith('Fin de la préparation'))globalThis.__fin={...globalThis.__ecrit,reprise:75+S.reprise.report.effects.morale};
    return globalThis.__news.apply(this,arguments);};0`);
  for (let jour = 0; jour < 90; jour++) {
    run(`(()=>{let v=${moral};Object.defineProperty(S,'morale',{enumerable:true,configurable:true,get:()=>v,set:x=>{globalThis.__ecrit={avant:v,apres:x};v=x;}});})()`);
    if (ancien) run('globalThis.nativeAncienMoralPreparation=true;0');
    model = model.meta.calendarCadence?.matchReady && model.next ? M.jouerLeMatch(jeu, model) : jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    const fin = run('JSON.stringify(globalThis.__fin)');
    if (fin !== 'null') { run('delete globalThis.nativeAncienMoralPreparation;0'); return JSON.parse(fin); }
  }
  assert.fail('préparation non close en 90 jours');
}
const attendu = r => run(`nativeSystems.domain('moralVestiaire').freine(${r.reprise},${Math.round(r.reprise + (r.avant - 75) / 2)})`);

test('moral gagné en préparation : la moitié reste, freinée près de 100', () => {
  const r = finDePreparation(91);
  console.log('gagné :', JSON.stringify(r));
  assert.ok(r.avant >= 91, JSON.stringify(r));
  assert.equal(r.apres, attendu(r));
  assert.ok(r.apres > r.reprise && r.apres < r.reprise + (r.avant - 75) / 2 + 1, JSON.stringify(r));
});

test('moral perdu en préparation : la moitié reste aussi', () => {
  const r = finDePreparation(51);
  console.log('perdu :', JSON.stringify(r));
  assert.ok(r.avant < 75, JSON.stringify(r));
  assert.equal(r.apres, Math.round(r.reprise + (r.avant - 75) / 2));
});

test('carrière d’avant : niveau de reprise seul', () => {
  const r = finDePreparation(91, true);
  console.log('ancien :', JSON.stringify(r));
  assert.equal(r.apres, r.reprise);
});
