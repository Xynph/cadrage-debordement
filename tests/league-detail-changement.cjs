'use strict';
// Championnats actifs « comme FM » : choix détaillé / résultats rapides par championnat du Monde.
// Changement en cours de partie (Paramètres), sur une partie de deux semaines enregistrée puis réimportée.
const test=require('node:test');
const assert=require('node:assert/strict');
const {ouvrir,creer,journee}=require('./helpers/league-detail-carriere.cjs');

test('Carrière Monde : changement de championnats détaillés prévu, puis appliqué à la journée suivante',()=>{
 const {raw,go,run,fermer}=ouvrir();
 try{
  let model=creer(go);
  for(let week=0;week<2;week++)model=journee(model,go);
  go('import',{text:go('export').meta.exportText});

  // Changement en cours de partie (Paramètres) : prévu, puis appliqué à la journée suivante.
  model=go('league_detail_set',{detailed:['prem','jlo-d1']});
  assert.deepEqual(model.clubLife.leagueDetail.pending,['elite','prem','jlo-d1']);
  assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l=>l.detailed).map(l=>l.id),['elite','urc'],'aucun effet avant la journée suivante');
  assert.equal(raw('league_detail_set',{detailed:['nulle-part']}).ok,false);
  assert.equal(raw('league_detail_set',{detailed:[],extra:1}).ok,false);
  model=journee(model,go);
  const applied=JSON.parse(run('JSON.stringify(S.leagueDetail)'));
  assert.deepEqual([applied.detailed,applied.pending],[['elite','prem','jlo-d1'],null],'appliqué dès la journée suivante');
  assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l=>l.detailed).map(l=>l.id),['elite','prem','jlo-d1']);
 }finally{fermer();}
});
