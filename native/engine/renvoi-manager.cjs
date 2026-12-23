'use strict';
// Renvoi du manager par le conseil (lot C de l'équilibre de carrière, 22/12/2026) : avertissement, ultimatum, renvoi, puis un
// autre club tout de suite. Conception : captures/equilibre-carriere/RENVOI-CONCEPTION.md. Réglages : renvoi-manager.json.
//
//  - Le conseil se réunit une fois par semaine, à l'ouverture de la semaine (lundi, aucun match ouvert). Il ne lit que S.trust,
//    la confiance affichée (jauge-conseil.cjs). Entre deux étapes, il faut au moins un nouveau bilan de direction.
//  - Une baisse depuis le dernier bilan (caisse dans le rouge, semaine sans match) ne déclenche rien : il juge ce bilan (23/12/2026).
//  - Objectif de classement tenu : avertissement possible, mais ni ultimatum ni renvoi (22/12/2026).
//  - Rien pendant les premières semaines dans un poste, avant le premier bilan de la saison, ni quand il reste trop peu de matchs
//    de championnat à jouer (donc rien après la dernière journée).
//  - Renvoyé, le manager reste à son club dans la sauvegarde tant qu'il n'a pas pris un des postes proposés : garde() refuse toute
//    autre décision. Le changement de club est celui de l'intersaison (managerMobilityOnSeasonStart, dist/manager-mobility.js) ;
//    solder() remet à zéro ce qui est daté de la saison et ne porte pas de numéro de club.
//  - Aucun club n'accepte : S.renvoi.fin, la carrière ne peut plus avancer.
// Aucun tirage dans le flux de hasard de la carrière (empreintes seulement).
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `renvoiManager`) ; une carrière d'avant n'a rien :
//  S.renvoi = {version:1, club, depuis:{saison, semaine}, saison, etape:'serein'|'averti'|'ultimatum', semaine:clé|null,
//   lettre:semaine|null (dernière lettre de la saison), ultimatum:null|{semaine, echeance, date},
//   ultimatumSaison:bool, detente:bool, depart:null|{saison, semaine, motif, postes:[id]}, fin:null|{saison, semaine, motif},
//   renvois:[{saison, semaine, club, vers, motif}]}.
// Projection : clubLife.renvoiManager = {etape, echeance, detente, postes, renvois} | null.
const files=Object.freeze([]),commands=Object.freeze(['renvoi_detente']);
const prelude='const nativeRenvoiReglages='+JSON.stringify(require('./renvoi-manager.json'))+';';
function factory(){
 const VERSION=1,MAX_RENVOIS=20,ETAPES=['serein','averti','ultimatum'],MOTIFS=['ultimatum','confiance'];
 // Renvoyé (poste à choisir) ou carrière terminée : seules ces commandes passent.
 const LIBRES=Object.freeze(['save','import','new_career','club_mail_reply','press_policy','league_benchmark','interclub_negotiate','affaire_devis','affaire_devis_contrat','academy_groups_preview']);
 const R=()=>nativeRenvoiReglages;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const check=(ok,msg)=>{if(!ok)throw Error('Renvoi du manager : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>!!s&&obj(s.renvoi)&&s.renvoi.version===VERSION;
 const regle=s=>present(s)&&globalThis.nativeAncienRenvoi!==true;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode&&s.national?.role?.club!==false;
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
 const nouveau=(s,garde={})=>({version:VERSION,club:s.club,depuis:{saison:s.season,semaine:s.worldMode?.week??0},saison:s.season,etape:'serein',semaine:null,lettre:null,ultimatum:null,ultimatumSaison:false,detente:garde.detente===true,depart:null,fin:null,renvois:garde.renvois||[]});
 // Création d'une carrière marquée (worker.cjs).
 function activer(s){if(s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!obj(s.renvoi))s.renvoi=nouveau(s);return true;}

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
 const dirige=(s,saison)=>{let club=s.club;for(const h of (s.managerMobility?.history||[]).slice().reverse())if(h.arrivalSeason>saison)club=h.fromClub;return club;};

 // ------------------------------------------------------------------ clubs qui proposent leur poste
 // Bancs à portée d'un manager renvoyé, du préféré au moins tentant. Aucune écriture, aucun tirage.
 function postes(s){
  const P=R().postes,st=s.renvoi,double=!!s.national?.role?.nation;
  if(!double&&st.renvois.length+1>=P.dernierRenvoi)return [];
  const quittes=new Set([s.club,...st.renvois.map(r=>r.club)]),registre=new Map(CDWorldCareer.edition(s).registry.clubs.map(c=>[c.id,c.country??null]));
  const max=Math.max(P.plancher,Math.min(worldClub(s.club).reputation-P.ecart,managerMobilityProfile()+P.portee)),pays=registre.get(s.club),F=P.preference;
  const lignes=[];
  for(const c of s.clubs){
   const lid=CDWorldCareer.leagueId(s,c.id),info=worldClub(c.id);
   if(quittes.has(c.id)||lid==='guest'||info.reputation>max||restants(s,c.id,semaine(s))<R().matchsRestantsMin)continue;
   const avis=managerMobilityOutlook(c.id);
   if(!avis||avis.reason==='finances'||avis.reason==='stable')continue;
   const but=s.clubDirections?.clubs?.[c.id]?.objective,place=rang(s,c.id),retard=Number.isInteger(but)&&place>0?Math.max(0,Math.min(F.retardMax,place-but)):0;
   lignes.push({id:c.id,note:info.reputation*F.reputation+(registre.get(c.id)===pays?F.pays:0)+retard*F.retard+info.consecutiveLosses*F.defaites,depart:hash([s.season,semaine(s),s.club,c.id].join(':'))});
  }
  return lignes.sort((a,b)=>b.note-a.note||a.depart-b.depart).slice(0,P.offres).map(l=>l.id);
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
  st.lettre=w;ecrire(s,'renvoi_avertissement',s.club,faits(s));
 }
 function ultimer(s,st){
  const w=semaine(s),n=R().delais.ultimatum,d=aujourdhui(s);
  st.etape='ultimatum';st.lettre=w;st.ultimatumSaison=true;
  st.ultimatum={semaine:w,echeance:w+n,date:d?plus(d,7*n):null};
  ecrire(s,'renvoi_ultimatum',s.club,{...faits(s),echeance:st.ultimatum.date?jourMois(st.ultimatum.date):'dans '+pluriel(n,'semaine'),semaines:pluriel(n,'semaine')},{attente:true});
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
 function renvoyer(s,st,motif){
  const ids=postes(s),ici={saison:s.season,semaine:semaine(s),motif};
  // Double poste sans aucun club à proposer : la carrière ne s'arrête jamais là-dessus, le conseil attend.
  if(!ids.length&&s.national?.role?.nation)return;
  fermer(s);
  if(typeof news==='function')news('Le conseil de '+nom(s,s.club)+' met fin à ton contrat.');
  if(!ids.length)return finir(s,st,motif);
  st.depart={...ici,postes:ids};
  ecrire(s,'renvoi_conseil',s.club,{...faits(s),duree:duree(s,st)});
  for(const id of ids){
   const pr=s.clubDirections?.clubs?.[id]?.president?.name;
   ecrire(s,'renvoi_poste',id,{club:nom(s,id),president:pr||'Le président de '+nom(s,id),classement:situation(s,id),championnat:ligue(s,id),matchs:pluriel(restants(s,id,semaine(s)),'match'),ancien:nom(s,s.club)},{attente:true,club:id});
  }
 }
 const ligue=(s,id)=>{const lid=CDWorldCareer.leagueId(s,id);return CDWorldCareer.edition(s).registry.leagues.find(l=>l.id===lid)?.name||'';};
 const duree=(s,st)=>{const n=enPoste(s,st);return n<CDWorldCareer.sizing(s).maxRound?pluriel(n,'semaine'):pluriel(Math.round(n/CDWorldCareer.sizing(s).maxRound),'saison');};
 function titres(s){
  const w=s.worldMode;let n=0;
  for(const y of [...(w.annualResults||[]),...(w.yearbook||[])]){const c=dirige(s,y.season);n+=Object.values(y.champions||{}).filter(id=>id===c).length;}
  return n;
 }
 function finir(s,st,motif){
  const clubs=new Set([st.club,...st.renvois.map(r=>r.club),...(s.managerMobility?.history||[]).flatMap(h=>[h.fromClub,h.toClub])]).size,n=titres(s);
  st.fin={saison:s.season,semaine:semaine(s),motif};
  ecrire(s,'renvoi_fin',s.club,{...faits(s),saisons:pluriel(s.season,'saison'),clubs:pluriel(clubs,'club'),titres:n?pluriel(n,'titre'):'aucun titre'});
 }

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
  if(st.etape==='ultimatum'){if(w>=st.ultimatum.echeance)renvoyer(s,st,'ultimatum');return;}
  if(t<Q.ultimatum&&!st.ultimatumSaison&&restants(s,s.club,w+R().delais.ultimatum)>=R().matchsRestantsMin)ultimer(s,st);
 }
 // Après chaque commande (worker.cjs), avant le courrier du jour.
 function observe(){
  const s=etat();
  // Sélectionneur seul : le compteur de semaines ne part qu'au retour dans un club.
  if(regle(s)&&s.national?.role?.club===false){if(s.renvoi.etape==='ultimatum')calmer(s.renvoi);s.renvoi=nouveau(s,s.renvoi);return 0;}
  if(!regle(s)||!monde(s)||s.live||s.phase!=='league'||s.worldMode.day)return 0;
  const st=s.renvoi;
  if(st.depart||st.fin||st.semaine===cle(s))return 0;
  if(st.club!==s.club){const n=nouveau(s,st);n.semaine=cle(s);s.renvoi=n;return 1;}
  if(st.saison!==s.season){st.saison=s.season;st.lettre=null;st.ultimatumSaison=false;calmer(st);}
  st.semaine=cle(s);
  if(!st.detente)reunion(s,st);
  return 1;
 }

 // ------------------------------------------------------------------ réponses aux lettres
 // `quoi` : « temps » (sursis demandé sur l'ultimatum) ou « poste ». Raison qui empêche la réponse ('' : possible).
 function refus(s,m,quoi){
  const st=s?.renvoi;
  if(!present(s))return 'Le conseil a déjà tranché.';
  if(quoi==='poste')return st.depart?.postes.includes(m.club)?'':'Ce poste n’est plus proposé.';
  if(st.etape!=='ultimatum'||st.depart||st.fin)return 'Le conseil a déjà tranché.';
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
  return quoi==='poste'?'Prise de poste immédiate':'';
 }
 function repondre(s,m,quoi){
  const non=refus(s,m,quoi);if(non)throw Error(non.replace(/\.$/,''));
  if(quoi==='poste'){prendre(s,m.club);return '';}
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
  delete s.cashHistory;delete s.groupHistory;delete s.blessuresSaison;delete s.memeSemaine;delete s.academyReport;delete s.worldMode.meteo;
  if(obj(s.defisConseil)){s.defisConseil.actifs=[];delete s.defisConseil.attente;}
  for(const k of ['conversations','conversationsStaff','conversationsGroupe'])if(obj(s[k]))s[k].courante=null;
  if(obj(s.negoDonnant)){s.negoDonnant.dossiers={};s.negoDonnant.attente={};}
  for(const a of Object.values(s.affairesTransferts?.affaires||{}))if(['a_traiter','en_attente','reserve'].includes(a.statut))a.statut='abandonne';
  if(obj(s.youthMatches?.own))s.youthMatches.own={C:[],E:[]};
 }
 function prendre(s,id){
  const st=s.renvoi,ancien=s.club,depart=st.depart;
  check(worldActive()&&careerIntegrated()&&aiRosterActive(),'prise de poste indisponible');
  if(!managerMobilityActive()){s.managerMobilityVersion=1;s.managerMobility=managerMobilityVierge();}
  const m=s.managerMobility,avis=managerMobilityOutlook(id),offre='job-'+s.season+'-'+id;
  check(!!avis&&m.pending===null,'prise de poste indisponible');
  solder(s);
  m.applications=m.applications.filter(a=>a.id!==offre);
  m.applications.push({id:offre,season:s.season,fromClub:ancien,clubId:id,status:'accepted',reason:'offer',reputation:avis.reputation,risk:avis.risk,affinity:avis.affinity,coachChanges:avis.coachChanges});
  m.pending={offerId:offre,fromClub:ancien,toClub:id,season:s.season,coachChanges:avis.coachChanges,renvoi:true};
  managerMobilityOnSeasonStart();
  check(s.club===id,'prise de poste incomplète');
  nativeSystems.domain('clubStrategy').presidentObjective(rang(s,id));
  if(typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
  s.renvoi={...nouveau(s,st),semaine:cle(s),renvois:[...st.renvois,{saison:depart.saison,semaine:depart.semaine,club:ancien,vers:id,motif:depart.motif}].slice(-MAX_RENVOIS)};
 }
 function garde(command,payload){
  const s=etat();
  if(!present(s)||!s.renvoi.depart&&!s.renvoi.fin||!commandeBloquee(s,command,payload))return true;
  throw Error(s.renvoi.fin?'Ta carrière de manager est terminée.':'Le conseil a mis fin à ton contrat : choisis ton prochain club dans la Réception.');
 }
 function commandeBloquee(s,command,payload){
  if(!LIBRES.includes(command))return true;
  return command==='club_mail_reply'&&s.clubMail?.mails?.find(m=>m.id===payload?.id)?.type!=='renvoi_poste';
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
  const st=s.renvoi;
  return {etape:st.fin?'fin':st.depart?'renvoye':st.etape,echeance:st.ultimatum?.date??null,detente:st.detente,postes:st.depart?st.depart.postes.slice():[],renvois:st.renvois.length};
 }
 function validate(s){
  const st=s?.renvoi;if(st===undefined)return true;
  const club=x=>int(x,0,s.clubs.length-1),date=x=>obj(x)&&int(x.saison,1,s.season)&&int(x.semaine,0,200),forme=(x,cles)=>obj(x)&&Object.keys(x).length===cles.length&&cles.every(k=>Object.hasOwn(x,k));
  check(forme(st,['version','club','depuis','saison','etape','semaine','lettre','ultimatum','ultimatumSaison','detente','depart','fin','renvois'])&&st.version===VERSION&&club(st.club)&&forme(st.depuis,['saison','semaine'])&&date(st.depuis)&&int(st.saison,1,s.season)&&ETAPES.includes(st.etape)&&(st.semaine===null||typeof st.semaine==='string'&&/^\d{1,3}:\d{1,3}$/.test(st.semaine))&&(st.lettre===null||int(st.lettre,0,200))&&typeof st.ultimatumSaison==='boolean'&&typeof st.detente==='boolean','état invalide');
  check((st.ultimatum===null)===(st.etape!=='ultimatum')&&(st.ultimatum===null||forme(st.ultimatum,['semaine','echeance','date'])&&int(st.ultimatum.semaine,0,200)&&int(st.ultimatum.echeance,st.ultimatum.semaine,300)&&(st.ultimatum.date===null||/^\d{4}-\d{2}-\d{2}$/.test(st.ultimatum.date))),'ultimatum invalide');
  check(st.depart===null||forme(st.depart,['saison','semaine','motif','postes'])&&date(st.depart)&&MOTIFS.includes(st.depart.motif)&&st.club===s.club&&Array.isArray(st.depart.postes)&&st.depart.postes.length>0&&st.depart.postes.length<=10&&new Set(st.depart.postes).size===st.depart.postes.length&&st.depart.postes.every(id=>club(id)&&id!==s.club),'départ invalide');
  check(st.fin===null||forme(st.fin,['saison','semaine','motif'])&&date(st.fin)&&MOTIFS.includes(st.fin.motif)&&st.depart===null,'fin de carrière invalide');
  check(Array.isArray(st.renvois)&&st.renvois.length<=MAX_RENVOIS&&st.renvois.every(r=>forme(r,['saison','semaine','club','vers','motif'])&&date(r)&&club(r.club)&&club(r.vers)&&r.club!==r.vers&&MOTIFS.includes(r.motif)),'renvois passés invalides');
  return true;
 }
 return {project,validate,execute,installHooks(){return true;},activer,observe,garde,refus,repondre,annonce,postes,prendre:id=>{const s=etat();check(present(s)&&s.renvoi.depart?.postes.includes(id),'ce poste n’est pas proposé');prendre(s,id);return true;}};
}
module.exports={files,commands,factory,prelude};
