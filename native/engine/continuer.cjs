'use strict';
// « Continuer » façon Football Manager (friction n°1 de l'audit de consolidation, 14/11/2026) : la commande
// `advance_until_event` avance la carrière jour après jour, dans le moteur, jusqu'au prochain événement qui
// mérite l'attention du joueur, puis s'arrête et dit pourquoi.
//
// Chaque jour est EXACTEMENT un « Jour suivant » (`advance_day`) : mêmes gardes, même code, mêmes observations
// (presse, rendez-vous, connaissance, profondeur pro, attributs), même sérialisation et même validation stricte.
// Seuls la projection du modèle pour l'interface (0,5 à 1,3 s par jour mesurés) et l'écriture atomique du profil
// (0,2 à 0,4 s) sont faites une seule fois, à l'arrêt : c'est là que se trouvait l'essentiel du coût d'un jour
// sans événement. La projection d'un jour n'a qu'un effet d'état connu (courrier de changement de date d'une
// rencontre, calendar-mail) ; tout changement des rencontres du club est donc un arrêt obligatoire, et la
// projection finale l'observe comme l'aurait fait le dernier « Jour suivant ».
//
// Ce module ne contient que la lecture des signaux (dans la VM) et la règle d'arrêt (pure) ; la boucle et la
// sauvegarde sont dans worker.cjs (advanceUntilEvent).

// Liste des événements « arrêt ». `mandatory` : jamais désactivable (un match ou une décision obligatoire n'est
// jamais sauté ; le moteur refuserait de toute façon d'avancer). Les autres sont réglables par le joueur
// (préférences « Continuer s'arrête aussi sur »), sans surcharger : messages et étendue des blessures.
const STOPS = Object.freeze({
  match: { mandatory: true, label: 'Jour de match' },
  rendez_vous: { mandatory: true, label: 'Rendez-vous obligatoire' },
  // Décisions de la préparation (reprise.cjs) : le jour dû, « Continuer » s'arrête ; tant qu'elles ne sont pas
  // prises ou confiées à Gabi, il refuse de repartir (comme un rendez-vous). « Jour suivant » les confie au staff.
  decision: { mandatory: true, label: 'Décision attendue' },
  // Conférence de presse (décision de Léo, 30/11/2026) : écran obligatoire qui arrive de temps en temps par son
  // courrier ; « Continuer » s'arrête dessus et refuse de repartir tant que les réponses ne sont pas publiées.
  // Plus aucune délégation à l'adjoint (réglage « Conférences ordinaires » et après-match tenu par Gabi retirés).
  conference: { mandatory: true, label: 'Conférence de presse obligatoire' },
  conversation: { mandatory: true, label: 'Un joueur demande à te parler' },
  // Imprévu (imprevus-carriere.cjs) : le temps s'arrête, la fenêtre Traitement attend un choix.
  imprevu: { mandatory: true, label: 'Imprévu' },
  // Dilemme de gestion (dilemmes-carriere.cjs) : « Continuer » s'arrête une fois à l'ouverture ; le choix reste libre jusqu'à l'échéance.
  dilemme: { mandatory: true, label: 'Dilemme' },
  // Semaine de doublon (semaine-doublon.cjs, marque `semaineDoublon`) : un titulaire part, ou un international rentre blessé.
  doublon: { mandatory: true, label: 'Semaine de doublon' },
  calendrier: { mandatory: true, label: 'Calendrier modifié' },
  blocage: { mandatory: true, label: 'Avance impossible' },
  invitation: { mandatory: false, label: 'Invitation de presse' },
  international: { mandatory: false, label: 'Courrier international' },
  blessure: { mandatory: false, label: 'Blessure' },
  effectif: { mandatory: false, label: 'Mouvement dans l’effectif' },
  marche: { mandatory: false, label: 'Fenêtre des transferts' },
  offre: { mandatory: false, label: 'Offre pour un joueur' },
  fatigue: { mandatory: false, label: 'Gabi : titulaires fatigués' },
  // Retour de blessure : seulement au rythme Complet (continuer-arrets.json, rythmes).
  retour: { mandatory: false, label: 'Retour de blessure' },
  reprise: { mandatory: false, label: 'Reprise de l’entraînement' },
  // Éléments informatifs de la pré-saison (reprise.cjs, courrier en Réception) : arrêt sans réponse attendue ; un
  // nouvel appui sur Continuer repart. Un seul arrêt par semaine, qui résume tous les éléments de la semaine.
  a_noter: { mandatory: false, label: 'À noter' },
  // Moments de la saison sans décision (veille et lendemain de match, rapport médical, mi-saison, fin de phase,
  // marché, recruteur, courrier du club) : réglés par continuer-arrets.json, toujours actifs. Un seul arrêt d'info par
  // jour, plus un arrêt par courrier qui attend une réponse (voir arrets()). Libellé : celui du plus important.
  info: { mandatory: false, label: 'À savoir' },
  message: { mandatory: false, label: 'Nouveau message' },
  ouverture: { mandatory: false, label: 'Ouverture de la saison' },
  limite: { mandatory: true, label: 'Pause' },
  arret: { mandatory: true, label: 'Avance arrêtée' },
});
const MAX_DAYS = 120;
// Réglage des arrêts informatifs de la saison (types, priorité, seuils) : données, pas code.
const ARRETS = require('./continuer-arrets.json');
// Alerte « Effectif au 1er juillet » (effectif-juillet.cjs) : lecture dans la VM, projection et paliers.
const EJ = require('./effectif-juillet.cjs');
const ALERTE_POSTES = require('./alerte-postes.cjs');
// Règle d'attente de la réouverture de la sélection : seule source, reprise telle quelle dans SIGNAL_SOURCE.
const { regleAttenteReouverture } = require('./international-native.cjs');
const MESSAGE_MODES = ['importants', 'tous', 'aucun'];
// Rythme d'avancée : Équilibré est le comportement d'avant le réglage (défaut, jamais envoyé à part).
const RYTHMES = ARRETS.rythmes.liste, RYTHME_DEFAUT = ARRETS.rythmes.defaut;
// Pas de niveaux (décision de Léo, 16/11/2026) : tous les éléments informatifs arrêtent l'avance ; le joueur ne
// choisit que les messages et les blessures. L'ancien réglage `stops.flux` est encore accepté, et ignoré.
const NOTE_LABELS = { retour: 'retour des internationaux', amical: 'compte rendu de match amical', stage: 'bilan du stage', recrutement: 'dernier point recrutement', veille: 'veille de la 1re journée' };
const INJURY_MODES = ['titulaires', 'effectif'];
// Messages de routine : ils restent dans la Réception mais n'arrêtent pas « Continuer » en mode « importants ».
const ROUTINE = [/^le point de la semaine/i, /^(votre|ton) bureau est ouvert/i, /entra[iî]nement.*retenu/i, /^feuille pr[ée]par[ée]e/i,
  /^r[ée]sultats? de la journ[ée]e/i, /^journ[ée]e \d+/i, /^conf[ée]rence tenue par/i,
  // Éléments de pré-saison : ils ont leur propre arrêt « À noter ».
  /^(match amical|retour de tourn[ée]e|fin du stage|dernier point recrutement|veille de la 1re journ[ée]e)/i,
  // Rapport d'une mission de recrutement : arrêt informatif « Rapport de recruteur ».
  /^rapport de recrutement disponible/i];

// Lecture des signaux dans la VM : état seul, aucune écriture. Évaluée avant la boucle puis après chaque jour.
const SIGNAL_SOURCE = `(function(){
 const MEDICAL_WEEKS=${Number(ARRETS.types.medical.semainesMin) || 4};
 const s=typeof S==='undefined'?null:S;if(!s)return null;
 const d=nativeDailyStatus(),pre=typeof CDPreseason!=='undefined'?CDPreseason.pending(s):null;
 const world=typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 // Intersaison avec carrière internationale : la date du monde est figée, seul le calendrier de la sélection avance
 // (international-native.cjs, advance) ; le jour suivant reste permis jusqu'à l'ouverture, comme à l'écran. Attente :
 // même règle que « saison suivante » grisée et le récap (regleAttenteReouverture), sur la date de la sélection.
 const off=world&&s.phase==='ended'?s.national?.career?.date??null:null,
  waiting=!!off&&(${regleAttenteReouverture})(off,()=>s.phase==='ended',()=>(typeof CDReprise!=='undefined'?CDReprise.jourOuverture(s):null)??CDWorldCareer.nextOpening(s));
 const today=off??(pre?pre.today:world&&s.worldMode?.day!==undefined?CDWorldCareer.calendarToday(s):null);
 const club=s.clubs?.[s.club],players=club?.players||[],byId=new Map(players.map(p=>[p.id,p]));
 const starters=(s.lineup||[]).slice(0,15).map(id=>byId.get(id)).filter(Boolean);
 const cm=s.clubMeetings,meeting=cm?.current||cm?.queue?.[0]||null;
 let press=false;try{press=!!nativeSystems.domain('press').requiresConference();}catch(e){press=false;}
 const fixtures=world?(s.worldMode.fixtures||[]).filter(f=>f.homeId===s.club||f.awayId===s.club):[];
 const next=fixtures.filter(f=>today&&f.date>=today).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0)[0]||null;
 const name=id=>s.clubs?.[id]?.name||'';
 const prevu=typeof CDReprise!=='undefined'&&today&&s.worldMode?.day!==undefined?CDReprise.amicauxVus(s).find(m=>!m.score&&m.date>=today):null;
 const friendly=prevu?{date:prevu.date,opponent:name(prevu.adv)}:null;
 return {...(s.national?.role?.club===false?{sansClub:true}:{}),today,clubNom:club?.name??null,matchReady:!!d?.matchReady,canAdvance:waiting||(d?d.canAdvance!==false:false),ended:s.phase==='ended'&&!waiting,live:!!s.live&&!(d?.resultConfirmed===true),
  ...(d?.feuille?{feuille:d.feuille}:{}),
  meeting:meeting&&!meeting.completed?{kind:meeting.kind,id:meeting.id}:meeting?{kind:meeting.kind,id:meeting.id,completed:true}:null,press,
  pressIds:(s.pressInvitations?.entries||[]).filter(e=>e.status==='pending').map(e=>e.id),
  sceneActive:s.sceneInvitations?.activeId||null,
  sceneIds:(s.sceneInvitations?.invitations||[]).filter(e=>e.status==='pending').map(e=>e.id),
  serial:s.manager?.serial??0,
  inbox:(s.manager?.inbox||[]).slice(0,12).map(m=>({n:Number(String(m.id).slice(4))||0,title:String(m.title||''),kind:String(m.kind||'')})),
  national:(s.national?.mail||[]).map(m=>m.id),
  nationalTitles:Object.fromEntries((s.national?.mail||[]).slice(-12).map(m=>[m.id,String(m.title||'')])),
  fixtures:fixtures.map(f=>f.id+'@'+f.date).join('|'),
  // Le jour d'un amical à jouer, c'est lui « la prochaine rencontre » ; sinon il reste à part (arrêt prévu).
  next:friendly&&friendly.date===today?friendly:next?{date:next.date,opponent:name(next.homeId===s.club?next.awayId:next.homeId)}:null,
  amical:friendly,
  starters:starters.map(p=>p.id),
  injured:players.filter(p=>p.injury>0).map(p=>p.id),
  names:Object.fromEntries(players.filter(p=>p.injury>0||(p.condition??100)<70).map(p=>[p.id,p.name])),
  tired:starters.filter(p=>(p.condition??100)<70).map(p=>p.id),
  squad:players.map(p=>p.id).sort().join(','),
  window:s.economy?.aiRecruitmentWindow??null,
  offers:(s.economy?.offers||[]).map(o=>({id:String(o.id),player:byId.get(o.playerId)?.name||''})),
  decisions:typeof CDReprise!=='undefined'?CDReprise.due(s):[],
  decisionNext:typeof CDReprise!=='undefined'?CDReprise.nextDecision(s):null,
  notes:typeof CDReprise!=='undefined'?CDReprise.notesSeen(s):[],
  notesNext:typeof CDReprise!=='undefined'?CDReprise.nextNotes(s):[],
  // Résumés des éléments des 7 derniers jours, lus seulement les jours où un élément arrive (arrêt hebdomadaire).
  notesBrief:typeof CDReprise!=='undefined'&&today&&(s.reprise?.notes||[]).some(id=>id.endsWith(':'+today))?CDReprise.notesBrief(s,new Date(Date.parse(today)-6*86400000).toISOString().slice(0,10),today):{},
  preseason:!!pre,
  imprevu:(()=>{try{return nativeSystems.domain('imprevus').arret(s);}catch(e){return null;}})(),
  dilemme:(()=>{try{return nativeSystems.domain('dilemmes').arret(s);}catch(e){return null;}})(),
  doublon:(()=>{try{const a=nativeSystems.domain('semaineDoublon').arret(s);return a?{raison:a.raison,cle:a.raison+':'+(a.fixtureId??a.playerIds.join(','))}:null;}catch(e){return null;}})(),
  courrier:(()=>{try{return nativeSystems.domain('clubMail').stops(s);}catch(e){return [];}})(),
  // Tout ce qui arrive en Réception ce jour (réglage d'arrêt \`courrier\`) : courrier du club et actualités. Un courrier « sansArret » (club-mail.json : lettre de départ d'un joueur suivi) y arrive sans retenir « Continuer ».
  boite:(()=>{try{return today?nativeSystems.domain('clubMail').recus(s,new Date(Date.parse(today)-86400000).toISOString().slice(0,10),60).filter(m=>!m.sansArret).map(m=>({id:m.id,sujet:m.sujet,type:m.type,expediteur:m.expediteur})):[];}catch(e){return [];}})(),
  actualites:(s.news||[]).slice(0,40).map(String),
  // Feuille de 23 impossible avec les seuls pros disponibles au prochain match (espoirs-match.cjs shortage), et dernier
  // avertissement donné (alerte-postes.cjs).
  court:world&&today?(()=>{try{const c=nativeSystems.domain('espoirsMatch').shortage(s),avis=c&&nativeSystems.domain('alertePostes').lire(s);return avis?{...c,avis}:c;}catch(e){return null;}})():null,
  // Effectif au 1er juillet (effectif-juillet.cjs, lecture seule) : nul hors des 6 semaines qui précèdent la bascule.
  juillet:world&&today?(()=>{try{return ${EJ.appelVM('s','today')};}catch(e){return null;}})():null,
  ...(world&&today?saison(s,today,fixtures,next,name,byId,players):{})};
 // Faits de la saison pour les arrêts informatifs (continuer-arrets.json) : lecture seule, calculés seulement les
 // jours où ils servent (veille, lendemain, mi-saison, fin de phase).
 function saison(s,today,fixtures,next,name,byId,players){
  const day=n=>new Date(Date.parse(today)+n*86400000).toISOString().slice(0,10),yesterday=day(-1),tomorrow=day(1);
  // Rencontre du club jouée : dans l'historique à la clôture de la semaine, dans S.live (terminée) avant.
  const hist=s.history||[],own=s.live&&s.live.finished&&Array.isArray(s.live.pair)?s.live:null;
  const resultOf=f=>hist.find(r=>r.fixtureId===f.id)||(own&&own.pair.includes(f.homeId)&&own.pair.includes(f.awayId)&&Array.isArray(own.score)?{pair:own.pair,score:own.score}:null);
  const lid=CDWorldCareer.leagueId(s);
  const standing=id=>{try{const r=CDWorldCareer.rows(s,id),i=r.findIndex(x=>x.clubId===s.club);return i<0?null:{rank:i+1,points:r[i].points,played:r[i].played,size:r.length};}catch(e){return null;}};
  const rankOf=(id,club)=>{try{const i=CDWorldCareer.rows(s,id).findIndex(x=>x.clubId===club);return i<0?null:i+1;}catch(e){return null;}};
  const form=club=>hist.filter(r=>Array.isArray(r.pair)&&r.pair.includes(club)).slice(-5).map(r=>{const i=r.pair.indexOf(club),a=r.score[i],b=r.score[1-i];return a>b?'V':a<b?'D':'N';}).join('');
  const out={round:s.round,season:s.season,leagueId:lid};
  const nf=next&&next.date===tomorrow?fixtures.find(f=>f.date===tomorrow):null;
  if(nf){
   const opp=nf.homeId===s.club?nf.awayId:nf.homeId,sheet=[...(s.lineup||[]),...(s.reserves||[])];
   // Classement seulement une fois la compétition lancée : avant la 1re journée, l'ordre est celui du départ.
   const ranked=nf.phase==='league'&&(standing(nf.competitionId)?.played||0)>0;
   out.veille={id:nf.id,opponent:name(opp),home:nf.homeId===s.club,competitionId:nf.competitionId,phase:nf.phase,
    sheet:sheet.length,sheetInjured:sheet.filter(id=>(byId.get(id)?.injury||0)>0).length,form:form(opp),
    rank:ranked?rankOf(nf.competitionId,opp):null,ownRank:ranked?rankOf(nf.competitionId,s.club):null};
  }
  const lf=fixtures.find(f=>f.date===yesterday),lr=lf?resultOf(lf):null;
  if(lr&&Array.isArray(lr.pair)){const i=lr.pair.indexOf(s.club);out.lendemain={id:lf.id,opponent:name(lr.pair[1-i]),home:i===0,us:lr.score[i],them:lr.score[1-i],injured:players.filter(p=>p.injury>0).length};}
  const league=fixtures.filter(f=>f.competitionId===lid&&f.phase==='league').sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0);
  const half=league.length>1?league[Math.ceil(league.length/2)-1]:null;
  if(half){out.halfDate=day(0)<=half.date?half.date:null;if(half.date===yesterday&&resultOf(half))out.miSaison={...(standing(lid)||{}),goal:s.clubs[s.club]?.goal||null,matches:league.length};}
  const phases={},w=s.worldMode;
  if(w.leagues?.[lid])phases[lid]={phase:w.leagues[lid].phase,champion:w.leagues[lid].champion!=null?name(w.leagues[lid].champion):null};
  for(const [id,cup]of Object.entries(w.europe||{}))if((cup.pools||[]).some(p=>p.includes(s.club)))phases[id]={phase:cup.phase,champion:cup.champion!=null?name(cup.champion):null};
  out.phases=phases;
  if(phases[lid]&&phases[lid].phase!=='league')out.standing=standing(lid);
  out.longInjured=players.filter(p=>p.injury>=MEDICAL_WEEKS).map(p=>p.id);
  out.injuryWeeks=Object.fromEntries(players.filter(p=>p.injury>=MEDICAL_WEEKS).map(p=>[p.id,p.injury]));
  const reports=s.manager?.reports||[];
  // Recherches « comme FM » (recherche-ciblee.cjs, S.rechercheFM) : leurs joueurs trouvés.
  out.missions=[...(s.manager?.missions||[]),...(s.rechercheFM?.recherches||[])].filter(m=>m.status==='done').map(m=>{const r=m.fm?m.fm.resultats:reports.filter(x=>x.mission===m.id);return {id:m.id,n:r.length,player:r[0]?.playerId!=null?String(r[0].playerId):null};});
  return out;
 }
})()`;

function options(payload = {}) {
  const stops = payload.stops ?? {};
  if (typeof stops !== 'object' || stops === null || Array.isArray(stops) || Object.keys(stops).some(k => !['messages', 'blessures', 'ignorer', 'flux', 'courrier', 'rythme', 'alerteVue', 'dejaLu'].includes(k)) || ['courrier', 'dejaLu'].some(k => stops[k] !== undefined && typeof stops[k] !== 'boolean'))
    throw Error('Réglages d’arrêt invalides.');
  // Alerte « Effectif au 1er juillet » réellement montrée au joueur (l'interface le confirme à l'appui suivant sur Continuer) : palier vu.
  if (stops.alerteVue !== undefined && !EJ.REGLES.paliers.includes(stops.alerteVue)) throw Error('Réglages d’arrêt invalides.');
  const rythme = stops.rythme ?? RYTHME_DEFAUT;
  if (!RYTHMES.includes(rythme)) throw Error('Rythme d’avancée inconnu.');
  const messages = stops.messages ?? 'importants', blessures = stops.blessures ?? 'titulaires';
  if (!MESSAGE_MODES.includes(messages) || !INJURY_MODES.includes(blessures) || (stops.flux !== undefined && typeof stops.flux !== 'string')) throw Error('Réglages d’arrêt invalides.');
  // Arrêts facultatifs ignorés (outils, essais, réglage avancé) : jamais un arrêt obligatoire.
  const ignorer = stops.ignorer ?? [];
  if (!Array.isArray(ignorer) || ignorer.length > 20 || ignorer.some(k => !STOPS[k] || STOPS[k].mandatory)) throw Error('Arrêt obligatoire ou inconnu : il ne peut pas être ignoré.');
  return reglagesRythme({ messages, blessures, ignorer: [...new Set(ignorer)], ...(stops.courrier === true ? { courrier: true } : {}), ...(stops.alerteVue !== undefined ? { alerteVue: stops.alerteVue } : {}), ...(stops.dejaLu === true ? { dejaLu: true } : {}) }, rythme);
}
// Rythme d'avancée appliqué aux réglages d'arrêt. Équilibré : tels quels (aucune clé en plus : même résultat qu'avant
// le réglage). Express : tous les arrêts facultatifs ignorés (le courrier à réponse reste, voir informatifs) et plus
// d'arrêt « un courrier est arrivé ». Complet : blessures et messages au plus large.
function reglagesRythme(base, rythme) {
  if (rythme === 'equilibre') return base;
  const r = ARRETS.rythmes[rythme];
  if (rythme === 'express') {
    const gardes = new Set(r.garde || []);
    const { courrier, ...reste } = base;
    return { ...reste, rythme, ignorer: [...new Set([...base.ignorer, ...Object.keys(STOPS).filter(k => !STOPS[k].mandatory && !gardes.has(k))])] };
  }
  return { ...base, rythme, messages: r.messages ?? base.messages, blessures: r.blessures ?? base.blessures };
}

function validate(payload) {
  if (typeof payload !== 'object' || payload === null || Array.isArray(payload)) throw Error('Paramètres d’avance invalides.');
  const allowed = ['fromDate', 'maxDays', 'budgetMs', 'partial', 'stop', 'stops'];
  if (Object.keys(payload).some(k => !allowed.includes(k))) throw Error('Paramètres d’avance invalides.');
  if (typeof payload.fromDate !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(payload.fromDate)) throw Error('Date de départ invalide.');
  const maxDays = payload.maxDays ?? MAX_DAYS;
  if (!Number.isSafeInteger(maxDays) || maxDays < 1 || maxDays > MAX_DAYS) throw Error('Nombre de jours invalide (1 à ' + MAX_DAYS + ').');
  const budgetMs = payload.budgetMs ?? 0;
  if (!Number.isFinite(budgetMs) || budgetMs < 0 || budgetMs > 60000) throw Error('Budget de temps invalide.');
  for (const k of ['partial', 'stop']) if (payload[k] !== undefined && typeof payload[k] !== 'boolean') throw Error('Paramètres d’avance invalides.');
  return { fromDate: payload.fromDate, maxDays, budgetMs, partial: payload.partial === true, stop: payload.stop === true, ...options(payload) };
}

const routine = title => ROUTINE.some(r => r.test(title));
const noteDate = id => String(id).split(':')[1] || '';
const plusDays = (iso, n) => new Date(Date.parse(iso) + n * 86400000).toISOString().slice(0, 10);
// Éléments « À noter » de la préparation (décision de Léo, 18/11/2026) : un seul arrêt par semaine qui résume tout.
// Chaque courrier arrive en Réception le jour où il se produit, sans arrêter l'avance. Les éléments sont regroupés
// en semaines glissantes : une semaine commence au premier élément pas encore résumé et couvre 7 jours ; l'arrêt
// tombe le jour de son dernier élément et les cite tous. Les décisions restent des arrêts à part.
function noteWeeks(seen, next) {
  const dates = [...new Set([...(seen || []).map(noteDate), ...(next || []).map(n => n.date)])].filter(Boolean).sort();
  const weeks = [];
  for (const d of dates) { const w = weeks[weeks.length - 1]; if (w && d < plusDays(w.from, 7)) w.to = d; else weeks.push({ from: d, to: d }); }
  return weeks;
}
function noteDigest(before, after) {
  const fresh = added(before.notes || [], after.notes || []);
  if (!fresh.length || !after.today) return false;
  const week = noteWeeks(after.notes, after.notesNext).find(w => w.to === after.today);
  if (!week) return false;
  const ids = (after.notes || []).filter(id => noteDate(id) >= week.from && noteDate(id) <= week.to)
    .sort((a, b) => noteDate(a) < noteDate(b) ? -1 : noteDate(a) > noteDate(b) ? 1 : 0);
  const items = ids.map(id => after.notesBrief?.[id] || NOTE_LABELS[id.split(':')[0]] || 'élément de préparation');
  return items.length ? 'Ta semaine de préparation : ' + items.join(' · ') + '.' : false;
}
// Arrêt hebdomadaire prévu : fin de la prochaine semaine d'éléments.
function nextDigest(seen, notesNext, today) {
  const week = noteWeeks(seen, notesNext).find(w => w.to > today);
  if (!week) return null;
  const kinds = (notesNext || []).filter(n => n.date >= week.from && n.date <= week.to).map(n => NOTE_LABELS[n.kind] || 'élément de préparation');
  return { date: week.to, detail: [...new Set(kinds)].join(', ') };
}
// Décisions de la préparation attendues (clés de reprise.cjs) : motif d'arrêt ou de refus, vu du manager.
const DECISION_TEXT = { amicaux: 'le programme des matchs amicaux', stage: 'l’orientation du stage de préparation' };
function decisionText(keys) {
  const what = (keys || []).map(k => DECISION_TEXT[k] || 'une décision de préparation');
  if (!what.length) return '';
  return 'Gabi attend ' + what.join(' et ') + ' : choisis dans « La reprise » ou confie-' + (what.length > 1 ? 'les' : 'la') + '-lui.';
}
const added = (before, after) => after.filter(id => !before.includes(id));
const shortDate = iso => { const [y, m, d] = iso.split('-'); return d + '/' + m; };

// Règle d'arrêt après un jour : premier événement trouvé, dans l'ordre de priorité (obligatoires d'abord). Un arrêt
// facultatif listé dans `settings.ignorer` est sauté. `repriseDate` : jour de reprise de l'entraînement du club.
function detect(before, after, settings, repriseDate = null) {
  if (!after) return { kind: 'blocage', label: STOPS.blocage.label, detail: 'Aucune carrière.' };
  const ignored = new Set(settings.ignorer || []);
  const checks = [
    ['imprevu', () => after.imprevu && after.imprevu.id !== before.imprevu?.id && after.imprevu.detail],
    ['dilemme', () => after.dilemme && after.dilemme.id !== before.dilemme?.id && after.dilemme.detail],
    ['match', () => after.matchReady && (after.feuille?.complete === false
      ? 'Feuille ' + after.feuille.compte + '/' + after.feuille.requis
      : after.next ? 'Rencontre contre ' + after.next.opponent + ' aujourd’hui.' : 'Rencontre prévue aujourd’hui.')],
    ['rendez_vous', () => after.meeting && !after.meeting.completed && (({ press: 'Conférence de presse', medical: 'Point médical', board: 'Rendez-vous avec la direction' })[after.meeting.kind] || 'Rendez-vous du club')],
    ['decision', () => added(before.decisions || [], after.decisions || []).length && decisionText(after.decisions)],
    ['conference', () => after.press && 'La presse t’attend avant de continuer.'],
    ['conversation', () => (after.sceneActive || added(before.sceneIds, after.sceneIds).length) && 'Une demande d’entretien t’attend en Réception.'],
    ['doublon', () => after.doublon && after.doublon.cle !== before.doublon?.cle && (after.doublon.raison === 'retour' ? 'Un international rentre blessé.' : 'Des titulaires partent en sélection.')],
    ['calendrier', () => after.fixtures !== before.fixtures && 'Une rencontre du club a été ajoutée ou déplacée.'],
    ['blocage', () => (after.ended || after.live || !after.canAdvance) && (after.ended ? 'La saison est terminée.' : 'Le moteur n’autorise pas le jour suivant.')],
    ['invitation', () => added(before.pressIds, after.pressIds).length && 'Une invitation de presse est arrivée en Réception.'],
    ['international', () => { const intl = added(before.national, after.national); return intl.length && (after.nationalTitles[intl[0]] || 'Un courrier international est arrivé.'); }],
    ['blessure', () => {
      const pool = settings.blessures === 'effectif' ? null : new Set(after.starters);
      const hurt = added(before.injured, after.injured).filter(id => !pool || pool.has(id));
      return hurt.length && (after.names[hurt[0]] || 'Un joueur') + (hurt.length > 1 ? ' et ' + (hurt.length - 1) + ' autre' + (hurt.length > 2 ? 's' : '') : '') + (hurt.length > 1 ? ' blessés' : ' blessé') + (pool ? ' (titulaire' + (hurt.length > 1 ? 's' : '') + ').' : '.');
    }],
    ['retour', () => {
      if (settings.rythme !== 'complet') return false;
      const club = new Set(String(after.squad || '').split(','));
      const back = (before.injured || []).filter(id => !(after.injured || []).includes(id) && club.has(String(id)));
      return back.length && (before.names?.[back[0]] || 'Un joueur') + (back.length > 1 ? ' et ' + (back.length - 1) + ' autre' + (back.length > 2 ? 's' : '') + ' sont de retour' : ' est de retour') + ' de blessure.';
    }],
    ['effectif', () => after.squad !== before.squad && 'Un joueur est arrivé ou a quitté le club.'],
    ['marche', () => after.window !== before.window && after.window !== null && 'Les clubs ont bougé sur le marché des transferts.'],
    ['offre', () => { const known = new Set((before.offers || []).map(o => o.id)), fresh = (after.offers || []).filter(o => !known.has(o.id));
      return fresh.length && (fresh.length > 1 ? fresh.length + ' offres reçues pour tes joueurs.' : 'Offre reçue pour ' + (fresh[0].player || 'un de tes joueurs') + '.'); }],
    ['fatigue', () => {
      const tired = added(before.tired, after.tired);
      if (!tired.length || !after.next) return false;
      const days = Math.round((Date.parse(after.next.date) - Date.parse(after.today)) / 86400000);
      return days >= 0 && (days <= 7 || settings.rythme === 'complet') && (after.names[tired[0]] || 'Un titulaire') + ' est sous 70 % de condition avant le match du ' + shortDate(after.next.date) + '.';
    }],
    ['a_noter', () => noteDigest(before, after)],
    ['reprise', () => !after.sansClub && repriseDate && after.today === repriseDate && before.today !== repriseDate && 'Le groupe reprend l’entraînement aujourd’hui.'],
    ['ouverture', () => before.preseason && !after.preseason && 'Le calendrier de la saison est ouvert.'],
    ['message', () => {
      if (settings.messages === 'aucun' || !(after.serial > before.serial)) return false;
      const fresh = after.inbox.filter(m => m.n > before.serial && (settings.messages === 'tous' || !routine(m.title)));
      return fresh.length && (fresh[fresh.length - 1].title || 'Nouveau message en Réception.');
    }],
  ];
  for (const [kind, check] of checks) {
    if (ignored.has(kind) && !STOPS[kind].mandatory) continue;
    const detail = check();
    if (detail) return { kind, label: STOPS[kind].label, detail, ...(kind === 'rendez_vous' ? { meeting: after.meeting.kind } : {}), ...(kind === 'imprevu' ? { heure: after.imprevu.heure } : {}),
      ...(kind === 'match' && after.feuille?.complete === false ? { ecran: 'Composition' } : {}) };
  }
  return null;
}

// ------------------------------------------------------------------ arrêts informatifs de la saison
// Façon Football Manager : « Continuer » s'arrête aussi sur des moments sans décision, plusieurs fois le même jour
// si besoin. Tout vient de la lecture des signaux de la veille et du jour (aucune écriture : l'avance reste
// exactement N « Jour suivant ») ; chaque élément n'apparaît qu'au passage du jour où il se produit.
const TYPES = ARRETS.types;
const ordinal = n => n + (n === 1 ? 're' : 'e');
const phaseLabel = p => ARRETS.phases[p] || p;
const competitionLabel = (id, after) => ARRETS.competitions[id] || (id === after.leagueId ? 'Championnat' : id);
const pts = st => st && st.rank ? ordinal(st.rank) + (st.size ? ' sur ' + st.size : '') + ' (' + st.points + ' pts, ' + st.played + ' matchs)' : null;

// Lettres du conseil au manager (avertissement, ultimatum, renvoi) : elles arrêtent « Continuer » dans tous les rythmes, même
// quand elles n'attendent pas de réponse (24/12/2026). Celles qui en attendent une sont déjà dans `after.courrier`.
const TOUJOURS_VUS = new Set(ARRETS.toujoursVus.types);
function lettresDuConseil(before, after) {
  const vues = new Set([...(before.boite || []), ...(after.courrier || [])].map(m => m.id));
  return (after.boite || []).filter(m => TOUJOURS_VUS.has(m.type) && !vues.has(m.id))
    .map(m => ({ type: 'courrier', key: 'courrier:' + m.id, label: TYPES.courrier.label, detail: (m.expediteur ? m.expediteur + ' : ' : '') + m.sujet, nature: 'info', mail: m.id, priorite: 0 }));
}
// Éléments informatifs apparus entre `before` et `after` (tous les types, toujours actifs), triés par priorité :
// [{type, key, label, detail, nature}]. Vide si l'arrêt « info » est ignoré.
function informatifs(before, after, settings = {}) {
  if (!before || !after || !after.today || before.today === after.today) return [];
  const conseil = lettresDuConseil(before, after);
  // Express : « info » est ignoré avec tous les facultatifs, mais un courrier qui attend une réponse arrête toujours.
  if ((settings.ignorer || []).includes('info') && settings.rythme !== 'express') return conseil;
  const allowed = new Set(Object.keys(TYPES)), out = [];
  const push = (type, key, detail, extra = {}) => { if (allowed.has(type) && detail) out.push({ type, key: type + ':' + key, label: TYPES[type].label, detail, nature: 'info', ...extra }); };
  const v = after.veille;
  // Veille de la 1re journée déjà annoncée par la préparation (reprise.cjs, « À noter ») : pas en double.
  const preVeille = (after.notes || []).includes('veille:' + after.today);
  if (v && !preVeille && (!before.veille || before.veille.id !== v.id)) {
    const where = v.home ? 'réception de ' + v.opponent : 'déplacement à ' + v.opponent;
    const sheet = v.sheet >= 23 ? 'feuille de match complète (23)' : 'feuille de match à compléter (' + v.sheet + '/23)';
    const hurt = v.sheetInjured ? ', ' + v.sheetInjured + ' blessé' + (v.sheetInjured > 1 ? 's' : '') + ' à remplacer' : '';
    const rapport = [v.rank ? v.opponent + ' ' + ordinal(v.rank) + (v.ownRank ? ', nous ' + ordinal(v.ownRank) : '') : null, v.form ? 'forme ' + v.form.split('').join('-') : null].filter(Boolean).join(', ');
    push('veille', v.id, 'Demain, ' + where + ' : ' + sheet + hurt + '.' + (rapport ? ' Adversaire : ' + rapport + '.' : ''));
  }
  // Effectif trop juste (décision de Léo du 19/11/2026 : plus de plancher de 40 pour le club joué) : alerte dans les jours qui
  // précèdent la rencontre quand la liste des postes sans personne change, puis la veille (décision de Léo du 30/12/2026 ; ce
  // qui a déjà été dit est retenu par la carrière, alerte-postes.cjs). Sans cette mémoire : une fois par match et par manque.
  const ck = courtKey(after);
  const avis = after.court?.avis;
  if (ck && ((avis ? avis.date === after.today : ck !== courtKey(before)) || courtDays(after) === 1)) push('effectif_court', ck, courtText(after));
  // Effectif au 1er juillet : due tant qu'un palier échu (6 puis 2 semaines avant) n'a pas été vu (marque écrite par le worker
  // quand l'arrêt est montré), seulement s'il y a un trou à un poste. Un autre arrêt le même jour, une partie rouverte ou un
  // « +1 j » ne la font pas perdre ; une fois montrée elle ne revient pas.
  const palier = after.juillet ? EJ.du(after.juillet) : null;
  if (palier !== null) {
    const projection = EJ.projeter(after.juillet);
    if (projection.trous > 0) push('effectif_juillet', after.season + ':' + palier, projection.total.aujourdhui + ' → ' + projection.total.juillet + ' joueurs', { projection, palier });
  }
  const l = after.lendemain;
  if (l && (!before.lendemain || before.lendemain.id !== l.id)) {
    const issue = l.us > l.them ? 'Victoire' : l.us < l.them ? 'Défaite' : 'Match nul';
    push('lendemain', l.id, issue + ' ' + l.us + '-' + l.them + (l.home ? ' contre ' : ' à ') + l.opponent + '. Infirmerie : ' + (l.injured ? l.injured + ' indisponible' + (l.injured > 1 ? 's' : '') : 'aucun indisponible') + '.');
  }
  const longs = added(before.longInjured || [], after.longInjured || []);
  if (longs.length) {
    const who = longs.map(id => (after.names?.[id] || 'Un joueur') + ' (' + (after.injuryWeeks?.[id] || '?') + ' sem.)');
    push('medical', longs.join(','), 'Absence longue : ' + who.slice(0, 3).join(', ') + (who.length > 3 ? ' et ' + (who.length - 3) + ' autres' : '') + '. Le staff médical détaille le protocole.');
  }
  for (const [id, now] of Object.entries(after.phases || {})) {
    const old = before.phases?.[id];
    if (!old || old.phase === now.phase) continue;
    const comp = competitionLabel(id, after);
    const own = id === after.leagueId && old.phase === 'league' ? pts(after.standing) : null;
    const suite = now.phase === 'ended' ? (now.champion ? now.champion + ' remporte le titre.' : 'Compétition terminée.') : 'Suite : ' + phaseLabel(now.phase) + '.';
    push('fin_phase', id + ':' + old.phase, comp + ' : fin de phase (' + phaseLabel(old.phase) + ')' + (own ? ', nous terminons ' + own : '') + '. ' + suite);
  }
  const m = after.miSaison;
  if (m && !before.miSaison) push('mi_saison', String(after.season), 'Mi-saison : ' + (pts(m) || 'classement en cours') + (m.goal ? '. Objectif de la direction : ' + m.goal.charAt(0).toLowerCase() + m.goal.slice(1) : '') + '.');
  const mercato = TYPES.mercato;
  if (mercato && after.round !== before.round && Number.isInteger(after.round)) {
    const ahead = mercato.semainesAvant ?? 1;
    if ((mercato.semaines || []).includes(after.round + ahead)) push('mercato', after.season + ':' + (after.round + ahead), 'Les clubs bougent sur le marché dans ' + (ahead > 1 ? ahead + ' semaines' : 'une semaine') + ' : derniers jours pour boucler tes dossiers dans Recrutement.');
  }
  const known = new Set((before.missions || []).map(x => x.id));
  for (const x of (after.missions || []).filter(x => !known.has(x.id)))
    push('recruteur', x.id, x.n ? x.n + ' profil' + (x.n > 1 ? 's' : '') + ' proposé' + (x.n > 1 ? 's' : '') + ' par ton recruteur, à comparer dans Recrutement.' : 'Mission terminée : aucun profil ne correspond à tous les critères.', x.player ? { joueur: x.player } : {});
  // Courrier du club du jour (club-mail.cjs), avec sa nature : « action » (réponse attendue), « info », « routine ».
  const lus = new Set((before.courrier || []).map(x => x.id));
  for (const c of (after.courrier || []).filter(x => !lus.has(x.id)))
    push('courrier', c.id, c.expediteur + ' : ' + c.sujet, { mail: c.id, nature: NATURES.includes(c.nature) ? c.nature : 'action', priorite: c.priorite, ...(c.joueur ? { joueur: c.joueur } : {}) });
  return [...out.filter(i => settings.rythme !== 'express' || (i.type === 'courrier' && i.nature === 'action')), ...conseil]
    .sort((a, b) => rangItem(a) - rangItem(b) || (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
}
// Manque d'effectif pour la feuille de 23 : clé (rencontre + places) tant que la rencontre est dans la fenêtre
// d'alerte (continuer-arrets.json, effectif_court.joursAvant), sinon null.
// Le manque est rappelé la veille même s'il était déjà connu (« au plus tard la veille »).
function courtDays(sig) {
  const c = sig?.court;
  return c && c.date && sig.today ? Math.round((Date.parse(c.date) - Date.parse(sig.today)) / 86400000) : null;
}
function courtKey(sig) {
  const c = sig?.court;
  if (!c || !Array.isArray(c.slots) || !c.slots.length || !c.date || !sig.today) return null;
  const days = courtDays(sig);
  const window = Number(TYPES.effectif_court?.joursAvant) || 7;
  return days >= 0 && days <= window ? (c.fixtureId || c.date) + ':' + c.slots.map(x => x.slot).join('-') : null;
}
// Texte côté manager : postes à couvrir, puis ce qui se passera le jour du match.
function courtText(sig) {
  const c = sig.court, n = c.slots.length;
  // Un même poste peut manquer deux fois (titulaire et remplaçant portent le même numéro de poste) : regroupé.
  const groupes = [];
  for (const x of c.slots) { const label = String(x.label).toLowerCase(), g = groupes.find(y => y.label === label); if (g) g.n++; else groupes.push({ label, number: x.number, n: 1 }); }
  const postes = groupes.map(g => g.n > 1 ? g.n + ' places de ' + g.label : 'la place de ' + g.label + ' (n°' + g.number + ')');
  const liste = postes.length > 1 ? postes.slice(0, -1).join(', ') + ' et ' + postes[postes.length - 1] : postes[0];
  const match = (sig.next && sig.next.date === c.date ? 'le match contre ' + sig.next.opponent : 'le prochain match') + ' du ' + shortDate(c.date);
  // Le titre de l'arrêt dit déjà « Effectif trop juste » : le détail commence par le match.
  const veille = courtDays(sig) === 1, avis = c.avis;
  return ALERTE_POSTES.texte({ match, liste, places: n, postes: groupes.length, jeunes: c.youth, veille, rang: avis ? (veille ? avis.v : avis.c) - 1 : 0 });
}
const NATURES = ['action', 'info', 'routine'];
// Ordre dans la journée : courriers à réponse, puis informations (moments de la saison et courriers d'info, par
// priorité du type), puis routine. Un courrier garde sa priorité propre (club-mail.json) dans sa nature.
const prio = item => item.type === 'courrier' && Number.isFinite(item.priorite) ? item.priorite : TYPES[item.type].priorite;
const rangItem = item => ({ action: 0, info: 1, routine: 2 })[item.nature || 'info'] * 1000 + Math.min(999, prio(item));

// Écran utile ouvert par l'interface sur cet arrêt (continuer-arrets.json, « ecran ») ; mail ou joueur concerné.
const infoStop = item => ({ kind: 'info', label: item.label, detail: item.detail, type: item.type, nature: item.nature || 'info',
  ...(item.projection ? { projection: item.projection, palier: item.palier } : {}),
  ...(TYPES[item.type]?.ecran ? { ecran: TYPES[item.type].ecran } : {}), ...(item.mail ? { mail: item.mail } : {}), ...(item.joueur ? { joueur: item.joueur } : {}) });
// Arrêt d'info du jour (décision de Léo, 18/11/2026) : un seul, qui range tous les éléments sans réponse attendue —
// moments de la saison (veille, lendemain, rapport médical…), courriers d'info et de routine. Le plus important est
// en tête (libellé, détail) ; s'il range du courrier d'info, la Réception s'ouvre sur le plus important (`mails` :
// tous les courriers rangés, dans l'ordre). De la routine seule n'arrête jamais l'avance.
function arretInfo(items) {
  const lead = items.find(i => i.nature !== 'routine');
  if (!lead) return null;
  const ordre = [lead, ...items.filter(i => i !== lead)];
  if (ordre.length === 1) return infoStop(lead);
  const mails = ordre.filter(i => i.mail).map(i => i.mail);
  const plusieurs = ordre.filter(i => i.nature !== 'routine').length > 1;
  // Détail qui se présente déjà (« Mi-saison : 13e sur 14… ») : pas de libellé en double (« Mi-saison : Mi-saison : », 28/11).
  const ligne = i => i.type === 'courrier' || i.detail.toLowerCase().startsWith(i.label.toLowerCase()) ? i.detail : i.label + ' : ' + i.detail;
  // Le groupe contient un autre moment que le courrier et le bilan du match : il garde son arrêt même tout lu.
  const autres = items.some(i => i.type !== 'courrier' && i.type !== 'lendemain');
  return { kind: 'info', ...(autres ? { autres } : {}), label: lead.label, detail: [lead.detail, ...ordre.slice(1).map(ligne)].join(' · '), type: plusieurs ? 'groupe' : lead.type, nature: 'info',
    // Courrier d'info rangé (ou rien d'autre où aller) : la Réception sur le plus important ; sinon l'écran du plus
    // important (veille : la composition), la routine restant lisible en Réception.
    ...(mails.length && (lead.mail || ordre.some(i => i.mail && i.nature !== 'routine') || !TYPES[lead.type]?.ecran) ? { ecran: 'Réception', mail: mails[0] }
      : TYPES[lead.type]?.ecran ? { ecran: TYPES[lead.type].ecran, ...(lead.joueur ? { joueur: lead.joueur } : {}) } : {}),
    ...(mails.length ? { mails } : {}), elements: ordre.length };
}
// Premier courrier arrivé en Réception entre `before` et `after` (son objet ou son texte), null sinon.
function arrivee(before, after) {
  const connus = new Set((before?.boite || []).map(m => m.id));
  const club = (after?.boite || []).find(m => !connus.has(m.id));
  if (club) return String(club.sujet || '');
  const restants = new Map();
  for (const t of before?.actualites || []) restants.set(t, (restants.get(t) || 0) + 1);
  for (const t of after?.actualites || []) {
    const n = restants.get(t) || 0;
    if (!n) return t;
    restants.set(t, n - 1);
  }
  for (const [champ, titres] of [['national', after?.nationalTitles], ['pressIds'], ['sceneIds']]) {
    const neufs = added(before?.[champ] || [], after?.[champ] || []);
    if (neufs.length) return String(titres?.[neufs[0]] || '');
  }
  return null;
}
// Sélectionneur sans club (23/12/2026) : seuls sa sélection et le calendrier de la saison l'arrêtent. Les affaires du club
// de fond (entretien, jeunes, marché, match déplacé, offres, arrivées et départs, infirmerie, courrier) se règlent seules :
// retirées du signal. Lecture seule : l'avance reste la même suite de « Jour suivant », rien à marquer au journal.
// Restent : jour de match, courrier de la sélection, ouverture et fin de saison, et tout ce que le moteur exige encore.
const CLUB_MUET = Object.freeze({ sceneActive: null, sceneIds: [], pressIds: [], serial: 0, inbox: [], fixtures: '', next: null, amical: null,
  starters: [], injured: [], names: {}, tired: [], squad: '', window: null, offers: [], notes: [], notesNext: [], notesBrief: {},
  doublon: null, courrier: [], boite: [], actualites: [], court: null, juillet: null, veille: null, lendemain: null, miSaison: null,
  halfDate: null, round: null, phases: {}, longInjured: [], missions: [] });
// Lettres du conseil et des clubs au manager sans club (renvoi-manager.cjs) : les siennes, elles l'arrêtent encore.
const pourLeManager = signal => signal?.sansClub ? { ...signal, ...CLUB_MUET, courrier: (signal.courrier || []).filter(c => String(c.type).startsWith('renvoi_')), boite: (signal.boite || []).filter(c => TOUJOURS_VUS.has(c.type)) } : signal;

// Arrêts du jour : l'arrêt principal (detect), puis l'arrêt d'info du jour (un seul), puis un arrêt par courrier qui
// attend une réponse (agent, joueur qui veut parler, contrat, décision…). Rend {stop, queue} : `queue` = arrêts
// suivants du même jour, montrés à chaque nouvel appui sur Continuer sans avancer (worker.cjs).
function arrets(before, after, settings, repriseDate = null) {
  // Renvoyé ou en poste depuis la veille (renvoi-manager.cjs) : les deux jours ne parlent pas du même club. Sans cela, le changement
  // passait pour « Une rencontre du club a été ajoutée ou déplacée » (24/12/2026).
  const enPoste = !!before && !!after && before.sansClub === true && !after.sansClub;
  if (enPoste) before = { ...after, today: before.today, national: before.national };
  else if (before && after?.sansClub && !before.sansClub) before = pourLeManager({ ...before, sansClub: true });
  const primary = detect(before, after, settings, repriseDate);
  if (primary && primary.kind === 'blocage' && !after) return { stop: primary, queue: [] };
  const items = informatifs(before, after, settings);
  // L'effectif au 1er juillet a son arrêt à part (fenêtre dédiée), jamais rangé dans l'arrêt d'info du jour.
  const juillet = items.filter(i => i.type === 'effectif_juillet').map(infoStop);
  const info = arretInfo(items.filter(i => i.nature !== 'action' && i.type !== 'effectif_juillet'));
  const actions = items.filter(i => i.nature === 'action').map(infoStop);
  const poste = enPoste ? [{ kind: 'info', label: 'Prise de poste', detail: after.clubNom ? 'Tu prends en charge ' + after.clubNom + '.' : 'Tu prends en charge ton nouveau club.', type: 'prise_de_poste', nature: 'info', ecran: 'Bureau' }] : [];
  const all = [...(primary ? [primary] : []), ...poste, ...juillet, ...(info ? [info] : []), ...actions];
  // Règle du courrier du jeu : un jour qui apporte du courrier ne se passe pas, même sans autre raison de s'arrêter.
  if (!all.length && settings.courrier) {
    const titre = arrivee(before, after);
    if (titre !== null) all.push({ kind: 'message', label: STOPS.message.label, detail: titre || 'Nouveau message en Réception.' });
  }
  // Rythme Complet : chaque message du jour a son arrêt (Équilibré n'en montre qu'un, le dernier arrivé) ; les autres
  // suivent le même jour, sans avancer (file des arrêts du jour).
  if (settings.rythme === 'complet' && after && before && after.serial > before.serial) {
    const fresh = (after.inbox || []).filter(m => m.n > before.serial);
    // Celui que montre déjà l'arrêt principal (detect : le dernier de la liste) n'est pas répété.
    const montres = primary && primary.kind === 'message' ? fresh.slice(-1) : [];
    for (const m of [...fresh].sort((a, b) => a.n - b.n)) if (!montres.includes(m)) all.push({ kind: 'message', label: STOPS.message.label, detail: m.title || 'Nouveau message en Réception.' });
  }
  return { stop: all[0] || null, queue: all.slice(1) };
}

// File des arrêts du jour à l'appui suivant. Rythme Complet : la règle du courrier fait lire chaque message avant de repartir ; quand
// l'interface confirme que tout est lu (`dejaLu`), ces messages ont eu leur arrêt et ne reviennent pas sur place (30/12/2026). Le
// reste (veille, rapport médical, courrier à réponse…) garde le sien.
// Équilibré (aucune clé rythme), tout lu et tranché (décision de Léo, 31/12/2026) : quittent aussi la file les arrêts qui ne feraient que
// changer d'écran : une lettre déjà lue, le bilan du match, leur groupe. Un moment qui mène ailleurs (veille, rapport médical…) reste.
const ecranSeul = s => s.kind === 'message' || s.kind === 'info' && !s.autres && (s.type === 'lendemain' || s.ecran === 'Réception' && !!s.mail);
const fileRestante = (stops, settings) => settings.dejaLu !== true ? stops : stops.filter(s => settings.rythme === 'complet' ? s.kind !== 'message' : !ecranSeul(s));

// Prochain arrêt PRÉVISIBLE depuis l'état du jour (pour le panneau « Continuer ») : le premier de la rencontre du
// club (jour de match), de la reprise de l'entraînement et d'un rendez-vous déjà en file (le jour suivant).
// Les arrêts imprévisibles (blessure, courrier, message) ne comptent pas : ils interrompent sans prévenir.
// Rend {kind, date, opponent|detail} ou null.
function plan(after, repriseDate = null, ignorer = []) {
  if (!after || !after.today) return null;
  const candidates = [], ign = Array.isArray(ignorer) ? ignorer : [];
  // Arrêts informatifs prévisibles de la saison : veille du prochain match, lendemain du match de mi-saison.
  if (!ign.includes('info')) {
    const types = new Set(Object.keys(TYPES)), shift = (iso, n) => new Date(Date.parse(iso) + n * 86400000).toISOString().slice(0, 10);
    const eve = after.next ? shift(after.next.date, -1) : null;
    const preVeille = (after.notesNext || []).some(n => n.kind === 'veille' && n.date === eve);
    if (types.has('veille') && eve && eve > after.today && !preVeille) candidates.push({ kind: 'info', date: eve, detail: 'veille du match contre ' + after.next.opponent });
    if (types.has('mi_saison') && after.halfDate) { const d = shift(after.halfDate, 1); if (d > after.today) candidates.push({ kind: 'info', date: d, detail: 'mi-saison' }); }
  }
  if (after.next && after.next.date >= after.today) candidates.push({ kind: 'match', date: after.next.date, opponent: after.next.opponent });
  if (after.amical && after.amical.date > after.today) candidates.push({ kind: 'match', date: after.amical.date, opponent: after.amical.opponent });
  // Une décision due le jour de la reprise passe avant elle (tri stable).
  if (after.decisionNext && after.decisionNext.date > after.today) candidates.push({ kind: 'decision', date: after.decisionNext.date, detail: after.decisionNext.detail });
  const note = ign.includes('a_noter') ? null : nextDigest(after.notes, after.notesNext, after.today);
  if (note) candidates.push({ kind: 'a_noter', date: note.date, detail: note.detail });
  if (!after.sansClub && repriseDate && repriseDate > after.today && !ign.includes('reprise')) candidates.push({ kind: 'reprise', date: repriseDate });
  if (after.meeting && !after.meeting.completed) {
    const label = ({ press: 'Conférence de presse', medical: 'Point médical', board: 'Rendez-vous avec la direction' })[after.meeting.kind] || 'Rendez-vous du club';
    candidates.push({ kind: 'rendez_vous', date: new Date(Date.parse(after.today) + 86400000).toISOString().slice(0, 10), detail: label });
  }
  candidates.sort((a, b) => (a.date < b.date ? -1 : a.date > b.date ? 1 : 0));
  return candidates[0] || null;
}

module.exports = { fileRestante, RYTHMES, RYTHME_DEFAUT, arrivee, plan, pourLeManager, arretInfo, STOPS, MAX_DAYS, MESSAGE_MODES, INJURY_MODES, ARRETS, SIGNAL_SOURCE, validate, detect, informatifs, arrets, routine, decisionText };
