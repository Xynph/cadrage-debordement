'use strict';
// Renvoi du manager par le conseil (lot C de l'équilibre de carrière, 22/12/2026) : avertissement, ultimatum, renvoi, puis le
// manager est sans club, comme dans FM (décision de Léo, 23/12/2026). Conception : captures/equilibre-carriere/RENVOI-CONCEPTION.md.
// Réglages : renvoi-manager.json.
//
//  - Le conseil se réunit une fois par semaine, à l'ouverture de la semaine (lundi, aucun match ouvert). Il ne lit que S.trust,
//    la confiance affichée (jauge-conseil.cjs). Entre deux étapes, il faut au moins un nouveau bilan de direction.
//  - Une baisse depuis le dernier bilan (caisse dans le rouge, semaine sans match) ne déclenche rien : il juge ce bilan (23/12/2026).
//  - À l’échéance de l’ultimatum, confiance et classement nettement remontés depuis qu’il est posé : un court sursis, une seule
//    fois, annoncé par une lettre (28/12/2026).
//  - Objectif de classement tenu : avertissement possible, mais ni ultimatum ni renvoi (22/12/2026).
//  - À la mi-saison du championnat du club (moitié de ses matchs joués), trois places de retard ou plus sur l'objectif : une lettre
//    d'avertissement, même si la confiance tient (décision de Léo, 25/12/2026). Elle ne touche ni l'étape, ni la date de la dernière
//    lettre, ni la confiance : aucun ultimatum ni renvoi n'en dépend. Rien si un avertissement ou un ultimatum court déjà.
//    Dans la zone de relégation (world-standings-zones.json, barrage compris), une ou deux places de retard suffisent : une lettre
//    qui parle de relégation, à la place de la précédente (décision de Léo, 27/12/2026).
//  - Rien pendant les premières semaines dans un poste, avant le premier bilan de la saison, ni quand il reste trop peu de matchs
//    de championnat à jouer (donc rien après la dernière journée, sauf le jugement de la saison).
//  - Jugement de la saison (décision de Léo, 29/12/2026, sévérité « équilibrée » de docs/renvois-manager-severite-20261229.md) : la
//    saison finie, objectif du président jugé et compté dans la confiance, le manager est renvoyé s'il finit à `finSaison.placesRetard`
//    places ou plus de l'objectif ET que la confiance affichée est sous `finSaison.confiance`. Objectif tenu (champion compris) :
//    jamais. Même protection des premières semaines. Seulement dans une carrière créée avec la règle (S.renvoi.finSaison, marque
//    `jugementSaison`). Il est alors sans club tout l'été : candidatures (Carrière), puis lettres des clubs à la reprise.
//  - Annonce du jugement (décision de Léo, 30/12/2026, marque de journal `lettreFinSaison`) : au premier lundi où il reste
//    `finSaison.annonce.journees` journées de championnat ou moins au club (ou au premier lundi d'un poste pris plus tard), à
//    `finSaison.placesRetard` places ou plus de l'objectif et sous `finSaison.annonce.confiance` (l'objectif raté retirera environ
//    16 points), le président écrit ce que le conseil fera et la place à atteindre. Une par saison et par club, mêmes carrières que le
//    jugement. Rien si un ultimatum court, en détente, sans club, ou si la protection des premières semaines jouera encore au
//    jugement. Elle ne change ni l'étape ni la confiance ; elle remplace un avertissement ou une mi-saison du même lundi ou d'après.
//  - Renvoyé, le manager est sans club : S.national.role.club passe à false, l'état du sélectionneur seul (sans sélection :
//    mandat « libre », international-manager.cjs). Le temps avance, le club quitté joue sans lui (S.club reste le club de fond).
//  - Sans club, renvoyé ou non : candidatures ouvertes toute la saison (managerMobilityWindow, dist/manager-mobility.js), et
//    chaque lundi un club à sa portée peut lui écrire (offre valable tant que la lettre attend sa réponse). Poste accepté : pris tout de suite
//    un lundi avant la séance, sinon le lundi qui suit (surPlace, managerMobilityOnSeasonStart) ; solder() remet à zéro ce qui est daté de la saison et ne porte pas de numéro de club.
//  - Aucune prise de poste forcée, aucune fin de carrière.
// Aucun tirage dans le flux de hasard de la carrière (empreintes seulement).
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `renvoiManager`) ; une carrière d'avant n'a rien :
//  S.renvoi = {version:1, club, depuis:{saison, semaine}, saison, etape:'serein'|'averti'|'ultimatum', semaine:clé|null,
//   lettre:semaine|null (dernière lettre de la saison), ultimatum:null|{semaine, echeance, date, confiance?, rang?, remontee?},
//   ultimatumSaison:bool, detente:bool, offres:[{club, semaine}] (clubs qui ont écrit cette saison),
//   renvois:[{saison, semaine, club, motif}], finSaison?:true (carrière créée avec le jugement de fin de saison)}.
// Projection : clubLife.renvoiManager = {etape (« sans_club » sans club), echeance, detente, postes (lettres ouvertes), renvois,
//  attendu (club du poste accepté), lundi (pris lundi), immediat (sans club : un poste accepté maintenant est pris tout de suite)} | null.
const files=Object.freeze([]),commands=Object.freeze(['renvoi_detente']);
const prelude='const nativeRenvoiReglages='+JSON.stringify(require('./renvoi-manager.json'))+';';
function factory(){
 const VERSION=1,MAX_RENVOIS=20,MAX_OFFRES=60,ETAPES=['serein','averti','ultimatum'],MOTIFS=['ultimatum','confiance','saison'];
 const R=()=>nativeRenvoiReglages;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const check=(ok,msg)=>{if(!ok)throw Error('Renvoi du manager : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>!!s&&obj(s.renvoi)&&s.renvoi.version===VERSION;
 const regle=s=>present(s)&&globalThis.nativeAncienRenvoi!==true;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const semaine=s=>s.worldMode.week;
 const cle=s=>s.season+':'+semaine(s);
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const MOIS=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
 const jourMois=d=>{const [,m,j]=d.split('-').map(Number);return (j===1?'1er':j)+' '+MOIS[m-1];};
 const aujourdhui=s=>{try{const d=CDWorldCareer.calendarToday(s);return typeof d==='string'?d:null;}catch(e){return null;}};
 const plus=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
 const nom=(s,id)=>String(s.clubs[id]?.name||'');
 const ordinal=n=>n===1?'1er':n+'e';
 const pluriel=(n,mot)=>n+' '+mot+(n>1?'s':'');
 const sansClub=s=>s.national?.role?.club===false;
 const nouveau=(s,garde={})=>({version:VERSION,club:s.club,depuis:{saison:s.season,semaine:s.worldMode?.week??0},saison:s.season,etape:'serein',semaine:null,lettre:null,ultimatum:null,ultimatumSaison:false,detente:garde.detente===true,offres:[],renvois:garde.renvois||[],...(garde.finSaison===true?{finSaison:true}:{})});
 // Création d'une carrière marquée (worker.cjs).
 function activer(s){if(s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!obj(s.renvoi))s.renvoi=nouveau(s);return true;}

 // Jugement de fin de saison : porté par la carrière, posé à la création (worker.cjs, marque `jugementSaison`).
 function jugerSaisons(s){if(present(s))s.renvoi.finSaison=true;return present(s);}

 // ------------------------------------------------------------------ faits (lecture seule)
 // Matchs de championnat qu'un club doit encore jouer à partir de la semaine w.
 const restants=(s,id,w)=>(s.worldMode.fixtures||[]).reduce((n,f)=>n+(f.phase==='league'&&f.week>=w&&(f.homeId===id||f.awayId===id)?1:0),0);
 const bilans=s=>(s.careerManagement?.boardHistory||[]).filter(b=>b.season===s.season);
 const bilanDepuis=(s,w)=>bilans(s).some(b=>b.round>=w);
 // Confiance que le conseil juge : celle du dernier bilan si elle a baissé depuis.
 const jugee=s=>Math.max(s.trust,bilans(s)[0]?.after??0);
 const enPoste=(s,st)=>(s.season-st.depuis.saison)*CDWorldCareer.sizing(s).maxRound+semaine(s)-st.depuis.semaine;
 const siege=(s,st)=>enPoste(s,st)>=R().delais.protection&&bilans(s).length>0&&restants(s,s.club,semaine(s))>=R().matchsRestantsMin;
 const table=(s,id)=>{const lid=CDWorldCareer.leagueId(s,id);return lid==='guest'?[]:CDWorldCareer.rows(s,lid);};
 const rang=(s,id)=>table(s,id).findIndex(r=>r.clubId===id)+1;
 const situation=(s,id)=>{const n=table(s,id).length,r=rang(s,id);return r>0?ordinal(r)+' sur '+n:'encore sans classement';};

 // ------------------------------------------------------------------ clubs qui proposent leur poste
 // Bancs à portée d'un manager sans club, du préféré au moins tentant ; un club n'écrit qu'une fois par saison. Aucune écriture, aucun tirage.
 // Réputation de club la plus haute à la portée d'un manager sans club (lettres des clubs et candidatures, dist/manager-mobility.js).
 const portee=s=>{const P=R().postes;return Math.max(P.plancher,Math.min(worldClub(s.club).reputation-P.ecart,managerMobilityProfile()+P.portee));};
 function candidats(s){
  const P=R().postes,st=s.renvoi;
  const exclus=new Set([s.club,...st.renvois.filter(r=>r.saison===s.season).map(r=>r.club),...st.offres.map(o=>o.club)]),registre=new Map(CDWorldCareer.edition(s).registry.clubs.map(c=>[c.id,c.country??null]));
  const max=portee(s),pays=registre.get(s.club),F=P.preference;
  const lignes=[];
  for(const c of s.clubs){
   const lid=CDWorldCareer.leagueId(s,c.id),info=worldClub(c.id);
   if(exclus.has(c.id)||lid==='guest'||info.reputation>max||restants(s,c.id,semaine(s))<R().matchsRestantsMin)continue;
   const avis=managerMobilityOutlook(c.id);
   if(!avis||avis.reason==='finances'||avis.reason==='stable')continue;
   const but=s.clubDirections?.clubs?.[c.id]?.objective,place=rang(s,c.id),retard=Number.isInteger(but)&&place>0?Math.max(0,Math.min(F.retardMax,place-but)):0;
   lignes.push({id:c.id,note:info.reputation*F.reputation+(registre.get(c.id)===pays?F.pays:0)+retard*F.retard+info.consecutiveLosses*F.defaites,depart:hash([s.season,semaine(s),s.club,c.id].join(':'))});
  }
  return lignes.sort((a,b)=>b.note-a.note||a.depart-b.depart).map(l=>l.id);
 }

 // ------------------------------------------------------------------ lettres (club-mail.cjs)
 const boite=()=>nativeSystems.domain('clubMail');
 function ecrire(s,type,sujet,vars,options={}){
  try{return boite().deposer(s,type,[s.season,semaine(s),sujet].join(':'),vars,{varie:true,...options});}catch(e){return false;}
 }
 // Place demandée par le conseil ; un objectif que le manager se fixe lui-même ne compte pas (même tri que jauge-conseil.cjs).
 const vise=s=>(s.nativeBoardCalendar?.season===s.season?s.nativeBoardCalendar.objectives:[]).find(x=>x.type==='rank'&&/^(pres|defi):/.test(String(x.id??'')));
 // Place demandée tenue ; sans match joué, le classement ne dit encore rien.
 const tenu=s=>{const o=vise(s),t=table(s,s.club),r=t.findIndex(x=>x.clubId===s.club);return !!o&&r>=0&&t[r].played>0&&r+1<=o.target;};
 const faits=s=>{
  const o=vise(s);
  const classement=situation(s,s.club),objectif=o?(o.target===1?'la première place':'la '+o.target+'e place'):'un meilleur classement',L=R().constats[o&&rang(s,s.club)<=o.target?'tenu':'retard'];
  return {club:nom(s,s.club),classement,objectif,constat:L[hash(cle(s)+':'+s.club)%L.length].replace('{classement}',classement).replace('{objectif}',objectif)};
 };
 function avertir(s,st){
  const w=semaine(s),recente=st.lettre!==null&&w-st.lettre<R().delais.rappel;
  st.etape='averti';
  if(recente)return;
  st.lettre=w;
  // Après la lettre de fin de saison (ou le même lundi), l'étape avance sans « personne ne parle de ton poste ».
  if(!finAnnoncee(s)&&!finADire(s,st))ecrire(s,'renvoi_avertissement',s.club,faits(s));
 }
 function ultimer(s,st){
  const w=semaine(s),n=R().delais.ultimatum,d=aujourdhui(s);
  st.etape='ultimatum';st.lettre=w;st.ultimatumSaison=true;
  st.ultimatum={semaine:w,echeance:w+n,date:d?plus(d,7*n):null};
  // Point de départ de la remontée ; une ligne de journal d'avant la règle ne note rien.
  if(globalThis.nativeAncienSursisRemontee!==true)Object.assign(st.ultimatum,{confiance:jugee(s),rang:rang(s,s.club)});
  ecrire(s,'renvoi_ultimatum',s.club,{...faits(s),echeance:st.ultimatum.date?jourMois(st.ultimatum.date):'dans '+pluriel(n,'semaine'),semaines:pluriel(n,'semaine')},{attente:true});
 }
 // Échéance manquée de peu : la confiance et la place disent que le redressement est en route. Une seule fois par ultimatum.
 function remonter(s,st,t){
  const u=st.ultimatum,M=R().remontee,r=rang(s,s.club);
  if(globalThis.nativeAncienSursisRemontee===true||u.remontee||u.confiance===undefined||r<1||t-u.confiance<M.confiance||u.rang-r<M.places)return false;
  const avant=ordinal(u.rang);
  u.remontee=true;u.echeance=semaine(s)+M.sursis;if(u.date)u.date=plus(u.date,7*M.sursis);
  const semaines=pluriel(M.sursis,'semaine');
  ecrire(s,'renvoi_remontee',s.club,{...faits(s),avant,echeance:u.date?'le '+jourMois(u.date):'dans '+semaines,semaines},{attente:true});
  return true;
 }
 // Ultimatum levé ou coupé : sa lettre n'attend plus de réponse.
 function calmer(st,etape='serein'){
  st.etape=etape;st.ultimatum=null;
  for(const m of etat().clubMail?.mails||[])if(m.type==='renvoi_ultimatum'&&m.status==='nouveau')m.status='classe';
 }
 // Ultimatum tombé sans que la confiance soit revenue (objectif rattrapé, réglage) : il ne compte pas pour celui de la saison.
 function suspendre(st,etape){if(st.etape==='ultimatum')st.ultimatumSaison=false;calmer(st,etape);}
 // Ce qui attendait une réponse au club quitté n'attend plus personne : courriers classés, décisions et entretiens fermés.
 function fermer(s){
  boite().quitter(s);
  for(const k of ['imprevus','dilemmes'])if(Array.isArray(s[k]?.dossiers))s[k].dossiers=s[k].dossiers.filter(d=>d.etat==='clos');
  if(obj(s.sceneInvitations)){for(const e of s.sceneInvitations.invitations)if(e.status==='pending')e.status=e.decision?'completed':'expired';s.sceneInvitations.activeId=null;}
  for(const m of s.calendarMail?.messages||[])if(m.status==='pending')m.status='expired';
 }
 // Changement de mandat (S.national.role, international-manager.cjs) : sans club, la réputation du jour est gardée.
 function mandat(s,club){
  const n=s.national,r=n.role;if(r.club===club)return;
  if(club)delete n.reputationGardee;else n.reputationGardee=managerMobilityProfile();
  n.role={version:1,club,nation:r.nation,since:n.career.date,history:[...r.history,{club:r.club,nation:r.nation,since:r.since}].slice(-40)};
 }
 // Renvoyé, le manager est sans club : le temps avance, il postule ou attend qu'un club lui écrive.
 function renvoyer(s,st,motif){
  // Sans carrière internationale ou sans mobilité possible, l'état « sans club » n'existe pas : le conseil attend.
  if(!obj(s.national?.role)||!obj(s.national.career)||!(managerMobilityActive()||worldActive()&&careerIntegrated()&&aiRosterActive()))return;
  fermer(s);
  if(typeof news==='function')news('Le conseil de '+nom(s,s.club)+' met fin à ton contrat.');
  if(motif==='saison'){const f=faits(s);ecrire(s,'renvoi_saison',s.club,{club:f.club,classement:f.classement,objectif:f.objectif,retard:pluriel(rang(s,s.club)-vise(s).target,'place'),confiance:s.trust,duree:duree(s,st)});}
  else ecrire(s,'renvoi_conseil',s.club,{...faits(s),duree:duree(s,st)});
  if(!managerMobilityActive()){s.managerMobilityVersion=1;s.managerMobility=managerMobilityVierge();}
  mandat(s,false);
  calmer(st);
  st.offres=[];
  st.renvois=[...st.renvois,{saison:s.season,semaine:semaine(s),club:s.club,motif}].slice(-MAX_RENVOIS);
  nativeSystems.domain('reputationManager').apresRenvoi(s);
 }
 const ligue=(s,id)=>{const lid=CDWorldCareer.leagueId(s,id);return CDWorldCareer.edition(s).registry.leagues.find(l=>l.id===lid)?.name||'';};
 const duree=(s,st)=>{const n=enPoste(s,st);return n<CDWorldCareer.sizing(s).maxRound?pluriel(n,'semaine'):pluriel(Math.round(n/CDWorldCareer.sizing(s).maxRound),'saison');};
 // Une offre tient tant que sa lettre attend une réponse (délai de réponse du courrier, club-mail.cjs).
 const ouverte=(s,o)=>(s.clubMail?.mails||[]).some(m=>m.type==='renvoi_poste'&&m.club===o.club&&m.status==='nouveau');

 // ------------------------------------------------------------------ réunion du lundi
 function reunion(s,st){
  const t=jugee(s),Q=R().seuils,w=semaine(s),depuis=st.lettre!==null&&bilanDepuis(s,st.lettre);
  if(!siege(s,st)){if(st.etape!=='serein')calmer(st);return;}
  if(st.etape==='ultimatum'&&t>=Q.retour){calmer(st);if(typeof news==='function')news('Le conseil lève son ultimatum : la confiance est revenue.');return;}
  if(st.etape==='averti'&&t>=Q.retour){calmer(st);return;}
  if(st.etape==='serein'){if(t<Q.avertissement)avertir(s,st);return;}
  if(!depuis)return;
  // Objectif tenu : le conseil peut s'inquiéter, jamais aller plus loin (un ultimatum parti plus tôt tombe).
  if(tenu(s)){if(st.etape==='ultimatum'){suspendre(st,'averti');if(typeof news==='function')news('Le conseil lève son ultimatum : l’objectif est tenu.');}return;}
  if(t<Q.renvoi)return renvoyer(s,st,'confiance');
  if(st.etape==='ultimatum'){if(w>=st.ultimatum.echeance&&!remonter(s,st,t))renvoyer(s,st,'ultimatum');return;}
  if(t<(globalThis.nativeAncienSeuilUltimatum===true?Q.ultimatumAncien:Q.ultimatum)&&!st.ultimatumSaison&&restants(s,s.club,w+R().delais.ultimatum)>=R().matchsRestantsMin)ultimer(s,st);
 }
 // Première réunion après la moitié des matchs de championnat du club, quel que soit le format : une seule semaine par saison.
 const miSaison=s=>{const w=semaine(s),moitie=restants(s,s.club,0)/2;return moitie>0&&restants(s,s.club,w)<=moitie&&restants(s,s.club,w-1)>moitie;};
 // Rang dans la zone de relégation du championnat, barrage compris (zones que le moteur de fin de saison applique).
 const menace=(s,r)=>(typeof CDWorldStandingsZones==='undefined'?[]:CDWorldStandingsZones.competitions?.[CDWorldCareer.leagueId(s,s.club)]?.zones||[]).some(z=>String(z.kind).startsWith('relegation')&&r>=z.from&&r<=z.to);
 function avisMiSaison(s,st){
  if(globalThis.nativeAncienAvisMiSaison===true||sansClub(s)||st.etape!=='serein'||!miSaison(s)||!siege(s,st)||finAnnoncee(s))return;
  // Averti il y a peu, puis confiance revenue : la lettre a déjà dit la place et l'objectif.
  if(st.lettre!==null&&semaine(s)-st.lettre<R().delais.rappel)return;
  const o=vise(s),r=rang(s,s.club);
  if(!o||r<1)return;
  const loin=r-o.target>=R().miSaison.placesRetard;
  if(!loin&&(globalThis.nativeAncienAvisZoneRelegation===true||r<=o.target||!menace(s,r)))return;
  const f=faits(s);
  ecrire(s,loin?'renvoi_mi_saison':'renvoi_zone',s.club,{club:f.club,classement:f.classement,objectif:f.objectif,retard:pluriel(r-o.target,'place')});
 }
 // ------------------------------------------------------------------ annonce du jugement, quelques journées avant la fin
 const cleFin=s=>s.season+':'+s.club;
 const finAnnoncee=s=>!!s.clubMail?.sent?.['renvoi_fin_saison:'+cleFin(s)];
 // Ce que la lettre dirait ce lundi ; null s'il n'y a rien à dire. Mêmes place et objectif que `jugement`.
 function finADire(s,st){
  if(globalThis.nativeAncienLettreFinSaison===true||st.finSaison!==true||st.detente||st.etape==='ultimatum'||sansClub(s))return null;
  const F=R().finSaison,w=semaine(s),reste=restants(s,s.club,w);
  // Un seul moment dans la saison : le passage sous le seuil, ou le premier lundi d'un poste pris après.
  const arrivee=st.depuis.saison===s.season&&w-st.depuis.semaine<=1;
  if(reste<1||reste>F.annonce.journees||!arrivee&&restants(s,s.club,w-1)<=F.annonce.journees)return null;
  const o=vise(s),r=rang(s,s.club),fin=CDWorldCareer.sizing(s).maxRound;
  if(!o||o.status==='met'||r<1||r-o.target<F.placesRetard||s.trust>=F.annonce.confiance)return null;
  // Protégé encore au jugement : annoncer un renvoi serait faux.
  if(enPoste(s,st)+fin-w<R().delais.protection)return null;
  return {reste,limite:o.target+F.placesRetard-1};
 }
 function avisFinSaison(s,st){
  const a=finADire(s,st);if(!a)return;
  const f=faits(s);
  try{boite().deposer(s,'renvoi_fin_saison',cleFin(s),{club:f.club,classement:f.classement,objectif:f.objectif,placeMini:'la '+a.limite+'e place',journees:pluriel(a.reste,'journée')},{varie:true});}catch(e){}
 }
 // Saison finie : une seule réunion. La confiance lue est celle que le jeu affiche, objectif raté déjà compté (jauge-conseil.cjs).
 function jugement(s,st){
  const F=R().finSaison,o=vise(s),r=rang(s,s.club);
  if(!o||o.status==='met'||r<1||enPoste(s,st)<R().delais.protection)return;
  if(r-o.target>=F.placesRetard&&s.trust<F.confiance)renvoyer(s,st,'saison');
 }
 // Sans club : chaque lundi, un club peut écrire.
 function marche(s,st){
  const P=R().postes,w=semaine(s);
  if(s.managerMobility?.pending||st.offres.filter(o=>ouverte(s,o)).length>=P.offres||hash([s.season,w,s.club,'offre'].join(':'))%100>=P.chance)return;
  const id=candidats(s)[0];if(id===undefined)return;
  const pr=s.clubDirections?.clubs?.[id]?.president?.name;
  st.offres.push({club:id,semaine:w});
  ecrire(s,'renvoi_poste',id,{club:nom(s,id),president:pr||'Le président de '+nom(s,id),classement:situation(s,id),championnat:ligue(s,id),matchs:pluriel(restants(s,id,w),'match')},{attente:true,club:id});
 }
 // Lundi, semaine pas encore entamée : un poste accepté est pris tout de suite ; sinon le lundi qui suit.
 const surPlace=s=>s.phase==='league'&&!s.live&&!s.worldMode.day&&!s.trained;
 // Après chaque commande (worker.cjs), avant le courrier du jour.
 function observe(){
  const s=etat();
  if(!regle(s)||!monde(s)||s.live)return 0;
  const st=s.renvoi,p=s.managerMobility?.pending;
  // Poste accepté en cours de saison et saison finie avant le lundi : prise de poste à l'intersaison, comme toute candidature.
  if(p?.renvoi&&s.phase!=='league')delete p.renvoi;
  if(s.phase==='ended'&&st.finSaison===true&&st.semaine!==cle(s)&&st.club===s.club&&st.saison===s.season&&!sansClub(s)){
   st.semaine=cle(s);
   if(!st.detente)jugement(s,st);
   return 1;
  }
  if(s.phase!=='league'||s.worldMode.day)return 0;
  if(p?.renvoi&&surPlace(s)){installer(s);return 1;}
  if(st.semaine===cle(s))return 0;
  if(sansClub(s)){
   // Le compteur de semaines ne part qu'au retour dans un club.
   if(st.etape!=='serein')calmer(st);
   if(st.saison!==s.season)st.offres=[];
   Object.assign(st,{club:s.club,depuis:{saison:s.season,semaine:semaine(s)},saison:s.season,semaine:cle(s),lettre:null,ultimatumSaison:false});
   marche(s,st);
   return 1;
  }
  if(st.club!==s.club){const n=nouveau(s,st);n.semaine=cle(s);s.renvoi=n;return 1;}
  if(st.saison!==s.season){st.saison=s.season;st.lettre=null;st.ultimatumSaison=false;st.offres=[];calmer(st);}
  st.semaine=cle(s);
  if(!st.detente){reunion(s,st);avisFinSaison(s,st);avisMiSaison(s,st);}
  return 1;
 }


 // ------------------------------------------------------------------ réponses aux lettres
 // `quoi` : « temps » (sursis demandé sur l'ultimatum), « poste » ou « decline » (lettre d'un club). Raison qui empêche la réponse ('' : possible).
 function refus(s,m,quoi){
  const st=s?.renvoi;
  if(!present(s))return 'Le conseil a déjà tranché.';
  if(quoi==='poste'||quoi==='decline'){const o=st.offres.find(x=>x.club===m.club);return sansClub(s)&&o&&ouverte(s,o)&&!s.managerMobility?.pending?'':'Ce poste n’est plus proposé.';}
  if(st.etape!=='ultimatum'||sansClub(s))return 'Le conseil a déjà tranché.';
  if(restants(s,s.club,st.ultimatum.echeance+R().delais.sursis)<R().matchsRestantsMin)return 'La saison sera finie avant.';
  return '';
 }
 // Effet annoncé sous une réponse.
 // Le prix du sursis est en euros : la Réception n'écrit sous une réponse que ses montants.
 function annonce(quoi){
  if(quoi==='temps'){
   const e=typeof budgetTransfertsEtat==='function'?budgetTransfertsEtat(false):null,semaines='+'+pluriel(R().delais.sursis,'semaine');
   return e?semaines+', budget de transferts −'+(e.enveloppe-Math.round(e.enveloppe*R().enveloppeSursis)).toLocaleString('fr-FR').replace(/[\u00a0\u202f]/g,' ')+' €':semaines;
  }
  return quoi==='poste'?(surPlace(etat())?'Prise de poste aujourd’hui':'Prise de poste lundi'):'';
 }
 function repondre(s,m,quoi){
  const non=refus(s,m,quoi);if(non)throw Error(non.replace(/\.$/,''));
  if(quoi==='poste'){engager(s,m.club);return '';}
  if(quoi==='decline')return '';
  const u=s.renvoi.ultimatum;
  u.echeance+=R().delais.sursis;if(u.date)u.date=plus(u.date,7*R().delais.sursis);
  const e=typeof budgetTransfertsEtat==='function'?budgetTransfertsEtat(true):null;
  if(e)e.enveloppe=Math.round(e.enveloppe*R().enveloppeSursis);
  return u.date?'Nouvelle échéance : le '+jourMois(u.date)+'.':'';
 }

 // ------------------------------------------------------------------ prise de poste en cours de saison
 // Ce que l'intersaison laisse périmer toute seule (daté de la saison, sans numéro de club).
 function solder(s){
  nativeSystems.domain('espoirsMatch')?.returnOwn?.(s);
  Object.assign(s.careerManagement,{sponsor:null,lastBoardRound:-1,promotions:0,academySpent:0,academyWeeks:0,lastAcademyWeek:null});
  // Les recherches en cours étaient payées par le club quitté (les joueurs déjà vus restent connus).
  if(obj(s.rechercheFM)){const f=s.rechercheFM;f.vus=[...f.vus,...f.recherches.filter(j=>j.status!=='done').flatMap(j=>j.fm.resultats.map(r=>r.playerId))].slice(-400);f.recherches=f.recherches.filter(j=>j.status==='done');}
  if(obj(s.billetterie))Object.assign(s.billetterie,{base:null,abonnement:null,affiche:null});
  delete s.cashHistory;delete s.groupHistory;delete s.blessuresSaison;delete s.memeSemaine;delete s.alertePostes;delete s.academyReport;delete s.worldMode.meteo;
  if(obj(s.defisConseil)){s.defisConseil.actifs=[];delete s.defisConseil.attente;}
  for(const k of ['conversations','conversationsStaff','conversationsGroupe'])if(obj(s[k]))s[k].courante=null;
  if(obj(s.negoDonnant)){s.negoDonnant.dossiers={};s.negoDonnant.attente={};}
  for(const a of Object.values(s.affairesTransferts?.affaires||{}))if(['a_traiter','en_attente','reserve'].includes(a.statut))a.statut='abandonne';
  if(obj(s.youthMatches?.own))s.youthMatches.own={C:[],E:[]};
 }
 // Poste accepté en cours de saison (lettre d'un club ou candidature, manager-career.cjs) : pris à l'ouverture de la semaine.
 function engager(s,id){
  if(!managerMobilityActive()){s.managerMobilityVersion=1;s.managerMobility=managerMobilityVierge();}
  const m=s.managerMobility,avis=managerMobilityOutlook(id),offre='job-'+s.season+'-'+id;
  check(!!avis&&m.pending===null,'prise de poste indisponible');
  m.applications=m.applications.filter(a=>a.id!==offre);
  for(const a of m.applications)if(a.status==='offered'){a.status='declined';a.reason='declined';}
  m.applications.push({id:offre,season:s.season,fromClub:s.club,clubId:id,status:'accepted',reason:'offer',reputation:avis.reputation,risk:avis.risk,affinity:avis.affinity,coachChanges:avis.coachChanges});
  m.pending={offerId:offre,fromClub:s.club,toClub:id,season:s.season,coachChanges:avis.coachChanges,...(s.phase==='league'?{renvoi:true}:{})};
 }
 function installer(s){
  const m=s.managerMobility,id=m.pending.toClub,st=s.renvoi,offre=m.pending.offerId,meme=id===s.club;
  if(!meme){fermer(s);solder(s);}
  managerMobilityOnSeasonStart();
  check(s.club===id&&m.pending===null,'prise de poste incomplète');
  // Son club de fond repris en cours de saison : le mandat est rendu ici. Sans cette trace, le passage de saison ne le lui
  // rend pas une seconde fois s'il le quitte d'ici là (international-native.cjs, reprendreClub).
  if(meme)m.applications=m.applications.filter(a=>a.id!==offre);
  mandat(s,true);
  nativeSystems.domain('clubStrategy').presidentObjective(rang(s,id));
  if(typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
  s.renvoi={...nouveau(s,st),semaine:cle(s)};
 }
 // Sans club (worker.cjs) : en plus de ce qu'un sélectionneur seul peut décider, répondre aux lettres du conseil et des clubs.
 function permise(command,payload){
  const s=etat();if(!regle(s))return false;
  return command==='renvoi_detente'||command==='club_mail_etoile'||command==='club_mail_ouverte'||command==='club_mail_reply'&&String(s.clubMail?.mails?.find(m=>m.id===payload?.id)?.type).startsWith('renvoi_');
 }

 // ------------------------------------------------------------------ réglage, projection, validation
 function execute(command,p){
  const s=etat();
  check(command==='renvoi_detente'&&present(s),'réglage indisponible dans cette carrière');
  check(obj(p)&&Object.keys(p).length===1&&typeof p.oui==='boolean','réglage invalide');
  const st=s.renvoi;st.detente=p.oui;if(p.oui)suspendre(st);
  return {renvoiDetente:p.oui};
 }
 function project(){
  const s=etat();if(!present(s)||!monde(s))return null;
  const st=s.renvoi,libre=sansClub(s),p=libre?s.managerMobility?.pending:null;
  return {etape:libre?'sans_club':st.etape,echeance:st.ultimatum?.date??null,detente:st.detente,postes:libre?st.offres.filter(o=>ouverte(s,o)).map(o=>o.club):[],renvois:st.renvois.length,...(libre&&surPlace(s)?{immediat:true}:{}),...(p?{attendu:p.toClub,lundi:p.renvoi===true}:{})};
 }
 function validate(s){
  const st=s?.renvoi;if(st===undefined)return true;
  const club=x=>int(x,0,s.clubs.length-1),date=x=>obj(x)&&int(x.saison,1,s.season)&&int(x.semaine,0,200),forme=(x,cles)=>obj(x)&&Object.keys(x).length===cles.length&&cles.every(k=>Object.hasOwn(x,k));
  const {finSaison,...base}=st;
  check(finSaison===undefined||finSaison===true,'jugement de saison invalide');
  check(forme(base,['version','club','depuis','saison','etape','semaine','lettre','ultimatum','ultimatumSaison','detente','offres','renvois'])&&st.version===VERSION&&club(st.club)&&forme(st.depuis,['saison','semaine'])&&date(st.depuis)&&int(st.saison,1,s.season)&&ETAPES.includes(st.etape)&&(st.semaine===null||typeof st.semaine==='string'&&/^\d{1,3}:\d{1,3}$/.test(st.semaine))&&(st.lettre===null||int(st.lettre,0,200))&&typeof st.ultimatumSaison==='boolean'&&typeof st.detente==='boolean','état invalide');
  check((st.ultimatum===null)===(st.etape!=='ultimatum')&&(st.ultimatum===null||(forme(st.ultimatum,['semaine','echeance','date'])||(forme(st.ultimatum,['semaine','echeance','date','confiance','rang'])||forme(st.ultimatum,['semaine','echeance','date','confiance','rang','remontee'])&&st.ultimatum.remontee===true)&&int(st.ultimatum.confiance,0,100)&&int(st.ultimatum.rang,0,60))&&int(st.ultimatum.semaine,0,200)&&int(st.ultimatum.echeance,st.ultimatum.semaine,300)&&(st.ultimatum.date===null||/^\d{4}-\d{2}-\d{2}$/.test(st.ultimatum.date))),'ultimatum invalide');
  check(Array.isArray(st.offres)&&st.offres.length<=MAX_OFFRES&&new Set(st.offres.map(o=>o?.club)).size===st.offres.length&&st.offres.every(o=>forme(o,['club','semaine'])&&club(o.club)&&int(o.semaine,0,200)),'offres invalides');
  check(Array.isArray(st.renvois)&&st.renvois.length<=MAX_RENVOIS&&st.renvois.every(r=>forme(r,['saison','semaine','club','motif'])&&date(r)&&club(r.club)&&MOTIFS.includes(r.motif)),'renvois passés invalides');
  return true;
 }
 return {project,validate,execute,installHooks(){return true;},activer,jugerSaisons,observe,permise,refus,repondre,annonce,candidats,libre:s=>regle(s)&&monde(s)&&sansClub(s),aPortee:(s,id)=>regle(s)&&monde(s)&&sansClub(s)&&worldClub(id).reputation<=portee(s),renvoyer:motif=>{const s=etat();check(regle(s)&&monde(s)&&!sansClub(s)&&MOTIFS.includes(motif),'renvoi impossible');renvoyer(s,s.renvoi,motif);return sansClub(s);}};
}
module.exports={files,commands,factory,prelude};
