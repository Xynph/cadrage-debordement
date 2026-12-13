'use strict';
// Tableau des phases finales (native/engine/world-phases.cjs, Compétitions › Phases finales) : juste pour tous les
// formats du jeu (4, 6, 8 et 16 qualifiés, barrages, tableaux reclassés, coupes à poules, barrages entre divisions),
// en lecture seule (état et hasard intacts), puis confronté aux affiches réellement créées pendant une saison jouée.
const assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');

const FORMATS={
 elite:{count:6,stages:['barrage:2','semi:2','final:1']},
 accession:{count:6,stages:['barrage:2','semi:2','final:1']},
 nationale:{count:6,stages:['barrage:2','semi:2','final:1']},
 champ:{count:6,stages:['quarter:2','semi:2','final:1'],reseeded:true},
 srp:{count:6,stages:['elimination:2','semi:2','final:1'],reseeded:true},
 'jlo-d1':{count:6,stages:['quarter:2','semi:2','final:1']},
 'jlo-d2':{count:0,stages:[]},
 prem:{count:4,stages:['semi:2','final:1']},
 urc:{count:8,stages:['quarter:4','semi:2','final:1']},
 champions:{count:16,stages:['r16:8','quarter:4','semi:2','final:1']},
 challenge:{count:16,stages:['r16:8','quarter:4','semi:2','final:1']},
};
const IDS=Object.keys(FORMATS);
const h=context(4242,{club:29});
try{
 const read=()=>JSON.parse(h.run(`JSON.stringify(Object.fromEntries(${JSON.stringify(IDS)}.map(id=>[id,CDWorldPhases.tableau(CDWorldCareer.phaseSpec(S,id),S.club)])))`));
 const shape=t=>t.stages.map(s=>s.phase+':'+s.matches.length);
 const seedsOf=match=>match.sides.map(x=>x.seed);

 // 1. Avant la 1re journée : la forme de chaque tableau est là, sans aucun club.
 const opening=read();
 for(const [id,format]of Object.entries(FORMATS)){
  const t=opening[id];
  assert.deepEqual(shape(t),format.stages,id+' : tours du tableau');
  assert.equal(t.count,format.count,id+' : nombre de qualifiés');
  assert.equal(t.basis,'none',id+' : rien de joué');
  assert.ok(t.stages.every(s=>s.matches.every(m=>m.sides.every(x=>x.clubId===null)&&!m.played&&m.fixtureId===null)),id+' : aucun club avant la 1re journée');
  assert.ok(t.stages.every(s=>s.matches.every(m=>typeof m.date==='string')),id+' : une date par affiche');
  assert.equal(t.champion,null);
  assert.deepEqual(t.marks,[],id+' : pas d’écart sans classement');
  if(!format.count)continue;
  const seeded=t.stages.flatMap(s=>s.matches.flatMap(seedsOf)).filter(Boolean);
  assert.deepEqual(seeded.sort((a,b)=>a-b),Array.from({length:format.count},(_,i)=>i+1),id+' : chaque tête de série entre une fois');
 }
 assert.deepEqual(opening.elite.stages[0].matches.map(seedsOf),[[3,6],[4,5]],'barrages 3-6 et 4-5');
 assert.deepEqual(opening.elite.stages[1].matches.map(m=>[m.sides[0].seed,m.sides[1].from]),[[1,1],[2,0]],'1er contre le vainqueur de 4-5, 2e contre celui de 3-6');
 assert.deepEqual(opening.champ.stages[1].matches.map(m=>[m.sides[0].seed,m.sides[1].reseed,m.sides[1].from]),[[1,'worst',1],[2,'best',0]],'tableau reclassé : 1er contre le moins bien classé');
 assert.deepEqual(opening.urc.stages[0].matches.map(seedsOf),[[1,8],[2,7],[3,6],[4,5]],'quarts à huit');
 assert.deepEqual(opening.urc.stages[1].matches.map(m=>m.sides.map(x=>x.from)),[[0,3],[1,2]]);
 assert.deepEqual(opening.prem.stages[0].matches.map(seedsOf),[[1,4],[2,3]],'demies à quatre');
 assert.deepEqual(opening.champions.stages[0].matches.map(seedsOf),Array.from({length:8},(_,i)=>[i+1,16-i]),'huitièmes 1-16 à 8-9');

 // 2. La forme dit juste quels que soient les résultats : 150 tableaux au sort (surprises comprises) rejoués par les
 // fonctions de règlement, comparés camp par camp à ce que la forme annonce.
 const mismatches=h.run(`(()=>{const out=[];let x=12345;const random=()=>(x=(x*1103515245+12345)%2147483648)>>16&1;
  for(const id of ${JSON.stringify(IDS)}){
   const spec=CDWorldCareer.phaseSpec(S,id);if(!spec.phases.length)continue;
   const seeds=Array.from({length:spec.count},(_,i)=>100+i),form=CDWorldPhases.tableau({...spec,seeds:null,projected:seeds,records:[],installed:[]},-1).stages;
   for(let run=0;run<150;run++){
    const results=[];let winners=[];
    spec.phases.forEach((phase,k)=>{
     const real=spec.build(phase,seeds,results);
     real.forEach((f,i)=>{const sides=form[k].matches[i].sides,clubs=[f.homeId,f.awayId];
      for(const side of sides){
       const expected=side.reseed?(side.reseed==='best'?Math.min(...winners):Math.max(...winners)):k&&side.from!==null?winners[side.from]:seeds[side.seed-1];
       if(!clubs.includes(expected))out.push([id,phase,i,run,expected,clubs]);
      }});
     winners=real.map(f=>{const away=random();results.push({fixtureId:f.id,competitionId:f.competitionId,season:f.season,phase:f.phase,pair:[f.homeId,f.awayId],score:away?[10,20]:[20,10],tries:away?[1,2]:[2,1],winner:away?f.awayId:f.homeId});return away?f.awayId:f.homeId;});
    });
   }
  }return JSON.stringify(out.slice(0,5));})()`,120000);
 assert.deepEqual(JSON.parse(mismatches),[],'forme du tableau contredite par le règlement');

 // 3. Quatre journées : tableau projeté avec le classement du jour, sans rien écrire ni tirer au hasard.
 h.week(8,{validate:false});
 const pure=h.run(`(()=>{const before=JSON.stringify(S),random=Math.random;let draws=0;Math.random=()=>{draws++;return random();};
  try{for(const id of ${JSON.stringify(IDS)})CDWorldPhases.tableau(CDWorldCareer.phaseSpec(S,id),S.club);}finally{Math.random=random;}
  return JSON.stringify({same:before===JSON.stringify(S),draws});})()`);
 assert.deepEqual(JSON.parse(pure),{same:true,draws:0},'lecture seule : état et hasard intacts');
 const model=h.command('snapshot');
 const projected=read();
 for(const league of model.leagues){
  const t=league.bracket,format=FORMATS[league.id];
  assert.deepEqual(t.stages,projected[league.id].stages,league.id+' : le modèle porte le tableau');
  const cites=[...t.stages.flatMap(s=>s.matches.flatMap(m=>m.sides)),...t.ties.flatMap(x=>[x.home,x.away])].map(x=>x.clubId).filter(c=>c!==null);
  assert.ok(cites.every(c=>league.rows.some(r=>r.id===c)||t.clubs.some(r=>r.id===c)),league.id+' : chaque club cité est publié');
  if(!format.count||league.pools||!league.rows.some(r=>r.played>0))continue;
  assert.equal(t.basis,'projected',league.id);
  assert.deepEqual(t.seeds,league.rows.slice(0,format.count).map(r=>r.id),league.id+' : têtes de série = classement du jour');
  assert.deepEqual(t.stages[0].matches.flatMap(m=>m.sides.map(x=>x.clubId)),t.stages[0].matches.flatMap(m=>m.sides.map(x=>league.rows[x.seed-1].id)),league.id);
 }
 const played=model.leagues.filter(l=>l.rows.some(r=>r.played>0));
 assert.ok(played.some(l=>l.id===model.meta.leagueId)&&FORMATS[model.meta.leagueId].count===6,'le championnat du club suivi a joué');
 // Écarts en points du club suivi, recalculés depuis le classement publié.
 const mine=model.leagues.find(l=>l.id===model.meta.leagueId),rank=mine.rows.findIndex(r=>r.id===29),points=i=>mine.rows[i].points;
 assert.deepEqual(mine.bracket.marks,[2,6].map(to=>({to,inside:rank<to,points:rank<to?points(rank)-points(to):points(to-1)-points(rank)})),'écarts aux paliers');
 const barrage=model.leagues.find(l=>l.id==='elite').bracket.ties.find(x=>x.kind==='access');
 assert.deepEqual([barrage.away.rank,barrage.home.clubId,barrage.legs.length],[13,null,0],'barrage d’accession annoncé : 13e, finaliste à venir');

 // 4. Saison jouée semaine par semaine : toute affiche publiée par le moteur est celle du tableau, et tout club annoncé
 // d'avance dans un tour encore à publier s'y retrouve ; résultats et champion reportés ; projection de la dernière
 // heure égale aux têtes de série réellement retenues.
 const announced=new Map(),compared=new Set();
 let weeks=0;
 while(h.run("S.phase!=='ended'")&&weeks++<60){
  h.week(1,{validate:false});
  const state=JSON.parse(h.run(`JSON.stringify({fixtures:S.worldMode.fixtures.filter(f=>f.phase!=='league'&&f.phase!=='pool'),results:S.history.filter(r=>r.phase!=='league'&&r.phase!=='pool').map(r=>({id:r.fixtureId,score:r.score,winner:r.winner}))})`));
  const now=read(),results=new Map(state.results.map(r=>[r.id,r])),fixtures=new Map(state.fixtures.map(f=>[f.id,f]));
  for(const [id,t]of Object.entries(now))for(const stage of t.stages)for(const m of stage.matches){
   const f=fixtures.get(m.id);
   if(!f){for(const x of m.sides)if(x.clubId!==null&&t.basis==='qualified')announced.set(m.id+':'+x.clubId,[id,m.id,x.clubId]);continue;}
   compared.add(m.id);
   assert.equal(m.fixtureId,f.id,id);
   assert.deepEqual(m.sides.map(x=>x.clubId),[f.homeId,f.awayId],id+' '+m.id+' : affiche réelle');
   assert.equal(m.date,f.date??f.dateWindow[0],id+' '+m.id+' : date réelle');
   const r=results.get(f.id);
   assert.deepEqual([m.played,m.score,m.winner],[!!r,r?r.score:null,r?r.winner:null],id+' '+m.id+' : résultat');
  }
 }
 const w=h.state().worldMode,end=read(),byId=new Map(w.fixtures.map(f=>[f.id,f]));
 for(const [,matchId,club]of announced.values()){const f=byId.get(matchId);assert.ok(f&&[f.homeId,f.awayId].includes(club),matchId+' : club annoncé d’avance absent de l’affiche');}
 for(const [id,format]of Object.entries(FORMATS)){
  const state=w.europe[id]||w.leagues[id];
  if(!format.count)continue;
  const t=end[id];
  assert.equal(t.basis,'done',id);
  assert.equal(t.champion,state.champion,id+' : champion au bout');
  assert.equal(t.stages.at(-1).matches[0].winner,state.champion,id+' : vainqueur de la finale');
  assert.ok(t.stages.every(s=>s.matches.every(m=>compared.has(m.id)&&m.played)),id+' : tout le tableau comparé');
  // Le tableau projeté depuis le classement final est celui que le moteur a créé.
  const again=JSON.parse(h.run(`(()=>{const spec=CDWorldCareer.phaseSpec(S,${JSON.stringify(id)});const cup=S.worldMode.europe[spec.id];
   if(cup){const seeds=cup.seeds;delete cup.seeds;const p=CDWorldCareer.phaseSpec(S,spec.id).projected;cup.seeds=seeds;return JSON.stringify([p,seeds]);}
   return JSON.stringify([CDWorldCareer.rows(S,spec.id).map(r=>r.clubId).slice(0,spec.count),spec.seeds]);})()`));
  assert.deepEqual(again[0],again[1],id+' : projection = qualifiés réels');
 }
 const final=h.command('snapshot');
 const down=final.leagues.find(l=>l.id==='jlo-d2').bracket;
 assert.deepEqual(down.ties.filter(x=>x.kind==='promotion').map(x=>x.legs.length),[2,2],'barrage japonais en deux manches');
 assert.ok(down.ties.every(x=>x.winner!==null));
 assert.ok(final.leagues.find(l=>l.id==='accession').bracket.ties.every(x=>x.legs.length===1&&x.legs[0].score),'barrages français joués');
 // 5. Saison suivante : tableaux vides, sans reste de la précédente.
 h.command('next_season',{confirmed:true});
 for(const [id,t]of Object.entries(read())){assert.equal(t.champion,null,id);assert.ok(t.stages.every(s=>s.matches.every(m=>!m.played&&m.fixtureId===null&&m.sides.every(x=>x.clubId===null))),id+' : saison 2 vierge');}
 console.log('phases PASS '+JSON.stringify({semaines:weeks,affiches:compared.size,annonces:announced.size}));
}finally{h.close();}
