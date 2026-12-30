'use strict';
// Récap de la saison passée (model.seasonRecap) : exécuté dans la VM du jeu, injecté comme nativeDecisions
// (worker.cjs), appelé par world-model.cjs à l'arrêt de fin de saison (S.phase 'ended', aucun direct).
// Calcul à la volée depuis S, sans rien écrire dans S (contrat temp/recap-saison-contrat.md, 30/11/2026) :
// même sauvegarde → même récap ; mémoire par saison, semaine et longueur de l'historique (coût nul ailleurs).
// Lecture seule : aucune fonction appelée ici ne modifie l'état, ne tire au hasard ni ne sauvegarde.
module.exports=function nativeSeasonRecapFactory(){
 const GRADES=['A+','A','A-','B+','B','B-','C+','C','C-','D'];
 const MENTION={'A+':'Exceptionnel',A:'Excellent','A-':'Très bien','B+':'Bien',B:'Assez bien','B-':'Correct','C+':'Passable',C:'Moyen','C-':'Fragile',D:'Insuffisant'};
 const WORDS={champion:'CHAMPION',finalist:'FINALISTE',semi:'DEMI-FINALISTE',quarter:'QUART DE FINALISTE',playoff:'BARRAGISTE',qualified:'QUALIFIÉ',promoted:'PROMU',maintained:'MAINTENU',relegated:'RELÉGUÉ',eliminated:'NON QUALIFIÉ'};
 const PHASE_LABELS={final:'Finale',semi:'Demi-finale',quarter:'Quart de finale',r16:'Huitième de finale',barrage:'Barrage',elimination:'Match éliminatoire','third-place':'Petite finale',access:'Barrage d’accession',promotion:'Barrage'};
 const OBJECTIVE_LABELS={rank:'Rang',wins:'Victoires',points:'Points',cash:'Trésorerie'};
 const REGULAR=new Set(['league','pool']),CUPS=new Set(['champions','challenge']);
 const clamp=i=>Math.max(0,Math.min(GRADES.length-1,i));
 const num=v=>typeof v==='number'&&Number.isFinite(v);
 const person=p=>({id:p.id,name:p.name,pos:p.pos,age:p.age});
 // Choix déterministe d'une variante (même saison, même club → même phrase).
 const pick=(list,key)=>{let h=2166136261;for(const ch of key){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return list[(h>>>0)%list.length];};
 const lastName=name=>String(name||'').trim().split(/\s+/).pop()||'';
 // Identité de S par WeakMap (pas WeakRef : une WeakRef garde S en vie jusqu'à la fin du tour de boucle, soit toute une partie jouée en synchrone, et les sauvegardes rouvertes s'empilaient en mémoire).
 let cacheKey=null,cacheText=null,cacheState=new WeakMap(),derniereCloture=null;

 // Barème (contrat, choix du chef de chantier) : indices 0 (A+) → 9 (D).
 function gradeResults(f){
  const v=f.verdict.code;
  if(v==='champion')return f.verdict.regularRank===1?0:1;
  if(v==='finalist'||v==='promoted')return 2;
  if(v==='semi')return 3;
  if(v==='quarter'||v==='playoff')return 4;
  if(v==='relegated')return 9;
  const n=f.leagueSize,r=f.verdict.regularRank;
  return r<=n/3?5:r<=2*n/3?6:7;
 }
 function gradePlayers(f){
  const k=f.xvMine;let i=k>=4?1:k===3?2:k===2?3:k===1?4:7;
  if(!f.seasonPlayer||!(f.seasonPlayer.moyenne>=7))i++;
  return clamp(i);
 }
 function gradeYouth(f){
  const n=f.launched.length;let i=n>=3?1:n===2?3:n===1?4:7;
  if(f.launched.some(p=>num(p.ratingStart)&&num(p.rating)&&p.rating<p.ratingStart))i++;
  // Blessures survenues pendant la saison (compteur persisté, blessures-saison.cjs) : ≥ 12 → deux crans, ≥ 8 → un cran.
  if(f.injuries>=35)i+=2;else if(f.injuries>=28)i++;
  return clamp(i);
 }
 function gradeFinances(f){return f.targetMet?(f.result<0?2:1):(f.result>0?4:7);}
 function gradeSupport(f){
  const m=f.mood;let i=!num(m)?8:m>=70?1:m>=55?3:m>=40?5:8;
  if(num(f.moraleStart)&&num(f.moraleEnd)&&f.moraleEnd<f.moraleStart)i++;
  if(num(f.fill)&&f.fill<0.8)i++;
  return clamp(i);
 }
 function gradeBoard(f){
  // Sans objectif évalué : B (aucun reproche chiffré possible), corrigé par la confiance.
  let i=f.total?(f.met===f.total?1:f.met/f.total>=0.75?4:f.met/f.total>=0.5?6:f.met/f.total>=0.25?8:9):4;
  if(num(f.trustStart)&&num(f.trustEnd)){const d=f.trustEnd-f.trustStart;if(d>=10)i--;else if(d<=-20)i+=2;else if(d<=-10)i++;}
  return clamp(i);
 }
 function grades(f){
  const g={res:gradeResults(f),jou:gradePlayers(f),rel:gradeYouth(f),fin:gradeFinances(f),sup:gradeSupport(f),con:gradeBoard(f)};
  g.gen=clamp(Math.round((2*g.res+g.jou+g.rel+g.fin+g.sup+g.con)/7));
  return g;
 }

 // Citations (≤ 8 mots) : contenu de jeu, selon la note et les faits ; « titre » réservé au champion.
 // Jamais une louange qui contredit le verdict, la confiance ou un chiffre affiché : confiance en baisse de 10 points ou
 // plus, ou verdict décevant (relégué, éliminé, maintenu de justesse) → aucune citation laudative du conseil ni du général.
 function quotes(f,g,key){
  const v=f.verdict.code,n=f.leagueSize,r=f.verdict.regularRank,q={};
  const trustDrop=num(f.trustStart)&&num(f.trustEnd)&&f.trustEnd-f.trustStart<=-10;
  const trustUp=num(f.trustStart)&&num(f.trustEnd)&&f.trustEnd>f.trustStart;
  const decevant=v==='relegated'||v==='eliminated'||(v==='maintained'&&r>2*n/3);
  const sombre=trustDrop||decevant;
  const res={
   champion:['Champions : une saison qui restera.','Le titre récompense toute une saison.','Sur le toit du championnat !'],
   finalist:['Une finale perdue, mais quelle saison.','Finalistes : la dernière marche était haute.','Si près du but, cette finale.'],
   semi:['Demi-finalistes, le dernier carré atteint.','Battus aux portes de la finale.'],
   quarter:['Qualifiés, mais sortis en quart.','Les phases finales, puis la sortie.'],
   playoff:['Un barrage, et l’aventure s’arrête là.','Le barrage nous a été fatal.'],
   qualified:['Qualifiés : la place est prise.','Le contrat sportif est rempli.'],
   promoted:['Promus : l’étage supérieur nous attend !','La montée, au bout de l’effort.'],
   relegated:['Relégués : une saison à reconstruire.','La descente, un coup dur pour tous.'],
   eliminated:r<=n/3?['Bien classés, mais hors des phases finales.','Il a manqué peu pour aller plus loin.']:['Hors des phases finales cette saison.','Non qualifiés, il faudra viser plus haut.']
  };
  res.maintained=r<=n/3?['Bien classés, sans phases finales cette fois.','Haut du tableau, sans phases finales.']:r<=2*n/3?['Saison moyenne, au milieu du tableau.','Ni exploit ni naufrage cette saison.']:['Le maintien, et rien de plus.','Une saison difficile, le maintien assuré.'];
  q.res=pick(res[v],key+':res');
  const sp=f.seasonPlayer;
  if(g.jou<=2)q.jou=sp&&sp.moyenne>=7?pick([lastName(sp.name)+' a porté l’équipe toute la saison.',f.xvMine+' des nôtres au XV de la saison.'],key+':jou'):f.xvMine+' des nôtres au XV de la saison.';
  else if(g.jou<=5)q.jou=f.xvMine>0?pick([f.xvMine===1?'Un seul des nôtres au XV de la saison.':f.xvMine+' des nôtres au XV de la saison.','Des individualités, mais peu de leaders.'],key+':jou'):pick(['Un effectif homogène, sans vraie star.','Du collectif, mais personne au-dessus.'],key+':jou');
  else q.jou=f.xvMine===0?pick(['Aucun des nôtres au XV de la saison.','Trop peu de joueurs à leur niveau.'],key+':jou'):'Trop peu de joueurs à leur niveau.';
  const nl=f.launched.length,regress=f.launched.some(p=>num(p.ratingStart)&&num(p.rating)&&p.rating<p.ratingStart);
  // Beaucoup de blessures (≥ 28) : la relève ne se dit jamais sans l'infirmerie (la note en tient déjà compte).
  const infirmerie=f.injuries>=28;
  q.rel=infirmerie&&g.rel>=4?'L’infirmerie a freiné la relève.':nl===0?pick(['Aucun jeune lancé cette saison.','La relève attend toujours sa chance.'],key+':rel'):regress?(infirmerie?'Jeunes fragiles, infirmerie pleine.':'Des jeunes lancés, mais encore fragiles.'):nl===1?(infirmerie?'Un jeune lancé, malgré l’infirmerie pleine.':'Un jeune lancé dans le grand bain.'):infirmerie?pick([nl+' jeunes lancés, malgré l’infirmerie pleine.','Des jeunes lancés, mais l’infirmerie déborde.'],key+':rel'):pick([nl+' jeunes lancés, l’avenir est là.','La relève a pris sa place.'],key+':rel');
  // Le signe de la variation de trésorerie commande la citation sur la caisse.
  q.fin=f.targetMet?(f.result>0?pick(['Trésorerie en hausse.','Objectif tenu.'],key+':fin'):f.result===0?'Objectif tenu, trésorerie stable.':'Objectif tenu.'):(f.result<0?pick(['Les finances inquiètent le conseil.','Les caisses se vident, il faut réagir.'],key+':fin'):'Objectif financier manqué.');
  const moraleBaisse=num(f.moraleStart)&&num(f.moraleEnd)&&f.moraleEnd<f.moraleStart;
  if(num(f.fill)&&f.fill<0.8&&g.sup>=4)q.sup='Des tribunes trop souvent clairsemées.';
  else if(moraleBaisse&&(g.sup>=4||f.moraleStart-f.moraleEnd>=10))q.sup='Le vestiaire a perdu de sa confiance.';
  else q.sup=g.sup<=2?(moraleBaisse?'Les tribunes ont vibré toute la saison.':pick(['Les tribunes ont vibré toute la saison.','Un public conquis, un vestiaire uni.'],key+':sup')):g.sup<=5?pick(['Un public fidèle, mais exigeant.','Des tribunes fidèles, sans folie.'],key+':sup'):'Le public gronde, il faut le reconquérir.';
  if(!f.total)q.con=trustDrop?'Sans cap chiffré, la confiance recule.':'Le conseil n’a fixé aucun cap chiffré.';
  else if(f.met===f.total)q.con=trustDrop?'Objectifs tenus, confiance en baisse.':decevant?'Objectifs tenus, verdict décevant.':pick(['Le conseil salue une saison maîtrisée.','Objectifs tenus, le conseil est satisfait.'],key+':con');
  else if(f.met===0)q.con=v==='champion'?(f.rankMissed?'Le titre, mais l’objectif de rang manqué.':'Le titre, mais des objectifs manqués.'):trustUp?'Objectifs manqués, mais la confiance progresse.':'Aucun objectif tenu, le conseil s’impatiente.';
  else q.con=trustDrop?'Objectifs en partie manqués, confiance en baisse.':trustUp?'Objectifs en partie manqués, la confiance progresse.':'Le conseil attend davantage la saison prochaine.';
  if(v==='champion'&&trustDrop)q.gen='Le titre, mais le conseil doute.';
  else if(v==='champion'&&g.gen<=2)q.gen='Une saison historique pour le club.';
  else if(v==='champion')q.gen='Le titre, mais des chantiers restent ouverts.';
  else if(v==='relegated')q.gen=g.gen<=5?'Relégués, malgré des signaux encourageants.':'Une saison noire, tout est à revoir.';
  else if(sombre)q.gen=g.gen<=5?(trustDrop?'Du bon, mais le conseil doute.':'Du bon, mais un verdict décevant.'):g.gen<=7?'Une saison décevante, il faut réagir.':'Une saison noire, tout est à revoir.';
  else q.gen=g.gen<=2?pick(['Une saison réussie, à prolonger.','Le club avance dans le bon sens.'],key+':gen'):g.gen<=5?pick(['Une saison correcte, des bases à consolider.','Du bon et du moins bon.'],key+':gen'):g.gen<=7?'Une saison décevante, il faut réagir.':'Une saison noire, tout est à revoir.';
  return q;
 }

 // Meilleure place de la saison régulière et la plus longue période passée à cette place (la première en cas d'égalité).
 function bestRun(rounds){
  if(!rounds.length)return null;
  const rank=Math.min(...rounds.map(r=>r.rank));let best=null,cur=null;
  rounds.forEach((r,i)=>{
   if(r.rank===rank){cur=cur&&rounds[i-1].rank===rank?{rank,from:cur.from,to:r.round}:{rank,from:r.round,to:r.round};if(!best||cur.to-cur.from>best.to-best.from)best={...cur};}
   else cur=null;
  });
  return best;
 }

 // Verdict : titre, finale, montée/descente (composition de la saison suivante), sinon dernière rencontre à élimination.
 function verdictOf(ctx){
  const {champion,finalist,clubId,regularRank,zoneKind,knockouts,nextLeague,leagueId,leagueSize,hasPlayoffZones}=ctx;
  if(champion===clubId)return 'champion';
  if(finalist===clubId)return 'finalist';
  if(nextLeague&&nextLeague!==leagueId)return regularRank<=leagueSize/2?'promoted':'relegated';
  const last=knockouts[knockouts.length-1];
  if(last){
   if(last.phase==='access'||last.phase==='promotion')return zoneKind==='relegation-playoff'?'maintained':'playoff';
   if(!last.won){
    if(last.phase==='semi'||last.phase==='third-place')return 'semi';
    if(last.phase==='quarter')return 'quarter';
    if(last.phase==='final')return 'finalist';
    return 'playoff';
   }
   return 'qualified';
  }
  if(zoneKind==='playoff'||zoneKind==='bye')return 'qualified';
  return hasPlayoffZones&&!ctx.hasRelegation?'eliminated':'maintained';
 }

 // Places par groupe de poste (même découpage que les équipes-types de match-notes.cjs).
 const MINI_XV=5,NUMEROS_XV=[[1],[2],[3],[4,5],[6,7,8],[9],[10],[11,14],[12,13],[15]];
 function composerClubXv(squad,championnat){
  let groupeDe=null;try{groupeDe=nativeSystems.domain('matchNotes').groupeDe;}catch(e){return null;}
  if(typeof groupeDe!=='function')return null;
  const rangs=squad.filter(x=>x.t.matchs>=MINI_XV&&typeof x.t.moyenne==='number')
   .sort((a,b)=>b.t.moyenne-a.t.moyenne||b.t.matchs-a.t.matchs||(a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0));
  const pris=NUMEROS_XV.map(()=>[]);
  for(const x of rangs){const g=groupeDe(x.p.pos);if(g>=0&&pris[g].length<NUMEROS_XV[g].length)pris[g].push(x);}
  const retenus=[];
  pris.forEach((liste,g)=>{
   const places=new Array(NUMEROS_XV[g].length).fill(null),reste=liste.slice();
   // Le numéro 8 revient au joueur inscrit à ce poste, s'il est retenu.
   if(g===4){const k=reste.findIndex(x=>x.p.pos==='Numéro 8');if(k>=0)places[2]=reste.splice(k,1)[0];}
   for(const x of reste)places[places.indexOf(null)]=x;
   places.forEach((x,k)=>{if(x)retenus.push([NUMEROS_XV[g][k],x]);});
  });
  if(!retenus.length)return null;
  retenus.sort((a,b)=>a[0]-b[0]);
  const auChampionnat=new Set((championnat?.players||[]).filter(j=>j.mine).map(j=>j.id));
  const players=retenus.map(([numero,x])=>({...person(x.p),numero,...x.t,noteMatch:x.t.moyenne,ratingStart:x.ratingStart,rating:x.rating,championnat:auChampionnat.has(x.p.id)}));
  const somme=cle=>players.reduce((a,j)=>a+(j[cle]||0),0),moyenne=cle=>Math.round(somme(cle)/players.length*10)/10;
  return {players,mini:MINI_XV,bilan:{moyenne:moyenne('moyenne'),age:moyenne('age'),essais:somme('essais'),points:somme('points'),hommeDuMatch:somme('hommeDuMatch'),
   jeunes:players.filter(j=>j.age<=23).length,championnat:players.filter(j=>j.championnat).length}};
 }

 function compute(m,club,cloture){
  const W=CDWorldCareer,season=S.season,clubId=S.club,own=S.clubs[clubId];
  const leagueId=W.leagueId(S),league=S.worldMode.leagues[leagueId];
  if(!league||!own)return null;
  const mLeague=(m.leagues||[]).find(l=>l.id===leagueId);
  const rowsFinal=mLeague?mLeague.rows:[],leagueSize=rowsFinal.length;
  const regularRank=rowsFinal.findIndex(r=>r.id===clubId)+1;
  const myRow=rowsFinal[regularRank-1]||{};
  const zoneKind=myRow.zone?.kind||null,zones=mLeague?.zones||[];
  const seasonHistory=S.history.filter(r=>r.season===season);
  const mine=seasonHistory.filter(r=>Array.isArray(r.pair)&&r.pair.includes(clubId));
  const side=r=>r.pair[0]===clubId?0:1;
  const scoreOf=r=>{const s=side(r);return [r.score[s],r.score[1-s]];};

  // Saison régulière : journées du club dans sa ligue, rang exact après chaque journée (même table que le classement).
  const regular=mine.filter(r=>r.competitionId===leagueId&&REGULAR.has(r.phase)).sort((a,b)=>(a.competitionRound-b.competitionRound)||String(a.date).localeCompare(String(b.date)));
  const leagueHistory=S.history.filter(r=>r.season===season&&r.competitionId===leagueId&&REGULAR.has(r.phase));
  const rounds=regular.map(r=>{
   const k=r.competitionRound,table=W.rows({...S,history:S.history.filter(h=>h.season!==season||h.competitionId!==leagueId||!REGULAR.has(h.phase)||h.competitionRound<=k)},leagueId);
   const sc=scoreOf(r),s=side(r);
   return {round:k+1,opponent:club(r.pair[1-s]),home:s===0&&!r.neutral,neutral:!!r.neutral,score:sc,result:sc[0]>sc[1]?'V':sc[0]<sc[1]?'D':'N',rank:table.findIndex(x=>x.clubId===clubId)+1};
  });
  const leagueRounds=Math.max(0,...S.worldMode.fixtures.filter(f=>f.competitionId===leagueId&&REGULAR.has(f.phase)).map(f=>f.round+1));
  const split={home:{won:0,drawn:0,lost:0},away:{won:0,drawn:0,lost:0}};let tries=0;
  for(const r of regular){const s=side(r),sc=scoreOf(r),b=split[s===0&&!r.neutral?'home':'away'];b[sc[0]>sc[1]?'won':sc[0]<sc[1]?'lost':'drawn']++;if(Array.isArray(r.tries))tries+=Number(r.tries[s])||0;}
  const record={played:myRow.played|0,won:myRow.won|0,drawn:myRow.drawn|0,lost:myRow.lost|0,pf:myRow.pf|0,pa:myRow.pa|0,diff:(myRow.pf|0)-(myRow.pa|0),points:myRow.points|0,bonus:myRow.bonus|0,tries,home:split.home,away:split.away};
  // Bilan toutes compétitions de la saison (championnat, phases finales, coupes d'Europe) : mêmes matchs que les feuilles de match.
  const overall={played:0,won:0,drawn:0,lost:0,pf:0,pa:0,tries:0,homeMatches:0};
  for(const r of mine){const s=side(r),sc=scoreOf(r);overall.played++;overall[sc[0]>sc[1]?'won':sc[0]<sc[1]?'lost':'drawn']++;overall.pf+=sc[0];overall.pa+=sc[1];if(Array.isArray(r.tries))overall.tries+=Number(r.tries[s])||0;if(s===0&&!r.neutral&&Number.isInteger(r.affluence))overall.homeMatches++;}
  record.overall=overall;
  const rankBest=bestRun(rounds);let rankWorst=null,streak=null,cur=null;
  rounds.forEach((r,i)=>{
   if(!rankWorst||r.rank>rankWorst.rank)rankWorst={rank:r.rank,round:r.round};
   if(r.result==='V'){cur=cur?{n:cur.n+1,from:cur.from,to:r.round}:{n:1,from:r.round,to:r.round};if(!streak||cur.n>streak.n)streak={...cur};}else cur=null;
  });

  // Phases finales nationales du club (coupes d'Europe à part : le verdict porte sur le championnat).
  const knockouts=mine.filter(r=>!REGULAR.has(r.phase)&&!CUPS.has(r.competitionId)).sort((a,b)=>String(a.date).localeCompare(String(b.date))||(a.week-b.week)).map(r=>{
   const s=side(r),sc=scoreOf(r);
   const won=r.winner!==undefined&&r.winner!==null?r.winner===clubId:sc[0]>sc[1];
   return {phase:r.phase,label:PHASE_LABELS[r.phase]||String(r.phase),opponent:club(r.pair[1-s]),home:s===0&&!r.neutral,neutral:!!r.neutral,score:sc,won};
  });
  const next=id=>S.worldMode.nationale?.movement?.[id]||S.worldMode.movement?.[id]||S.worldMode.japan?.movement?.[id]||null;
  const ids=Object.keys(S.worldMode.leagues);
  const nextLeague=ids.find(id=>{const n=next(id);return Array.isArray(n)&&n.includes(clubId);})||null;
  // En D2 japonaise, finalist contient le 2e du classement, qualifié pour le barrage d’accession.
  const finalist=leagueId==='jlo-d2'?null:league.finalist;
  const code=verdictOf({champion:league.champion,finalist,clubId,regularRank,zoneKind,knockouts,nextLeague,leagueId,leagueSize,
   hasPlayoffZones:zones.some(z=>['playoff','bye'].includes(z.kind)),hasRelegation:zones.some(z=>String(z.kind).startsWith('relegation'))});
  let highlight=null;
  const finalMatch=knockouts.find(k=>k.phase==='final');
  if(finalMatch)highlight={...finalMatch,reason:'Finale'};
  else if(knockouts.length)highlight={...knockouts[knockouts.length-1],reason:'Dernier match de phase finale'};
  else{const best=rounds.filter(r=>r.result==='V').sort((a,b)=>(b.score[0]-b.score[1])-(a.score[0]-a.score[1])||a.round-b.round)[0];if(best)highlight={phase:'league',label:'Journée '+best.round,opponent:best.opponent,home:best.home,neutral:best.neutral,score:best.score,won:true,reason:'Plus large victoire'};}
  if(highlight)highlight.venue=highlight.neutral?'Terrain neutre':highlight.home?(own.stadium||''):(S.clubs[highlight.opponent.id]?.stadium||'');

  const standings=rowsFinal.map((r,i)=>({rank:i+1,club:club(r.id),played:r.played|0,won:r.won,drawn:r.drawn,lost:r.lost,pf:r.pf|0,pa:r.pa|0,diff:r.pf-r.pa,bonus:r.bonus,points:r.points,zone:r.zone?{kind:r.zone.kind,label:r.zone.label}:null,champion:league.champion===r.id,finalist:finalist===r.id,mine:r.id===clubId}));

  // Joueurs : totaux de la saison (feuilles de match, toutes compétitions).
  const st=S.matchNotes,current=st&&st.saison===season;
  const totals=p=>{const j=current?st.joueurs?.[p.id]:null,n=j?j.s[0]:0;return {matchs:n,moyenne:n?Math.round(j.s[1]/n)/10:null,essais:n?j.s[3]:0,points:n&&j.s.length>10?j.s[10]:0,minutes:n?j.s[2]:0,hommeDuMatch:n?j.s[6]:0};};
  // Notes de la saison match par match (détail de l'effectif du manager, match-notes.cjs), dans l'ordre joué.
  const notesDe=id=>{const d=current?st.detail?.[id]:null;return Array.isArray(d)?d.map(r=>r[4]/10):[];};
  const programme=typeof nativeProgrammeBilan==='function'?nativeProgrammeBilan():undefined;
  // Après le 1er juillet (calJuilletObserver), la saison close se lit sur son effectif : les partis du jour y sont encore, les
  // arrivés n'y sont pas.
  const juillet=S.calendrierMutations?.juillet?.saison===season?S.calendrierMutations.juillet:null;
  const arrivesJuillet=new Set(juillet?.arrivees||[]),libresJuillet=new Set(juillet?.libres||[]);
  const partisJuillet=(juillet?.departs||[]).map(id=>{
   for(const liste of [S.economy?.freeAgents,...S.clubs.map(c=>c.players)]){const p=(liste||[]).find(q=>q.id===id);if(p)return p;}
   return null;
  }).filter(Boolean);
  const effectifSaison=juillet?(own.players||[]).filter(p=>!arrivesJuillet.has(p.id)).concat(partisJuillet.filter(p=>!(own.players||[]).includes(p))):own.players||[];
  // Empruntés (prets-entrants.cjs) : leur contrat n'est pas le nôtre.
  const empruntes=new Set((S.pretsEntrants?.prets||[]).filter(l=>l.statut==='en-cours').map(l=>l.joueur));
  const finDeContrat=p=>!empruntes.has(p.id)&&(libresJuillet.has(p.id)||Number.isInteger(p.contractEnd)&&p.contractEnd<=season);
  const squad=effectifSaison.map(p=>{
   // Projeter la reprise sur une copie avec le programme courant et le joueur source pour reconnaître son club.
   const next=JSON.parse(JSON.stringify(p));
   ageDevelopmentPlayerWithoutPotentialReview(next,season,{joueur:p,programme});
   return {p,t:totals(p),ratingStart:num(p.dev?.seasonStart)?Math.round(p.dev.seasonStart):null,rating:num(next.rating)?Math.round(next.rating):null};
  });
  const eligible=squad.filter(x=>x.t.matchs>=10&&num(x.t.moyenne)).sort((a,b)=>b.t.moyenne-a.t.moyenne||(a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0));
  const seasonPlayer=eligible[0]?{...person(eligible[0].p),...eligible[0].t}:null;
  const joues=squad.filter(x=>x.t.matchs>0).sort((a,b)=>b.t.matchs-a.t.matchs||(b.t.moyenne-a.t.moyenne)||(a.p.id<b.p.id?-1:1));
  // Le joueur de la saison figure toujours dans le mur (il remplace le dernier si le tri par matchs l'a laissé de côté).
  const mur=joues.slice(0,12);
  if(seasonPlayer&&!mur.some(x=>x.p.id===seasonPlayer.id)){const sx=joues.find(x=>x.p.id===seasonPlayer.id);if(sx)mur[11]=sx;}
  const list=mur.map(x=>({...person(x.p),...x.t,ratingStart:x.ratingStart,rating:x.rating,notes:notesDe(x.p.id),contractEnd:Number.isInteger(x.p.contractEnd)?x.p.contractEnd:null}));
  const playerTotals=squad.reduce((a,x)=>({points:a.points+(x.t.points||0),tries:a.tries+(x.t.essais||0)}),{points:0,tries:0});
  const launched=squad.filter(x=>x.p.age<=21&&x.t.matchs>=1).sort((a,b)=>b.t.matchs-a.t.matchs||(a.p.id<b.p.id?-1:1)).map(x=>({...person(x.p),matchs:x.t.matchs,moyenne:x.t.moyenne,ratingStart:x.ratingStart,rating:x.rating}));
  const variations=squad.filter(x=>num(x.ratingStart)&&num(x.rating)&&x.rating!==x.ratingStart);
  const hausse=x=>x.rating>x.ratingStart;
  const parAmplitude=(a,b)=>Math.abs(b.rating-b.ratingStart)-Math.abs(a.rating-a.ratingStart)||(a.p.id<b.p.id?-1:1);
  // La Relève affiche les six premières lignes dans cet ordre : garder les hausses prioritaires.
  const progressions=variations.sort((a,b)=>Number(hausse(b))-Number(hausse(a))||parAmplitude(a,b))
   .slice(0,8).map(x=>({...person(x.p),ratingStart:x.ratingStart,rating:x.rating}));

  // XV de la saison du championnat du club (créé en fin de saison régulière par les notes de match).
  let xv=null;
  try{
   const fiche=(nativeSystems.domain('matchNotes').project().equipeType?.ligues||[]).find(l=>l.manager&&l.saison&&l.saison.saison===season);
   if(fiche){const players=fiche.saison.joueurs.map(j=>{const o={id:j.id,name:j.name,pos:j.pos,age:j.age,numero:j.numero,poste:j.poste,matchs:j.matchs,noteMatch:j.noteMatch,club:club(j.club.id),mine:j.club.id===clubId};for(const k of ['portraitIndex','appearanceBankVersion','appearanceId','appearanceAge','sourcePlayerId','portraitPath'])if(j[k]!==undefined)o[k]=j[k];return o;});xv={players,mine:players.filter(p=>p.mine).length};}
  }catch(e){xv=null;}

  // XV de la saison de NOTRE club : les meilleures moyennes par poste (toutes compétitions, au moins MINI_XV matchs).
  // Poste sans joueur éligible : maillot vide (le numéro manque dans la liste).
  const clubXv=composerClubXv(squad,xv);

  // Finances : cumuls de la saison (budget du club), relevés hebdomadaires, objectif de trésorerie du conseil.
  const budget=S.clubBudget?.clubs?.[clubId]||S.clubBudget?.clubs?.[String(clubId)]||{};
  const cashHistory=(Array.isArray(S.cashHistory)?S.cashHistory:[]).filter(h=>h.saison===season).map((h,i)=>({week:i+1,date:h.date,cash:h.cash}));
  const cashEnd=Math.round(cloture?.cash??own.cash);
  const cashStart=num(budget.depart)?Math.round(budget.depart):cashHistory.length?cashHistory[0].cash:cashEnd;
  if(cashHistory.at(-1)?.cash!==cashEnd)cashHistory.push({week:cashHistory.length+1,date:W.calendarToday(S),cash:cashEnd});
  const board=S.nativeBoardCalendar&&S.nativeBoardCalendar.season===season?S.nativeBoardCalendar:null;
  const cashObjective=(board?.objectives||[]).find(o=>o.type==='cash');
  const cashTarget=cashObjective?cashObjective.target:0;
  const homeGames=seasonHistory.filter(r=>r.pair[0]===clubId&&!r.neutral&&Number.isInteger(r.affluence));
  const capacity=Number.isFinite(own.stadiumCapacity)?own.stadiumCapacity:null;
  const average=homeGames.length?Math.round(homeGames.reduce((a,r)=>a+r.affluence,0)/homeGames.length):null;
  const finances={cashStart,cashEnd,result:cashEnd-cashStart,revenue:Math.round(cloture?.recettes??(budget.recettes||0)),charges:Math.round(cloture?.charges??(budget.charges||0)),wages:Math.round(budget.salaires||0),cashHistory,cashTarget,
   targetMet:cashObjective&&cashObjective.status!=='pending'&&cashObjective.status!=='unverified'?cashObjective.status==='met':cashEnd>=cashTarget,
   attendance:{average,capacity,fill:average!==null&&capacity?Math.round(average/capacity*1000)/1000:null,homeMatches:homeGames.length}};

  // Conseil : objectifs de la saison et confiance (S.trust ; début = « previous » du plus ancien bilan de la saison).
  const achieved={rank:regularRank,wins:own.won,points:own.points};
  const objectives=(board?.objectives||[]).map(o=>{
   // Les anciennes décisions ne conservaient que le verdict, pas la trésorerie à l'échéance.
   const value=o.type==='cash'?o.achieved:achieved[o.type];
   return {type:o.type,label:OBJECTIVE_LABELS[o.type]||o.type,target:o.target,achieved:num(value)?value:null,status:o.status};
  });
  const judged=objectives.filter(o=>o.status==='met'||o.status==='missed');
  const reviews=(S.careerManagement?.boardHistory||[]).filter(h=>h.season===season);
  const trustStart=reviews.length&&num(reviews[reviews.length-1].previous)?reviews[reviews.length-1].previous:num(S.trust)?S.trust:null;
  const boardOut={objectives,met:judged.filter(o=>o.status==='met').length,total:judged.length,trustStart,trustEnd:num(S.trust)?S.trust:null};

  const groups=(Array.isArray(S.groupHistory)?S.groupHistory:[]).filter(h=>h.saison===season);
  const mood=typeof budgetHumeur==='function'?budgetHumeur():null;
  const fans={mood:num(mood)?mood:null,moraleStart:groups.length?groups[0].morale:null,moraleEnd:groups.length?groups[groups.length-1].morale:null};
  const contracts=squad.filter(x=>finDeContrat(x.p)).sort((a,b)=>b.t.matchs-a.t.matchs||(a.p.id<b.p.id?-1:1)).map(x=>({...person(x.p),matchs:x.t.matchs,moyenne:x.t.moyenne,...(typeof recapContratEtat==='function'?recapContratEtat(x.p):null)}));
  // Retraites au passage (rollDevelopmentYear : âge + 1 ≥ retireAge), sous contrat ou non : comptées dans les départs.
  const retraites=squad.filter(x=>Number.isInteger(x.p.dev?.retireAge)&&x.p.age+1>=x.p.dev.retireAge).map(x=>({...person(x.p),matchs:x.t.matchs,moyenne:x.t.moyenne}));
  const trophies=(m.leagues||[]).filter(l=>l.champion?.id===clubId).map(l=>l.name);

  // Blessures survenues pendant la saison (S.blessuresSaison, compteur persisté ; absent : ancienne sauvegarde → zéro).
  const bs=S.blessuresSaison&&S.blessuresSaison.saison===season?S.blessuresSaison:null;
  const who=id=>{for(const p of own.players||[])if(String(p.id)===id)return person(p);for(const c of S.clubs)for(const p of c.players||[])if(String(p.id)===id)return person(p);return {id,name:'',pos:'',age:null};};
  const injuries={count:bs?bs.nombre:0,weeks:bs?bs.semaines:0,longest:bs&&bs.plusLongue?{...who(bs.plusLongue.id),weeks:bs.plusLongue.semaines}:null,
   mostHit:bs?Object.entries(bs.joueurs).sort((a,b)=>b[1][0]-a[1][0]||b[1][1]-a[1][1]||(a[0]<b[0]?-1:1)).slice(0,3).map(([id,j])=>({...who(id),count:j[0],weeks:j[1]})):[]};
  // Joueurs disponibles semaine par semaine (relevé du groupe) : seulement les semaines réellement relevées, sinon rien.
  const dispo=groups.filter(h=>Number.isInteger(h.dispo)).map(h=>({date:h.date,n:h.dispo}));
  const availability=dispo.length>=2?{seuil:23,weeks:dispo}:null;
  // Soirée de fin de saison (lecture seule, rien n'est écrit ni tiré) : révélation, départs et arrivées du 1er juillet,
  // effectif et masse salariale de la saison suivante. Départ = retraite, transfert ou pré-contrat conclu, contrat qui
  // s'achève sans prolongation voulue ; arrivée = accord ou pré-contrat signé (calJoueMouvements, calendrier-mutations.cjs).
  const soiree=(()=>{
   const trouve=id=>{for(const c of S.clubs)for(const p of c.players||[])if(String(p.id)===String(id))return p;return null;};
   const mouvements=typeof calJoueMouvements==='function'?calJoueMouvements():[];
   const rev=squad.filter(x=>x.p.age<=21&&x.t.matchs>=5&&num(x.t.moyenne)&&x.p.id!==seasonPlayer?.id)
    .sort((a,b)=>b.t.moyenne-a.t.moyenne||b.t.matchs-a.t.matchs||(a.p.id<b.p.id?-1:1))[0];
   const nomClub=id=>{const c=id==null?null:club(id);return c&&c.name?c.name:'';};
   const departs=[],vus=new Set();
   const ajouter=(x,raison,vers)=>{if(vus.has(x.p.id))return;vus.add(x.p.id);departs.push({...person(x.p),matchs:x.t.matchs,moyenne:x.t.moyenne,raison,...(vers?{vers}:{})});};
   for(const x of squad)if(Number.isInteger(x.p.dev?.retireAge)&&x.p.age+1>=x.p.dev.retireAge)ajouter(x,'retraite');
   for(const m of mouvements)if(m.de===clubId){const x=squad.find(y=>y.p.id===m.playerId);if(x)ajouter(x,'transfert',nomClub(m.vers));}
   // Ventes et pré-contrats déjà exécutés le 1er juillet.
   for(const x of squad){
    if(!juillet?.departs.includes(x.p.id)||libresJuillet.has(x.p.id))continue;
    const chez=S.clubs.find(c=>c.id!==clubId&&c.players.includes(x.p));
    if(chez)ajouter(x,'transfert',nomClub(chez.id));
   }
   for(const x of squad){
    if(!finDeContrat(x.p))continue;
    const e=typeof recapContratEtat==='function'?recapContratEtat(x.p):null;
    // Déjà libre : seul un « Prolonger » choisi ici le retient.
    if(e&&(e.choix==='prolonger'||!libresJuillet.has(x.p.id)&&e.delegue===true&&e.staffDepart!==true&&e.choix!=='liberer'))continue;
    ajouter(x,'contrat');
   }
   const arrivees=[];
   for(const m of mouvements){
    if(m.vers!==clubId)continue;
    const p=trouve(m.playerId);if(!p)continue;
    const t=totals(p);
    arrivees.push({...person(p),moyenne:t.moyenne,matchs:t.matchs,salaire:Math.round(m.salaire||0),de:nomClub(m.de)});
   }
   // Arrivés le 1er juillet : transferts et pré-contrats annoncés ; les prêtés rentrés comptent sans être des arrivées.
   const venus=(own.players||[]).filter(p=>arrivesJuillet.has(p.id));
   for(const p of venus){
    if(p.joinedSeason!==season+1||arrivees.some(a=>a.id===p.id))continue;
    const t=totals(p);
    arrivees.push({...person(p),moyenne:t.moyenne,matchs:t.matchs,salaire:Math.round(p.salary||0),de:p.formerClub||''});
   }
   const restent=squad.filter(x=>!vus.has(x.p.id)),rentres=venus.filter(p=>!arrivees.some(a=>a.id===p.id));
   const masse=restent.concat(rentres.map(p=>({p}))).reduce((a,x)=>a+(num(x.p.salary)?x.p.salary:0),0)+arrivees.reduce((a,x)=>a+x.salaire,0);
   // Ce qui t'attend (30/12/2026) : jeune encore au club qui a le plus gagné cette saison, succès entamés ; le record à portée
   // s'ajoute côté worker (ce-qui-attend.cjs), qui choisit les trois lignes.
   const monte=restent.filter(x=>x.p.age<=21&&x.t.matchs>=1&&num(x.ratingStart)&&num(x.rating)&&x.rating-x.ratingStart>=2)
    .sort((a,b)=>(b.rating-b.ratingStart)-(a.rating-a.ratingStart)||b.t.matchs-a.t.matchs||(a.p.id<b.p.id?-1:1))
    .map(x=>({...person(x.p),gain:x.rating-x.ratingStart,matchs:x.t.matchs,essais:x.t.essais}));
   let proches=[];try{proches=typeof nativeSuccesCarriere!=='undefined'?nativeSuccesCarriere.proches(S):[];}catch(e){proches=[];}
   return {revelation:rev?{...person(rev.p),...rev.t}:null,departs,arrivees,aVenir:{jeunes:monte.slice(0,4),succes:proches.slice(0,4)},
    prochaine:{label:(typeof libelleSaison==='function'?libelleSaison:String)(season+1),effectif:restent.length+rentres.length+arrivees.length,masse:Math.round(masse)}};
  })();
  const verdict={code,word:WORDS[code],regularRank};
  let defisSaison=null;try{const dc=typeof nativeSystems!=='undefined'?nativeSystems.domain('defisConseil'):null;defisSaison=dc?dc.bilanSaison(S,season):null;}catch(e){defisSaison=null;}
  const facts={verdict,injuries:injuries.count,leagueSize,xvMine:xv?xv.mine:0,seasonPlayer,launched,targetMet:finances.targetMet,result:finances.result,mood:fans.mood,moraleStart:fans.moraleStart,moraleEnd:fans.moraleEnd,fill:finances.attendance.fill,met:boardOut.met,total:boardOut.total,rankMissed:objectives.some(o=>o.type==='rank'&&o.status==='missed'),trustStart,trustEnd:boardOut.trustEnd};
  const idx=grades(facts),letters={},mentions={};
  for(const k of Object.keys(idx)){letters[k]=GRADES[idx[k]];mentions[k]=MENTION[letters[k]];}
  return {season,label:(typeof libelleSaison==='function'?libelleSaison:String)(season),club:club(clubId),
   league:{id:leagueId,name:mLeague?.name||leagueId,rounds:leagueRounds},verdict,highlight,record,rounds,rankBest,rankWorst,winStreak:streak,knockouts,standings,xv,clubXv,bilanCourrier:!!S.clubMail?.mails?.some(c=>c.type==='bilan_championnat'&&c.bilan?.saison===season),
   players:{seasonPlayer,list,totals:playerTotals},
   youth:{launched,progressions},injuries,availability,
   finances,board:boardOut,fans,contracts,retraites,trophies,soiree,grades:letters,mentions,quotes:quotes(facts,idx,season+':'+clubId),
   // Défis de période du conseil de la saison (defis-conseil.cjs) : lecture seule, absent sans la marque (aucune note n'en dépend).
   ...(defisSaison?{defisConseil:defisSaison}:{})};
 }
 // Récit de la saison (recit-saison.cjs, pur) : ajouté après le calcul, absent hors VM du jeu.
 const ajouterRecit=r=>{if(r&&typeof nativeRecitSaison!=='undefined'){const t=nativeRecitSaison.build(r);if(t)r.recit=t;}return r;};

 return {
  GRADES,MENTION,WORDS,
  // Tests : citations à partir de faits et de notes donnés.
  quotes,bestRun,
  // Tests : oublie la mémoire (calcul refait au prochain appel).
  reset(){cacheKey=cacheText=null;cacheState=new WeakMap();},
  // Récap à l'arrêt de fin de saison, null ailleurs (et pour un sélectionneur sans club : S.club reste l'ancien club). `club(id)` : résumé de club du model ({id,name,abbr,color,presentation}).
  // Dernière clôture lue par ce récap (null hors de l'arrêt de fin de saison) : Finances la reprend (club-strategy.cjs).
  cloture(){return derniereCloture;},
  project(m,club){
   derniereCloture=null;
   if(!S||S.phase!=='ended'||S.live||S.national?.role?.club===false)return null;
   // Sélection en attente de la prochaine ouverture : « saison suivante » grisée, récap inaccessible ; ni récap ni solde
   // clos (copie de la bascule, ≈ 3 s) ces jours-là. Même règle que canAdvanceSeason (international-native.cjs).
   if(typeof nativeSaisonEnAttente==='function'&&nativeSaisonEnAttente())return null;
   const own=S.clubs[S.club];
   const cloture=typeof budgetBilanCloture==='function'?budgetBilanCloture():null;
   derniereCloture=cloture;
   // Mémoire : même carrière (objet S), même saison, semaine et historique ; plus les rares données qui bougent encore à
   // l'arrêt (trésorerie, effectif, confiance, blessures).
   const key=[S.season,S.worldMode?.week,S.history.length,S.club,own?.cash,own?.players?.length,S.trust,S.blessuresSaison?.nombre,S.blessuresSaison?.semaines,cloture?.cash,cloture?.recettes,cloture?.charges,JSON.stringify(S.manager?.recapContrats??null),S.clubMail?.seq,S.manager?.delegation?.contracts,typeof calJoueMouvements==='function'?calJoueMouvements().length:0].join(':');
   if(key!==cacheKey||!cacheState.has(S)){cacheText=JSON.stringify(ajouterRecit(compute(m,club,cloture)));cacheKey=key;cacheState=new WeakMap([[S,true]]);}
   return JSON.parse(cacheText);
  }
 };
};
