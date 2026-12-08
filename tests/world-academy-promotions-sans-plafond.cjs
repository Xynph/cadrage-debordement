'use strict';
// Promotions sans plafond (12/11/2026) : promouvoir 4 jeunes ou plus dans une saison bloquait « Saison suivante »
// (« Formation : tableau hors borne. ») car le bilan de fin de saison du Centre (v90to94.history[].graduates) restait
// validé à 3 promus au plus. Carrière Monde réelle : activation du Centre, promotions par la vraie commande, puis
// clôture du Centre sur une copie en fin de saison (même enchaînement que closeSeason d'academy.cjs), validation,
// sauvegarde relue, et saison d'après avec le bilan archivé.
const assert=require('node:assert/strict');
const H=require('./helpers/carriere-monde.cjs');
const PROMUS=Number(process.env.CD_PROMUS||5);
const jeu=H.ouvrir({simulation:true,testVm:true});
try{
 const lire=expr=>JSON.parse(jeu.bridge.vm.run('JSON.stringify('+expr+')'));
 let model=H.creer(jeu,102);
 const ap=()=>model.clubLife.academyPathways;
 const ok=(command,payload)=>{const r=jeu.brut(command,{...ap().context,...payload});assert.equal(r.ok,true,command+' : '+r.error);model=r.model;};
 ok('academy_activate',{confirmed:true});
 // Places professionnelles libérées au besoin : seule compte ici la borne du bilan de fin de saison.
 jeu.bridge.vm.run('globalThis.professionalPlaces=(c,s)=>99');
 for(let i=0;i<PROMUS;i++){
  const jeune=ap().players.find(p=>!p.injury)||ap().players[0];
  assert.ok(jeune,'un jeune à promouvoir ('+i+')');
  ok('academy_promote',{playerId:jeune.id,years:2,confirmed:true});
 }
 assert.equal(lire('S.v77Promotions.promotions.length'),PROMUS,PROMUS+' promotions dans la saison');
 // Fin de saison sur une copie : l'état réel reste intact.
 const avant=lire('S');
 const clore=c=>`(()=>{const c=${c},phase=c.phase;c.phase='ended';CDEspoirsCareerV82V85.seasonEnd(c,()=>true);CDEspoirsDynamicsV90V94.seasonEnd(c);CDEspoirsStrategyV95V100.settle(c);CDEspoirsCoachingV101V104.closeSeason(c,()=>true);CDNativeAcademy.returnLoans(c);c.nativeAcademy.lastClosed=c.season;c.phase=phase;return c})()`;
 jeu.bridge.vm.run('globalThis.fin='+clore('JSON.parse(JSON.stringify(S))'));
 assert.equal(lire('fin.v90to94.history[0].graduates.length'),PROMUS,'bilan : tous les promus de la saison');
 assert.doesNotThrow(()=>jeu.bridge.vm.run('CDNativeAcademy.validate(fin)'),'Centre valide après la clôture');
 // Sauvegarde relue (partie bloquée rechargée) : la clôture faite, le document se relit et se valide (phase d'origine
 // remise sur la copie : une fin de saison posée à la main au milieu du calendrier est refusée par la sauvegarde).
 assert.doesNotThrow(()=>jeu.bridge.vm.run('(()=>{const s=S;try{S=fin;validateCareer(S);parseSaveDocument(JSON.stringify(createSaveDocument()))}finally{S=s}})()'),'sauvegarde valide');
 // Saison d'après : le bilan archivé (plus de 3 promus) reste valide pendant la saison suivante et sa clôture.
 jeu.bridge.vm.run('globalThis.suite='+clore('(()=>{const c=JSON.parse(JSON.stringify(fin));c.season++;c.nativeAcademy.season=c.season;c.nativeAcademy.guestIntake=c.season;c.v77Promotions.history=[{season:fin.season,promotions:c.v77Promotions.promotions},...c.v77Promotions.history].slice(0,4);c.v77Promotions.promotions=[];c.v77Promotions.season=c.season;return c})()'));
 assert.equal(lire('suite.v90to94.history[1].graduates.length'),PROMUS,'bilan précédent archivé');
 assert.doesNotThrow(()=>jeu.bridge.vm.run('CDNativeAcademy.validate(suite)'),'saison suivante valide');
 assert.deepEqual(lire('S'),avant,'carrière réelle inchangée');
 // La borne reste une borne : au-delà des 60 promotions possibles d'une saison, refus.
 assert.throws(()=>jeu.bridge.vm.run('(()=>{const c=JSON.parse(JSON.stringify(fin));const g=c.v90to94.history[0].graduates;while(g.length<61)g.push({...g[0],id:"x"+g.length});CDNativeAcademy.validate(c)})()'),/hors borne/);
 console.log('OK promotions sans plafond : '+PROMUS+' promus, clôture, sauvegarde et saison suivante valides');
}finally{jeu.fermer();}
