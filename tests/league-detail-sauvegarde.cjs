'use strict';
// Championnats actifs « comme FM » : choix détaillé / résultats rapides par championnat du Monde.
// Après une saison de résultats rapides : journées réelles, sauvegarde réimportée, sauvegardes trafiquées refusées.
const test=require('node:test');
const assert=require('node:assert/strict');
const {ouvrir,creer,saisonRapide,journee}=require('./helpers/league-detail-carriere.cjs');

test('Carrière Monde : résultats rapides sauvegardés et réimportés, sauvegardes trafiquées refusées',()=>{
 const {raw,go,run,fermer}=ouvrir();
 try{
  let model=creer(go);
  go('export');
  assert.equal(saisonRapide(run).matches,90,'même point de départ que league-detail.cjs');

  // Deux semaines réelles : les résultats rapides passent la validation de sauvegarde et l'import.
  for(let week=0;week<2;week++)model=journee(model,go);
  const text=go('export').meta.exportText,state=JSON.parse(text).state;
  assert.ok(state.history.some(r=>r.competitionId==='nationale'),'la Nationale a joué en résultats rapides');
  go('import',{text});

  // Sauvegardes trafiquées refusées.
  const forged=JSON.parse(text);
  for(const breakage of [s=>{s.leagueDetail.detailed=['inconnu'];},s=>{s.leagueDetail.extra=1;},s=>{s.leagueDetail.detailed=['urc','elite'];},s=>{s.leagueDetail.pending=[];},s=>{s.leagueDetail.salt=-1;},s=>{delete s.leagueDetail.salt;}]){
   const copy=JSON.parse(JSON.stringify(forged));breakage(copy.state);
   const r=raw('import',{text:JSON.stringify(copy)});assert.equal(r.ok,false);assert.match(r.error,/Championnats actifs/);
  }
 }finally{fermer();}
});
