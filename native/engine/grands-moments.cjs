'use strict';
// Grands moments du club (02/01/2027) : titre, montée, qualification pour une finale, finale perdue. Exécuté dans la VM du jeu,
// injecté comme nativeSuccesCarriere (worker.cjs), appelé par world-model.cjs (model.grandsMoments) ; l'écran est
// native/godot/ui/contextual/grand_moment_view.gd.
// Fonction PURE en lecture seule : rien n'est écrit dans S, aucun tirage. Tout vient des faits déjà gardés :
//  - saison en cours : S.worldMode (championnats, coupes, rencontres), S.history, relevé de la mémoire du club, notes de match ;
//  - saisons closes : S.memoireClub (moments, saisons) et le détail des archives du Monde (phases finales).
// Rend null, ou {actuels:[fiche], passes:[fiche]} : `actuels`, moments de la saison que l'écran joue une fois ; `passes`, titres et
// montées gardés par la mémoire du club, à revoir depuis Club › Histoire › Souvenirs.
// Fiche : {cle, genre, saison, date, competition:{id,nom}, adversaire:{id,nom}|null, pour, contre, tour, depart?, arrivee?,
//  bilan:{v,n,d}|null, capitaine, buteur, marqueur, jeune, chemin:[{phase,adversaire,pour,contre,gagne}], rencontre?}
//  `tour` : combien de moments de ce genre le club du manager a déjà vécus (les scènes et les textes tournent avec lui).
module.exports=function nativeGrandsMomentsFactory(){
 const MONTEES={nationale:'accession',accession:'elite',champ:'prem','jlo-d2':'jlo-d1'};
 // Divisions dont le champion monte à coup sûr : annoncé avec le titre. Ailleurs, la montée a sa propre scène le jour où elle est acquise.
 const MONTE_D_OFFICE=new Set(['nationale','accession']);
 const AVANT=Object.fromEntries(Object.entries(MONTEES).map(([a,b])=>[b,a]));
 const COUPES=['champions','challenge'],ORDINAIRES=new Set(['league','pool']);
 const memeClub=(a,b)=>a!==null&&a!==undefined&&Number(a)===Number(b);
 const nomClub=(s,id)=>String(s.clubs?.[id]?.name||'');

 function joueurs(lignes){
  const meilleur=k=>lignes.filter(j=>j[k]>0).sort((a,b)=>b[k]-a[k]||b[2]-a[2]||(a[0]<b[0]?-1:1))[0];
  const p=meilleur(4),e=meilleur(3);
  return {buteur:p?{id:p[0],nom:p[1],n:p[4]}:null,marqueur:e?{id:e[0],nom:e[1],n:e[3]}:null};
 }
 // Révélation de la saison en cours : même règle que la soirée de fin de saison (season-recap.cjs, `soiree`).
 function revelation(s){
  const st=s.matchNotes?.saison===s.season?s.matchNotes:null,moyenne=p=>{const j=st?.joueurs?.[p.id]?.s;return j&&j[0]?{n:j[0],m:Math.round(j[1]/j[0])/10}:{n:0,m:0};};
  const tous=(s.clubs[s.club]?.players||[]).map(p=>({p,...moyenne(p)})),ordre=(a,b)=>b.m-a.m||(a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0);
  const premier=tous.filter(x=>x.n>=10).sort(ordre)[0];
  const r=tous.filter(x=>x.p.age<=21&&x.n>=5&&x.p.id!==premier?.p.id).sort((a,b)=>b.m-a.m||b.n-a.n||(a.p.id<b.p.id?-1:1))[0];
  return r?{id:String(r.p.id),nom:String(r.p.name||''),age:r.p.age,n:r.n,revelation:true}:null;
 }
 // Saison close : les moyennes ne sont plus là. Le jeune (21 ans au plus à l'époque) le plus souvent aligné, encore au club.
 function jeuneDe(s,ligne){
  const ans=s.season-ligne.saison,parId=new Map((s.clubs[s.club]?.players||[]).map(p=>[String(p.id),p]));
  const r=ligne.joueurs.filter(j=>j[2]>=5&&parId.get(j[0])?.age-ans<=21).sort((a,b)=>b[2]-a[2]||(a[0]<b[0]?-1:1))[0];
  return r?{id:r[0],nom:r[1],age:parId.get(r[0]).age-ans,n:r[2],revelation:false}:null;
 }
 function saisonDe(s,ligne,jeune){
  return ligne?{bilan:{v:ligne.bilan[0],n:ligne.bilan[1],d:ligne.bilan[2]},capitaine:ligne.capitaine?{...ligne.capitaine,n:ligne.joueurs.find(j=>j[0]===ligne.capitaine.id)?.[2]??0}:null,...joueurs(ligne.joueurs),jeune}
   :{bilan:null,capitaine:null,buteur:null,marqueur:null,jeune:null};
 }
 const pas=(s,phase,pair,score,vainqueur)=>{
  const i=memeClub(pair[0],s.club)?0:1,a=score[i]|0,b=score[1-i]|0;
  return {phase,adversaire:{id:pair[1-i],nom:nomClub(s,pair[1-i])},pour:a,contre:b,gagne:vainqueur===null||vainqueur===undefined?a>b:memeClub(vainqueur,s.club)};
 };
 const notre=(s,pair)=>Array.isArray(pair)&&pair.some(id=>memeClub(id,s.club));
 // Matchs à élimination de la saison en cours dans cette compétition, dans l'ordre joué.
 const cheminActuel=(s,id)=>(s.history||[]).filter(r=>r.season===s.season&&r.competitionId===id&&!ORDINAIRES.has(r.phase)&&notre(s,r.pair)&&Array.isArray(r.score))
  .sort((a,b)=>String(a.date).localeCompare(String(b.date))).map(r=>({...pas(s,r.phase,r.pair,r.score,r.winner),date:r.date}));
 const cheminPasse=(s,saison,id)=>((s.worldMode.yearbook||[]).find(y=>y.season===saison)?.detail?.ko||[])
  .filter(k=>k[0]===id&&notre(s,[k[2],k[3]])).map(k=>pas(s,k[1],[k[2],k[3]],[k[4],k[5]],k[6]));
 // Division de la saison suivante, quand les mouvements sont connus (même lecture que le récap).
 function suivante(s){
  const w=s.worldMode;
  return Object.keys(w.leagues).find(id=>(w.nationale?.movement?.[id]||w.movement?.[id]||w.japan?.movement?.[id])?.includes?.(s.club))||null;
 }

 function project(s,nom){
  if(!s||s.live||!s.worldMode?.leagues||!Number.isSafeInteger(s.club)||s.national?.role?.club===false)return null;
  const w=s.worldMode,comp=id=>({id,nom:String(nom(id)||'')});
  const memoire=s.memoireClub&&typeof s.memoireClub==='object'?s.memoireClub:{},siens=(memoire.moments||[]).filter(x=>x.club===s.club);
  const lignes=new Map((memoire.saisons||[]).filter(l=>l.club===s.club).map(l=>[l.saison,l]));
  const date=String((typeof CDWorldCareer!=='undefined'?CDWorldCareer.calendarToday(s):'')||'').slice(0,10);
  const ligue=Object.keys(w.leagues).find(id=>(w.leagues[id].members||[]).includes(s.club))||null;
  const competitions=[...(ligue?[[ligue,w.leagues[ligue]]]:[]),...COUPES.map(id=>[id,w.europe?.[id]])].filter(([,c])=>c);

  // Combien de fois déjà ? Archives (finales et titres des saisons dirigées ici) et moments gardés.
  const ici=new Set([...lignes.keys()]),annees=[...(w.annualResults||[]),...(w.yearbook||[])].filter(y=>ici.has(y.season));
  const compter=(cle,y)=>[...Object.values(y[cle]||{}),...COUPES.map(id=>y.europe?.[id]?.[cle.slice(0,-1)])].filter(id=>memeClub(id,s.club)).length;
  const avantTitres=annees.reduce((n,y)=>n+compter('champions',y),0),avantPerdues=annees.reduce((n,y)=>n+compter('finalists',y),0);

  const actuels=[];let releve;
  const saison=()=>{
   if(releve===undefined){let l=null;try{l=nativeSystems.domain('memoireClub').releve(s);}catch(e){l=null;}releve=saisonDe(s,l,l?revelation(s):null);}
   return releve;
  };
  let titres=0,perdues=0,finales=0;
  for(const [id,c] of competitions){
   const champion=c.champion===s.club,decide=c.champion!==null&&c.champion!==undefined;
   const finale=(w.fixtures||[]).find(f=>f.competitionId===id&&f.phase==='final'&&notre(s,[f.homeId,f.awayId]));
   if(!champion&&!finale)continue;
   const chemin=cheminActuel(s,id),jouee=chemin.find(x=>x.phase==='final')||null,base={saison:s.season,competition:comp(id)};
   if(champion){
    const dernier=jouee||(s.history||[]).filter(r=>r.season===s.season&&r.competitionId===id&&notre(s,r.pair)).at(-1);
    actuels.push({cle:'titre:'+s.season+':'+id,genre:'titre',...base,date:dernier?.date||date,adversaire:jouee?.adversaire??null,pour:jouee?.pour??null,contre:jouee?.contre??null,
     tour:avantTitres+titres++,...(MONTE_D_OFFICE.has(id)?{depart:comp(id),arrivee:comp(MONTEES[id])}:{}),...saison(),chemin});
   }else if(jouee&&decide){
    actuels.push({cle:'perdue:'+s.season+':'+id,genre:'finale_perdue',...base,date:jouee.date,adversaire:jouee.adversaire,pour:jouee.pour,contre:jouee.contre,tour:avantPerdues+perdues++,...saison(),chemin});
   }else if(!jouee&&!decide){
    const autre=memeClub(finale.homeId,s.club)?finale.awayId:finale.homeId;
    actuels.push({cle:'finale:'+s.season+':'+id,genre:'finale',...base,date:chemin.at(-1)?.date||date,adversaire:{id:autre,nom:nomClub(s,autre)},pour:null,contre:null,
     tour:avantTitres+avantPerdues+finales++,rencontre:{id:finale.id,date:finale.date},...saison(),chemin});
   }
  }
  // Montée gagnée sans le titre (barrage), ou titre d'une division où la montée ne se sait qu'après.
  const montees=siens.filter(x=>x.genre==='montee');
  if(ligue&&MONTEES[ligue]&&suivante(s)===MONTEES[ligue]&&!(w.leagues[ligue].champion===s.club&&MONTE_D_OFFICE.has(ligue))){
   const barrage=(s.history||[]).filter(r=>r.season===s.season&&['access','promotion'].includes(r.phase)&&notre(s,r.pair)).at(-1);
   const b=barrage?pas(s,barrage.phase,barrage.pair,barrage.score,barrage.winner):null;
   actuels.push({cle:'montee:'+s.season,genre:'montee',saison:s.season,date:barrage?.date||date,competition:comp(MONTEES[ligue]),depart:comp(ligue),arrivee:comp(MONTEES[ligue]),
    adversaire:b?.adversaire??null,pour:b?.pour??null,contre:b?.contre??null,tour:montees.length,...saison(),chemin:[...cheminActuel(s,ligue),...(b?[b]:[])]});
  }

  // Titres et montées gardés : les mêmes fiches, depuis la mémoire du club.
  const passes=[];let nT=0,nM=0;
  for(const x of siens){
   if(x.genre!=='titre'&&x.genre!=='montee')continue;
   const sacre=x.genre==='titre'||x.champion===true,id=x.genre==='montee'&&sacre?AVANT[x.info]:x.info,monte=x.genre==='montee'||MONTE_D_OFFICE.has(id)&&x.saison===s.season;
   const cle=(sacre?'titre:'+x.saison+':'+id:'montee:'+x.saison);
   const tour=sacre?nT++:nM++,meme=actuels.find(a=>a.cle===cle);
   const souvenir={genre:x.genre,date:x.date,info:x.info};
   if(meme){passes.push({...meme,souvenir});continue;}
   const avant=x.genre==='montee'?AVANT[x.info]:id,ligne=lignes.get(x.saison)||null;
   const chemin=x.saison===s.season?cheminActuel(s,id):cheminPasse(s,x.saison,avant||id);
   if(!sacre)for(const a of ['access','access-nationale','jlo-d1-d2'])chemin.push(...cheminPasse(s,x.saison,a));
   const barrage=sacre?null:chemin.filter(c=>c.phase==='access'||c.phase==='promotion').at(-1)||null;
   passes.push({cle,genre:sacre?'titre':'montee',saison:x.saison,date:x.date,competition:comp(id),adversaire:x.adversaire!==null?{id:x.adversaire,nom:nomClub(s,x.adversaire)}:barrage?.adversaire??null,
    pour:x.pour??barrage?.pour??null,contre:x.contre??barrage?.contre??null,tour,...(monte?{depart:comp(avant),arrivee:comp(MONTEES[avant])}:{}),
    ...saisonDe(s,ligne,ligne?jeuneDe(s,ligne):null),chemin,souvenir});
  }
  // Montée constatée seulement au passage de saison (division anglaise) : l'écran la joue au début de la nouvelle.
  const recente=passes.filter(p=>p.souvenir.genre==='montee'&&p.saison===s.season-1&&!MONTE_D_OFFICE.has(p.depart?.id)).at(-1);
  if(recente)actuels.push({...recente,cle:'montee:'+recente.saison,genre:'montee',competition:recente.arrivee,tour:Math.max(0,montees.length-1)});
  return actuels.length||passes.length?{actuels,passes}:null;
 }
 return {project};
};
