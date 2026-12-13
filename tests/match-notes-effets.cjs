'use strict';
// Qualités des joueurs dans le match (QUALITES, dist/match-pilotage.js, 08/12/2026) : vitesse des ailiers, jeu au pied,
// endurance, chasse et jeu aérien, ballon porté, déblayage et touche des 3es lignes pèsent sur le match du manager.
// Vérifie la marque (match neuf marqué ; rencontre mise au calendrier avant le renvoi du 05/12, ligne de
// journal d'avant ou portant seulement equilibreTactique : rien), les
// règles (écart antisymétrique, borné, nul hors des rencontres marquées), puis un petit échantillon de matchs (mêmes
// graines) : identité au bit près sans la marque, effet dans le bon sens avec. Mesure complète (banc miroir, 1 600 matchs
// par cas) : temp/rl27-notes-banc (hors dépôt), chiffres dans la description de la PR.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

const N = Number(process.env.CD_QUALITES_MATCHS) || 40;
const jeu = ouvrir({ hebdomadaire: true, testVm: true });
try {
  let m = jusquAuMatch(jeu, creer(jeu));
  if (m.selection?.errors?.length) m = jeu.call('auto_lineup');
  m = jeu.call('begin_match');
  const vm = jeu.bridge.vm;
  const lire = src => JSON.parse(vm.run(`JSON.stringify((()=>{${src}})())`));

  // 1. Marque : match neuf du manager marqué ; ligne d'avant (aucune marque) ou ligne du 07/12 (equilibreTactique seule) :
  // aucun champ ajouté.
  const marque = lire(`const l=S.live,vierge=()=>{const c=JSON.parse(JSON.stringify(l));delete c.pilotage;delete c.equilibreVersion;delete c.qualitesVersion;return c};
    const avant=vierge();globalThis.nativeAncienEquilibre=true;globalThis.nativeAncienQualites=true;try{initPilotage(avant)}finally{delete globalThis.nativeAncienEquilibre;delete globalThis.nativeAncienQualites}
    const equilibreSeul=vierge();globalThis.nativeAncienQualites=true;try{initPilotage(equilibreSeul)}finally{delete globalThis.nativeAncienQualites}
    const neuf=vierge();initPilotage(neuf);
    const ancienneRencontre=vierge();delete ancienneRencontre.worldContext.renvoiScoreVersion;initPilotage(ancienneRencontre);
    const fx=S.worldMode.fixtures;
    return {v:l.qualitesVersion,rencontre:l.worldContext.renvoiScoreVersion,calendrier:fx.length>0&&fx.every(f=>!('qualitesVersion' in f)),ancienneRencontre:ancienneRencontre.qualitesVersion??null,
     avant:[avant.equilibreVersion??null,avant.qualitesVersion??null],equilibreSeul:[equilibreSeul.equilibreVersion??null,equilibreSeul.qualitesVersion??null],neuf:[neuf.equilibreVersion,neuf.qualitesVersion]}`);
  assert.equal(marque.v, 1, 'match du manager marqué');
  assert.equal(marque.rencontre, 1, 'rencontre mise au calendrier depuis le renvoi du 05/12');
  assert.equal(marque.calendrier, true, 'aucun champ ajouté au calendrier (empreintes figées inchangées)');
  assert.equal(marque.ancienneRencontre, null, 'rencontre d’une carrière plus ancienne (sans renvoiScoreVersion) : match d’avant');
  assert.deepEqual(marque.avant, [null, null], 'ligne de journal d’avant : règles d’avant');
  assert.deepEqual(marque.equilibreSeul, [1, null], 'ligne portant seulement equilibreTactique : qualités d’avant');
  assert.deepEqual(marque.neuf, [1, 1]);
  vm.run('globalThis.__base=JSON.stringify(S.live);');

  // Qualités de la fiche montées (ou baissées) de `d` pour tout le club du manager (copie complète des 36 qualités) ;
  // écarts recalculés (cache par minute du moteur, fiches fixes pendant un match).
  const MODIF = d => `for(const p of S.clubs[l.pair[l.userSide]].players){const f=qualitesFiche(p);if(!f)continue;const n={...f};
      for(const k of ['acceleration','topSpeed','kickDistance','kickAccuracy','endurance','kickChase','aerialAbility','maul','ruckClearout','lineoutJump','jumping'])n[k]=Math.max(20,Math.min(97,n[k]+(${d})));p.attributesV2=n}QUALITES_CACHE.delete(l);`;
  const Q = ['vitesse', 'pied', 'endurance', 'aerien', 'renvoi', 'maul', 'ruck', 'touche3'];

  // 2. Règles : écart antisymétrique et borné, effets dans le bon sens, rien hors des rencontres marquées.
  const regles = lire(`const l=JSON.parse(__base),u=l.userSide,o=1-u,q=${JSON.stringify(Q)};S.live=l;l.minute=70;
    const r={};r.fiche=activePlayers(l,u).filter(p=>qualitesFiche(p)).length;
    r.anti=q.every(k=>Math.abs(qualitesEcart(l,u,k)+qualitesEcart(l,o,k))<1e-9);
    const avant=q.map(k=>qualitesEcart(l,u,k)),ef0=[qualitesFinition(l,u),qualitesPerdu(l,u),qualitesRecup(l,u),qualitesMaul(l,u),qualitesTouche(l,u),qualitesEdge(l,u)];
    const etat=JSON.stringify(S.clubs[l.pair[u]].players);
    ${MODIF(15)}
    r.monte=q.map((k,i)=>qualitesEcart(l,u,k)-avant[i]);
    const ef1=[qualitesFinition(l,u),-qualitesPerdu(l,u),qualitesRecup(l,u),qualitesMaul(l,u),qualitesTouche(l,u),qualitesEdge(l,u)];ef0[1]=-ef0[1];
    r.mieux=ef1.map((x,i)=>x>ef0[i]);r.adversePire=qualitesFinition(l,o)<0&&qualitesPerdu(l,o)>1;
    ${MODIF(80)}
    r.borne=q.map(k=>Math.abs(qualitesEcart(l,u,k))<=QUALITES.borne);
    l.minute=20;const tot=qualitesEdge(l,u);l.minute=80;r.endurance=qualitesEdge(l,u)>tot;
    delete l.qualitesVersion;r.ancien=[...q.map(k=>qualitesEcart(l,u,k)),qualitesFinition(l,u),qualitesPerdu(l,u),qualitesRecup(l,u),qualitesRenvoi(l,u),qualitesMaul(l,u),qualitesTouche(l,u),qualitesEdge(l,u),qualitesPiedMetres(l,u)];
    l.qualitesVersion=1;QUALITES_RULES=0;r.coupe=qualitesEcart(l,u,'vitesse');QUALITES_RULES=1;
    const ps=S.clubs[l.pair[u]].players,e0=JSON.parse(etat);ps.forEach((p,j)=>{for(const k of Object.keys(p))if(!(k in e0[j]))delete p[k];Object.assign(p,e0[j])});S.live=null;return r`);
  assert.ok(regles.fiche >= 12, 'les joueurs du match ont leur fiche de qualités (' + regles.fiche + ')');
  assert.equal(regles.anti, true, 'écart antisymétrique : ce que gagne l’un, l’autre le perd');
  assert.ok(regles.monte.every(x => x > 3),'qualités montées : écart en faveur du manager (' + regles.monte.map(x => x.toFixed(1)).join(' ') + ')');
  assert.deepEqual(regles.mieux, [true, true, true, true, true, true], 'finition, ballons perdus au pied, reprises, ballon porté, touche, avantage : mieux');
  assert.equal(regles.adversePire, true, 'adversaire : effet inverse');
  assert.deepEqual(regles.borne, Q.map(() => true), 'écart borné : une qualité seule ne devient pas imparable');
  assert.equal(regles.endurance, true, 'endurance : pèse davantage en fin de match');
  assert.deepEqual(regles.ancien, [...Q.map(() => 0), 0, 1, 0, 0, 0, 0, 0, 0], 'match non marqué : ajout 0, facteur 1');
  assert.equal(regles.coupe, 0, 'QUALITES_RULES=0 : aucun effet');

  // 3. Échantillon de matchs, mêmes graines. Joueurs des deux clubs (forme, blessures, fiche) et confiance remis à
  // l'identique avant chaque match.
  const serie = (modif, marque, regle = 1) => lire(`const acc={ecart:0,essais:0,encaisses:0,points:0,trace:[]},alea=Math.random;
    const paire=JSON.parse(__base).pair,ps=paire.flatMap(id=>S.clubs[id].players),avant=JSON.stringify([ps,S.pilotage??null]);
    const remettre=()=>{const r0=JSON.parse(avant);ps.forEach((p,j)=>{for(const k of Object.keys(p))if(!(k in r0[0][j]))delete p[k];Object.assign(p,r0[0][j])});S.pilotage=r0[1]};
    try{for(let i=0;i<${N};i++){remettre();
      const l=JSON.parse(__base);S.live=l;QUALITES_RULES=${regle};if(!${marque})delete l.qualitesVersion;${modif}
      let x=(i*7919+17)>>>0;Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296};
      let k=0;while(!l.finished&&k++<400){l.paused=false;advanceRugby(l)}
      const u=l.userSide,o=1-u;acc.ecart+=l.score[u]-l.score[o];acc.essais+=l.tries[u];acc.encaisses+=l.tries[o];acc.points+=l.score[u]+l.score[o];
      acc.trace.push(l.score.join('-')+'/'+l.events.length)}}
    finally{Math.random=alea;QUALITES_RULES=1;S.live=null;remettre()}
    for(const k of ['ecart','essais','encaisses','points'])acc[k]=Math.round(acc[k]/${N}*1000)/1000;return acc`);
  const sansMarque = serie('', false), regleCoupee = serie('', true, 0);
  assert.deepEqual(sansMarque, regleCoupee, 'match non marqué : identique au bit près aux règles d’avant');
  const neutre = serie('', true);
  const fortAvant = serie(MODIF(15), false), faibleAvant = serie(MODIF(-15), false);
  const fort = serie(MODIF(15), true), faible = serie(MODIF(-15), true);
  const r = x => JSON.stringify({ ecart: x.ecart, essais: x.essais, encaisses: x.encaisses, points: x.points });
  console.log(N + ' matchs\n sans marque', r(sansMarque), '\n neutre', r(neutre), '\n +15 avant', r(fortAvant), '\n −15 avant', r(faibleAvant),
    '\n +15', r(fort), '\n −15', r(faible));
  const gainAvant = fortAvant.ecart - faibleAvant.ecart, gain = fort.ecart - faible.ecart;
  assert.ok(gain > gainAvant + 3, 'qualités +15 contre −15 : écart de points nettement plus grand qu’avant (' + gain.toFixed(1) + ' contre ' + gainAvant.toFixed(1) + ')');
  assert.ok(fort.ecart > neutre.ecart && neutre.ecart > faible.ecart, 'une meilleure qualité aide, une moins bonne pénalise');
  assert.ok(Math.abs(neutre.points - sansMarque.points) < 6, 'nombre de points du match comparable');
  console.log('Qualités des joueurs : marque, règles et effets vérifiés.');
} finally {
  jeu.fermer?.();
}
