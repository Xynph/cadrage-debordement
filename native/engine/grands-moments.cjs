'use strict';
// Grands moments du club (02/01/2027) : titre, montée, qualification pour une finale, finale perdue. Exécuté dans la VM du jeu,
// injecté comme nativeSuccesCarriere (worker.cjs), appelé par world-model.cjs (model.grandsMoments) ; l'écran est
// native/godot/ui/contextual/grand_moment_view.gd.
// Fonction PURE en lecture seule : rien n'est écrit dans S, aucun tirage. Tout vient des faits déjà gardés :
//  - saison en cours : S.worldMode (championnats, coupes, rencontres), S.history, relevé de la mémoire du club, notes de match ;
//    un résultat validé mais pas encore clos (du match au lundi) compte tout de suite : la scène suit le match, pas la semaine ;
//  - saisons closes : S.memoireClub (moments, saisons) et le détail des archives du Monde (phases finales).
// Rend null, ou {actuels:[fiche], passes:[fiche]} : `actuels`, moments de la saison que l'écran joue une fois ; `passes`, titres et
// montées gardés par la mémoire du club, à revoir depuis Club › Histoire › Souvenirs.
// Fiche : {cle, genre, saison, date, competition:{id,nom}, adversaire:{id,nom}|null, pour, contre, tour, depart?, arrivee?,
//  bilan:{v,n,d}|null, capitaine, realisateur, marqueur, jeune, chemin:[{phase,adversaire,pour,contre,gagne}], rencontre?,
//  manches? (barrage en deux matchs : pour et contre sont alors les points marqués et encaissés sur les deux), barrage? (finale perdue, montée encore possible)}
//  `tour` : combien de moments de ce genre le club du manager a déjà vécus, dans l'ordre des dates (scènes et textes tournent avec lui).
// Limite : la division d'accession anglaise n'échange pas de club avec l'élite (world-career.cjs, premExchange) : pas de montée à jouer.
module.exports=function nativeGrandsMomentsFactory(){
 const MONTEES={nationale:'accession',accession:'elite','jlo-d2':'jlo-d1'};
 // Divisions dont le champion monte à coup sûr : le panneau suit le titre. Ailleurs, la montée a sa propre scène le jour où elle est acquise.
 const MONTE_D_OFFICE=new Set(['nationale','accession']);
 const AVANT=Object.fromEntries(Object.entries(MONTEES).map(([a,b])=>[b,a]));
 const BARRAGES={nationale:'access-nationale',accession:'access'},JAPON='jlo-d1-d2';
 const COUPES=['champions','challenge'],ORDINAIRES=new Set(['league','pool']);
 // Notes de match, détail d'un joueur (match-notes.cjs) : adversaire, puis score dans les deux derniers champs.
 const ADV=1;
 const memeClub=(a,b)=>a!==null&&a!==undefined&&Number(a)===Number(b);
 const nomClub=(s,id)=>String(s.clubs?.[id]?.name||'');
 const parDate=(a,b)=>String(a.date).localeCompare(String(b.date));

 function joueurs(lignes){
  const meilleur=k=>lignes.filter(j=>j[k]>0).sort((a,b)=>b[k]-a[k]||b[2]-a[2]||(a[0]<b[0]?-1:1))[0];
  const p=meilleur(4),e=meilleur(3);
  return {realisateur:p?{id:p[0],nom:p[1],n:p[4]}:null,marqueur:e?{id:e[0],nom:e[1],n:e[3]}:null};
 }
 // Révélation de la saison en cours : même règle que la soirée de fin de saison (season-recap.cjs, `soiree`). Une saison close
 // n'a plus ces moyennes : pas de jeune dans ses souvenirs, plutôt qu'un autre visage que le premier soir.
 function revelation(s){
  const st=s.matchNotes?.saison===s.season?s.matchNotes:null,moyenne=p=>{const j=st?.joueurs?.[p.id]?.s;return j&&j[0]?{n:j[0],m:Math.round(j[1]/j[0])/10}:{n:0,m:0};};
  const tous=(s.clubs[s.club]?.players||[]).map(p=>({p,...moyenne(p)})),ordre=(a,b)=>b.m-a.m||(a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0);
  const premier=tous.filter(x=>x.n>=10).sort(ordre)[0];
  const r=tous.filter(x=>x.p.age<=21&&x.n>=5&&x.p.id!==premier?.p.id).sort((a,b)=>b.m-a.m||b.n-a.n||(a.p.id<b.p.id?-1:1))[0];
  return r?{id:String(r.p.id),nom:String(r.p.name||''),age:r.p.age,n:r.n}:null;
 }
 function saisonDe(s,ligne,jeune){
  return ligne?{bilan:{v:ligne.bilan[0],n:ligne.bilan[1],d:ligne.bilan[2]},capitaine:ligne.capitaine?{...ligne.capitaine,n:ligne.joueurs.find(j=>j[0]===ligne.capitaine.id)?.[2]??0}:null,...joueurs(ligne.joueurs),jeune}
   :{bilan:null,capitaine:null,realisateur:null,marqueur:null,jeune:null};
 }
 const pas=(s,phase,pair,score,vainqueur)=>{
  const i=memeClub(pair[0],s.club)?0:1,a=score[i]|0,b=score[1-i]|0;
  return {phase,adversaire:{id:pair[1-i],nom:nomClub(s,pair[1-i])},pour:a,contre:b,gagne:vainqueur===null||vainqueur===undefined?a>b:memeClub(vainqueur,s.club)};
 };
 const notre=(s,pair)=>Array.isArray(pair)&&pair.some(id=>memeClub(id,s.club));
 // Matchs à élimination de la saison en cours dans cette compétition, dans l'ordre joué.
 const cheminActuel=(s,id)=>(s.history||[]).filter(r=>r.season===s.season&&r.competitionId===id&&!ORDINAIRES.has(r.phase)&&notre(s,r.pair)&&Array.isArray(r.score))
  .sort(parDate).map(r=>({...pas(s,r.phase,r.pair,r.score,r.winner),date:r.date}));
 const cheminPasse=(s,saison,id)=>((s.worldMode.yearbook||[]).find(y=>y.season===saison)?.detail?.ko||[])
  .filter(k=>k[0]===id&&notre(s,[k[2],k[3]])).map(k=>pas(s,k[1],[k[2],k[3]],[k[4],k[5]],k[6]));
 // Du coup de sifflet validé au lundi, l'historique n'a pas encore notre match : la carrière vue avec lui (copie, rien n'est écrit).
 function duSoir(s){
  const l=s.live,f=l?.worldContext;
  if(!l)return s;
  if(l.finished!==true||s.worldMode.resultConfirmed!==true||!f?.id||f.competitionId==='amical'||!notre(s,l.pair)||(s.history||[]).some(r=>r.fixtureId===f.id))return null;
  const r={season:s.season,competitionId:f.competitionId,phase:f.phase,pair:l.pair.slice(),score:l.score.slice(),tries:(l.tries||[]).slice(),stats:l.stats,...(l.winner!==undefined?{winner:l.winner}:{}),date:f.date,week:s.worldMode.week??f.week,fixtureId:f.id,neutral:!!f.neutral};
  return {...s,live:null,history:(s.history||[]).concat(r)};
 }
 // Champion d'une compétition, notre finale du soir comprise.
 function issue(s,id,c){
  if(c.champion!==null&&c.champion!==undefined)return c.champion;
  const r=(s.history||[]).find(x=>x.season===s.season&&x.competitionId===id&&x.phase==='final'&&notre(s,x.pair));
  if(!r)return null;
  if(r.winner!==undefined&&r.winner!==null)return r.winner;
  return r.score[0]===r.score[1]?null:r.pair[r.score[0]>r.score[1]?0:1];
 }
 // Arrivé en cours de saison : un match n'est à nous que si nos joueurs y ont des notes (elles ne sont tenues que pour notre club).
 function jouePourNous(s,m){
  const h=(s.managerMobility?.history||[]).at(-1);
  if(!h||h.toClub!==s.club||h.arrivalSeason!==s.season||h.departureSeason!==s.season)return true;
  return !!m&&Object.values(s.matchNotes?.detail||{}).some(l=>Array.isArray(l)&&l.some(x=>Array.isArray(x)&&memeClub(x[ADV],m.adversaire.id)&&x.at(-2)===m.pour&&x.at(-1)===m.contre));
 }
 // Barrage de montée gagné : en un match en France, en deux manches au Japon (départage officiel : points de classement d'abord).
 function barrageGagne(s,ligue){
  const siens=id=>(s.history||[]).filter(r=>r.season===s.season&&r.competitionId===id&&notre(s,r.pair)).sort(parDate);
  if(BARRAGES[ligue]){const r=siens(BARRAGES[ligue]).at(-1),b=r&&pas(s,r.phase,r.pair,r.score,r.winner);return b?.gagne?{...b,date:r.date}:null;}
  const pair=(s.worldMode.japan?.pairs||[]).find(x=>x.lowerId===s.club),legs=pair?siens(JAPON):[];
  if(legs.length!==2)return null;
  let d=null;try{d=CDWorldJapan.promotionDecision(pair,legs.map(r=>({fixtureId:r.fixtureId,pair:r.pair,score:r.score,tries:r.tries,conversions:(r.stats||[]).map(x=>x.conversions)})));}catch(e){d=null;}
  return d?.promoted?totalDe(s,legs.map(r=>({...pas(s,r.phase,r.pair,r.score),date:r.date}))):null;
 }
 function totalDe(s,manches){
  const m=manches.at(-1);
  return {...m,gagne:true,pour:manches.reduce((n,x)=>n+x.pour,0),contre:manches.reduce((n,x)=>n+x.contre,0),manches:manches.map(x=>({pour:x.pour,contre:x.contre}))};
 }

 function project(etat,nom){
  if(!etat||!etat.worldMode?.leagues||!Number.isSafeInteger(etat.club)||etat.national?.role?.club===false)return null;
  const s=duSoir(etat);
  if(!s)return null;
  const w=s.worldMode,comp=id=>({id,nom:String(nom(id)||'')});
  const memoire=s.memoireClub&&typeof s.memoireClub==='object'?s.memoireClub:{},siens=(memoire.moments||[]).filter(x=>x.club===s.club);
  const lignes=new Map((memoire.saisons||[]).filter(l=>l.club===s.club).map(l=>[l.saison,l]));
  const date=String((typeof CDWorldCareer!=='undefined'?CDWorldCareer.calendarToday(etat):'')||'').slice(0,10);
  const ligue=Object.keys(w.leagues).find(id=>(w.leagues[id].members||[]).includes(s.club))||null;
  const competitions=[...(ligue?[[ligue,w.leagues[ligue]]]:[]),...COUPES.map(id=>[id,w.europe?.[id]])].filter(([,c])=>c);

  // Combien de fois déjà ? Archives des saisons dirigées ici, puis la saison en cours dans l'ordre des dates.
  const ici=new Set([...lignes.keys()]),annees=[...(w.annualResults||[]),...(w.yearbook||[])].filter(y=>ici.has(y.season));
  const compter=(cle,y)=>[...Object.values(y[cle]||{}),...COUPES.map(id=>y.europe?.[id]?.[cle.slice(0,-1)])].filter(id=>memeClub(id,s.club)).length;
  const sacre=x=>x.genre==='titre'||x.champion===true;
  const avantTitres=Math.max(annees.reduce((n,y)=>n+compter('champions',y),0),siens.filter(x=>sacre(x)&&x.saison<s.season).length);
  const avantPerdues=annees.reduce((n,y)=>n+compter('finalists',y),0);

  const actuels=[];let releve;
  const saison=()=>{
   if(releve===undefined){let l=null;try{l=nativeSystems.domain('memoireClub').releve(s);}catch(e){l=null;}releve=saisonDe(s,l,l?revelation(s):null);}
   return releve;
  };
  for(const [id,c] of competitions){
   const gagnant=issue(s,id,c),champion=memeClub(gagnant,s.club),decide=gagnant!==null&&gagnant!==undefined;
   const finale=(w.fixtures||[]).find(f=>f.competitionId===id&&f.phase==='final'&&notre(s,[f.homeId,f.awayId]));
   if(!champion&&!finale)continue;
   const chemin=cheminActuel(s,id),jouee=chemin.find(x=>x.phase==='final')||null,base={saison:s.season,competition:comp(id)};
   const dernier=jouee||(()=>{const r=(s.history||[]).filter(x=>x.season===s.season&&x.competitionId===id&&notre(s,x.pair)).sort(parDate).at(-1);return r?{...pas(s,r.phase,r.pair,r.score,r.winner),date:r.date}:null;})();
   if(!jouePourNous(s,dernier))continue;
   if(champion){
    actuels.push({cle:'titre:'+s.season+':'+id,genre:'titre',...base,date:dernier?.date||date,adversaire:jouee?.adversaire??null,pour:jouee?.pour??null,contre:jouee?.contre??null,
     ...(MONTE_D_OFFICE.has(id)?{depart:comp(id),arrivee:comp(MONTEES[id])}:{}),...saison(),chemin});
   }else if(jouee&&decide){
    // Finaliste d'une division française du bas : le barrage de montée se joue encore.
    const b=BARRAGES[id],f=b&&(w.fixtures||[]).find(x=>x.competitionId===b&&notre(s,[x.homeId,x.awayId])),joue=b&&(s.history||[]).some(r=>r.season===s.season&&r.competitionId===b&&notre(s,r.pair));
    const autre=f?memeClub(f.homeId,s.club)?f.awayId:f.homeId:null;
    actuels.push({cle:'perdue:'+s.season+':'+id,genre:'finale_perdue',...base,date:jouee.date,adversaire:jouee.adversaire,pour:jouee.pour,contre:jouee.contre,
     ...(b&&!joue?{barrage:{date:f?.date??null,adversaire:autre===null?null:{id:autre,nom:nomClub(s,autre)}}}:{}),...saison(),chemin});
   }else if(!jouee&&!decide){
    const autre=memeClub(finale.homeId,s.club)?finale.awayId:finale.homeId;
    actuels.push({cle:'finale:'+s.season+':'+id,genre:'finale',...base,date:chemin.at(-1)?.date||date,adversaire:{id:autre,nom:nomClub(s,autre)},pour:null,contre:null,
     rencontre:{id:finale.id,date:finale.date},...saison(),chemin});
   }
  }
  // Montée gagnée sans le titre : le barrage.
  const avantMontees=siens.filter(x=>x.genre==='montee'&&x.champion!==true&&x.saison<s.season).length;
  const b=ligue&&MONTEES[ligue]?barrageGagne(s,ligue):null;
  if(b&&jouePourNous(s,b.manches?{...b,...b.manches.at(-1)}:b))actuels.push({cle:'montee:'+s.season,genre:'montee',saison:s.season,date:b.date||date,competition:comp(MONTEES[ligue]),depart:comp(ligue),arrivee:comp(MONTEES[ligue]),
   adversaire:b.adversaire,pour:b.pour,contre:b.contre,...(b.manches?{manches:b.manches}:{}),...saison(),chemin:[...cheminActuel(s,ligue),b]});
  actuels.sort((a,b)=>parDate(a,b)||(a.genre==='montee')-(b.genre==='montee'));
  // Rang de chacun. Une finale atteinte compte comme finale, jouée ou non : deux finales la même saison n'ont pas les mêmes mots.
  const finales=actuels.filter(a=>a.genre!=='montee'&&(a.genre==='finale'||a.chemin.some(x=>x.phase==='final')));
  let nTitres=0,nPerdues=0;
  for(const a of actuels){
   if(a.genre==='titre')a.tour=avantTitres+nTitres++;
   else if(a.genre==='finale_perdue')a.tour=avantPerdues+nPerdues++;
   else if(a.genre==='finale')a.tour=avantTitres+avantPerdues+finales.indexOf(a);
   else a.tour=avantMontees;
  }

  // À revoir : titres et montées de la mémoire du club, finales perdues des archives (et de la saison en cours).
  const passes=[];let nM=0,nT=avantTitres-siens.filter(x=>sacre(x)&&x.saison<s.season).length;
  for(const x of siens.slice().sort(parDate)){
   if(x.genre!=='titre'&&x.genre!=='montee')continue;
   const titre=sacre(x),avant=x.genre==='montee'?AVANT[x.info]:x.info,id=titre?avant:x.info,monte=x.genre==='montee';
   if(!id)continue;
   const cle=titre?'titre:'+x.saison+':'+id:'montee:'+x.saison,tour=titre?nT++:nM++,souvenir={genre:x.genre,date:x.date},meme=actuels.find(a=>a.cle===cle);
   if(meme){passes.push({...meme,souvenir});continue;}
   const ligne=lignes.get(x.saison)||null,chemin=x.saison===s.season?cheminActuel(s,avant):cheminPasse(s,x.saison,avant);
   let barrage=null;
   if(!titre){
    const manches=cheminPasse(s,x.saison,BARRAGES[avant]||JAPON);
    barrage=manches.length>1?totalDe(s,manches):manches[0]||null;
    if(barrage)chemin.push(barrage);
   }
   passes.push({cle,genre:titre?'titre':'montee',saison:x.saison,date:x.date,competition:comp(id),adversaire:x.adversaire!==null?{id:x.adversaire,nom:nomClub(s,x.adversaire)}:barrage?.adversaire??null,
    pour:x.pour??barrage?.pour??null,contre:x.contre??barrage?.contre??null,...(barrage?.manches?{manches:barrage.manches}:{}),tour,...(monte?{depart:comp(avant),arrivee:comp(MONTEES[avant])}:{}),
    ...saisonDe(s,ligne,null),chemin,souvenir});
  }
  let nP=0;
  for(const y of w.yearbook||[]){
   if(!ici.has(y.season))continue;
   for(const id of [...Object.keys(y.finalists||{}),...COUPES]){
    const chemin=cheminPasse(s,y.season,id),f=chemin.find(x=>x.phase==='final');
    if(f&&!f.gagne)passes.push({cle:'perdue:'+y.season+':'+id,genre:'finale_perdue',saison:y.season,date:'',competition:comp(id),adversaire:f.adversaire,pour:f.pour,contre:f.contre,tour:Math.max(0,avantPerdues-perduesDetaillees(s,ici))+nP++,...saisonDe(s,lignes.get(y.season)||null,null),chemin});
   }
  }
  for(const a of actuels)if(a.genre==='finale_perdue')passes.push(a);
  return actuels.length||passes.length?{actuels,passes}:null;
 }
 // Finales perdues dont les archives gardent le détail (les plus anciennes n'ont plus que le nom du finaliste).
 const perduesDetaillees=(s,ici)=>(s.worldMode.yearbook||[]).filter(y=>ici.has(y.season)).reduce((n,y)=>n+[...Object.keys(y.finalists||{}),...COUPES].filter(id=>{const f=cheminPasse(s,y.season,id).find(x=>x.phase==='final');return f&&!f.gagne;}).length,0);
 return {project};
};
