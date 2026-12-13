'use strict';
// Carrière Monde longue : le compte de nœuds de la sauvegarde plafonne autour de 2,3 M au début des saisons 5 à 7 mais
// monte d'environ 0,27 M pendant la saison (mesuré, graine 7 : 2,29 M au début de la saison 5, plus de 2,6 M vers sa fin :
// « Le fichier est trop complexe », clôture refusée). L'édition 5 accepte désormais 4,2 M nœuds (≈ 60 % de marge).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('édition 5 : la validation de la sauvegarde accepte plus de 2,6 M de nœuds', { timeout: 300000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 7 });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const run = src => jeu.bridge.vm.run(src);
    assert.ok(run('CDWorldCareer.edition(S).limits.maxSaveNodes') >= 4000000, 'plafond de nœuds de l\'édition');
    // Une table de 1,6 M nombres ajoutée à l'état fait passer le total au-delà de l'ancien plafond (2,6 M).
    run('S.__noeuds=Array.from({length:1600},()=>Array.from({length:1000},(_,i)=>i));');
    const noeuds = run('(()=>{let n=0;const v=x=>{n++;if(Array.isArray(x))x.forEach(v);else if(x&&typeof x==="object")Object.values(x).forEach(v);};v(S);return n;})()');
    assert.ok(noeuds > 2600000, 'état de plus de 2,6 M de nœuds : ' + noeuds);
    assert.doesNotThrow(() => run('safeTree(S)'), 'la validation complète accepte l\'état');
  } finally { jeu.fermer(); }
});
