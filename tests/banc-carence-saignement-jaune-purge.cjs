'use strict';
// Mêlées non disputées après deux saignements successifs au poste de pilier gauche (banc v1) :
// un ancien jaune déjà purgé d'un autre première ligne ne doit pas ajouter la réduction d'effectif due aux cartons.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const run = jeu.run;
  run(`beginMatch(); pauseMatch();
    var lCar=S.live, sideCar=lCar.userSide, avantCar=JSON.stringify(lCar);
    globalThis.deuxSaignements = jaune => {
      const l=S.live=JSON.parse(avantCar), sh=l.sheets[sideCar];
      l.incidentsVersion=1; l.incidents=[]; l.minute=1;
      const piliers=sh.bench.filter(id=>slotEligible(matchPlayer(l,sideCar,id),0));
      piliers.slice(1).forEach(id=>matchPlayer(l,sideCar,id).injury=1);
      if(jaune){
        if(!giveMatchCard(l,sideCar,sh.on[1]))throw Error('jaune refusé');
        prepareFrontRows(l);
        l.minute=12; sh.cards=sh.cards.filter(c=>c.until>l.minute); resolveFrontExpiries(l,sideCar); prepareFrontRows(l);
        if(sh.front.exclusions.some(e=>!e.closed))throw Error('jaune non purgé');
      }
      l.minute++;
      if(!matchIncidents().start(l,sideCar,0,'saignement'))throw Error('premier saignement refusé');
      prepareFrontRows(l); l.minute++;
      if(!matchIncidents().start(l,sideCar,0,'saignement'))throw Error('second saignement refusé');
      prepareFrontRows(l); validateCareer(S);
      return JSON.stringify({ joueurs: activePlayers(l,sideCar).length, carence: sh.front.uncontested });
    };`);
  const sans = JSON.parse(run('deuxSaignements(false)'));
  assert.deepEqual(sans, { joueurs: 15, carence: true }, 'mêlées simulées sans réduction après deux saignements');
  assert.deepEqual(JSON.parse(run('deuxSaignements(true)')), sans, 'un jaune déjà purgé ne change rien à la carence médicale');
  console.log('Carence après saignements : un ancien jaune purgé ne réduit pas l’effectif.');
} finally { jeu.close(); }
