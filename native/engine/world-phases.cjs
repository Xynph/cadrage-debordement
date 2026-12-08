'use strict';
// Tableau des phases finales (Compétitions › Phases finales) : le tableau projeté avec le classement du jour, puis les
// affiches et résultats réels. Lecture seule : rien n'est écrit dans la partie, aucun tirage, aucun hasard.
// Les affiches viennent des fonctions de règlement de chaque compétition (spec.build, world-career.cjs phaseSpec) ;
// les résultats « supposés » ci-dessous ne servent qu'à lire la forme du tableau et ne quittent jamais ce fichier.
// Injecté tel quel dans la VM (factory.toString()) : aucune dépendance.
function factory(){
 const forms=new Map();
 const assumed=(f,side)=>({fixtureId:f.id,competitionId:f.competitionId,season:f.season,phase:f.phase,pair:[f.homeId,f.awayId],
  score:side?[10,20]:[20,10],tries:side?[1,2]:[2,1],winner:side?f.awayId:f.homeId});
 const numbers=n=>Array.from({length:n},(_,i)=>i+1);
 // Forme du tableau, indépendante des clubs : les têtes de série sont leurs numéros (1 = premier). `from` d'un camp :
 // {seed} qualifié direct, {winner:j} vainqueur de la j-ième affiche du tour précédent, {reseed:'best'|'worst', via:j}
 // quand le règlement reclasse les vainqueurs (via = l'affiche d'origine si le mieux classé gagne toujours).
 function form(spec){
  if(forms.has(spec.formKey))return forms.get(spec.formKey);
  const seeds=numbers(spec.count),results=[],stages=[];
  const shape=(f,sides)=>({id:f.id,date:f.date??f.dateWindow?.[0]??null,neutral:!!f.neutral,sides});
  spec.phases.forEach((phase,k)=>{
   if(!k){stages.push(spec.build(phase,seeds,[]).map(f=>shape(f,[{seed:f.homeId},{seed:f.awayId}])));return;}
   const previous=spec.build(spec.phases[k-1],seeds,results);
   const outcomes=[];
   for(let mask=0;mask<1<<previous.length;mask++){
    const winners=previous.map((f,j)=>mask>>j&1?f.awayId:f.homeId);
    const next=spec.build(phase,seeds,results.concat(previous.map((f,j)=>assumed(f,mask>>j&1))));
    outcomes.push({winners,next,keys:next.map(f=>[f.homeId,f.awayId].map(club=>winners.includes(club)?'w'+winners.indexOf(club):'s'+club))});
   }
   const favourites=outcomes[0];
   stages.push(favourites.next.map((f,i)=>{
    const keys=favourites.keys[i];
    const fixed=keys.filter(key=>outcomes.every(o=>o.keys[i].includes(key)));
    const sides=keys.map((key,side)=>{
     if(fixed.includes(key))return key[0]==='s'?{seed:Number(key.slice(1))}:{winner:Number(key.slice(1))};
     const club=side?f.awayId:f.homeId;
     return {reseed:club===Math.min(...favourites.winners)?'best':'worst',via:Number(key.slice(1))};
    });
    return shape(f,sides);
   }));
   results.push(...previous.map(f=>assumed(f,0)));
  });
  forms.set(spec.formKey,stages);
  return stages;
 }
 // Têtes de série du jour : celles du moteur une fois la saison régulière finie, sinon le classement actuel ; aucune
 // tant que rien n'est joué (l'ordre d'avant la 1re journée ne dit rien).
 function seedsOf(spec){
  if(spec.seeds)return {seeds:spec.seeds,basis:'qualified'};
  if(spec.projected&&spec.projected.length>=spec.count)return {seeds:spec.projected.slice(0,spec.count),basis:'projected'};
  return {seeds:null,basis:'none'};
 }
 function tree(spec){
  const {seeds,basis}=seedsOf(spec),stages=[],acquired=[];
  const records=new Map(spec.records.map(r=>[r.fixtureId,r]));
  const installed=new Map(spec.installed.map(f=>[f.id,f]));
  const seedNumber=club=>seeds&&seeds.includes(club)?seeds.indexOf(club)+1:null;
  form(spec).forEach((shapes,k)=>{
   const phase=spec.phases[k];
   const real=basis==='qualified'?spec.build(phase,seeds,acquired):[];
   const matches=shapes.map((shapeOf,i)=>{
    const f=real[i]||null,id=f?f.id:shapeOf.id,record=f?records.get(id):null,planned=installed.get(id)||f;
    const sides=shapeOf.sides.map((from,side)=>{
     let club=null;
     if(f)club=side?f.awayId:f.homeId;
     else if(seeds&&from.seed)club=seeds[from.seed-1];
     else if(from.winner!==undefined&&k)club=stages[k-1].matches[from.winner].winner;
     return {clubId:club,seed:club===null?from.seed??null:seedNumber(club),
      from:from.winner!==undefined?from.winner:from.via??null,reseed:from.reseed??null};
    });
    return {id,fixtureId:planned&&installed.has(id)?id:null,date:planned?.date??planned?.dateWindow?.[0]??shapeOf.date,
     neutral:planned?!!planned.neutral:shapeOf.neutral,played:!!record,score:record?record.score.slice():null,
     winner:record?record.winner:null,sides};
   });
   // Un camp peut être connu avant que l'affiche soit publiée : le moteur la publie quand le tour précédent est fini.
   for(const f of real){const record=records.get(f.id);if(record)acquired.push(assumed(f,record.winner===f.awayId?1:0));}
   stages.push({phase,matches});
  });
  return {basis:spec.champion!==null&&spec.champion!==undefined?'done':basis,seeds:seeds?seeds.slice():null,stages};
 }
 // Écart en points du club suivi avec chaque palier : `to` dernier rang du palier ; `inside` déjà dedans, `points`
 // alors son avance sur le premier club dehors, sinon ce qui lui manque pour rejoindre le dernier dedans.
 function marks(spec,own){
  const table=spec.table||[],index=table.findIndex(r=>r.clubId===own);
  if(index<0||!table.some(r=>r.played>0))return [];
  const mine=table[index].points;
  return spec.marks.filter(to=>to<table.length).map(to=>{
   const inside=index<to;
   return {to,inside,points:inside?mine-table[to].points:table[to-1].points-mine};
  });
 }
 // Coupes : les seize qualifiés viennent de plusieurs poules ; on compare au dernier d'entre eux issu de la coupe.
 function cupMark(spec,own){
  const cut=spec.cut,mine=cut?.points.find(r=>r.clubId===own);
  if(!mine)return [];
  const seeds=seedsOf(spec).seeds||[],inside=seeds.includes(own);
  return [{to:spec.count,inside,points:inside?mine.points-cut.firstOut:cut.lastIn-mine.points}];
 }
 function tableau(spec,own){
  if(!spec)return null;
  const built=spec.phases.length?tree(spec):{basis:spec.champion!==null&&spec.champion!==undefined?'done':'none',seeds:null,stages:[]};
  return {...built,count:spec.count,champion:spec.champion??null,
   marks:spec.kind==='cup'?cupMark(spec,own):marks(spec,own),ties:spec.ties};
 }
 return Object.freeze({tableau});
}
module.exports={factory,...factory()};
