'use strict';
// Un manager à dix partout joue la même carrière, au bit près, qu'un manager sans attributs : même graine, deux matchs joués ;
// (diplôme fédéral : les autres donnaient un petit appui à l'entraînement, passé dans les attributs) ;
// un manager qui a tout à vingt, non (les attributs sont bien branchés).
const {test}=require('node:test'),assert=require('node:assert/strict');
const M=require('./helpers/carriere-monde.cjs');
const manager={genre:'h',prenom:'Bastien',nom:'Orvalle',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-h15'},passe:'pro',poste:5,diplome:'initial',rugby:'equilibre',caractere:'calme',clubCoeur:null};
function carriere(note){
 const jeu=M.ouvrir({testVm:true,hebdomadaire:true,rapide:true,passeManager:true,diplomesManager:true,attributsManager:note!==null});
 try{
  const m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:29,manager}));
  if(note!==null)jeu.bridge.vm.run(`for(const k in S.attributsManager.valeurs)S.attributsManager.valeurs[k]=S.attributsManager.depart[k]=${note};0`);
  M.jouer(jeu,m,2);
  return jeu.bridge.vm.run("JSON.stringify(S,(k,v)=>k==='attributsManager'?undefined:v)");
 }finally{jeu.fermer();}
}
test('dix partout = sans attributs, au bit près ; vingt partout = une autre carrière',{timeout:1500000},()=>{
 const sans=carriere(null);assert.equal(carriere(10)===sans,true,'manager neutre');assert.equal(carriere(20)===sans,false,'attributs branchés');
});
