'use strict';
// Vraies conversations avec les joueurs (demande de Léo du 05/12/2026 : « il faut qu'il puisse nous répondre et qu'on lui
// re-réponde si besoin »). Lot 1 : moteur commun et répliques « temps de jeu » et « mécontent » (banque
// native/engine/conversations-repliques.json, écrite à l'avance : aucune génération en ligne).
//  - Déroulé : le joueur ouvre (il a demandé à te voir) ; le manager dit une phrase parmi 3 (clic = envoi) ; le joueur
//    réagit, et sa réplique ouvre le moment suivant (confidence, objection, question…) dont les phrases répondent à ce
//    qu'il vient de dire. Fin naturelle : phrase de conclusion du manager (une est toujours proposée à partir du 2e
//    échange), réplique finale du joueur, patience épuisée (il se lève) ou plafond de 4 phrases du manager.
//  - Réaction à une phrase (fonction pure, rejouable, aucun Math.random) = base de la nature + caractère du joueur
//    (le mot de CDLivingLockerRoom.personality, le même que « Discuter », inchangé) + nuance des traits cachés
//    (professionnalisme, ambition) + sujet + rang (relais, cadre, jeune) + humeur (satisfaction) + paroles rompues +
//    usure (même nature déjà dite) + imprévu (hachage FNV de la graine, de la saison, de la semaine, du joueur et du tour),
//    bornée à ±5, rangée en 5 degrés (très bien … très mal). La réplique et la suite dépendent du degré.
//  - Effet sur la satisfaction : réaction entière au 1er échange, moitié (arrondie en s'éloignant de zéro) ensuite,
//    total borné à ±6, appliqué tour après tour (comme « Discuter »). À la fin, un relais ou un cadre fait bouger le
//    moral du groupe (CDDiscussionJoueur.moralGroupe). Une phrase « promesse » enregistre la promesse de temps de jeu
//    existante (makePlayingPromise : suivie et jugée comme aujourd'hui) ; elle n'est proposée que si elle est possible.
//  - Rien de chiffré n'est projeté pendant l'échange : attitude (6 paliers), répliques et gestes ; à la fin, des
//    tendances (▲▲ … ▼▼). Le caractère est découvert (mot affiché) après 2 conversations avec le joueur.
//  - Variantes : 1 à n formulations par moment, filtrées par caractère et intensité, jamais une formulation dite
//    récemment à ce joueur (mémoire des 8 dernières).
// Répliques (10/12/2026) : chaque phrase du manager a ses propres réponses (`reponses` bien / neutre / mal), le moment de
// suite ne donne que les phrases et le geste. Les mots de la fin suivent le bilan cumulé (celui des flèches), pas le dernier tour.
// Sauvegarde (créée à la première conversation seulement : une carrière qui n'en ouvre aucune reste identique) :
// S.conversations = {version:1, courante:C|null, historique:[H] (60 au plus), connus:{idJoueur:n}, dits:{idJoueur:[clé]}}.
// Commandes : conversation_ouvrir {context, playerId, sujet[, courrier]}, conversation_dire {context, id, phrase}.
// Projection : model.clubLife.conversations = {version, sujets:[{playerId, sujet}], discussions, courriers:[{mailId, playerId, sujet}],
// courante:vue|null}.
// Lot 5 : un courrier du joueur qui demande à te voir (club-mail : temps_de_jeu, relance_temps_de_jeu, promesse_rompue,
// cadre_rdv) ouvre la conversation par « Le recevoir » (champ `courrier` = id du mail, nouveau, du bon type, de ce joueur) :
// le sujet vient du type (temps_jeu, ou `cadre` pour un cadre après une série de défaites), pas de la situation du moment ;
// l'ouverture reconnaît qu'il a écrit. À la fin (hors interruption), le courrier reçoit sa réponse par la commande existante
// club_mail_reply : « Le recevoir » (aucun effet de plus), ou, sur une bonne fin, la réponse existante en tête à tête du courrier
// (cadre_rdv : « Le recevoir tout de suite », promesse_rompue : « S'expliquer en tête à tête ») avec ses effets habituels.
// Le fil (10/12/2026, proposition A choisie par Léo) : l'entretien individuel demandé par la Réception (prise de fonctions, rôle,
// temps de jeu, contrat, moral : invitations private_player de scene-invitations.cjs) se tient ici, champ `invitation`, sujet de
// « Discuter », même après une discussion de la semaine ; `invitations` de la banque donne l'ouverture propre au motif ; à la fin son reçu est consigné sans rejouer d'effet. La vue donne
// l'accord et la patience (jauges), la promesse et son suivi (matchs joués sur trois), et le moral du groupe réellement bougé.
const DATA=require('./conversations-repliques.json');
const files=Object.freeze([]),commands=Object.freeze(['conversation_ouvrir','conversation_dire']);
const prelude='const nativeConversationsData=JSON.parse('+JSON.stringify(JSON.stringify(DATA))+');';
function factory(donnees){
 const BANQUE=donnees||(typeof nativeConversationsData!=='undefined'?nativeConversationsData:null);
 const NATURES=Object.freeze(['ecoute','soutien','eloge','franchise','exigence','collectif','promesse','conclure']);
 const BASE=Object.freeze({ecoute:2,soutien:1,eloge:2,franchise:-1,exigence:0,collectif:1,promesse:2,conclure:0});
 // Mêmes tendances que « Discuter » (discussion-joueur.cjs) pour les natures communes ; franchise = critique.
 const TRAITS=Object.freeze({
  ecoute:Object.freeze({Sensible:2,Discret:1,Loyal:1,Exigeant:-1,Competiteur:-1}),
  soutien:Object.freeze({Sensible:1,Loyal:1,Collectif:1,Protecteur:1,Ambitieux:-1,Competiteur:-1}),
  eloge:Object.freeze({Ambitieux:1,Competiteur:1,Sensible:1,Discret:-1,Exigeant:-1}),
  franchise:Object.freeze({Exigeant:3,Competiteur:1,Discret:-1,Protecteur:-1,Ambitieux:-3,Sensible:-3}),
  exigence:Object.freeze({Exigeant:2,Ambitieux:1,Competiteur:1,Sensible:-1}),
  collectif:Object.freeze({Collectif:2,Protecteur:2,Loyal:1,Ambitieux:-2}),
  promesse:Object.freeze({Ambitieux:1,Competiteur:1,Exigeant:-1}),
  conclure:Object.freeze({Discret:1,Loyal:1,Ambitieux:-1})});
 const SUJETS_MOD=Object.freeze({
  temps_jeu:Object.freeze({ecoute:1,soutien:-1,promesse:1}),
  mecontent:Object.freeze({ecoute:1,franchise:-1}),
  // Lot 3 (« Discuter » sur le même écran) : mêmes tendances que les situations de discussion-joueur.cjs.
  blesse:Object.freeze({soutien:1,exigence:-1,franchise:-1}),
  banc:Object.freeze({soutien:1}),
  en_forme:Object.freeze({eloge:1,franchise:-1}),
  normal:Object.freeze({}),
  // Lot 5 : un cadre qui vient après une série de défaites veut être écouté et parler du groupe ; la flatterie sonne faux.
  cadre:Object.freeze({ecoute:1,collectif:1,eloge:-1})});
 // Courriers qui demandent à te voir (club-mail.json) -> sujet de la conversation ; REPONSE : réponse « Le recevoir » du courrier.
 const COURRIERS=Object.freeze({temps_de_jeu:'temps_jeu',relance_temps_de_jeu:'temps_jeu',promesse_rompue:'temps_jeu',role_avertissement:'temps_jeu',role_ultimatum:'temps_jeu',role_depart:'temps_jeu',cadre_rdv:'cadre'}),REPONSE='entretien';
 // Bonne fin (bilan en hausse, sans rupture) d'un courrier reçu : sa réponse existante en tête à tête (mêmes effets, même apply de
 // club-mail) au lieu de « Le recevoir » ; mauvaise fin : « Le recevoir », sans effet.
 const REPONSE_BONNE=Object.freeze({cadre_rdv:'recevoir',promesse_rompue:'expliquer'});
 const RANGS=Object.freeze({
  jeune:Object.freeze({soutien:1,franchise:-1}),
  cadre:Object.freeze({ecoute:1,collectif:1}),
  relais:Object.freeze({ecoute:1,collectif:1}),
  groupe:Object.freeze({})});
 const DEGRES=Object.freeze(['tres_bien','bien','neutre','mal','tres_mal']);
 const SEUILS_ATTITUDE=Object.freeze([30,45,55,65,80]);
 const BORNE=5,BORNE_TOTAL=6,MAX_TOURS=4,MAX_HISTORIQUE=60,MAX_JOUEURS=400,MEMOIRE=8,DECOUVERTE=2;
 const PATIENTS=Object.freeze(['Loyal','Discret','Collectif','Protecteur']),IMPATIENTS=Object.freeze(['Ambitieux','Exigeant']);
 const TITRES_INVITATION=Object.freeze({intro:'Prise de fonctions',role:'Son rôle',playtime:'Temps de jeu',contract:'Son contrat',morale:'Moral'});
 const PROMESSES=Object.freeze({rotation:'Rotation',regulier:'Temps de jeu régulier',titulaire:'Titulaire'}),MATCHS_PROMESSE=3;
 const patienceDe=(trait,sat)=>borne(3+(PATIENTS.includes(trait)?1:0)-(IMPATIENTS.includes(trait)?1:0)-(sat<35?1:0),2,4);
 const INV=()=>typeof nativeSystems!=='undefined'?nativeSystems.domain('sceneInvitations'):null;
 // Invitation de la Réception encore ouverte pour ce joueur (null sinon).
 function invitationDe(s,id,playerId){
  const e=Array.isArray(s?.sceneInvitations?.invitations)?s.sceneInvitations.invitations.find(x=>x&&x.id===id):null;
  if(!e||e.kind!=='private_player'||e.status!=='pending'||e.decision||e.participantId!==playerId)return null;
  const inv=INV();return !inv||typeof inv.disponible!=='function'||inv.disponible(id,'private_player')?e:null;
 }
 const vm=()=>typeof S==='undefined'?null:S;
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const entier=(x,a=-1e9,b=1e9)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,max=300)=>typeof x==='string'&&x.length>0&&x.length<=max&&!/[\u0000-\u001f]/.test(x);
 const objet=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const cles=(x,ok)=>objet(x)&&Object.keys(x).every(k=>ok.includes(k));
 // FNV-1a 32 bits (comme ton-agent.cjs).
 function hache(t){let h=0x811c9dc5;for(const c of String(t)){h^=c.codePointAt(0);h=Math.imul(h,0x01000193)>>>0;}return h>>>0;}
 const graine=s=>Number.isInteger(s?.careerVariation?.seed)?s.careerVariation.seed:0;
 const semaine=s=>s?.economy?.week??0;
 // --- Banque -------------------------------------------------------------------------------------------------------
 const sujet=id=>BANQUE&&Object.hasOwn(BANQUE.sujets,id)?BANQUE.sujets[id]:null;
 const moment=id=>BANQUE&&Object.hasOwn(BANQUE.moments,id)?BANQUE.moments[id]:null;
 const phrase=id=>BANQUE&&Object.hasOwn(BANQUE.phrases,id)?BANQUE.phrases[id]:null;
 const bucket=d=>d==='tres_bien'||d==='bien'?'bien':d==='neutre'?'neutre':'mal';
 // --- Lecture du joueur --------------------------------------------------------------------------------------------
 const traitDe=p=>{try{return typeof CDLivingLockerRoom!=='undefined'?String(CDLivingLockerRoom.personality(p)?.trait||''):'';}catch(e){return '';}};
 const score=p=>Number.isFinite(p?.satisfaction?.score)?p.satisfaction.score:65;
 const palier=v=>SEUILS_ATTITUDE.filter(x=>v>=x).length;
 function rompues(p,s){
  let n=0;for(const h of p?.satisfaction?.history||[])if(h?.status==='broken'&&h.season===s.season)n++;
  for(const c of s?.livingLockerRoom?.commitments||[])if(c?.playerId===p?.id&&c.status==='broken'&&c.originSeason===s.season)n++;
  return n;
 }
 const effectif=s=>s?.clubs?.[s.club]?.players||[];
 function rangDe(p,s){
  if(typeof CDDiscussionJoueur==='undefined'||typeof CDRelationsV70==='undefined')return 'groupe';
  try{return CDDiscussionJoueur.hierarchie(effectif(s),CDRelationsV70.leader(s)?.id??null).get(p.id)||'groupe';}catch(e){return 'groupe';}
 }
 function situationDe(p,s){
  if(typeof CDDiscussionJoueur==='undefined')return Number(p?.injury)>0?'blesse':score(p)<45?'mecontent':'normal';
  return CDDiscussionJoueur.situation(p,s);
 }
 // Sujet d'une conversation possible avec ce joueur maintenant ('' sinon).
 function sujetPossible(p,s){
  if(!p||Number(p.injury)>0)return '';
  const sit=situationDe(p,s);
  // Lot 3 : un joueur seulement peu utilisé ne demande pas à te voir (sujet « banc » de « Discuter », voulu par le manager).
  if(sit==='temps_jeu')return 'temps_jeu';
  if(sit==='mecontent')return 'mecontent';
  return '';
 }
 // Sujet de « Discuter » (le manager fait venir le joueur) : toujours un sujet, selon la situation du joueur.
 // Blessé : blesse ; temps de jeu promis ou humeur : les sujets qu'il aurait pu demander ; peu utilisé : banc ; en forme ; sinon normal.
 function sujetDiscuter(p,s){
  if(!p)return '';
  if(Number(p.injury)>0)return 'blesse';
  const sit=situationDe(p,s);
  if(sit==='temps_jeu')return 'temps_jeu';
  if(sit==='peu_utilise')return 'banc';
  if(sit==='mecontent')return 'mecontent';
  if(sit==='en_forme')return 'en_forme';
  return 'normal';
 }
 // Variables glissées dans les répliques : moyenne de minutes, matchs comptés, concurrent au poste.
 function variables(p,s){
  const v={};
  const t=typeof roleContratTempsJeu==='function'?roleContratTempsJeu(p):null;
  // Moyenne nulle ou d'une minute : la formulation à chiffre est écartée (« 1 minutes »).
  if(t&&Number.isInteger(t.juges)&&t.juges>0){if(t.moyenne>=2)v.minutes=String(t.moyenne);v.matchs=String(t.juges);}
  const rivaux=effectif(s).filter(x=>x&&x.id!==p.id&&x.pos===p.pos&&!(Number(x.injury)>0)&&Number.isFinite(x.rating)&&x.rating>(p.rating||0));
  rivaux.sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
  if(rivaux[0]&&texte(rivaux[0].name,80))v.concurrent=rivaux[0].name;
  return v;
 }
 const remplir=(t,v)=>(typeof accordTexte==='function'?accordTexte(t):t).replace(/\{(\w+)\}/g,(m,k)=>Object.hasOwn(v,k)?v[k]:m);
 const complet=(t,v)=>(t.match(/\{(\w+)\}/g)||[]).every(m=>Object.hasOwn(v,m.slice(1,-1)));
 // Choix d'une formulation : celles du caractère d'abord, l'intensité (fort) aux degrés extrêmes, sans les variables
 // manquantes ni les formulations dites récemment à ce joueur ; départage par hachage.
 function choisir(liste,cleBase,trait,degre,vars,deja,cle){
  const ok=liste.map((x,i)=>({x,i})).filter(({x})=>complet(x.t,vars));
  const car=ok.filter(({x})=>x.car&&[].concat(x.car).includes(trait)),gen=ok.filter(({x})=>!x.car);
  // Les formulations du caractère d'abord ; toutes déjà dites : une générique encore neuve plutôt qu'une redite.
  const frais=l=>l.some(({i})=>!deja.includes(cleBase+'#'+i));
  let pool=frais(car)?car:frais(gen)?gen:car.length?car:gen;if(!pool.length)pool=ok;
  const neufs=pool.filter(({i})=>!deja.includes(cleBase+'#'+i));if(neufs.length)pool=neufs;
  const extreme=degre==='tres_bien'||degre==='tres_mal';
  const fort=pool.filter(({x})=>!!x.fort===extreme);if(fort.length)pool=fort;
  if(!pool.length)return null;
  const c=pool[hache(cle)%pool.length];
  return {i:c.i,cle:cleBase+'#'+c.i,t:remplir(c.x.t,vars)};
 }
 const geste=(m,cle)=>Array.isArray(m?.geste)&&m.geste.length?m.geste[hache(cle+':geste')%m.geste.length]:'';
 // --- Réaction -----------------------------------------------------------------------------------------------------
 function reaction(c,nature,p,s,cle){
  const h=p?.hiddenTraitsV2||{},pro=Number(h.professionalism),amb=Number(h.ambition),sat=score(p);
  let r=BASE[nature]+(TRAITS[nature][c.trait]||0)+(SUJETS_MOD[c.sujet]?.[nature]||0)+(RANGS[c.rang]?.[nature]||0);
  if(pro>=70&&(nature==='exigence'||nature==='franchise'))r++;
  if(pro<=30&&nature==='exigence')r--;
  if(amb>=70&&nature==='promesse')r++;
  if(sat<35)r--;else if(sat>=70)r++;
  // Le passé et le caractère du manager (passe-manager.cjs) ; rien sans S.passeManager.
  const passe=s?.passeManager&&typeof nativeSystems!=='undefined'?nativeSystems.domain('passeManager'):null;
  if(rompues(p,s)>0&&(nature==='promesse'||nature==='soutien'))r-=2+(passe?passe.paroleRompue(s):0);
  if(s?.attributsManager&&typeof nativeSystems!=='undefined')r+=nativeSystems.domain('attributsManager').entretien(s,cle);
  if(passe)r+=passe.entretien(s,{nature,rang:c.rang,connu:(s.conversations?.connus?.[c.playerId]||0)>0,joueur:p});
  if(nature!=='conclure'&&c.tours.some(t=>phrase(t.p)?.nature===nature))r--;
  r+=[-1,0,0,1][hache(cle+':imprevu')%4];
  // Rôle promis non tenu, il a écrit (role-contrat.cjs) : neutre au mieux, sauf si on lui promet du temps de jeu.
  if(nature!=='promesse'&&typeof rolePromisEcrit==='function'&&rolePromisEcrit(p?.id))r=Math.min(0,r);
  return borne(r,-BORNE,BORNE);
 }
 const degreDe=r=>r>=3?'tres_bien':r>=1?'bien':r===0?'neutre':r>=-2?'mal':'tres_mal';
 const poids=(r,i)=>i===0?r:Math.sign(r)*Math.ceil(Math.abs(r)/2);
 const total=rs=>borne(rs.reduce((n,r,i)=>n+poids(r,i),0),-BORNE_TOTAL,BORNE_TOTAL);
 const tendance=e=>e>=3?'▲▲':e>0?'▲':e<=-3?'▼▼':e<0?'▼':'=';
 // --- État ---------------------------------------------------------------------------------------------------------
 function etat(s,ecrire){
  if(objet(s?.conversations))return s.conversations;
  const neuf={version:1,courante:null,historique:[],connus:{},dits:{}};
  if(ecrire&&s)s.conversations=neuf;
  return neuf;
 }
 const joueur=(s,id)=>effectif(s).find(p=>p&&p.id===id)||null;
 const faiteCetteSemaine=(e,id,s)=>e.historique.some(h=>h.playerId===id&&h.season===s.season&&h.week===semaine(s))
  ||!!(e.courante&&e.courante.playerId===id&&e.courante.season===s.season&&e.courante.week===semaine(s));
 function promessePossible(p,s,cible){
  if(typeof PROMISE_MINUTES==='undefined'||!Object.hasOwn(PROMISE_MINUTES,cible))return false;
  if(s.satisfactionVersion!==1||s.live||s.phase!=='league'||s.round>23||Object.keys(s.economy?.talks||{}).length)return false;
  return !!p&&!(Number(p.injury)>0)&&!p.satisfaction?.promise;
 }
 // Une promesse n'est proposée que si elle a un sens : joueur disponible (ni suspendu ni absent) et pas déjà à ce temps de jeu.
 function promesseUtile(p,cible){
  if(Number(p?.suspension)>0||(typeof clubMatchAbsence==='function'&&clubMatchAbsence(p)))return false;
  const t=typeof roleContratTempsJeu==='function'?roleContratTempsJeu(p):null;
  return !(t&&t.juges>=3&&t.moyenne>=PROMISE_MINUTES[cible]/MATCHS_PROMESSE);
 }
 // Phrases proposées au manager dans le moment courant (3 au plus, jamais une déjà dite ; à partir du 2e échange, une conclusion au moins).
 function options(c,p,s){
  if(!c||c.fin)return [];
  const m=moment(c.moment);if(!m)return [];
  const vars=variables(p,s),blesse=Number(p?.injury)>0;
  // Un blessé (courrier reçu après sa blessure) n'est jamais renvoyé à l'entraînement.
  let l=m.choix.filter(id=>{const ph=phrase(id);return ph&&complet(ph.texte,vars)&&!c.tours.some(t=>t.p===id)&&!(blesse&&ph.terrain)&&(!ph.promesse||(promessePossible(p,s,ph.promesse)&&promesseUtile(p,ph.promesse)));});
  const fins=l.filter(id=>phrase(id).fin);
  if(blesse&&c.tours.length>=1&&!fins.length&&phrase('tj.conclure_porte')){fins.push('tj.conclure_porte');l.push('tj.conclure_porte');}
  // Jamais un menu à un seul choix : des mots de la fin neutres complètent.
  for(const id of ['tj.conclure_porte','ro.fin2']){if(l.length>=2)break;if(phrase(id)&&!l.includes(id)&&!c.tours.some(t=>t.p===id)){l.push(id);fins.push(id);}}
  l=l.slice(0,3);
  if(c.tours.length>=1&&!l.some(id=>phrase(id).fin)&&fins.length)l[Math.min(l.length,3)-1]=fins[0];
  return l.map(id=>({id,texte:remplir(phrase(id).texte,vars),nature:phrase(id).nature,...(phrase(id).promesse?{promesse:true}:{})}));
 }
 function noterDit(e,id,cle){
  const l=(e.dits[id]||[]).filter(x=>x!==cle);l.push(cle);
  if(Object.hasOwn(e.dits,id))delete e.dits[id];
  const ids=Object.keys(e.dits);if(ids.length>=MAX_JOUEURS)for(const k of ids.slice(0,ids.length-MAX_JOUEURS+1))delete e.dits[k];
  e.dits[id]=l.slice(-MEMOIRE);
 }
 // Courrier « il demande à te voir » encore sans réponse, de ce joueur (null sinon).
 function courrierDe(s,mailId,playerId){
  const m=Array.isArray(s?.clubMail?.mails)?s.clubMail.mails.find(x=>x&&x.id===mailId):null;
  return m&&m.status==='nouveau'&&Object.hasOwn(COURRIERS,m.type)&&m.player===playerId?m:null;
 }
 // Réponse au courrier possible (mêmes bornes que club_mail_reply : ni match en cours, ni saison finie).
 const reponseLibre=s=>!(s.live&&!(s.live.finished&&s.worldMode?.resultConfirmed))&&s.phase!=='ended';
 // Vrai quand la conversation ouverte par ce courrier est finie (hors interruption) : club-mail accepte alors « Le recevoir ».
 function courrierTenu(s,mailId){
  const c=objet(s?.conversations)?s.conversations.courante:null;
  return !!c&&c.courrier===mailId&&!!c.fin&&c.fin!=='interrompue';
 }
 function ouvrir(s,p){
  const id=p.playerId,pj=joueur(s,id);
  if(!texte(id,180)||!pj)throw Error('Conversation : joueur absent de l’effectif.');
  if(s.satisfactionVersion!==1||s.relationsVersion!==1)throw Error('Conversation : suivi du vestiaire inactif.');
  // Courrier : le sujet vient de son type (il a écrit), pas de la situation du moment.
  const mail=p.courrier===undefined?null:texte(p.courrier,40)?courrierDe(s,p.courrier,id):null;
  if(p.courrier!==undefined&&(!mail||!reponseLibre(s)))throw Error('Conversation : courrier indisponible.');
  const invite=p.invitation===undefined?null:texte(p.invitation,240)&&p.courrier===undefined?invitationDe(s,p.invitation,id):null;
  if(p.invitation!==undefined&&(!invite||!reponseLibre(s)))throw Error('Conversation : invitation indisponible.');
  if(invite){if(!sujet(p.sujet)||sujetDiscuter(pj,s)!==p.sujet)throw Error('Conversation : sujet indisponible pour ce joueur.');}
  else if(mail){if(!sujet(p.sujet)||COURRIERS[mail.type]!==p.sujet)throw Error('Conversation : sujet indisponible pour ce joueur.');}
  else{
   const su=sujetPossible(pj,s);
   const ancien=p.sujet==='temps_jeu'&&!(Number(pj?.injury)>0)&&situationDe(pj,s)==='peu_utilise'; // anciennes sauvegardes : le peu utilisé pouvait demander à te voir
   if(!sujet(p.sujet)||(su!==p.sujet&&sujetDiscuter(pj,s)!==p.sujet&&!ancien))throw Error('Conversation : sujet indisponible pour ce joueur.');
  }
  // Tout est vérifié avant d'écrire : une ouverture refusée ne crée pas S.conversations.
  // Une seule discussion par joueur et par semaine, toutes commandes confondues (« Discuter », entretien, conversation).
  const rdv=pj.satisfaction?.coachMeeting;
  // L'invitation de la Réception est un rendez-vous à part : elle se tient même après une discussion de la semaine.
  if(!invite&&(faiteCetteSemaine(etat(s,false),id,s)||(rdv&&rdv.season===s.season&&rdv.week===semaine(s))))throw Error('Conversation : déjà tenue cette semaine.');
  if(Object.keys(s.economy?.talks||{}).length)throw Error('Conversation : indisponible pendant une négociation.');
  // Ouverture : celle du courrier (il a écrit), sinon celle du motif de l'invitation, sinon celle du sujet.
  const motif=invite&&BANQUE.invitations&&Object.hasOwn(BANQUE.invitations,invite.topic)?BANQUE.invitations[invite.topic]:null;
  const propre=motif&&motif.sujets.includes(p.sujet)&&(invite.topic!=='contract'||pj.contractEnd===s.season)&&moment(motif.moment)?motif.moment:'';
  const su2=sujet(p.sujet),debut=mail&&moment(su2.courrier?.[mail.type])?su2.courrier[mail.type]:propre||su2.ouverture,m=moment(debut);
  if(!m)throw Error('Conversation : sujet indisponible pour ce joueur.');
  const trait=traitDe(pj),cle=graine(s)+':'+s.season+':'+semaine(s)+':'+id+':conv:0',vars=variables(pj,s);
  const dit=choisir(m.dit,debut,trait,'neutre',vars,etat(s,false).dits[id]||[],cle);
  if(!dit)throw Error('Conversation : sujet indisponible pour ce joueur.');
  const e=etat(s,true);
  if(e.courante&&!e.courante.fin)clore(s,e,'interrompue');
  if(typeof ensureSatisfaction==='function')ensureSatisfaction(pj);
  // L'entretien de la semaine est tenu : « Discuter », l'entretien en scène et coachConversation le refusent ensuite.
  if(pj.satisfaction)pj.satisfaction.coachMeeting={season:s.season,week:semaine(s),choice:'ecouter'};
  const patience=patienceDe(trait,score(pj));
  e.courante={id:s.season+':'+semaine(s)+':'+id+(invite?':'+invite.id:''),playerId:id,sujet:p.sujet,season:s.season,week:semaine(s),trait,
   rang:rangDe(pj,s),avant:score(pj),patience,moment:debut,ouverture:{t:dit.t,g:geste(m,cle)},tours:[],effet:0,fin:'',...(mail?{courrier:mail.id}:{}),...(invite?{invitation:invite.id}:{})};
  noterDit(e,id,dit.cle);
 }
 const reponseCourrier=(type,issue,effet)=>issue!=='rupture'&&effet>0&&REPONSE_BONNE[type]||REPONSE;
 function clore(s,e,issue){
  const c=e.courante;c.fin=issue;c.moment='';
  const pj=joueur(s,c.playerId);
  // La flèche « Moral » ne montre que ce que l'entretien a fait bouger (pas le seul écrêtage d'un moral déjà au-delà de 98).
  if(issue!=='interrompue'&&typeof CDDiscussionJoueur!=='undefined'){const avant=s.morale,delta=CDDiscussionJoueur.moralGroupe(c.rang,c.effet);s.morale=borne(s.morale+delta,25,98);if(delta&&Math.sign(s.morale-avant)===Math.sign(delta))c.moral=Math.sign(delta);}
  e.connus[c.playerId]=(e.connus[c.playerId]||0)+1;
  const ids=Object.keys(e.connus);if(ids.length>MAX_JOUEURS)for(const k of ids.slice(0,ids.length-MAX_JOUEURS))delete e.connus[k];
  e.historique.unshift({id:c.id,playerId:c.playerId,sujet:c.sujet,season:c.season,week:c.week,chemin:c.tours.map(t=>t.p),
   reactions:c.tours.map(t=>t.r),effet:c.effet,issue,avant:c.avant,apres:score(pj)});
  e.historique=e.historique.slice(0,MAX_HISTORIQUE);
  // Courrier reçu en tête à tête : sa réponse par le domaine du courrier (commande existante) ; bonne fin = réponse existante du courrier.
  const mail=c.courrier&&issue!=='interrompue'&&typeof nativeSystems!=='undefined'&&reponseLibre(s)?courrierDe(s,c.courrier,c.playerId):null;
  if(mail)nativeSystems.domain('clubMail').execute('club_mail_reply',{id:c.courrier,choice:reponseCourrier(mail.type,issue,c.effet)});
  // Invitation de la Réception : son reçu, sans rejouer d'effet (humeur, moral et promesse sont déjà appliqués).
  const inv=c.invitation&&issue!=='interrompue'?INV():null;
  if(inv&&typeof inv.consigner==='function'&&invitationDe(s,c.invitation,c.playerId))inv.consigner(c.invitation,issue==='rupture'?'Entretien tenu : il s’est levé.':'Entretien tenu.');
 }
 function dire(s,p){
  const e=etat(s,false),c=e.courante;
  if(!c||c.fin||c.id!==p.id)throw Error('Conversation : aucune conversation en cours.');
  if(c.season!==s.season||c.week!==semaine(s))throw Error('Conversation périmée.');
  const pj=joueur(s,c.playerId);if(!pj)throw Error('Conversation : joueur absent de l’effectif.');
  const offertes=options(c,pj,s);
  if(!texte(p.phrase,80)||!offertes.some(o=>o.id===p.phrase))throw Error('Conversation : phrase indisponible.');
  const ph=phrase(p.phrase),i=c.tours.length,cle=graine(s)+':'+s.season+':'+semaine(s)+':'+c.playerId+':conv:'+(i+1)+':'+p.phrase;
  const r=reaction(c,ph.nature,pj,s,cle),d=degreDe(r),vars=variables(pj,s),deja=e.dits[c.playerId]||[];
  if(ph.promesse&&typeof makePlayingPromise==='function'&&!makePlayingPromise(c.playerId,ph.promesse))throw Error('Conversation : promesse impossible.');
  // Effet tour après tour (écart avec l'effet déjà appliqué).
  const rs=[...c.tours.map(t=>t.r),r],tot=total(rs),st=pj.satisfaction;
  if(st&&Number.isFinite(st.score))st.score=borne(Math.round(st.score+tot-c.effet),20,95);
  c.effet=tot;
  c.patience-=d==='tres_mal'?2:d==='mal'?1:0;
  const su=sujet(c.sujet),bilan=degreDe(tot),b=bucket(d);let issue='',suite='',m=null,base,liste,ton=d;
  // Bilan en hausse après un moment tendu (ou un dernier mot tiède) : une fin mitigée, pas un grand merci.
  const mitigee=tot>0&&!!BANQUE.fin_mitigee&&(rs.some(x=>x<0)||!ph.fin&&r<=0&&(bilan!=='tres_bien'||globalThis.nativeAnciennesDecisions===true));
  const conclusion=()=>{base=mitigee?'mitigee':'limite.'+bilan;liste=mitigee?BANQUE.fin_mitigee:BANQUE.fin_limite[bilan];ton=bilan;};
  if(ph.fin){issue='conclue';ton=bilan;
   // À la Réception, c'est lui qui est venu : la fin commune, pas celle d'un sujet où tu l'as fait venir.
   if(c.invitation||mitigee)conclusion();else{base=c.sujet+'.fin.'+bilan;liste=su.fins[bilan];}}
  else if(c.patience<=0){issue='rupture';if(tot>0){base='rupture.calme';liste=BANQUE.rupture_calme;}else{base=c.sujet+'.rupture';liste=su.rupture;}}
  else{suite=ph.suite[b];m=moment(suite);base=p.phrase+'.'+b;liste=ph.reponses[b];if(m.final)issue='close';
   // Dernier mot : plafond d'échanges, ou réplique finale qui contredirait le bilan.
   if(i+1>=MAX_TOURS||(m.final&&((b==='bien'&&tot<0)||(b!=='bien'&&tot>0)||(b==='neutre'&&tot<=-3)))){issue=issue||'limite';conclusion();}}
  const rep=choisir(liste,base,c.trait,ton,vars,deja,cle);
  c.tours.push({p:p.phrase,r,t:rep.t,g:m&&base===p.phrase+'.'+b?geste(m,cle):''});
  noterDit(e,c.playerId,rep.cle);
  if(!issue)c.moment=suite;
  if(issue)clore(s,e,issue);
 }
 // --- Vue (rien de chiffré) ----------------------------------------------------------------------------------------
 function vue(c,s,e){
  const pj=joueur(s,c.playerId),vars=pj?variables(pj,s):{};
  const fil=[{qui:'lui',texte:c.ouverture.t,...(c.ouverture.g?{geste:c.ouverture.g}:{})}];
  for(const t of c.tours){const ph=phrase(t.p);
   fil.push({qui:'toi',id:t.p,texte:ph?remplir(ph.texte,{concurrent:'Ton concurrent',...vars}):'',nature:ph?.nature||'',...(ph?.promesse?{promesse:true}:{})});
   fil.push({qui:'lui',texte:t.t,...(t.g?{geste:t.g}:{})});}
  const avant=palier(c.avant),apres=borne(avant+(c.effet>=3?2:c.effet>0?1:c.effet<=-3?-2:c.effet<0?-1:0),0,5);
  const topic=c.invitation?s.sceneInvitations?.invitations?.find(x=>x&&x.id===c.invitation)?.topic:'';
  const pr=pj?.satisfaction?.promise,promise=pr&&Object.hasOwn(PROMESSES,pr.target)&&pr.season===s.season?{cible:pr.target,libelle:PROMESSES[pr.target],joues:borne(Number(pr.completed)||0,0,MATCHS_PROMESSE),sur:MATCHS_PROMESSE,ici:c.tours.some(t=>!!phrase(t.p)?.promesse)}:null;
  return {id:c.id,playerId:c.playerId,nom:pj?.name||'',sujet:c.sujet,titre:TITRES_INVITATION[topic]||sujet(c.sujet)?.titre||'',echange:c.tours.length,
   patience:borne(c.patience,0,4),patienceMax:patienceDe(c.trait,c.avant),tours:MAX_TOURS,...(promise?{promesse:promise}:{}),...(c.invitation?{invitation:c.invitation}:{}),
   attitudeAvant:avant,attitude:apres,caractere:(e.connus[c.playerId]||0)>=DECOUVERTE||(c.fin&&(e.connus[c.playerId]||0)>=DECOUVERTE)?c.trait:'',
   fil,phrases:pj&&!c.fin?options(c,pj,s):[],fini:!!c.fin,issue:c.fin||'',...(c.courrier?{courrier:c.courrier}:{}),...(c.fin?{bilan:{satisfaction:tendance(c.effet),...(c.moral?{moral:c.moral>0?'▲':'▼'}:{})}}:{})};
 }
 function project(){
  const s=vm();if(!s||s.satisfactionVersion!==1)return null;
  const e=etat(s,false),sujets=[];
  for(const p of effectif(s)){const su=sujetPossible(p,s);if(su&&moment(sujet(su)?.ouverture)&&!faiteCetteSemaine(e,p.id,s))sujets.push({playerId:p.id,sujet:su});}
  // « Discuter » : le sujet de chaque joueur qu'on peut encore faire venir cette semaine.
  const discussions=[];
  for(const p of effectif(s)){const su=sujetDiscuter(p,s);if(su&&moment(sujet(su)?.ouverture)&&!faiteCetteSemaine(e,p.id,s)&&!(p.satisfaction?.coachMeeting?.season===s.season&&p.satisfaction.coachMeeting.week===semaine(s)))discussions.push({playerId:p.id,sujet:su});}
  // Courriers « il demande à te voir » qu'on peut encore recevoir cette semaine (bouton « Le recevoir » de la Réception).
  const courriers=[],libre=s.relationsVersion===1&&reponseLibre(s)&&!Object.keys(s.economy?.talks||{}).length&&!(s.live&&!s.live.finished);
  if(libre)for(const ml of Array.isArray(s.clubMail?.mails)?s.clubMail.mails:[]){
   if(!ml||ml.status!=='nouveau'||!Object.hasOwn(COURRIERS,ml.type))continue;
   const p=joueur(s,ml.player),su=COURRIERS[ml.type];
   if(p&&moment(sujet(su)?.ouverture)&&!faiteCetteSemaine(e,p.id,s)&&!(p.satisfaction?.coachMeeting?.season===s.season&&p.satisfaction.coachMeeting.week===semaine(s)))courriers.push({mailId:ml.id,playerId:p.id,sujet:su});
  }
  // Invitations de la Réception (entretien individuel) tenables dans le fil.
  const invitations=[];
  if(libre)for(const x of Array.isArray(s.sceneInvitations?.invitations)?s.sceneInvitations.invitations:[]){
   if(x?.kind!=='private_player'||e.courante?.invitation===x.id||!invitationDe(s,x.id,x.participantId))continue;
   const p=joueur(s,x.participantId),su=p?sujetDiscuter(p,s):'';
   if(su&&moment(sujet(su)?.ouverture))invitations.push({invitation:x.id,playerId:p.id,sujet:su,titre:TITRES_INVITATION[x.topic]||''});
  }
  const c=e.courante&&e.courante.season===s.season&&e.courante.week===semaine(s)?e.courante:null;
  return {version:1,sujets,discussions,courriers,invitations,courante:c?vue(c,s,e):null};
 }
 const context=s=>({season:s.season,week:semaine(s),club:s.club});
 function execute(command,p){
  const s=vm();if(!s)throw Error('Aucune carrière.');
  if(!objet(p)||!cles(p.context,['season','week','club'])||JSON.stringify(context(s))!==JSON.stringify({season:p.context.season,week:p.context.week,club:p.context.club}))throw Error('Conversation : contexte périmé.');
  if(s.live&&!s.live.finished)throw Error('Conversation : indisponible pendant un match.');
  if(command==='conversation_ouvrir'){if(!cles(p,['context','playerId','sujet','courrier','invitation']))throw Error('Conversation invalide.');ouvrir(s,p);}
  else if(command==='conversation_dire'){if(!cles(p,['context','id','phrase']))throw Error('Conversation invalide.');dire(s,p);}
  else throw Error('Commande de conversation inconnue.');
  validate(s);
  return {conversation:{command,context:context(s)}};
 }
 // --- Validation stricte de la sauvegarde --------------------------------------------------------------------------
 const tourValide=t=>cles(t,['p','r','t','g'])&&texte(t.p,80)&&entier(t.r,-BORNE,BORNE)&&texte(t.t)&&typeof t.g==='string'&&t.g.length<=80;
 const courValide=c=>c===null||(cles(c,['id','playerId','sujet','season','week','trait','rang','avant','patience','moment','ouverture','tours','effet','fin','courrier','invitation','moral'])
  &&texte(c.id,250)&&texte(c.playerId,180)&&texte(c.sujet,40)&&entier(c.season,1)&&entier(c.week,0)&&typeof c.trait==='string'&&c.trait.length<=40
  &&Object.hasOwn(RANGS,c.rang)&&Number.isFinite(c.avant)&&entier(c.patience,-2,4)&&typeof c.moment==='string'&&c.moment.length<=80
  &&cles(c.ouverture,['t','g'])&&texte(c.ouverture.t)&&typeof c.ouverture.g==='string'&&Array.isArray(c.tours)&&c.tours.length<=MAX_TOURS&&c.tours.every(tourValide)
  &&entier(c.effet,-BORNE_TOTAL,BORNE_TOTAL)&&['','conclue','close','rupture','limite','interrompue'].includes(c.fin)&&(c.courrier===undefined||/^mail-\d{1,9}$/.test(c.courrier))&&(c.invitation===undefined||texte(c.invitation,240))&&(c.moral===undefined||c.moral===1||c.moral===-1));
 const histValide=h=>cles(h,['id','playerId','sujet','season','week','chemin','reactions','effet','issue','avant','apres'])&&texte(h.id,250)&&texte(h.playerId,180)
  &&texte(h.sujet,40)&&entier(h.season,1)&&entier(h.week,0)&&Array.isArray(h.chemin)&&h.chemin.length<=MAX_TOURS&&h.chemin.every(x=>texte(x,80))
  &&Array.isArray(h.reactions)&&h.reactions.length===h.chemin.length&&h.reactions.every(x=>entier(x,-BORNE,BORNE))&&entier(h.effet,-BORNE_TOTAL,BORNE_TOTAL)
  &&['conclue','close','rupture','limite','interrompue'].includes(h.issue)&&Number.isFinite(h.avant)&&Number.isFinite(h.apres);
 function validate(s){
  const e=s?.conversations;if(e===undefined)return true;
  const ok=cles(e,['version','courante','historique','connus','dits'])&&e.version===1&&courValide(e.courante)&&Array.isArray(e.historique)
   &&e.historique.length<=MAX_HISTORIQUE&&e.historique.every(histValide)&&objet(e.connus)&&Object.keys(e.connus).length<=MAX_JOUEURS
   &&Object.values(e.connus).every(n=>entier(n,1))&&objet(e.dits)&&Object.keys(e.dits).length<=MAX_JOUEURS
   &&Object.values(e.dits).every(l=>Array.isArray(l)&&l.length<=MEMOIRE&&l.every(x=>texte(x,120)));
  if(!ok)throw Error('Conversations invalides.');
  return true;
 }
 function installHooks(){return true;}
 return {project,validate,execute,installHooks,NATURES,BASE,TRAITS,DEGRES,MAX_TOURS,BORNE_TOTAL,degreDe,total,poids,palier,
  reaction,options,sujetPossible,sujetDiscuter,variables,choisir,hache,courrierTenu,COURRIERS,REPONSE,REPONSE_BONNE,reponseCourrier};
}
// Contrôle de la banque (tests et chargement) : sujets, moments, phrases, suites, natures, longueurs.
// `parPhrase` : banque des joueurs, où chaque phrase porte ses réponses (le staff répond encore par moment).
function verifierBanque(d=DATA,{parPhrase=true}={}){
 const err=[],natures=['ecoute','soutien','eloge','franchise','exigence','collectif','promesse','conclure'],degres=['tres_bien','bien','neutre','mal','tres_mal'];
 const variante=(x,ou)=>{if(!x||typeof x.t!=='string'||x.t.length<4||x.t.length>220)err.push(ou+' : texte');if(/'/.test(x?.t||''))err.push(ou+' : apostrophe droite');
  for(const k of Object.keys(x||{}))if(!['t','car','fort'].includes(k))err.push(ou+' : champ '+k);};
 const liste=(l,ou)=>{if(!Array.isArray(l)||!l.length)return err.push(ou+' : vide');l.forEach((x,i)=>variante(x,ou+'#'+i));
  if(!l.some(x=>!x.car&&!/\{\w+\}/.test(x.t)))err.push(ou+' : aucune formulation générique sans variable');};
 for(const [id,s] of Object.entries(d.sujets||{})){
  if(!d.moments[s.ouverture])err.push(id+' : ouverture absente');
  // Lot 5 : ouvertures propres à un courrier (il a écrit) : type de courrier -> moment existant, non final.
  for(const [type,mo] of Object.entries(s.courrier||{}))if(!d.moments[mo]||d.moments[mo].final)err.push(id+' : ouverture du courrier '+type);
  for(const g of degres)liste(s.fins?.[g],id+'.fin.'+g);liste(s.rupture,id+'.rupture');
 }
 for(const [motif,x] of Object.entries(d.invitations||{}))if(!d.moments[x?.moment]||d.moments[x.moment].final||!Array.isArray(x.sujets)||!x.sujets.every(k=>d.sujets[k]))err.push(motif+' : ouverture de l’invitation');
 const ouvertures=new Set([...Object.values(d.sujets||{}).flatMap(s=>[s.ouverture,...Object.values(s.courrier||{})]),...Object.values(d.invitations||{}).map(x=>x?.moment)]);
 if(parPhrase){for(const g of degres)liste(d.fin_limite?.[g],'fin_limite.'+g);liste(d.rupture_calme,'rupture_calme');liste(d.fin_mitigee,'fin_mitigee');}
 for(const [id,m] of Object.entries(d.moments||{})){
  if(!parPhrase||ouvertures.has(id))liste(m.dit,id);
  if(!m.final&&(!Array.isArray(m.choix)||m.choix.length<2))err.push(id+' : moins de 2 phrases');
  for(const p of m.choix||[])if(!d.phrases[p])err.push(id+' : phrase absente '+p);
 }
 for(const [id,p] of Object.entries(d.phrases||{})){
  if(!natures.includes(p.nature))err.push(id+' : nature');
  if(typeof p.texte!=='string'||p.texte.length<4||p.texte.length>140||/'/.test(p.texte))err.push(id+' : texte');
  if(p.fin!==true)for(const b of ['bien','neutre','mal']){if(!d.moments[p.suite?.[b]])err.push(id+' : suite '+b);if(parPhrase)liste(p.reponses?.[b],id+'.'+b);}
  if(p.promesse!==undefined&&!['rotation','regulier','titulaire'].includes(p.promesse))err.push(id+' : promesse');
 }
 return err;
}
module.exports={files,commands,factory,prelude,DATA,verifierBanque};
