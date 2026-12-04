'use strict';
// Vrai ancien direct (sans bancVersion) après deux jaunes en première ligne : la lecture de la sauvegarde ne doit pas
// le migrer. Le moteur de main refuse cet état ; l'ancien régime du lot doit faire exactement pareil.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const run = jeu.run;
  const r = JSON.parse(run(`JSON.stringify((() => {
    globalThis.nativeBancVersion = 0;
    try {
      const nommes=[...S.lineup,...S.reserves];
      const pilier=club().players.find(p=>!p.injury&&!nommes.includes(p.id)&&slotEligible(p,0));
      chooseSheet(3,pilier.id); beginMatch();
    } finally { delete globalThis.nativeBancVersion; }
    const l=S.live,side=l.userSide,sh=l.sheets[side];
    for(const id of sh.on)matchPlayer(l,side,id).condition=id===sh.on[3]?20:100;
    l.minute=10;giveMatchCard(l,side,sh.on[0]);prepareFrontRows(l);
    l.minute=12;giveMatchCard(l,side,sh.on[0]);prepareFrontRows(l);
    const copie=JSON.parse(JSON.stringify(S)),avant=JSON.stringify(copie.live);
    migrateRecalledFrontDonor(copie.live,copie);
    let refus=null;try{validateCareer(copie)}catch(e){refus=e.message}
    const suite=c=>{const L=c.live,s=L.sheets[side];return [20,22].map(m=>{L.minute=m;s.cards=s.cards.filter(x=>x.until>m);resolveFrontExpiries(L,side);return activePlayers(L,side).length})};
    return {banc:l.bancVersion??0,inchange:JSON.stringify(copie.live)===avant,refus,memoire:suite(S),copie:suite(copie)};
  })())`));
  assert.equal(r.banc, 0, 'rencontre de l’ancien régime');
  assert.equal(r.inchange, true, 'aucune migration du banc v1 sur un ancien direct');
  assert.match(String(r.refus), /incohérentes/, 'même refus que main à la relecture');
  assert.deepEqual(r.memoire, [14, 15], 'ancien moteur en mémoire');
  assert.deepEqual(r.copie, r.memoire, 'même suite que main');
  console.log('Ancien direct après deux jaunes : relecture identique à main.');
} finally { jeu.close(); }
