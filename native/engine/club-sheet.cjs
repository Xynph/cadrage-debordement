'use strict';
// Fiche d'un club (demande de Léo, 14 novembre 2026 : « quand on clique sur le nom d'un club ou
// qu'on le recherche, il faut que ça ouvre la fiche du club, avec l'effectif et le XV type, celui
// qui revient le plus »).
//
// Deux parties :
//  1. un compteur compact des feuilles de match de chaque club pour la saison en cours
//     (`S.clubSheet.clubs`), alimenté à la fin de chaque match détaillé (crochet sur
//     `recordDevelopmentMatch`, comme les notes de match) : pour chaque joueur, le nombre de
//     titularisations par maillot (1 à 15) et le nombre d'entrées en jeu depuis le banc ;
//  2. une projection en lecture seule d'un club (`sheet(clubId)`), servie par la commande
//     `club_sheet` du worker : identité, classement, forme, résultats, prochain match,
//     confrontations avec le club du manager, effectif (la connaissance des joueurs est appliquée
//     ensuite par `projectKnowledge`, comme partout ailleurs), XV type et statistiques.
//
// XV type = pour chaque maillot 1 à 15, le joueur de l'effectif actuel le plus souvent titulaire à
// ce maillot cette saison (un joueur n'occupe qu'un maillot : attribution gloutonne par nombre de
// titularisations décroissant, égalités départagées par le total de titularisations puis
// l'identifiant — résultat déterministe). Saison pas commencée, club sans feuille (championnat en
// résultats rapides) ou maillot jamais rempli par un joueur encore au club : XV probable de la
// composition automatique (`buildSheet`), annoncé comme tel.
//
// Format compact (profil Monde proche de 24 Mio) : une chaîne par club,
//   "<matchs>|<jeton>:<maillot>x<nombre>.<maillot>x<nombre>.b<entrées> <jeton>:…"
// où <jeton> est l'empreinte FNV-1a 32 bits de l'identifiant du joueur en base 36 (7 caractères au
// plus). Les collisions au sein d'un même effectif (≈ 5·10⁻⁷) sont détectées à la lecture : le
// jeton ambigu est ignoré. Remis à zéro à chaque nouvelle saison. Anciennes sauvegardes : état
// absent = aucune feuille comptée, créé au premier match (XV probable en attendant).
//
// Clubs suivis (`S.clubSheet.followed`, 24 au plus) : commande `club_follow` ; une brève de
// résultat par club suivi à la fin de chaque journée.
const files=Object.freeze([]),commands=Object.freeze(['club_follow']);

function factory(){
 const VERSION=1,MAX_FOLLOW=24,MAX_TEXT=8000,DERNIERS_DUELS=5;
 const state=()=>typeof S==='undefined'?null:S;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(n,a,b)=>Number.isSafeInteger(n)&&n>=a&&n<=b;
 const check=(ok,message)=>{if(!ok)throw Error('Fiche club : '+message+'.');};
 function jeton(id){let h=0x811c9dc5;const t=String(id);for(let i=0;i<t.length;i++){h^=t.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}return h.toString(36);}
 const vide=s=>({version:VERSION,season:s.season,clubs:{},followed:[]});
 function etat(s){
  if(!obj(s.clubSheet))s.clubSheet=vide(s);
  if(s.clubSheet.season!==s.season){s.clubSheet.season=s.season;s.clubSheet.clubs={};delete s.clubSheet.derniers;}
  return s.clubSheet;
 }
 // Chaîne -> {n, joueurs:Map(jeton -> {m:[15 compteurs], b})}.
 function decoder(texte){
  const out={n:0,joueurs:new Map()};
  if(typeof texte!=='string'||!texte)return out;
  const [tete,corps='']=texte.split('|');out.n=Number(tete)||0;
  for(const entree of corps.split(' ')){
   if(!entree)continue;
   const [tk,parts='']=entree.split(':'),j={m:new Array(15).fill(0),b:0};
   for(const p of parts.split('.')){
    if(!p)continue;
    if(p[0]==='b'){j.b=Number(p.slice(1))||0;continue;}
    const [m,c]=p.split('x').map(Number);if(m>=1&&m<=15)j.m[m-1]=c||0;
   }
   out.joueurs.set(tk,j);
  }
  return out;
 }
 function encoder(d){
  const parts=[];
  for(const [tk,j] of [...d.joueurs.entries()].sort((a,b)=>a[0]<b[0]?-1:a[0]>b[0]?1:0)){
   const t=[];j.m.forEach((c,i)=>{if(c>0)t.push((i+1)+'x'+c);});if(j.b>0)t.push('b'+j.b);
   if(t.length)parts.push(tk+':'+t.join('.'));
  }
  return d.n+'|'+parts.join(' ');
 }
 // Fin d'un match détaillé (tous les clubs) : titulaires par maillot et entrées depuis le banc.
 function enregistrer(l){
  const s=state();if(!s||!l||!Array.isArray(l.pair)||!Array.isArray(l.sheets)||l.clubSheetRecorded)return false;
  if(l.pair.some(ci=>!int(ci,0,s.clubs.length-1)))return false;
  l.clubSheetRecorded=true;
  const st=etat(s);
  for(let side=0;side<2;side++){
   const sh=l.sheets[side],club=s.clubs[l.pair[side]];if(!sh||!club||!Array.isArray(sh.initial))continue;
   const membres=new Set(club.players.map(p=>String(p.id)));
   const initial=sh.initial.slice(0,15).map(id=>id==null?null:String(id));
   // Garde : une feuille qui ne vient pas de ce club (sélection, match spécial) n'est pas comptée.
   if(initial.filter(id=>id&&membres.has(id)).length<8)continue;
   const d=decoder(st.clubs[club.id]);d.n++;
   const fiche=id=>{const tk=jeton(id);let j=d.joueurs.get(tk);if(!j){j={m:new Array(15).fill(0),b:0};d.joueurs.set(tk,j);}return j;};
   initial.forEach((id,i)=>{if(id&&membres.has(id))fiche(id).m[i]++;});
   const titulaires=new Set(initial.filter(Boolean));
   for(const id of new Set((sh.used||[]).map(String)))if(!titulaires.has(id)&&membres.has(id)&&(Number(sh.minutes?.[id])||0)>0)fiche(id).b++;
   const texte=encoder(d);
   if(texte.length<=MAX_TEXT)st.clubs[club.id]=texte;
   // Dernier XV aligné (petit terrain du rapport adverse, idée FM27 n° 29) : quinze jetons, vide = maillot hors club.
   if(!obj(st.derniers))st.derniers={};
   st.derniers[club.id]=Array.from({length:15},(_,i)=>initial[i]??null).map(id=>id&&membres.has(id)?jeton(id):'').join('.');
  }
  return true;
 }
 // Lecture des compteurs pour l'effectif ACTUEL d'un club : {n, parJoueur:Map(id -> {m,b,total})}.
 function compteurs(s,club){
  const d=decoder(s.clubSheet?.season===s.season?s.clubSheet.clubs?.[club.id]:null),par=new Map(),vus=new Map();
  for(const p of club.players){const tk=jeton(p.id);vus.set(tk,(vus.get(tk)||0)+1);}
  for(const p of club.players){
   const tk=jeton(p.id);if(vus.get(tk)!==1)continue;
   const j=d.joueurs.get(tk);if(!j)continue;
   par.set(String(p.id),{m:j.m.slice(),b:j.b,total:j.m.reduce((a,x)=>a+x,0)});
  }
  return {n:d.n,parJoueur:par};
 }
 // XV le plus fréquent (déterministe) : couples (maillot, joueur) triés par titularisations au
 // maillot, puis titularisations totales, puis maillot et identifiant ; chaque maillot et chaque
 // joueur pris une seule fois.
 function xvFrequent(par){
  const couples=[];
  for(const [id,j] of par)j.m.forEach((c,i)=>{if(c>0)couples.push([i,id,c,j.total]);});
  couples.sort((a,b)=>b[2]-a[2]||b[3]-a[3]||a[0]-b[0]||(a[1]<b[1]?-1:a[1]>b[1]?1:0));
  const maillots=new Array(15).fill(null),pris=new Set();
  for(const [i,id,c] of couples){if(maillots[i]||pris.has(id))continue;maillots[i]={id,starts:c};pris.add(id);}
  return maillots;
 }
 function probable(club){
  if(typeof buildSheet!=='function')return {lineup:new Array(15).fill(null),bench:[]};
  try{const r=buildSheet(club);return {lineup:(r.lineup||[]).map(x=>x==null?null:String(x)),bench:(r.bench||[]).filter(x=>x!=null).map(String)};}
  catch(e){return {lineup:new Array(15).fill(null),bench:[]};}
 }
 function xvType(s,club){
  const {n,parJoueur}=compteurs(s,club),frequent=xvFrequent(parJoueur),prob=probable(club);
  const pris=new Set(frequent.filter(Boolean).map(x=>x.id));
  let completes=0;
  const slots=frequent.map((x,i)=>{
   if(x)return {jersey:i+1,id:x.id,starts:x.starts,source:'feuilles'};
   // Maillot sans titulaire encore au club : XV probable, sans doublon.
   const id=prob.lineup[i];
   if(id&&!pris.has(id)){pris.add(id);completes++;return {jersey:i+1,id,starts:parJoueur.get(id)?.m[i]||0,source:'probable'};}
   completes++;return {jersey:i+1,id:null,starts:0,source:'probable'};
  });
  // Le banc ne reprend jamais un joueur du XV type affiché à côté (cohérence de la fiche).
  const xvIds=new Set(slots.map(x=>x.id).filter(Boolean));
  const bench=[...parJoueur.entries()].filter(([id,j])=>j.b>0&&!xvIds.has(id)).sort((a,b)=>b[1].b-a[1].b||b[1].total-a[1].total||(a[0]<b[0]?-1:1)).slice(0,8).map(([id,j])=>({id,entries:j.b,starts:j.total}));
  return {matches:n,source:n===0?'probable':completes===0?'feuilles':'mixte',completed:completes,slots,bench,probableBench:n===0?prob.bench.filter(id=>!xvIds.has(id)).slice(0,8):[]};
 }
 function nomLigue(s,id){
  const reg=typeof CDWorldCareer!=='undefined'?CDWorldCareer.edition(s)?.registry?.leagues:null;
  return (reg||[]).find(l=>l.id===id)?.name||null;
 }
 function ligueDe(s,clubId){
  const leagues=s.worldMode?.leagues;if(!obj(leagues))return null;
  return Object.keys(leagues).find(id=>leagues[id].members?.includes(clubId))??null;
 }
 function resultat(r,clubId,fixture=null,venue=null){
  const side=r.pair.indexOf(clubId),pour=r.score[side],contre=r.score[1-side];
  const neutral=!!(fixture?.neutral??r.neutral);
  const outcome=pour>contre?'V':pour<contre?'D':r.winner===clubId?'V':r.winner===r.pair[1-side]?'D':'N';
  return {fixtureId:r.fixtureId??null,date:r.date??null,competitionId:r.competitionId??null,phase:r.phase??null,home:side===0&&!neutral,neutral,venue,
   opponent:r.pair[1-side],for:pour,against:contre,outcome,tries:Array.isArray(r.tries)?[r.tries[side],r.tries[1-side]]:null};
 }
 const scoreConfrontation=(r,club,saison,base=resultat(r,club))=>{
  const gagnant=CDInterclubWorld.matchWinner(r),season=r.season??saison;
  const stadium=base.neutral?nativePublishedVenue({
   id:r.fixtureId,date:r.date,competitionId:r.competitionId,phase:r.phase,homeId:r.pair[0],awayId:r.pair[1],neutral:true
  },season):null;
  return {...base,season,stadium,outcome:gagnant===null?'N':gagnant===club?'V':'D'};
 };
 const cleDuel=(a,b)=>Math.min(a,b)+':'+Math.max(a,b);
 const cleResultat=(r,saison)=>(r.season??saison)+':'+r.fixtureId;
 const dejaComptes=registre=>new Set([...(registre?.seen||[]),...(registre?.events||[]).map(e=>e.id)]);
 const ordreDuels=(dateA,saisonA,dateB,saisonB)=>saisonB-saisonA||String(dateB||'').localeCompare(String(dateA||''));
 // Les manches du barrage japonais restent dans le palmarès détaillé. Les anciennes carrières ne les inscrivaient pas au
 // registre interclubs ; depuis qu'il les inscrit comme phases d'historique (`historyOnly`), la paire garde une
 // rivalité distincte (`rivalry`) et le registre les compte déjà : le palmarès n'est alors plus relu pour cette paire.
 // `exclues` reçoit les clés saison:rencontre déjà comptées : chaque manche n'est rendue qu'une fois.
 function manchesJapon(s,exclues){
  const manches=[],registre=s.interclubWorld?.pairs;
  for(const y of s.worldMode?.yearbook??[])for(const manche of y.japan?.legs??[]){
   const cle=y.season+':'+manche.fixtureId;
   if(!Array.isArray(manche.pair)||!Array.isArray(manche.score)||exclues.has(cle))continue;
   if(registre?.[cleDuel(...manche.pair)]?.rivalry)continue;
   exclues.add(cle);
   manches.push({...manche,season:y.season});
  }
  return manches;
 }
 // Une paire conserve les derniers scores et, séparément, les issues absentes du cumul interclubs.
 function archiverConfrontations(s){
  if(!s.history.length)return;
  const creation=s.clubSheet?.confrontations===undefined;
  const archive=etat(s).confrontations??={},enregistres=dejaComptes(s.interclubWorld),modifiees=new Set();
  const archivees=new Set(s.history.map(r=>cleResultat(r,s.season-1)));
  // Sauvegarde d'avant l'archive : les manches japonaises déjà au palmarès n'étaient comptées nulle part ailleurs.
  if(creation)for(const manche of manchesJapon(s,archivees)){
   const [a,b]=manche.pair.slice().sort((x,y)=>x-y),gagnant=CDInterclubWorld.matchWinner(manche);
   (archive[cleDuel(a,b)]??={victoiresA:0,nuls:0,victoiresB:0,scores:[]})[gagnant===null?'nuls':gagnant===a?'victoiresA':'victoiresB']++;
  }
  for(const r of s.history){
   const [a,b]=r.pair.slice().sort((x,y)=>x-y),cle=cleDuel(a,b);
   const reste=archive[cle]??={victoiresA:0,nuls:0,victoiresB:0,scores:[]};
   const gagnant=CDInterclubWorld.matchWinner(r),aDomicile=r.pair[0]===a;
   if(!enregistres.has(cleResultat(r,s.season-1)))reste[gagnant===null?'nuls':gagnant===a?'victoiresA':'victoiresB']++;
   // [rencontre, date, saison, score A, score B, club qui reçoit (null en terrain neutre), vainqueur].
   reste.scores.push([r.fixtureId,r.date,r.season,r.score[aDomicile?0:1],r.score[aDomicile?1:0],r.neutral?null:r.pair[0],gagnant]);
   modifiees.add(cle);
  }
  for(const cle of modifiees){
   const reste=archive[cle];
   reste.scores.sort((a,b)=>ordreDuels(a[1],a[2],b[1],b[2]));
   reste.scores=reste.scores.slice(0,DERNIERS_DUELS);
  }
 }
 function stadeNeutreArchive(id,date,season,a,b){
  // Le score archivé garde l'identifiant et la paire, mais pas l'ordre nominal du terrain neutre.
  const [competitionId,,phase]=id.split(':',3),f={id,date,competitionId,phase,neutral:true};
  return nativePublishedVenue({...f,homeId:a,awayId:b},season)??nativePublishedVenue({...f,homeId:b,awayId:a},season);
 }
 function scoreArchive(ligne,own,club){
  const [fixtureId,date,season,scoreA,scoreB,domicile,gagnant]=ligne,coteA=own<club;
  const neutral=domicile===null,stadium=neutral?stadeNeutreArchive(fixtureId,date,season,own,club):null;
  return {fixtureId,date,season,home:domicile===undefined?null:domicile===own,neutral,stadium,opponent:club,
   for:coteA?scoreA:scoreB,against:coteA?scoreB:scoreA,outcome:gagnant===null?'N':gagnant===own?'V':'D'};
 }
 function cumulsConfrontations(s,cles,historique=s.history||[]){
  const registre=s.interclubWorld,archive=s.clubSheet?.confrontations,cumuls=new Map();
  for(const cle of cles){
   const r=registre?.pairs?.[cle],a=archive?.[cle];
   const score=a?.scores?.[0];
   const dernier=score?{date:score[1],season:score[2],winner:score[6]}:null;
   cumuls.set(cle,{winsA:(r?.winsA||0)+(a?.victoiresA||0),draws:(r?.draws||0)+(a?.nuls||0),winsB:(r?.winsB||0)+(a?.victoiresB||0),dernier});
  }
  if(!cumuls.size)return cumuls;
  const enregistres=dejaComptes(registre),vus=new Set();
  for(const r of historique){
   if(!Array.isArray(r.pair))continue;
   vus.add(cleResultat(r,s.season));
   const [a,b]=r.pair,p=cumuls.get(cleDuel(a,b));
   if(!p)continue;
   const gagnant=CDInterclubWorld.matchWinner(r),season=r.season??s.season;
   if(!p.dernier||ordreDuels(r.date,season,p.dernier.date,p.dernier.season)<0)p.dernier={date:r.date,season,winner:gagnant};
   if(enregistres.has(cleResultat(r,s.season)))continue;
   p[gagnant===null?'draws':gagnant===Math.min(a,b)?'winsA':'winsB']++;
  }
  // Une fois l'archive créée, elle contient déjà ces manches (archiverConfrontations).
  if(archive===undefined)for(const manche of manchesJapon(s,vus)){
   const [a,b]=manche.pair,p=cumuls.get(cleDuel(a,b));
   if(!p)continue;
   const gagnant=CDInterclubWorld.matchWinner(manche);
   p[gagnant===null?'draws':gagnant===Math.min(a,b)?'winsA':'winsB']++;
  }
  for(const p of cumuls.values())p.games=p.winsA+p.draws+p.winsB;
  return cumuls;
 }
 // Dernières rencontres de TOUS les duels en un seul passage (Compétitions › Rivalités), lecture seule : mêmes sources que
 // la fiche (archive des saisons closes, historique de la saison, échos des anciennes sauvegardes). Clé du duel →
 // [saison, date, rencontre, score du plus petit identifiant, score de l'autre, vainqueur], plus récentes d'abord.
 function rencontresDuels(s){
  const duels=new Map(),vus=new Set(),registre=s.interclubWorld,archive=s.clubSheet?.confrontations;
  const ajouter=(a,b,season,date,id,pa,pb,gagnant)=>{
   const cle=cleDuel(a,b),connu=season+':'+id+':'+cle;if(vus.has(connu))return;vus.add(connu);
   let liste=duels.get(cle);if(!liste)duels.set(cle,liste=[]);
   liste.push([season,date??null,id,a<b?pa:pb,a<b?pb:pa,gagnant]);
  };
  for(const [cle,reste] of Object.entries(archive||{})){
   const [a,b]=cle.split(':').map(Number);
   for(const [id,date,season,scoreA,scoreB,,gagnant] of reste.scores||[])ajouter(a,b,season,date,id,scoreA,scoreB,gagnant);
  }
  for(const r of s.history||[]){
   if(!Array.isArray(r.pair)||!Array.isArray(r.score))continue;
   ajouter(r.pair[0],r.pair[1],r.season??s.season,r.date,r.fixtureId,r.score[0],r.score[1],CDInterclubWorld.matchWinner(r));
  }
  if(archive===undefined)for(const m of manchesJapon(s,new Set()))if(Array.isArray(m.score))ajouter(m.pair[0],m.pair[1],m.season,m.date,m.fixtureId,m.score[0],m.score[1],CDInterclubWorld.matchWinner(m));
  for(const e of registre?.events||[])if(e.season<s.season&&e.fixtureId)ajouter(e.a,e.b,e.season,null,e.fixtureId,e.home,e.away,e.winner);
  for(const [cle,liste] of duels)duels.set(cle,liste.sort((a,b)=>ordreDuels(a[1],a[0],b[1],b[0])).slice(0,DERNIERS_DUELS));
  return duels;
 }
 // `own` : point de vue du bilan (le club du manager par défaut) ; `limite` : nombre de duels rendus.
 function bilanConfrontations(s,club,historique=s.history||[],lire=resultat,own=s.club,limite=DERNIERS_DUELS){
  const bilan={played:0,won:0,drawn:0,lost:0,last:[]};
  if(club===own)return bilan;
  const cle=cleDuel(own,club),registre=s.interclubWorld,reste=s.clubSheet?.confrontations?.[cle];
  const {games,winsA,draws,winsB}=cumulsConfrontations(s,[cle],historique).get(cle);
  Object.assign(bilan,{played:games,won:own<club?winsA:winsB,drawn:draws,lost:own<club?winsB:winsA});
  const face=(reste?.scores||[]).map(r=>scoreArchive(r,own,club));
  for(const r of historique){
   if(!Array.isArray(r.pair)||!r.pair.includes(club)||!r.pair.includes(own))continue;
   face.push(scoreConfrontation(r,own,s.season,lire(r,own)));
  }
  // Les anciennes sauvegardes peuvent encore contenir quelques résultats
  // dans les événements interclubs, avec la saison mais sans date ni lieu.
  const vus=new Set(face.map(r=>cleResultat(r,s.season)));
  for(const e of (registre?.events||[]).slice().reverse()){
   if(e.season>=s.season||!e.fixtureId||vus.has(e.id)||cleDuel(e.a,e.b)!==cle)continue;
   const scores=e.a<e.b?[e.home,e.away]:[e.away,e.home];
   face.push(scoreArchive([e.fixtureId,null,e.season,...scores,undefined,e.winner],own,club));
  }
  bilan.last=face.sort((a,b)=>ordreDuels(a.date,a.season,b.date,b.season)).slice(0,limite);
  return bilan;
 }
 // Rapport sur l'adversaire : essais marqués / encaissés de la saison (minute, origine j = jeu courant,
 // b = ballon porté, m = mêlée, profondeur du départ de l'action en mètres de la ligne d'essai), lus dans
 // l'historique (`essais`, rencontres jouées avec le moteur complet) ; titulaires par maillot (trois premiers).
 function rapportAdverse(s,club,historique){
  const id=club.id,essais=[];let detailles=0;
  for(const r of historique){
   if(!Array.isArray(r.essais))continue;detailles++;
   const side=r.pair.indexOf(id);
   for(const e of r.essais)if(Array.isArray(e)&&e.length>=4)essais.push({minute:e[0],for:e[1]===side,origin:e[2],depth:e[3],opponent:r.pair[1-side],fixtureId:r.fixtureId??null,date:r.date??null,score:[r.score?.[side]??0,r.score?.[1-side]??0]});
  }
  const {n,parJoueur}=compteurs(s,club),maillots=[];
  for(let i=0;i<15;i++)maillots.push([...parJoueur.entries()].filter(([,j])=>j.m[i]>0).sort((a,b)=>b[1].m[i]-a[1].m[i]||b[1].total-a[1].total||(a[0]<b[0]?-1:1)).slice(0,3).map(([pid,j])=>({id:pid,starts:j.m[i]})));
  return {matches:historique.length,detailed:detailles,sheets:n,essais,maillots,dernier:dernierXV(s,club),probable:probable(club).lineup.slice(0,15)};
 }
 // Points forts / faibles de l'adversaire (idée FM27 n° 29, choix de Léo du 23/11/2026) : chaque indicateur du club
 // comparé à la moyenne de son championnat, sur les matchs joués (`S.history`). Saison en cours ; saison passée tant
 // que le club n'a pas joué FORCES.minMatchs rencontres. Moyenne = tous les matchs entre membres du championnat
 // (chaque camp compte pour une équipe-match) ; club hors championnat : tous les matchs de la saison.
 //  - essais marqués / encaissés par match : fort ou faible à ±20 % de la moyenne ;
 //  - touches et mêlées gagnées (%) : ±4 points ; pénalités concédées par match : ±15 % ;
 //  - part des essais (marqués, encaissés) venus du ballon porté, marqués après la 60e, partis de plus de 50 m :
 //    10 points au-dessus de la moyenne, sur 4 essais détaillés au moins.
 const FORCES=Object.freeze({minMatchs:2,minEssais:4,relatif:.2,discipline:.15,conquete:4,part:10});
 function cumul(){return {m:0,essais:0,contre:0,t:0,tg:0,mel:0,melg:0,pen:0,penM:0,pour:{n:0,b:0,fin:0,loin:0},subis:{n:0,b:0,fin:0}};}
 function cumuler(c,r,side){
  c.m++;
  if(Array.isArray(r.tries)){c.essais+=Number(r.tries[side])||0;c.contre+=Number(r.tries[1-side])||0;}
  const st=Array.isArray(r.stats)&&obj(r.stats[side])?r.stats[side]:{},n=x=>Number.isFinite(x)&&x>=0;
  if(n(st.lineouts)&&n(st.lineoutsWon)&&st.lineoutsWon<=st.lineouts){c.t+=st.lineouts;c.tg+=st.lineoutsWon;}
  if(n(st.scrums)&&n(st.scrumsWon)&&st.scrumsWon<=st.scrums){c.mel+=st.scrums;c.melg+=st.scrumsWon;}
  if(n(st.penalties)){c.pen+=st.penalties;c.penM++;}
  if(Array.isArray(r.essais))for(const e of r.essais){
   if(!Array.isArray(e)||e.length<4)continue;
   const k=e[1]===side?c.pour:c.subis;k.n++;if(e[2]==='b')k.b++;if(Number(e[0])>=60)k.fin++;if(k===c.pour&&Number(e[3])>50)k.loin++;
  }
 }
 const arrondi=x=>x===null||!Number.isFinite(x)?null:Math.round(x*10)/10;
 function taux(c){
  const part=(k,x)=>k.n>=FORCES.minEssais?arrondi(100*x/k.n):null;
  return {matchs:c.m,essais:c.m?arrondi(c.essais/c.m):null,encaisses:c.m?arrondi(c.contre/c.m):null,
   touches:c.t?arrondi(100*c.tg/c.t):null,melees:c.mel?arrondi(100*c.melg/c.mel):null,penalites:c.penM?arrondi(c.pen/c.penM):null,
   porte:part(c.pour,c.pour.b),fin:part(c.pour,c.pour.fin),loin:part(c.pour,c.pour.loin),porteContre:part(c.subis,c.subis.b),finContre:part(c.subis,c.subis.fin),
   detailles:c.pour.n,detaillesContre:c.subis.n};
 }
 // [clé, sens (+1 : plus = mieux, -1 : moins = mieux), mesure (relatif / points), seuil, seulement fort / faible].
 const INDICATEURS=Object.freeze([['essais',1,'relatif',FORCES.relatif],['encaisses',-1,'relatif',FORCES.relatif],['touches',1,'points',FORCES.conquete],['melees',1,'points',FORCES.conquete],
  ['penalites',-1,'relatif',FORCES.discipline],['porte',1,'points',FORCES.part,'fort'],['fin',1,'points',FORCES.part,'fort'],['loin',1,'points',FORCES.part,'fort'],['porteContre',-1,'points',FORCES.part,'faible'],['finContre',-1,'points',FORCES.part,'faible']]);
 function forcesAdverses(s,clubId,historiqueAffiche){
  const lg=ligueDe(s,clubId),membres=lg?new Set(s.worldMode.leagues[lg].members||[]):null;
  const valide=r=>Array.isArray(r?.pair)&&r.pair.length===2&&Array.isArray(r.score);
  for(const saison of [s.season,s.season-1]){
   if(!(saison>=1))break;
   const lignes=historiqueAffiche.filter(r=>valide(r)&&(r.season===undefined?saison===s.season:r.season===saison));
   const club=cumul();
   for(const r of lignes)if(r.pair.includes(clubId))cumuler(club,r,r.pair.indexOf(clubId));
   if(club.m<FORCES.minMatchs)continue;
   const ligue=cumul();
   for(const r of lignes)if(!membres||r.pair.every(id=>membres.has(id)))for(let side=0;side<2;side++)cumuler(ligue,r,side);
   const eux=taux(club),moy=taux(ligue),points=[];
   for(const [cle,sens,mesure,seuil,seul] of INDICATEURS){
    const v=eux[cle],m=moy[cle];if(v===null||m===null||(mesure==='relatif'&&m<=0))continue;
    const ecart=mesure==='relatif'?(v/m-1)/seuil:(v-m)/seuil,signe=ecart*sens;
    if(Math.abs(ecart)<1)continue;
    const fort=signe>0;if(seul&&(seul==='fort')!==fort)continue;
    points.push({cle,fort,valeur:v,ligue:m,force:Math.round(Math.abs(ecart)*100)/100});
   }
   points.sort((a,b)=>b.force-a.force||(a.cle<b.cle?-1:1));
   return {saison:saison===s.season?'en cours':'passée',ligue:lg?nomLigue(s,lg)||lg:null,club:eux,moyenne:moy,points};
  }
  return null;
 }
 // XV du dernier match (jetons enregistrés à la fin du match) et XV probable (composition automatique) : 15 identifiants.
 function dernierXV(s,club){
  const texte=s.clubSheet?.season===s.season?s.clubSheet?.derniers?.[club.id]:null;if(typeof texte!=='string')return null;
  const par=new Map(),vus=new Map();
  for(const p of club.players){const tk=jeton(p.id);vus.set(tk,(vus.get(tk)||0)+1);par.set(tk,String(p.id));}
  return texte.split('.').slice(0,15).map(tk=>tk&&vus.get(tk)===1?par.get(tk):null);
 }
 // Début de la ligne d'effectif d'un joueur dans la fiche de son club : identité, Niveau brut et qualités / notes au poste
 // (décision de Léo du 25/11/2026 : visibles chez les autres clubs, comme FM ; la projection de connaissance les met en
 // fourchette ou les cache selon l'option de carrière, puis en tire le Niveau calculé `niveauCalcule`).
 const CLES_QUALITES=['attributesV2','primaryPosition','primaryPositions','secondaryPositions','positionRatings','qualifiedFrontRowPositions','positionFamiliarity','positionFamiliarityLevels'];
 function ligneNiveau(p,qa=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(p):{}){
  const qualites={};for(const k of CLES_QUALITES)if(qa[k]!==undefined)qualites[k]=qa[k];
  return {id:String(p.id),name:p.name,pos:p.pos,fam:p.fam,age:p.age,rating:p.rating,potential:p.potential,...(p.roleId?{roleId:p.roleId}:{}),...qualites};
 }
 // Lignes de plusieurs joueurs ([[id, clubId]…]) : Niveau calculé des convoqués de la sélection dirigée, le même que sur la
 // fiche de leur club (international-native.cjs, projection de connaissance). Lecture seule ; id → ligne.
 function lignesNiveau(s,paires){
  const out={};if(!s||!Array.isArray(paires))return out;
  for(const [id,clubId] of paires){
   // Même club que la commande club_sheet (S.clubs[clubId]).
   const club=Number.isSafeInteger(clubId)?s.clubs?.[clubId]:null,p=club?club.players.find(x=>String(x.id)===String(id)):null;
   if(p)out[String(id)]=ligneNiveau(p);
  }
  return out;
 }
 function visage(s,id){
  const p=id==null?null:(s.staffCareer?.people?.flat()||[]).find(x=>x.id===id);if(!p)return null;
  const out={id:p.id};for(const k of ['age','appearanceId','appearanceAge','appearanceBankVersion','sourcePlayerId'])if(p[k]!==undefined)out[k]=p[k];
  return out;
 }
 function sheet(clubId){
  const s=state();check(s,'aucune carrière');
  check(int(clubId,0,s.clubs.length-1),'club inconnu');
  const club=s.clubs[clubId],own=s.club,saison=s.season;
  const fixtures=s.worldMode?.fixtures||[],fixtureById=new Map(fixtures.map(f=>[f.id,f]));
  const venue=f=>f?nativeWorldVenue(f,saison,s.clubs):null;
  const registry=s.worldMode?CDWorldCareer.edition(s).registry:null;
  const match=(r,id)=>{
   const f=(r.season===undefined||r.season===saison)?fixtureById.get(r.fixtureId):null;
   return resultat(r,id,f,venue(f));
  };
  const programme=(f,id)=>({fixtureId:f.id,date:f.date??null,
   kickoffLocal:registry&&f.date?nativeWorldSchedule(f,registry).kickoffLocal:null,
   competitionId:f.competitionId??null,phase:f.phase??null,
   home:f.homeId===id&&!f.neutral,neutral:!!f.neutral,venue:venue(f),opponent:f.homeId===id?f.awayId:f.homeId});
  // Entre validation et clôture, le résultat est encore dans le direct. L'ajout est local à la fiche.
  const archives=s.history||[];
  const confirme=s.worldMode?.resultConfirmed===true&&s.live?.finished?s.live.worldContext:null;
  const historiqueAffiche=confirme&&!archives.some(r=>r.fixtureId===confirme.id)
   ? archives.concat({...CDWorldCareer.multiplex(s).live(),fixtureId:confirme.id,date:confirme.date,
    competitionId:confirme.competitionId,phase:confirme.phase,neutral:confirme.neutral,season:saison})
   : archives;
  const historique=historiqueAffiche.filter(r=>Array.isArray(r.pair)&&r.pair.includes(clubId)&&(r.season===undefined||r.season===saison));
  const tous=historique.map(r=>match(r,clubId));
  const recents=tous.slice().sort((a,b)=>String(b.date||'').localeCompare(String(a.date||''))).slice(0,6);
  const joues=new Set(historiqueAffiche.map(r=>r.fixtureId).filter(Boolean));
  const prochain=fixtures.filter(f=>(f.homeId===clubId||f.awayId===clubId)&&!joues.has(f.id)&&f.homeId!=null&&f.awayId!=null)
   .sort((a,b)=>String(a.date||'').localeCompare(String(b.date||''))||String(a.id).localeCompare(String(b.id)))[0]||null;
  // Le registre conserve le total intersaisons ; l'archive de la fiche, les issues hors registre des saisons closes ;
  // l'historique affiché, la saison en cours (résultat validé compris).
  const bilan=bilanConfrontations(s,clubId,historiqueAffiche,match);
  const registre=s.interclubWorld;
  bilan.partial=saison>1&&((registre?.lastSeason??0)<saison-1||
   (registre.years.length<20&&registre.years[0]?.season!==1)||registre.years.some(y=>y.matches===0));
  // Prochain match entre les deux clubs (calendrier du Monde), même sans confrontation passée.
  // Le match en cours de jeu n'est pas « prochain » ; terminé mais non validé, il le reste jusqu'à la validation.
  const enJeu=s.live&&!s.live.finished?s.live.worldContext?.id:undefined;
  const prochainFace=clubId===own?null:fixtures.filter(f=>!joues.has(f.id)&&f.id!==enJeu&&f.homeId!=null&&f.awayId!=null&&((f.homeId===clubId&&f.awayId===own)||(f.homeId===own&&f.awayId===clubId)))
   .sort((a,b)=>String(a.date||'').localeCompare(String(b.date||''))||String(a.id).localeCompare(String(b.id)))[0]||null;
  bilan.upcoming=prochainFace?{...programme(prochainFace,own),stadium:venue(prochainFace)}:null;
  const {parJoueur}=compteurs(s,club),notes=s.matchNotes?.joueurs||{};
  const squad=club.players.map(p=>{
   const c=parJoueur.get(String(p.id)),j=notes[p.id]?.s;
   // Qualités et notes au poste (décision de Léo du 25/11/2026 : visibles chez les autres clubs, comme FM ; la projection
   // de connaissance les met en fourchette ou les cache selon l'option de carrière) : ligne commune avec la sélection.
   const qa=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(p):{};
   // Faits du joueur (nationalité, sélections, taille, poids) : projetés comme sur les autres écrans, pas portés par le joueur.
   const f=qa.playerFacts||p.playerFacts||{};
   return {...ligneNiveau(p,qa),
    ...(p.commotion?.protocole?{commotion:{retour:p.commotion.protocole.retour,enCours:true}}:{}),
    injury:Number(p.injury)||0,suspension:Number(p.suspension)||0,contractEnd:p.contractEnd??null,salary:p.salary??null,
    nationality:f.nationality??p.lnrNationality??null,flagCode:f.flagCode??null,seniorCaps:f.seniorCaps??null,seniorNationName:f.seniorNationName??null,onInternationalDuty:!!f.onInternationalDuty,
    appearanceId:p.appearanceId??null,appearanceBuild:p.appearanceBuild??null,appearanceBankVersion:p.appearanceBankVersion??null,portraitPath:p.portraitPath??null,
    heightCm:f.heightCm??null,weightKg:f.weightKg??null,
    starts:c?.total||0,benchEntries:c?.b||0,
    matches:j?j[0]:0,average:j&&j[0]?Math.round(j[1]/j[0])/10:null,tries:j?j[3]:0,tackles:j?j[4]:0,metres:j?j[5]:0,playerOfMatch:j?j[6]:0};
  });
  const d=s.clubDirections?.clubs?.[clubId];
  const lg=ligueDe(s,clubId);
  const capacites=typeof nativeStadiumCapacities==='object'&&nativeStadiumCapacities?nativeStadiumCapacities:null;
  const essais=historique.reduce((a,r)=>a+(Array.isArray(r.tries)?Number(r.tries[r.pair.indexOf(clubId)])||0:0),0);
  const encaisses=historique.reduce((a,r)=>a+(Array.isArray(r.tries)?Number(r.tries[1-r.pair.indexOf(clubId)])||0:0),0);
  return {
   id:clubId,own:clubId===own,season:saison,followed:(s.clubSheet?.followed||[]).includes(clubId),
   name:club.name,abbr:club.abbr,color:club.color,stadium:club.stadium||null,
   capacity:Number.isFinite(club.stadiumCapacity)?club.stadiumCapacity:(capacites?.[clubId]??null),
   reputation:Number.isFinite(club.base)?club.base:null,cash:Number.isFinite(club.cash)?club.cash:null,goal:club.goal||null,
   leagueId:lg,leagueName:lg?nomLigue(s,lg):null,
   // Santé financière (club-finance-health.cjs) : étiquette, propriétaire, résultats des trois dernières saisons.
   finances:typeof santeFiche==='function'&&typeof budgetActif==='function'&&budgetActif()?santeFiche(clubId):null,
   coach:d?.coach?.name||null,coachId:d?.coach?.id??null,
   // Visages de la direction (fiche « carte d'identité ») : apparence de l'entraîneur et identifiants du président et du
   // directeur sportif. Lecture seule, rien n'est écrit dans la carrière.
   coachFace:visage(s,d?.coach?.id),presidentId:d?.president?.id??null,directorId:d?.director?.id??null,
   // Style de jeu de l'entraîneur (identité du club dans le moteur de match : conquete, large, occupation, equilibre).
   coachStyle:typeof managerStyle==='function'?managerStyle(clubId):null,
   president:d?.president?.name||null,director:d?.director?.name||null,strategy:d?.strategy||null,
   wageBill:club.players.reduce((a,p)=>a+(Number(p.salary)||0),0),squadSize:club.players.length,
   averageAge:club.players.length?Math.round(club.players.reduce((a,p)=>a+(Number(p.age)||0),0)/club.players.length*10)/10:null,
   table:{points:club.points??0,played:club.played??0,won:club.won??0,drawn:club.drawn??0,lost:club.lost??0,pf:club.pf??0,pa:club.pa??0,bonus:club.bonus??0,form:Array.isArray(club.form)?club.form.slice(-5):[]},
   team:{matches:historique.length,triesFor:essais,triesAgainst:encaisses,pointsFor:historique.reduce((a,r)=>a+(Number(r.score?.[r.pair.indexOf(clubId)])||0),0),pointsAgainst:historique.reduce((a,r)=>a+(Number(r.score?.[1-r.pair.indexOf(clubId)])||0),0),
    won:tous.filter(x=>x.outcome==='V').length,drawn:tous.filter(x=>x.outcome==='N').length,lost:tous.filter(x=>x.outcome==='D').length},
   results:recents,
   // Calendrier du club pour la saison : matchs joués (score) et à venir, dans l'ordre des dates.
   fixtures:fixtures.filter(f=>f.homeId===clubId||f.awayId===clubId).map(f=>{
    const r=historiqueAffiche.find(h=>h.fixtureId===f.id),x=r&&Array.isArray(r.pair)?resultat(r,clubId,f):null;
    return {...programme(f,clubId),
     played:!!x,for:x?x.for:null,against:x?x.against:null,outcome:x?x.outcome:null};
   }).filter(f=>f.opponent!=null).sort((a,b)=>String(a.date||'').localeCompare(String(b.date||''))||String(a.fixtureId).localeCompare(String(b.fixtureId))).slice(0,60),
   next:prochain?programme(prochain,clubId):null,
   headToHead:bilan,
   squad,
   xv:xvType(s,club),
   rapport:rapportAdverse(s,club,historique),
   forces:forcesAdverses(s,clubId,historiqueAffiche),
  };
 }
 function execute(command,payload){
  const s=state();check(command==='club_follow','commande inconnue');check(s,'aucune carrière');
  check(obj(payload)&&Object.keys(payload).every(k=>['club','follow'].includes(k))&&int(payload.club,0,s.clubs.length-1)&&typeof payload.follow==='boolean','paramètres invalides');
  check(payload.club!==s.club,'ton club est déjà suivi par tes soins');
  const st=etat(s),liste=st.followed.filter(id=>id!==payload.club);
  if(payload.follow){check(liste.length<MAX_FOLLOW,'24 clubs suivis au plus');liste.push(payload.club);}
  st.followed=liste;
  return {clubFollow:{club:payload.club,followed:payload.follow}};
 }
 function project(){const s=state();return {followed:(s?.clubSheet?.followed||[]).slice()};}
 function validate(s){
  if(!s||s.clubSheet===undefined)return true;
  const st=s.clubSheet;
  check(obj(st)&&st.version===VERSION&&int(st.season,0,10000)&&obj(st.clubs)&&Array.isArray(st.followed),'état invalide');
  check(st.followed.length<=MAX_FOLLOW&&new Set(st.followed).size===st.followed.length&&st.followed.every(id=>int(id,0,s.clubs.length-1)),'clubs suivis invalides');
  for(const [k,v] of Object.entries(st.clubs)){
   check(/^\d{1,4}$/.test(k)&&Number(k)<s.clubs.length&&typeof v==='string'&&v.length<=MAX_TEXT&&/^\d{1,4}\|([0-9a-z]{1,7}:(\d{1,2}x\d{1,4}|b\d{1,4})(\.(\d{1,2}x\d{1,4}|b\d{1,4}))*( |$))*$/.test(v),'feuilles du club invalides');
  }
  if(st.derniers!==undefined){
   check(obj(st.derniers),'derniers XV invalides');
   for(const [k,v] of Object.entries(st.derniers))check(/^\d{1,4}$/.test(k)&&Number(k)<s.clubs.length&&typeof v==='string'&&/^([0-9a-z]{0,7}\.){14}[0-9a-z]{0,7}$/.test(v),'derniers XV invalides');
  }
  if(st.confrontations!==undefined){
   check(obj(st.confrontations)&&Object.keys(st.confrontations).length<=saveClubPairCap(s.clubs.length),'confrontations archivées invalides');
   for(const [cle,duels] of Object.entries(st.confrontations)){
    const [a,b]=cle.split(':').map(Number);
    check(int(a,0,s.clubs.length-1)&&int(b,a+1,s.clubs.length-1)&&cle===cleDuel(a,b)&&obj(duels)&&
     [duels.victoiresA,duels.nuls,duels.victoiresB].every(n=>Number.isSafeInteger(n)&&n>=0)&&
     Array.isArray(duels.scores)&&duels.scores.length<=DERNIERS_DUELS,'confrontations archivées invalides');
    for(const ligne of duels.scores){
     check(Array.isArray(ligne)&&ligne.length===7,'score de confrontation invalide');
     const [id,date,saison,scoreA,scoreB,domicile,gagnant]=ligne;
     check(typeof id==='string'&&id.length>0&&/^\d{4}-\d{2}-\d{2}$/.test(date)&&int(saison,1,s.season-1)&&
      saveResultPoints(scoreA)&&saveResultPoints(scoreB)&&[a,b,null].includes(domicile)&&[a,b,null].includes(gagnant),'score de confrontation invalide');
    }
   }
  }
  return true;
 }
 // Brève de fin de journée pour chaque club suivi qui vient de jouer.
 let vus=null;
 function breves(){
  const s=state(),liste=s?.clubSheet?.followed;if(!s||!Array.isArray(liste)||!liste.length||typeof news!=='function')return;
  const clubs=new Set(liste);
  for(const r of (s.history||[]).slice(-200)){
   if(!r?.fixtureId||vus?.has(r.fixtureId)||!Array.isArray(r.pair))continue;
   vus?.add(r.fixtureId);
   const c=r.pair.find(id=>clubs.has(id));if(c===undefined||r.pair.includes(s.club))continue;
   news('Club suivi · '+s.clubs[r.pair[0]].name+' '+r.score[0]+'–'+r.score[1]+' '+s.clubs[r.pair[1]].name+'.');
  }
 }
 function installHooks(){
  if(typeof recordDevelopmentMatch==='function'&&!recordDevelopmentMatch.__clubSheet){
   const original=recordDevelopmentMatch,wrapped=function(l){try{if(l&&!l.developmentRecorded&&l?.worldContext?.competitionId!=='amical')enregistrer(l);}catch(e){}return original.apply(this,arguments);};
   Object.assign(wrapped,original);wrapped.__clubSheet=true;recordDevelopmentMatch=wrapped;
  }
  if(typeof finishRound==='function'&&!finishRound.__clubSheet){
   const original=finishRound,wrapped=function(){
    const s=state();vus=new Set((s?.history||[]).map(r=>r?.fixtureId).filter(Boolean));
    const result=original.apply(this,arguments);try{breves();}catch(e){}vus=null;return result;
   };
   Object.assign(wrapped,original);wrapped.__clubSheet=true;finishRound=wrapped;
  }
  if(typeof advanceSeason==='function'&&!advanceSeason.__clubSheet){
   const original=advanceSeason,wrapped=function(){const result=original.apply(this,arguments);const s=state();if(s?.clubSheet&&s.clubSheet.season!==s.season){s.clubSheet.season=s.season;s.clubSheet.clubs={};delete s.clubSheet.derniers;}return result;};
   Object.assign(wrapped,original);wrapped.__clubSheet=true;advanceSeason=wrapped;
  }
  return true;
 }
 return {project,validate,execute,installHooks,sheet,lignesNiveau,enregistrer,archiverConfrontations,cumulsConfrontations,rencontresDuels,faceAFace:(s,own,adv,historique,limite)=>bilanConfrontations(s,adv,historique,resultat,own,limite),ligneNiveau,jeton,decoder,encoder,xvFrequent,compteurs,xvType,forcesAdverses,dernierXV,FORCES};
}
module.exports={files,commands,factory};
