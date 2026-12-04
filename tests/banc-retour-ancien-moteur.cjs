'use strict';
// Direct du banc v1 repris puis sauvegardé par un ancien exécutable : celui-ci a pu accorder un retour tactique
// (quatre retours de l'ancien cadre). Le lot ne doit pas accepter ce mouvement sous les huit remplacements définitifs :
// le validateur le refuse, la lecture du fichier repasse la rencontre dans l'ancien cadre, sans rien perdre.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const run = jeu.run;
  run(`beginMatch(); pauseMatch();
    var lAnc=S.live, sideAnc=lAnc.userSide, shAnc=lAnc.sheets[sideAnc];
    lAnc.minute=30;
    var slotAnc=[...shAnc.on.keys()].find(i=>i>=3&&shAnc.bench.some(id=>slotEligible(matchPlayer(lAnc,sideAnc,id),i)));
    var sortantAnc=shAnc.on[slotAnc], entrantAnc=shAnc.bench.find(id=>slotEligible(matchPlayer(lAnc,sideAnc,id),slotAnc));
    if(!makeSub(lAnc,sideAnc,slotAnc,entrantAnc))throw Error('changement refusé');
    lAnc.minute=50;
    if(legalChange(lAnc,sideAnc,slotAnc,sortantAnc))throw Error('retour tactique accepté par le banc v1');
    // Ce que fait l'ancien moteur (main, revisedSub) : retour tactique compté sur quatre.
    shAnc.bench=shAnc.bench.filter(id=>id!==sortantAnc).concat(entrantAnc); shAnc.on[slotAnc]=sortantAnc;
    shAnc.tacticalReturns++; shAnc.subs++;
    lAnc.subs.push({minute:50,side:sideAnc,out:entrantAnc,in:sortantAnc,reason:'tactical',returning:true});`);
  assert.equal(run('lAnc.bancVersion'), 1);
  assert.throws(() => run('validateCareer(JSON.parse(JSON.stringify(S)))'), /remplacements/, 'retour tactique refusé sous le banc v1');
  const lu = JSON.parse(run(`JSON.stringify((() => {
    const state=JSON.parse(JSON.stringify(S));
    const doc={format:SAVE_FORMAT,exportVersion:1,exportedAt:new Date().toISOString(),checksum:saveChecksum(state),state};
    const l=parseSaveObject(doc,null).state.live;
    return {banc:l.bancVersion??0,subs:l.subs.length,retours:l.sheets[sideAnc].tacticalReturns};
  })())`));
  assert.deepEqual(lu, { banc: 0, subs: run('lAnc.subs.length'), retours: 1 }, 'la rencontre finit dans l’ancien cadre, mouvements gardés');
  console.log('Retour à l’ancien moteur : retour tactique refusé sous le banc v1, rencontre relue dans l’ancien cadre.');
} finally { jeu.close(); }
