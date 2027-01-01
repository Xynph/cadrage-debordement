'use strict';
// Conversations avec le staff (lot 4 des vraies conversations, 07/12/2026) : l'adjoint, le médecin et le préparateur
// répondent dans le même panneau que les joueurs. Domaine séparé de conversations.cjs (dont la sauvegarde et le rejeu
// restent intacts) ; il en reprend les fonctions pures (hache, choisir, degreDe) sans les modifier.
//  - Tempérament (Franc, Prudent, Pédagogue, Râleur, Enthousiaste) = hachage FNV de l'identifiant du membre : fonction
//    pure, rien de stocké, aucune nouvelle statistique. Il choisit la voix (variantes « car » de la banque) et nuance la
//    réaction à nos phrases.
//  - Ce que dit le staff est une ESTIMATION en mots, d'autant plus large que son niveau est bas (fourchette() :
//    « trois semaines » à haut niveau, « deux à cinq semaines » à bas niveau), qui contient toujours la vraie valeur.
//  - Son conseil vient de l'existant : adjoint -> CDStaffAdvisorV66.diagnostic (recommended) pour staff_meeting ;
//    médecin -> medical_protocol (prudent si l'absence est longue, standard sinon ; commotions exclues, décision
//    médicale) ; préparateur -> training_plan (proteger / relever / equilibrer). La phrase « conseil » applique la
//    commande existante par le domaine clubSupport (mêmes contrôles, même effet), rien d'autre.
//  - Une discussion par membre du staff et par semaine. Aucun Math.random : hachage de la graine, de la saison, de la
//    semaine, du membre et du tour.
// Sauvegarde (créée à la première ouverture seulement : une carrière qui n'en ouvre aucune reste identique) :
// S.conversationsStaff = {version:1, courante:C|null, historique:[H] (60 au plus), connus:{idStaff:n}, dits:{idStaff:[clé]}}.
// Commandes : conversation_staff_ouvrir {context, staffId, sujet[, invitation]}, conversation_staff_dire {context, id, phrase}.
// Projection : model.clubLife.conversationsStaff = {version, context, discussions:[{staffId, sourceId, role, sujet}], invitations, courante, echanges?}.
// Le fil (10/12/2026, proposition A choisie par Léo) : tout entretien du staff passe par ce domaine, y compris l'invitation de la
// Réception (prise de fonctions, charge) avec n'importe quel membre du staff (entraîneur -> « groupe », autre rôle -> « accueil »), même si une
// discussion a déjà eu lieu cette semaine. Décision finale réelle : suivre son conseil (commande existante) ou TRANCHER
// autrement (la commande existante avec l'autre choix, ALTERNATIVES) ; trancher contre lui se prend selon son tempérament et
// son accord, et il peut refuser (aucune commande appliquée, issue « refus »). La vue donne l'accord et la patience (jauges),
// la décision et ses effets réels (EFFETS, tirés des modules appliqués, jamais un effet qui n'existe pas).
const DATA=require('./conversations-staff-repliques.json');
const files=Object.freeze([]),commands=Object.freeze(['conversation_staff_ouvrir','conversation_staff_dire']);
const prelude='const nativeConversationsStaffData=JSON.parse('+JSON.stringify(JSON.stringify(DATA))+');';
function factory(donnees,outils){
 const BANQUE=donnees||(typeof nativeConversationsStaffData!=='undefined'?nativeConversationsStaffData:null);
 const J=()=>outils||(typeof nativeSystems!=='undefined'?nativeSystems.domain('conversations'):null);
 const TEMPERAMENTS=Object.freeze(['Franc','Prudent','Pedagogue','Raleur','Enthousiaste']);
 const LIBELLES=Object.freeze({Franc:'Franc',Prudent:'Prudent',Pedagogue:'Pédagogue',Raleur:'Râleur',Enthousiaste:'Enthousiaste'});
 const BASE=Object.freeze({ecoute:2,soutien:1,eloge:1,franchise:0,exigence:-1,collectif:1,conclure:0});
 const TEMP=Object.freeze({
  Franc:Object.freeze({franchise:2,exigence:1,eloge:-1}),
  Prudent:Object.freeze({ecoute:1,exigence:-1,franchise:-1}),
  Pedagogue:Object.freeze({ecoute:2,collectif:1,exigence:-1}),
  Raleur:Object.freeze({eloge:-1,soutien:-1,franchise:1,exigence:-1}),
  Enthousiaste:Object.freeze({eloge:2,collectif:1,franchise:-1})});
 const ROLES=Object.freeze({assistant:'adjoint',medical:'medical',fitness:'preparateur'});
 const BORNE=5,BORNE_TOTAL=6,MAX_TOURS=4,MAX_HISTORIQUE=60,MAX_STAFF=200,MEMOIRE=8,DECOUVERTE=2;
 const vm=()=>typeof S==='undefined'?null:S;
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const entier=(x,a=-1e9,b=1e9)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,max=300)=>typeof x==='string'&&x.length>0&&x.length<=max&&!/[\u0000-\u001f]/.test(x);
 const objet=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const cles=(x,ok)=>objet(x)&&Object.keys(x).every(k=>ok.includes(k));
 function hache(t){let h=0x811c9dc5;for(const c of String(t)){h^=c.codePointAt(0);h=Math.imul(h,0x01000193)>>>0;}return h>>>0;}
 const graine=s=>Number.isInteger(s?.careerVariation?.seed)?s.careerVariation.seed:0;
 const semaine=s=>s?.economy?.week??0;
 const sujet=id=>BANQUE&&Object.hasOwn(BANQUE.sujets,id)?BANQUE.sujets[id]:null;
 const moment=id=>BANQUE&&Object.hasOwn(BANQUE.moments,id)?BANQUE.moments[id]:null;
 const phrase=id=>BANQUE&&Object.hasOwn(BANQUE.phrases,id)?BANQUE.phrases[id]:null;
 const bucket=d=>d==='tres_bien'||d==='bien'?'bien':d==='neutre'?'neutre':'mal';
 // --- Tempérament et estimation (fonctions pures) -------------------------------------------------------------------
 const temperament=id=>TEMPERAMENTS[hache('temperament:'+id)%TEMPERAMENTS.length];
 const ecart=niveau=>niveau>=80?0:niveau>=65?1:niveau>=50?2:3;
 const UNITES=['zéro','un','deux','trois','quatre','cinq','six','sept','huit','neuf','dix','onze','douze','treize','quatorze','quinze','seize','dix-sept','dix-huit','dix-neuf','vingt'];
 const lettres=(n,fem)=>n===1&&fem?'une':n<=20?UNITES[n]:'plus de vingt';
 // Fourchette [bas, haut] de largeur ecart(niveau), qui contient toujours la vraie valeur, décalée par hachage.
 function fourchette(vrai,niveau,min,cle){
  const e=ecart(niveau),bas=Math.max(min,vrai-(e?hache(cle)%(e+1):0));
  return [bas,bas+e];
 }
 function enMots([bas,haut],unite,fem){
  const u=n=>unite==='semaine'?(n>1?'semaines':'semaine'):unite;
  // Effectifs : toujours au pluriel (« un ou deux gars au plus »), jamais « personne » ni « un gars » (accords des répliques).
  if(unite!=='semaine'&&haut<=1)return 'un ou deux '+unite+' au plus';
  // Au-delà de vingt, une seule tournure (jamais « plus de vingt à plus de vingt »).
  if(unite!=='semaine'&&haut>20)return bas>20?'plus de vingt '+unite:bas>=17?'une bonne vingtaine de '+unite:'au moins '+lettres(bas,fem)+' '+unite;
  if(bas===haut)return lettres(bas,fem)+' '+u(bas);
  if(bas===0)return lettres(haut,fem)+' '+u(haut)+' au plus';
  return lettres(bas,fem)+' à '+lettres(haut,fem)+' '+u(haut);
 }
 // --- Lecture du club ------------------------------------------------------------------------------------------------
 const effectif=s=>s?.clubs?.[s.club]?.players||[];
 const membres=s=>s?.staffCareer?.version===1&&Array.isArray(s.staffCareer.people)?s.staffCareer.people.flat().filter(p=>p&&p.clubId===s.club):[];
 const membre=(s,id)=>membres(s).find(p=>p.id===id)||null;
 const roleDe=p=>ROLES[p?.role]||'';
 const commotion=p=>!!p?.commotion?.protocole;
 const blesse=s=>effectif(s).filter(p=>Number(p.injury)>0&&!commotion(p)).sort((a,b)=>b.injury-a.injury||(a.id<b.id?-1:1))[0]||null;
 // Blessé le plus long, commotions comprises (le médecin en parle, sans conseil : décision médicale non arbitrable).
 const absent=s=>blesse(s)||effectif(s).filter(p=>Number(p.injury)>0).sort((a,b)=>b.injury-a.injury||(a.id<b.id?-1:1))[0]||null;
 function sujetDe(p,s){
  const r=roleDe(p);
  return r==='adjoint'?'groupe':r==='preparateur'?'forme':r==='medical'?(absent(s)?'medical':'medical_calme'):'';
 }
 const MOTS_REUNION=Object.freeze({recuperation:'la récupération',cohesion:'la cohésion',exigence:'l’exigence'});
 const MOTS_PROTOCOLE=Object.freeze({prudent:'la rééducation prudente',standard:'le suivi standard',accelere:'le retour accéléré'});
 const MOTS_PLAN=Object.freeze({proteger:'protéger le quinze',relever:'faire progresser la relève',equilibrer:'équilibrer les charges'});
 // Pourquoi il conseille cela (dit quand on le fait développer), tiré de la même situation que le conseil.
 const RAISONS=Object.freeze({
  fatigue:'Les gars ont trop tiré, les jambes ne répondent plus.',moral:'Le moral est bas : il faut d’abord les ressouder.',
  direction:'Les dirigeants nous attendent au tournant : montrons qu’on bosse dur.',calme:'Rien ne cloche : c’est le bon moment pour souder le groupe.',
  prudent:'Une absence longue, ça ne se bâcle pas.',standard:'C’est court : un suivi normal suffit.',commotion:'Après une commotion, c’est le protocole qui décide, pas nous.',
  proteger:'Trop de titulaires sont entamés, il faut les faire souffler.',relever:'Les titulaires tiennent et les jeunes sont frais : on peut les pousser.',
  equilibrer:'Certains sont chargés, d’autres non : on dose au cas par cas.',frais:'Personne n’est dans le rouge : chacun peut s’entraîner selon sa forme.'});
 // Trancher autrement : l'autre choix de la même commande (le plus opposé à son conseil).
 const ALTERNATIVES=Object.freeze({staff_meeting:Object.freeze({recuperation:'exigence',cohesion:'exigence',exigence:'cohesion'}),
  training_plan:Object.freeze({proteger:'relever',relever:'proteger',equilibrer:'relever'}),medical_protocol:Object.freeze({prudent:'accelere',standard:'accelere'})});
 // Effets réels de chaque décision, tels que les modules les appliquent (staff-meeting-v65, training-plans-v67, medical-decisions-v68).
 const EFFETS=Object.freeze({
  staff_meeting:Object.freeze({recuperation:[['Condition','▲'],['Confiance du conseil','▼']],cohesion:[['Moral','▲'],['Condition','▼']],exigence:[['Confiance du conseil','▲'],['Moral','▼'],['Condition','▼']]}),
  training_plan:Object.freeze({proteger:[['Titulaires','repos'],['Remplaçants','normal']],relever:[['Jeunes frais','intensif'],['Titulaires usés','repos']],equilibrer:[['Joueurs usés','repos'],['Les autres','auto']]}),
  medical_protocol:Object.freeze({prudent:[['Condition','▲'],['Fatigue','▼']],standard:[['Condition','▲'],['Fatigue','▼']],accelere:[['Condition','▼'],['Fatigue','▲'],['Rechute','risque']]})});
 const planDe=k=>k.commande==='medical_protocol'?k.charge.protocol:k.charge.plan;
 function autre(k){
  if(!k)return null;const v=ALTERNATIVES[k.commande]?.[planDe(k)];if(!v)return null;
  return k.commande==='medical_protocol'?{commande:k.commande,charge:{id:k.charge.id,protocol:v}}:{commande:k.commande,charge:{plan:v}};
 }
 const effets=k=>(EFFETS[k.commande]?.[planDe(k)]||[]).map(([libelle,signe])=>({libelle,signe}));
 const sameCtx=(a,b)=>!!a&&!!b&&a.season===b.season&&a.week===b.week&&a.club===b.club;
 const context=s=>({season:s.season,week:semaine(s),club:s.club});
 // Contexte du domaine clubSupport (sa semaine est la journée de championnat).
 const contexteSoutien=s=>({season:s.season,week:s.franceMode?.version===1?s.franceMode.week:s.round,club:s.club});
 const reunionLibre=s=>typeof CDStaffMeetingV65!=='undefined'&&CDStaffMeetingV65.available(s)&&!sameCtx(s.nativeSupport?.meeting?.context,contexteSoutien(s));
 const planLibre=s=>typeof CDTrainingPlansV67!=='undefined'&&CDTrainingPlansV67.allowed(s);
 const soinsLibres=(s,id)=>typeof CDMedicalV68!=='undefined'&&CDMedicalV68.canManage(s)&&effectif(s).some(p=>p.id===id&&Number(p.injury)>0&&!commotion(p));
 // Ce que le membre estime et conseille maintenant (texte des variables et commande existante, ou null).
 function lecture(p,s,su){
  const cle=graine(s)+':'+s.season+':'+semaine(s)+':'+p.id+':estimation',v={};let conseil=null,ouverture='';
  const niveau=Number.isFinite(p.level)?p.level:50;
  if(su==='groupe'){
   const d=typeof CDStaffAdvisorV66!=='undefined'&&typeof CDStaffMeetingV65!=='undefined'?CDStaffAdvisorV66.diagnostic(s,CDStaffMeetingV65):null;
   const fatigues=d&&Number.isInteger(d.tired)?d.tired:effectif(s).filter(x=>!(Number(x.injury)>0)&&Number(x.condition)<85).length;
   v.estimation=enMots(fourchette(fatigues,niveau,0,cle),'gars',false);
   // Il parle de ce qui motive son conseil : fatigue, moral, dirigeants, ou rien à signaler.
   const climat=!d?(fatigues>=3?'fatigue':'calme'):d.recommended==='recuperation'?'fatigue':d.recommended==='exigence'?'direction':Number.isFinite(s.morale)&&s.morale<68?'moral':'calme';
   ouverture={fatigue:'grp.debut',moral:'grp.moral',direction:'grp.direction',calme:'grp.calme'}[climat];v.raison=RAISONS[climat];
   if(d&&Object.hasOwn(MOTS_REUNION,d.recommended)&&reunionLibre(s)){v.conseil=MOTS_REUNION[d.recommended];conseil={commande:'staff_meeting',charge:{plan:d.recommended}};}
  }else if(su==='medical'){
   const b=absent(s);
   if(b){v.joueur=String(b.name||'');v.estimation=enMots(fourchette(Math.max(1,Math.round(b.injury)),niveau,1,cle),'semaine',true);
    const pr=b.injury>=4?'prudent':'standard';
    ouverture=commotion(b)?'med.commotion':pr==='standard'?'med.court':'med.debut';v.raison=RAISONS[commotion(b)?'commotion':pr];
    if(soinsLibres(s,b.id)){v.conseil=MOTS_PROTOCOLE[pr];conseil={commande:'medical_protocol',charge:{id:b.id,protocol:pr}};}}
  }else if(su==='forme'){
   const titulaires=new Set(Array.isArray(s.lineup)?s.lineup:[]),aptes=effectif(s).filter(x=>!(Number(x.injury)>0));
   const lourd=x=>Number(x.physicalLoad?.fatigue)>=45||Number(x.condition)<65;
   const n=aptes.filter(lourd).length,usés=aptes.filter(x=>titulaires.has(x.id)&&(Number(x.condition)<75||Number(x.physicalLoad?.fatigue)>=45)).length;
   const jeunes=aptes.filter(x=>Number(x.age)<=23&&Number(x.condition)>=80&&!(Number(x.physicalLoad?.fatigue)>=35)).length;
   v.estimation=enMots(fourchette(n,niveau,0,cle),'gars',false);
   const plan=usés>=4?'proteger':jeunes>=3&&usés<=1?'relever':'equilibrer';
   ouverture=n<=2&&plan!=='proteger'?'frm.frais':'frm.debut';v.raison=RAISONS[plan==='equilibrer'&&n===0?'frais':plan];
   if(planLibre(s)){v.conseil=MOTS_PLAN[plan];conseil={commande:'training_plan',charge:{plan}};}
  }
  if(su==='accueil'&&moment('acc.'+p.role))ouverture='acc.'+p.role;
  return {vars:v,conseil,ouverture};
 }
 function conseilPossible(c,s){
  const k=c.conseil;if(!k)return false;
  if(k.commande==='staff_meeting')return reunionLibre(s);
  if(k.commande==='training_plan')return planLibre(s);
  if(k.commande==='medical_protocol')return soinsLibres(s,k.charge.id);
  return false;
 }
 // Part d'imprévu d'une réponse, selon « Gestion des hommes » de ce membre (attributs-staff.cjs).
 const imprevu=(c,cle)=>{const x=[-1,0,0,1][hache(cle+':imprevu')%4],s=vm();return typeof CDAttributsStaff!=='undefined'&&CDAttributsStaff.actif(s)?CDAttributsStaff.entretien(membres(s).find(p=>p.id===c.staffId),x,s):x;};
 // --- Réaction (pure) -------------------------------------------------------------------------------------------------
 function reaction(c,nature,cle,conseil=false){
  let r=(BASE[nature]||0)+(TEMP[c.temperament]?.[nature]||0);
  // Suivre son propre conseil ne le vexe jamais : au moins « bien ».
  if(conseil)return Math.max(1,borne(r+imprevu(c,cle),-BORNE,BORNE));
  if(nature!=='conclure'&&c.tours.some(t=>phrase(t.p)?.nature===nature))r--;
  r+=imprevu(c,cle)+duPasse(c,nature);
  return borne(r,-BORNE,BORNE);
 }
 // Un ancien préparateur qui corrige le sien (passe-manager.cjs) ; 0 sans S.passeManager.
 const duPasse=(c,nature)=>{const s=vm();if(!s?.passeManager||typeof nativeSystems==='undefined')return 0;return nativeSystems.domain('passeManager').entretienStaff(s,membres(s).find(p=>p.id===c.staffId)?.role,nature);};
 // Trancher contre son conseil : une exigence, un cran plus dure, adoucie s'il est déjà d'accord avec toi.
 function reactionImpose(c,cle){
  let r=BASE.exigence+(TEMP[c.temperament]?.exigence||0)-1+(c.effet>=3?1:0);
  r+=imprevu(c,cle)+duPasse(c,'exigence');
  return borne(r,-BORNE,BORNE);
 }
 const degreDe=r=>J().degreDe(r);
 const total=rs=>J().total(rs);
 const tendance=e=>e>=3?'▲▲':e>0?'▲':e<=-3?'▼▼':e<0?'▼':'=';
 // --- État ------------------------------------------------------------------------------------------------------------
 function etat(s,ecrire){
  if(objet(s?.conversationsStaff))return s.conversationsStaff;
  const neuf={version:1,courante:null,historique:[],connus:{},dits:{}};
  if(ecrire&&s)s.conversationsStaff=neuf;
  return neuf;
 }
 const faiteCetteSemaine=(e,id,s)=>e.historique.some(h=>h.staffId===id&&h.season===s.season&&h.week===semaine(s))
  ||!!(e.courante&&e.courante.staffId===id&&e.courante.season===s.season&&e.courante.week===semaine(s));
 const geste=(m,cle)=>Array.isArray(m?.geste)&&m.geste.length?m.geste[hache(cle+':geste')%m.geste.length]:'';
 // Phrases proposées : deux relances au plus, puis le conseil s'il est encore possible, sinon (dès le 2e échange) la conclusion.
 function options(c,s,tout=false){
  if(!c||c.fin)return [];
  const m=moment(c.moment);if(!m)return [];
  const dites=new Set(tout?[]:c.tours.map(t=>t.p));
  const ok=(m.choix||[]).filter(id=>{const ph=phrase(id);return ph&&(ph.fin||!dites.has(id))&&J().choisir([{t:ph.texte}],'',c.temperament,'neutre',c.vars,[],'')!==null;});
  const l=ok.filter(id=>!phrase(id).fin).slice(0,2);
  const conseil=ok.find(id=>phrase(id).conseil),conclure=ok.find(id=>phrase(id).fin&&!phrase(id).conseil&&!phrase(id).impose);
  // La pilule « conseil » ne vient qu'une fois le conseil dit dans le fil, et elle nomme la décision.
  const imposer=ok.find(id=>phrase(id).impose);
  if(conseil&&conseilPossible(c,s)&&conseilDit(c)){
   // Plus de relance neuve : on peut encore sortir sans rien décider.
   if(!l.length&&conclure)l.push(conclure);
   if(imposer&&autre(c.conseil))l.push(imposer);l.push(conseil);}
  else if(conclure&&(c.tours.length>=1||l.length<2))l.push(conclure);
  else{const autre=ok.filter(id=>!phrase(id).fin)[2];if(autre)l.push(autre);}
  return l.map(id=>({id,texte:texteDe(c,id),nature:phrase(id).nature,...(phrase(id).conseil?{conseil:true}:{}),...(phrase(id).impose?{impose:true}:{})}));
 }
 const conseilDit=c=>!!c.vars.conseil&&[c.ouverture.t,...c.tours.map(t=>t.t)].some(t=>t.includes(c.vars.conseil));
 // Décision nommée, sans chiffre : « Réunion : la cohésion », « Plan : faire progresser la relève », « Protocole : la rééducation prudente ».
 function decision(k){
  if(!k)return '';
  if(k.commande==='staff_meeting')return 'Réunion : '+MOTS_REUNION[k.charge.plan];
  if(k.commande==='training_plan')return 'Plan : '+MOTS_PLAN[k.charge.plan];
  return 'Protocole : '+MOTS_PROTOCOLE[k.charge.protocol];
 }
 function texteDe(c,id){
  const ph=phrase(id),t=J().choisir([{t:ph.texte}],'',c.temperament,'neutre',c.vars,[],'')?.t||ph.texte;
  if(ph.impose&&c.conseil&&autre(c.conseil))return decision(autre(c.conseil))+'. '+t;
  return ph.conseil&&c.conseil?decision(c.conseil)+'. '+t:t;
 }
 function noterDit(e,id,cle){
  const l=(e.dits[id]||[]).filter(x=>x!==cle);l.push(cle);
  if(Object.hasOwn(e.dits,id))delete e.dits[id];
  const ids=Object.keys(e.dits);if(ids.length>=MAX_STAFF)for(const k of ids.slice(0,ids.length-MAX_STAFF+1))delete e.dits[k];
  e.dits[id]=l.slice(-MEMOIRE);
 }
 const patienceDe=t=>borne(3+(t==='Pedagogue'?1:0)-(t==='Raleur'?1:0),2,4);
 // Sujet de l'entretien demandé par la Réception : celui de son rôle ; un entraîneur parle du groupe ; les autres (recrutement,
 // vidéo, formation, intendance) font connaissance dans leur domaine, sans décision.
 const sujetInvitation=(p,s)=>roleDe(p)?sujetDe(p,s):p.role==='coach'?'groupe':'accueil';
 const INV=()=>typeof nativeSystems!=='undefined'?nativeSystems.domain('sceneInvitations'):null;
 function invitationLibre(s,pm,id){
  const e=invitationDe(s,pm,id),inv=INV();
  return !!e&&(!inv||typeof inv.disponible!=='function'||!!inv.disponible(id,'private_staff'));
 }
 function invitationDe(s,p,id){
  const e=s.sceneInvitations?.invitations?.find(x=>x.id===id);
  return e&&e.kind==='private_staff'&&e.status==='pending'&&!e.decision&&(e.participantId===p.id||e.participantId===p.sourceStaffId)?e:null;
 }
 function ouvrir(s,p){
  const pm=membre(s,p.staffId);
  if(!texte(p.staffId,240)||!pm||(!roleDe(pm)&&p.invitation===undefined))throw Error('Conversation : membre du staff absent du club.');
  const invite=p.invitation!==undefined;
  if(!sujet(p.sujet)||(invite?sujetInvitation(pm,s):sujetDe(pm,s))!==p.sujet)throw Error('Conversation : sujet indisponible pour ce membre du staff.');
  // L'invitation de la Réception est un rendez-vous à part : elle se tient même après une discussion de la semaine.
  if(!invite&&faiteCetteSemaine(etat(s,false),pm.id,s))throw Error('Conversation : déjà tenue cette semaine.');
  if(invite&&!invitationLibre(s,pm,p.invitation))throw Error('Conversation : invitation indisponible.');
  const su=sujet(p.sujet),t=temperament(pm.id),cle=graine(s)+':'+s.season+':'+semaine(s)+':'+pm.id+':staff:0',lu=lecture(pm,s,p.sujet);
  const ouv=moment(lu.ouverture)?lu.ouverture:su.ouverture,m=moment(ouv);if(!m)throw Error('Conversation : sujet indisponible pour ce membre du staff.');
  const dit=J().choisir(m.dit,ouv,t,'neutre',lu.vars,etat(s,false).dits[pm.id]||[],cle);
  if(!dit)throw Error('Conversation : sujet indisponible pour ce membre du staff.');
  // Le conseil est dit dès l'ouverture, dans la voix de son tempérament, s'il ne l'est pas déjà.
  if(lu.vars.conseil&&!dit.t.includes(lu.vars.conseil)&&Array.isArray(su.conseil)){const k=J().choisir(su.conseil,p.sujet+'.conseil',t,'neutre',lu.vars,[],cle+':conseil');if(k)dit.t+=' '+k.t;}
  // Réception : mot d'accueil à la prise de fonctions.
  if(invite&&BANQUE.accueil?.bienvenue&&invitationDe(s,pm,p.invitation)?.topic==='staff_alignment')dit.t=BANQUE.accueil.bienvenue+' '+dit.t;
  // Un seul « boss » à l'ouverture (mot d'accueil, réplique et conseil mis bout à bout).
  let appels=0;dit.t=dit.t.replace(/, boss(?=\s*[.!?:,])/g,x=>appels++?'':x);
  const e=etat(s,true);
  if(e.courante&&!e.courante.fin)clore(s,e,'interrompue');
  const patience=patienceDe(t);
  e.courante={id:s.season+':'+semaine(s)+':'+pm.id+(invite?':'+p.invitation:''),staffId:pm.id,sujet:p.sujet,season:s.season,week:semaine(s),temperament:t,patience,
   moment:ouv,vars:lu.vars,conseil:lu.conseil,ouverture:{t:dit.t,g:geste(m,cle)},tours:[],effet:0,suivi:false,fin:'',
   ...(p.invitation!==undefined?{invitation:p.invitation}:{})};
  noterDit(e,pm.id,dit.cle);
 }
 // Fin : l'entretien demandé par la Réception reçoit son reçu habituel (staff_receipt) par le domaine des invitations.
 function clore(s,e,issue){
  const c=e.courante;c.fin=issue;c.moment='';
  e.connus[c.staffId]=(e.connus[c.staffId]||0)+1;
  const ids=Object.keys(e.connus);if(ids.length>MAX_STAFF)for(const k of ids.slice(0,ids.length-MAX_STAFF))delete e.connus[k];
  e.historique.unshift({id:c.id,staffId:c.staffId,sujet:c.sujet,season:c.season,week:c.week,chemin:c.tours.map(t=>t.p),reactions:c.tours.map(t=>t.r),effet:c.effet,suivi:c.suivi,issue,...(c.decision?{decision:c.decision}:{})});
  e.historique=e.historique.slice(0,MAX_HISTORIQUE);
  // Invitation de la Réception : son reçu, sans autre effet que ceux de l'entretien (décision appliquée ou refusée).
  if(c.invitation&&issue!=='interrompue'){
   const inv=INV(),pm=membre(s,c.staffId),en=pm&&invitationDe(s,pm,c.invitation);
   if(inv&&en&&typeof inv.consigner==='function')inv.consigner(en.id,issue==='refus'?'Entretien tenu : il refuse ta décision.':c.decision?'Entretien tenu : '+decision(c.decision)+'.':'Entretien tenu.');
  }
 }
 function dire(s,p){
  const e=etat(s,false),c=e.courante;
  if(!c||c.fin||c.id!==p.id)throw Error('Conversation : aucune conversation en cours.');
  if(c.season!==s.season||c.week!==semaine(s))throw Error('Conversation périmée.');
  if(!membre(s,c.staffId))throw Error('Conversation : membre du staff absent du club.');
  if(!texte(p.phrase,80)||![...options(c,s),...options(c,s,true)].some(o=>o.id===p.phrase))throw Error('Conversation : phrase indisponible.');
  const ph=phrase(p.phrase),i=c.tours.length,cle=graine(s)+':'+s.season+':'+semaine(s)+':'+c.staffId+':staff:'+(i+1)+':'+p.phrase;
  // Suivre son conseil : la commande existante, par son domaine (mêmes contrôles) ; un refus annule toute la commande.
  // Trancher autrement : sa réaction d'abord (tempérament, accord déjà gagné) ; très mal reçu, il refuse et rien n'est appliqué.
  const r=ph.impose?reactionImpose(c,cle):reaction(c,ph.nature,cle,!!ph.conseil),d=degreDe(r),deja=e.dits[c.staffId]||[];
  // Seul un râleur va jusqu'à refuser ; les autres appliquent en le prenant plus ou moins mal.
  const refus=!!ph.impose&&d==='tres_mal'&&c.temperament==='Raleur';
  if(ph.conseil||(ph.impose&&!refus)){
   const sup=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSupport'):null,k=ph.impose?autre(c.conseil):c.conseil;
   if(!sup||!k)throw Error('Conversation : conseil indisponible.');
   sup.execute(k.commande,{context:contexteSoutien(s),...k.charge});
   c.suivi=!!ph.conseil;c.decision={...JSON.parse(JSON.stringify(k)),impose:!!ph.impose};
  }
  const rs=[...c.tours.map(t=>t.r),r];c.effet=total(rs);
  c.patience-=d==='tres_mal'?2:d==='mal'?1:0;
  const su=sujet(c.sujet);let issue='',m=null,base,liste;
  if(refus){issue='refus';base=c.sujet+(su.refus?'.refus':'.rupture');liste=su.refus||su.rupture;}
  else if(ph.fin){issue='conclue';base=c.sujet+'.fin.'+d;liste=su.fins[d];}
  else if(c.patience<=0){issue='rupture';base=c.sujet+'.rupture';liste=su.rupture;}
  else{const suite=ph.suite[bucket(d)];m=moment(suite);base=suite;liste=m.dit;if(m.final)issue='close';}
  // Jamais deux fois la même réplique dans un entretien : les variantes déjà dites sont écartées (variable absente).
  const dites=[c.ouverture.t,...c.tours.map(t=>t.t)];
  const neuves=liste.map(x=>dites.some(t=>t.includes(x.t.replace(/\{(\w+)\}/g,(a,k)=>c.vars[k]??a)))?{...x,t:'{deja}'}:x);
  const rep=J().choisir(neuves,base,c.temperament,d,c.vars,deja,cle)||J().choisir(liste,base,c.temperament,d,c.vars,deja,cle);
  c.tours.push({p:p.phrase,r,t:rep.t,g:m?geste(m,cle):''});
  noterDit(e,c.staffId,rep.cle);
  if(!issue&&m)c.moment=base;
  if(!issue&&c.tours.length>=MAX_TOURS)issue='limite';
  if(issue)clore(s,e,issue);
 }
 // --- Vue (aucun chiffre hors niveau, que l'interface rend en lettre) ---------------------------------------------------
 function vue(c,s,e){
  const pm=membre(s,c.staffId);
  const fil=[{qui:'lui',texte:c.ouverture.t,...(c.ouverture.g?{geste:c.ouverture.g}:{})}];
  for(const t of c.tours){const ph=phrase(t.p);
   fil.push({qui:'toi',id:t.p,texte:ph?texteDe(c,t.p):'',nature:ph?.nature||'',...(ph?.conseil?{conseil:true}:{}),...(ph?.impose?{impose:true}:{})});
   fil.push({qui:'lui',texte:t.t,...(t.g?{geste:t.g}:{})});}
  const apres=borne(3+(c.effet>=3?2:c.effet>0?1:c.effet<=-3?-2:c.effet<0?-1:0),0,5);
  return {id:c.id,staffId:c.staffId,sourceId:pm?.sourceStaffId||c.staffId,nom:pm?.name||'',role:roleDe(pm),roleLabel:pm?.roleLabel||'',niveau:Number.isFinite(pm?.level)?pm.level:50,
   appearanceId:pm?.appearanceId||c.staffId,sujet:c.sujet,titre:sujet(c.sujet)?.titre||'',echange:c.tours.length,attitudeAvant:3,attitude:apres,
   temperament:(e.connus[c.staffId]||0)>=DECOUVERTE?LIBELLES[c.temperament]:'',fil,phrases:!c.fin?options(c,s):[],fini:!!c.fin,issue:c.fin||'',suivi:!!c.suivi,
   patience:borne(c.patience,0,4),patienceMax:patienceDe(c.temperament),tours:MAX_TOURS,
   ...(c.decision?{decision:{texte:decision(c.decision),impose:!!c.decision.impose,effets:effets(c.decision)}}:{}),
   ...(c.fin==='refus'&&c.conseil&&autre(c.conseil)?{decision:{texte:decision(autre(c.conseil)),refus:true,effets:[]}}:{}),
   ...(c.invitation?{invitation:c.invitation}:{}),...(c.fin?{bilan:{attitude:tendance(c.effet)}}:{})};
 }
 function project(){
  const s=vm();if(!s||s.staffCareer?.version!==1||!J())return null;
  const e=etat(s,false),discussions=[];
  for(const p of membres(s)){const su=sujetDe(p,s);if(su&&moment(sujet(su)?.ouverture)&&!faiteCetteSemaine(e,p.id,s))discussions.push({staffId:p.id,sourceId:p.sourceStaffId||p.id,role:roleDe(p),sujet:su});}
  const c=e.courante&&e.courante.season===s.season&&e.courante.week===semaine(s)?e.courante:null;
  // Derniers entretiens terminés (fiche du staff) : lecture seule de l'état déjà gardé ; clé absente tant qu'il n'y en a pas.
  // Invitations de la Réception tenables dans le fil (n'importe quel membre du staff du club).
  const invitations=[];
  for(const x of Array.isArray(s.sceneInvitations?.invitations)?s.sceneInvitations.invitations:[]){
   if(x?.kind!=='private_staff'||x.status!=='pending'||x.decision||e.courante?.invitation===x.id)continue;
   const pm=membres(s).find(p=>p.id===x.participantId||p.sourceStaffId===x.participantId);if(!pm||!invitationLibre(s,pm,x.id))continue;
   const su=sujetInvitation(pm,s);if(su&&moment(sujet(su)?.ouverture))invitations.push({invitation:x.id,staffId:pm.id,sourceId:pm.sourceStaffId||pm.id,role:roleDe(pm),sujet:su});
  }
  const echanges=e.historique.map(h=>({staffId:h.staffId,titre:sujet(h.sujet)?.titre||'',season:h.season,week:h.week,attitude:tendance(h.effet),suivi:!!h.suivi}));
  return {version:1,context:context(s),discussions,invitations,courante:c?vue(c,s,e):null,...(echanges.length?{echanges}:{})};
 }
 function execute(command,p){
  const s=vm();if(!s)throw Error('Aucune carrière.');
  if(!objet(p)||!cles(p.context,['season','week','club'])||JSON.stringify(context(s))!==JSON.stringify({season:p.context.season,week:p.context.week,club:p.context.club}))throw Error('Conversation : contexte périmé.');
  if(s.live&&!s.live.finished)throw Error('Conversation : indisponible pendant un match.');
  if(command==='conversation_staff_ouvrir'){if(!cles(p,['context','staffId','sujet','invitation']))throw Error('Conversation invalide.');ouvrir(s,p);}
  else if(command==='conversation_staff_dire'){if(!cles(p,['context','id','phrase']))throw Error('Conversation invalide.');dire(s,p);}
  else throw Error('Commande de conversation inconnue.');
  validate(s);
  return {conversationStaff:{command,context:context(s)}};
 }
 // --- Validation stricte de la sauvegarde -------------------------------------------------------------------------------
 const varsValides=v=>cles(v,['estimation','joueur','conseil','raison'])&&Object.values(v).every(x=>typeof x==='string'&&x.length<=120);
 const conseilValide=k=>k===null||(cles(k,['commande','charge'])&&(
  (k.commande==='staff_meeting'&&cles(k.charge,['plan'])&&Object.hasOwn(MOTS_REUNION,k.charge.plan))
  ||(k.commande==='training_plan'&&cles(k.charge,['plan'])&&Object.hasOwn(MOTS_PLAN,k.charge.plan))
  ||(k.commande==='medical_protocol'&&cles(k.charge,['id','protocol'])&&texte(k.charge.id,180)&&Object.hasOwn(MOTS_PROTOCOLE,k.charge.protocol))));
 const tourValide=t=>cles(t,['p','r','t','g'])&&texte(t.p,80)&&entier(t.r,-BORNE,BORNE)&&texte(t.t)&&typeof t.g==='string'&&t.g.length<=80;
 const ISSUES=['conclue','close','rupture','limite','interrompue','refus'];
 const decisionValide=k=>k===undefined||(objet(k)&&typeof k.impose==='boolean'&&conseilValide({commande:k.commande,charge:k.charge})&&k.commande!==undefined&&cles(k,['commande','charge','impose']));
 const courValide=c=>c===null||(cles(c,['id','staffId','sujet','season','week','temperament','patience','moment','vars','conseil','ouverture','tours','effet','suivi','fin','invitation','decision'])
  &&texte(c.id,300)&&texte(c.staffId,240)&&texte(c.sujet,40)&&entier(c.season,1)&&entier(c.week,0)&&TEMPERAMENTS.includes(c.temperament)
  &&entier(c.patience,-2,4)&&typeof c.moment==='string'&&c.moment.length<=80&&varsValides(c.vars)&&conseilValide(c.conseil)
  &&cles(c.ouverture,['t','g'])&&texte(c.ouverture.t,600)&&typeof c.ouverture.g==='string'&&Array.isArray(c.tours)&&c.tours.length<=MAX_TOURS&&c.tours.every(tourValide)
  &&entier(c.effet,-BORNE_TOTAL,BORNE_TOTAL)&&typeof c.suivi==='boolean'&&['',...ISSUES].includes(c.fin)&&(c.invitation===undefined||texte(c.invitation,240))&&decisionValide(c.decision));
 const histValide=h=>cles(h,['id','staffId','sujet','season','week','chemin','reactions','effet','suivi','issue','decision'])&&texte(h.id,300)&&texte(h.staffId,240)
  &&texte(h.sujet,40)&&entier(h.season,1)&&entier(h.week,0)&&Array.isArray(h.chemin)&&h.chemin.length<=MAX_TOURS&&h.chemin.every(x=>texte(x,80))
  &&Array.isArray(h.reactions)&&h.reactions.length===h.chemin.length&&h.reactions.every(x=>entier(x,-BORNE,BORNE))&&entier(h.effet,-BORNE_TOTAL,BORNE_TOTAL)
  &&typeof h.suivi==='boolean'&&ISSUES.includes(h.issue)&&decisionValide(h.decision);
 function validate(s){
  const e=s?.conversationsStaff;if(e===undefined)return true;
  const ok=cles(e,['version','courante','historique','connus','dits'])&&e.version===1&&courValide(e.courante)&&Array.isArray(e.historique)
   &&e.historique.length<=MAX_HISTORIQUE&&e.historique.every(histValide)&&objet(e.connus)&&Object.keys(e.connus).length<=MAX_STAFF
   &&Object.values(e.connus).every(n=>entier(n,1))&&objet(e.dits)&&Object.keys(e.dits).length<=MAX_STAFF
   &&Object.values(e.dits).every(l=>Array.isArray(l)&&l.length<=MEMOIRE&&l.every(x=>texte(x,120)));
  if(!ok)throw Error('Conversations du staff invalides.');
  return true;
 }
 function installHooks(){return true;}
 return {project,validate,execute,installHooks,TEMPERAMENTS,temperament,ecart,fourchette,enMots,reaction,reactionImpose,sujetDe,sujetInvitation,lecture,autre,effets,ALTERNATIVES,EFFETS};
}
// Contrôle de la banque du staff : celui de la banque des joueurs, plus les rôles, le conseil et l'absence de chiffres.
function verifierBanque(d=DATA){
 const err=require('./conversations.cjs').verifierBanque(d,{parPhrase:false});
 const temps=['Franc','Prudent','Pedagogue','Raleur','Enthousiaste'];
 if(/[0-9]/.test(JSON.stringify(d).replace(/"version":\s*1/,'')))err.push('chiffre dans la banque');
 for(const [id,s] of Object.entries(d.sujets||{}))if(!['adjoint','medical','preparateur','autre'].includes(s.role))err.push(id+' : rôle');
 for(const [id,p] of Object.entries(d.phrases||{})){if(p.nature==='promesse')err.push(id+' : promesse');if(p.conseil!==undefined&&(p.conseil!==true||p.fin!==true))err.push(id+' : conseil');if(p.impose!==undefined&&(p.impose!==true||p.fin!==true||p.conseil))err.push(id+' : trancher');}
 for(const [id,m] of Object.entries(d.moments||{}))for(const x of m.dit||[])if(x.car!==undefined&&!temps.includes(x.car))err.push(id+' : tempérament '+x.car);
 return err;
}
module.exports={files,commands,factory,prelude,DATA,verifierBanque};
