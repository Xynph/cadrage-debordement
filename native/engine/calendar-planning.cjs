'use strict';

const DAY = 86400000;
const activation = [0,'speed','Activation'];
const recovery = [2,'recovery','Récupération'];
const scrum = [-4,'team','Ateliers par poste','Mêlée','Lancements'];
const lineout = [-3,'team','Ateliers par poste','Touche','Jeu de ligne'];
const programmes = {
 standard:{label:'Semaine standard', slots:[
  [-5,'strength','Force'],scrum,[-3,'video','Vidéo'],[-3,'kicking','Jeu au pied'],
  [-2,'skills','Plaquage'],[-1,'tactics','Mise en place'],activation,recovery
 ]},
 away:{label:'Long déplacement',slots:[
  [-5,'strength','Puissance'],[-4,'video','Analyse adverse'],lineout,
  [-2,'tactics','Transitions'],[-1,'skills','Passes légères'],activation,recovery
 ]},
 congested:{label:'Matchs rapprochés',slots:[
  [-2,'tactics','Mise en place légère'],[-1,'video','Vidéo'],activation,[1,'recovery','Récupération']
 ]},
 break:{label:'Reprise après la trêve',slots:[
  [-10,'recovery','Mobilité'],[-8,'strength','Reprise physique'],[-6,'speed','Vitesse'],
  scrum,[-2,'skills','Passes et appuis'],[-1,'tactics','Mise en place'],activation,recovery
 ]}
};
const kinds = new Set(['team','strength','speed','tactics','skills','recovery','video','kicking']);
// Séances au choix pour remplacer UNE séance d'un jour (idée FM27 n° 25, 23/11/2026) : chaque séance distincte des
// semaines types et des blocs d'entraînement (famille + nom), sans les groupes avants / arrières des ateliers.
const REGULAR = [[0,'strength','Force'],[2,'team','Ateliers par poste','Conquête','Circulation'],[4,'skills','Passes et appuis']];
const OPTIONS_GENERIQUES = [...new Map([...Object.values(programmes).flatMap(({slots})=>slots),...REGULAR]
 .map(([,kind,label])=>[kind+'|'+label,Object.freeze({kind,label})])).values()];
// L’atelier existant des avants en déplacement, proposé comme choix explicite sur un créneau.
const ATELIER_TOUCHE = Object.freeze({kind:lineout[1],label:'Atelier touche',forwards:lineout[3],backs:lineout[4]});
const CATALOGUE = Object.freeze([...OPTIONS_GENERIQUES, ATELIER_TOUCHE]);
// Camp de chaque séance (calendrier à deux lignes AVANTS / TROIS-QUARTS, 08/12/2026). « avants » / « arrieres » : ne se
// pose que sur sa ligne et n'agit que sur ce camp ; « deux » (un atelier par camp) et « collectif » (toute séance absente
// de la table) occupent les deux lignes. Nouvelle séance : l'ajouter au catalogue, ici, et son groupe de qualités dans
// entrainement-cible.cjs. Règles appliquées aux seules semaines posées avec les commandes de camp (state.weeks) : les
// autres semaines gardent exactement l'ancienne simulation.
const CAMPS_SEANCES = Object.freeze({
 'team|Atelier touche':'avants',
 'kicking|Jeu au pied':'arrieres',
 'skills|Passes et appuis':'arrieres',
 'team|Ateliers par poste':'deux',
 'team|Mêlée':'avants',
 'team|Conquête':'avants',
 'skills|Lancements':'arrieres',
 'skills|Jeu de ligne':'arrieres',
 'skills|Circulation':'arrieres'
});
// Séances propres à un camp (moitiés des ateliers, 08/12/2026) : seulement sur le calendrier à deux lignes, jamais dans
// les semaines types ni les propositions automatiques. Avants : effets d'un atelier ; trois-quarts : d'une séance de gestes.
const NOUVELLES = Object.freeze([['team','Mêlée'],['team','Conquête'],['skills','Lancements'],['skills','Jeu de ligne'],['skills','Circulation']]
 .map(([kind,label])=>Object.freeze({kind,label})));
const estNouvelle = (kind,label) => NOUVELLES.some(item=>item.kind === kind && item.label === label);
const LIGNES = Object.freeze(['avants','arrieres']);
const natureOf = session => CAMPS_SEANCES[session.kind+'|'+session.label] ?? 'collectif';
const campOf = session => LIGNES.includes(natureOf(session)) ? natureOf(session) : 'collectif';
const lignesDe = session => campOf(session) === 'collectif' ? [...LIGNES] : [campOf(session)];
const MAX_PAR_CASE = 2, SEMAINES_VUE = 8;
// Séance propre à la pré-saison (programme-presaison.cjs) : reconnue dans une semaine posée, jamais dans la palette.
const PRESAISON = Object.freeze([Object.freeze({kind:'speed',label:'Tests physiques'})]);
const sessionOption = (kind,label) => [...CATALOGUE,...NOUVELLES,...PRESAISON].find(item=>item.kind === kind && item.label === label);
const inCatalogue = (kind,label) => !!sessionOption(kind,label);
// Qualités travaillées par chaque séance (entraînement ciblé, 24/11/2026) : groupe des avants et des arrières,
// montré au choix de la séance sans chiffre (tendance) ; appliqué par la VM (entrainement-cible.cjs).
// Programme de pré-saison (25/12/2026) : `model.preSaison` ({rep, fm, amicaux, stage, ouverture}, CDPreSaison.contexteManager),
// absent d'une carrière d'avant : rien ne change.
const preSaison = require('./programme-presaison.cjs');
const enPreSaison = (model,lundi) => !!model?.preSaison && lundi < model.preSaison.fm && lundi >= weekStart(model.preSaison.rep);
const baremeDe = (model,lundi) => enPreSaison(model,lundi) ? preSaison.REGLES.bareme : null;
const entrainement = require('./entrainement-cible.cjs').factory();
const qualitesSeance = session => entrainement.qualitesSeance(session);
// Séance d'un seul camp sur une semaine posée : rien pour l'autre.
const qualitesCamp = session => {
 const q = qualitesSeance(session);
 return session.camp === 'avants' ? {...q,arrieres:[]} : session.camp === 'arrieres' ? {...q,avants:[]} : q;
};
const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const owns = (record,key) => Object.hasOwn(record,key);
const validFixtureId = value => typeof value === 'string' && value.length > 0 && value.length <= 160
 && !['__proto__','constructor','prototype'].includes(value);
const programmeExists = id => typeof id === 'string' && owns(programmes,id);

// Dates déjà contrôlées (calcul pur) : les mêmes quelques centaines de dates sont relues des milliers de fois par réponse.
const datesVues = new Map();
function isDate(value) {
 if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
 const vue = datesVues.get(value);
 if (vue !== undefined) return vue;
 const time = Date.parse(value), valide = Number.isFinite(time) && new Date(time).toISOString().slice(0,10) === value;
 if (datesVues.size >= 5000) datesVues.clear();
 datesVues.set(value,valide);
 return valide;
}

function dayOffset(date, days) {
 return new Date(Date.parse(date)+days*DAY).toISOString().slice(0,10);
}

function dayGap(first, last) {
 return (Date.parse(last)-Date.parse(first))/DAY;
}

function seasonOf(model) {
 return Number.isSafeInteger(model?.meta?.season) && model.meta.season > 0 ? model.meta.season : 1;
}

function dateOf(model, date) {
 return [date,model?.meta?.today,model?.meta?.date].find(isDate) ?? null;
}

function fixturesOf(model) {
 const clubId = model?.club?.id;
 return (model?.calendar ?? []).filter(fixture=>isRecord(fixture)
  && isDate(fixture.date) && validFixtureId(fixture.id)
  && (clubId == null || fixture.home?.id === clubId || fixture.away?.id === clubId));
}

function activeState(model, state) {
 return state?.season === seasonOf(model) ? state.fixtures : {};
}

function anchorIndex(anchors) {
 return new Map(anchors.filter(anchor=>validFixtureId(anchor?.fixtureId) && isDate(anchor?.date))
  .map(anchor=>[anchor.fixtureId,anchor.date]));
}

function defaultProgramme(fixture, previous, model) {
 if (previous) {
  const gap = dayGap(previous.anchor,fixture.anchor);
  if (gap <= 4) return 'congested';
  if (gap >= 15) return 'break';
 }
 return fixture.away?.id === model?.club?.id && !fixture.neutral ? 'away' : 'standard';
}

function makeSession(fixtureId, date, slot, index) {
 const [,kind,label,forwards,backs] = slot;
 return {
  id:fixtureId ? `${fixtureId}:${date}:${kind}:${index}` : `club:${date}:${kind}`,
  date,kind,label,
  ...(fixtureId ? {fixtureId} : {}),
  ...(forwards ? {forwards,backs} : {})
 };
}

function freeSessions(first, last) {
 // A date gap between known matches is a training block. The week before
 // the next fixture is reserved for that fixture's own programme.
 const gap = dayGap(first,last);
 if (gap < 15) return [];
 const sessions = [];
 for (let week=4; week < gap-10 && week <= 70; week+=7) {
  for (const slot of REGULAR) {
   const offset = week+slot[0];
   if (offset < gap-10) sessions.push(makeSession(null,dayOffset(first,offset),slot,0));
  }
 }
 return sessions;
}

function preparation(model, state, today, anchors, chosen = null) {
 const stored = activeState(model,state);
 const saved = state?.season === seasonOf(model) ? state : null;
 const anchorByFixture = anchorIndex(anchors);
 const fixtures = fixturesOf(model).map(fixture=>{
  const override = owns(stored,fixture.id) ? stored[fixture.id] : null;
  return {...fixture,anchor:anchorByFixture.get(fixture.id) ?? override?.date ?? fixture.date,override};
 }).sort((a,b)=>a.anchor.localeCompare(b.anchor) || a.id.localeCompare(b.id));
 const matchDates = new Set([...fixtures.map(fixture=>fixture.anchor),...(model.preSaison?.amicaux ?? [])]);
 // Semaines posées par le manager (ou l'adjoint) : leur liste remplace le programme, tant que les matchs de la semaine
 // sont ceux d'alors (sinon le programme du staff revient, match compris).
 const posees = new Map(Object.entries(saved?.weeks ?? {}).filter(([lundi,entry])=>entry.matches === matchsDe(matchDates,lundi)));
 const sessionsByDate = new Map();
 function add(session) {
  if (!isDate(session.date) || (saved?.through && session.date < saved.through)) return;
  const sessions = sessionsByDate.get(session.date) ?? [];
  sessions.push(session);
  sessionsByDate.set(session.date,sessions);
 }
 if (model.preSaison) for (const {lundi} of preSaison.plan.semaines(model.preSaison)) {
  for (const {date,kind,label,forwards,backs} of preSaison.plan.seances(model.preSaison,lundi)) add(makeSession(null,date,[0,kind,label,forwards,backs],0));
 }
 for (const [index,fixture] of fixtures.entries()) {
  const previous = fixtures[index-1];
  if (previous) freeSessions(previous.anchor,fixture.anchor).forEach(add);
  const programme = fixture.override?.template ?? defaultProgramme(fixture,previous,model);
  if (chosen) chosen[fixture.id] = programme;
  programmes[programme].slots.forEach((slot,slotIndex)=>{
   const [offset] = slot;
   const date = dayOffset(fixture.anchor,offset);
   if (offset !== 0 && matchDates.has(date)) return;
   if (model.preSaison && offset < 0 && date < model.preSaison.fm) return;
   // During a short turnaround, only the recovery and the new fixture's
   // preparation survive. Work already performed is preserved separately.
   if (previous && offset < 0 && date <= previous.anchor) return;
   add(makeSession(fixture.id,date,slot,slotIndex));
  });
 }
 const displayed = (saved?.history ?? []).filter(session=>!posees.has(weekStart(session.date)));
 for (const [date,sessions] of sessionsByDate.entries()) {
  if (posees.has(weekStart(date))) continue;
  const recuperation = sessions.find(session=>session.kind === 'recovery');
  if (recuperation) displayed.push(recuperation,...sessions.filter(session=>session.kind === 'video'));
  else displayed.push(...sessions);
 }
 const swaps = saved?.swaps ?? {};
 return [...new Map(displayed.map(session=>[session.id,session])).values()]
  .map(session=>(saved?.through && session.date < saved.through) || !owns(swaps,session.id) ? session : swapped(session,swaps[session.id]))
  .concat([...posees.values()].flatMap(entry=>entry.sessions.map(session=>({...session,camp:campOf(session)}))))
  .sort((a,b)=>a.date.localeCompare(b.date) || (a.sourceId ?? a.id).localeCompare(b.sourceId ?? b.id))
  .map(session=>({...session,completed:today !== null && session.date < today}));
}

// Séance remplacée : même jour, même place (identifiant d'origine dans sourceId, ordre du jour inchangé), nouvelle
// famille et nouveau nom ; l'identifiant suit la famille (format de l'historique : <match>:<date>:<famille>:<rang>).
function swapped(session, {kind,label}) {
 const {forwards,backs,...rest} = session;
 const option = sessionOption(kind,label);
 const id = session.fixtureId ? session.id.replace(/:[a-z]+:(\d)$/,`:${kind}:$1`) : `club:${session.date}:${kind}`;
 return {...rest,...option,id,sourceId:session.id,swapped:true};
}

// Effets des séances sur la semaine (22/11/2026, Entraînement › Mois, choix de Léo) : chaque séance du programme
// jour par jour agit sur la semaine simulée du club. Effet par séance (points de fatigue, de condition, % de progression
// des avants / des arrières, % d'organisation collective), en écart à une semaine de référence (REFERENCE) : une semaine
// au niveau de la référence laisse la semaine simulée d'avant (seule charge hebdomadaire) intacte.
// La charge choisie dans l'onglet Semaine (repos / normale / intensive) garde son rôle : l'intensité de la semaine ;
// le programme en règle le contenu, sans compter deux fois le même effet.
// (table et calcul : effets-seances.cjs)
const {EFFETS,AXES,effectsOf} = require('./effets-seances.cjs');
// Risque de blessure (blessure) et effet moral (moral) par séance (idée FM27 n° 25, choix de Léo du 23/11/2026) :
// points de risque de la semaine (contact, intensité ; la récupération en retire) et points de moral du groupe
// (séances ludiques ou au ballon : +, force et vidéo : −). Appliqués à la séance collective du club du manager
// (programme-semaine.cjs) : le risque pèse sur les blessures à l'entraînement, le moral sur le moral du groupe.
// Vrais choix (choix-formation.json, carrières nouvelles, 22/12/2026) : dans la semaine, la 2e séance d'une même famille
// n'apporte que la moitié de ses bienfaits et les suivantes plus rien ; ses coûts restent entiers. Une semaine ne peut plus
// être à la fois fraîche et au maximum de progression. `repetition` absent : ancienne somme.
const REPETITION = Object.freeze(require('./choix-formation.json').entrainement.repetition);
const PROGRESSION = Object.freeze(require('./choix-formation.json').entrainement.progression);
function weekStart(date) {
 const weekday = new Date(Date.parse(date)).getUTCDay();
 return dayOffset(date,-((weekday+6)%7));
}

// Semaine (lundi → dimanche) qui contient `today` : séances comptées par famille et effets bornés, écart à la semaine
// standard (zéro pour une semaine sans séance). null sans date du jour.
// Semaine posée (`camps`, ou séances marquées d'un camp) : fatigue, condition, risque et progression sont comptés camp par
// camp ; organisation et moral, valeurs du groupe entier, sont la moyenne des deux camps.
function weekEffects(sessions, today, camps = false, repetition = null, bareme = null) {
 if (!isDate(today)) return null;
 const lundi = weekStart(today), dimanche = dayOffset(lundi,6);
 const counts = Object.fromEntries(Object.keys(EFFETS).map(kind=>[kind,0])), seances = [];
 for (const session of sessions ?? []) {
  if (!isRecord(session) || !isDate(session.date) || session.date < lundi || session.date > dimanche) continue;
  if (owns(counts,session.kind)) { counts[session.kind]++; seances.push({kind:session.kind,label:session.label,...(session.forwards ? {forwards:session.forwards,backs:session.backs} : {}),...(session.camp ? {camp:session.camp} : {})}); }
 }
 if (camps || seances.some(seance=>seance.camp)) return {weekStart:lundi,counts,effects:effetsCamps(seances,repetition,bareme),seances,camps:true};
 // Séances de la semaine (famille, nom, ateliers) : groupes de qualités travaillés par la VM (entrainement-cible.cjs).
 return {weekStart:lundi,counts,effects:effectsOf(counts,undefined,repetition,bareme),seances};
}

function effetsCamps(seances, repetition, bareme = null) {
 const [avants,arrieres] = LIGNES.map(camp=>effectsOf(Object.fromEntries(Object.keys(EFFETS).map(kind=>
  [kind,seances.filter(seance=>seance.kind === kind && lignesDe(seance).includes(camp)).length])),true,repetition,bareme));
 const moyenne = axe => Math.round((avants[axe]+arrieres[axe])/2) || 0;
 const part = effets => ({fatigue:effets.fatigue,condition:effets.condition,blessure:effets.blessure});
 return {...Object.fromEntries(AXES.map(axe=>[axe,moyenne(axe)])),avants:avants.avants,arrieres:arrieres.arrieres,
  camps:{avants:part(avants),arrieres:part(arrieres)}};
}

function weeksEffects(sessions, posees = [], repetition = null, model = null) {
 const starts = new Set([...(sessions ?? []).filter(session=>isRecord(session) && isDate(session.date)).map(session=>weekStart(session.date)),...posees]);
 return Object.fromEntries([...starts].sort().map(start=>[start,weekEffects(sessions,start,posees.includes(start),repetition,baremeDe(model,start)).effects]));
}

// Part du bienfait gardée par chaque séance (identifiant de la carte → {avants, arrieres}), comptée comme weekEffects :
// rang dans la semaine (lundi → dimanche) parmi les séances de sa famille, camp par camp dans une semaine posée. Seules
// les séances réduites y figurent. Lecture pour l'écran (signe « ½ », séance éteinte) : aucun effet sur la simulation.
function partsSeances(sessions, posees, repetition) {
 const valides = (sessions ?? []).filter(session=>isRecord(session) && isDate(session.date) && owns(EFFETS,session.kind));
 const parCamp = new Set([...posees,...valides.filter(session=>session.camp).map(session=>weekStart(session.date))]);
 const rangs = {}, out = {};
 for (const session of valides.map((session,i)=>[session,i]).sort((a,b)=>a[0].date < b[0].date ? -1 : a[0].date > b[0].date ? 1 : a[1]-b[1]).map(([session])=>session)) {
  const lundi = weekStart(session.date), lignes = lignesDe(session), parts = {};
  for (const camp of parCamp.has(lundi) ? lignes : ['groupe']) {
   const cle = lundi+'|'+camp+'|'+session.kind, n = rangs[cle] ?? 0;
   rangs[cle] = n+1;
   const part = repetition[Math.min(n,repetition.length-1)];
   for (const ligne of camp === 'groupe' ? lignes : [camp]) parts[ligne] = part;
  }
  if (Object.values(parts).some(part=>part < 1)) out[session.sourceId ?? session.id] = parts;
 }
 return out;
}

// Séances déjà au programme par semaine, camp et famille (lundi → {avants:{famille:n}, arrieres:{…}}) : une séance ajoutée
// pose la semaine par camp, l'écran y lit la part que garderait la suivante avant de la choisir.
function comptesSeances(sessions) {
 const out = {};
 for (const session of sessions ?? []) {
  if (!isRecord(session) || !isDate(session.date) || !owns(EFFETS,session.kind)) continue;
  const semaine = out[weekStart(session.date)] ??= {avants:{},arrieres:{}};
  for (const camp of lignesDe(session)) semaine[camp][session.kind] = (semaine[camp][session.kind] ?? 0)+1;
 }
 return out;
}

function matchsDe(dates, lundi) {
 return [...dates].filter(date=>weekStart(date) === lundi).sort().join(',');
}

function datesMatchs(model, state, anchors) {
 const stored = activeState(model,state), anchorByFixture = anchorIndex(anchors);
 return new Set([...fixturesOf(model).map(fixture=>anchorByFixture.get(fixture.id) ?? (owns(stored,fixture.id) ? stored[fixture.id].date : fixture.date)),...(model.preSaison?.amicaux ?? [])]);
}

// Semaines posées qui s'appliquent encore (mêmes matchs).
function semainesPosees(model, state, anchors) {
 const saved = state?.season === seasonOf(model) ? state : null, dates = datesMatchs(model,state,anchors);
 return Object.entries(saved?.weeks ?? {}).filter(([lundi,entry])=>entry.matches === matchsDe(dates,lundi)).map(([lundi])=>lundi);
}

// Semaine en cours pour la séance collective. En pré-saison : marque `preparation`, et avant l'ouverture du calendrier les
// semaines à venir que le manager a composées (`preSaison`, lundi → semaine), pour une avance de plusieurs semaines.
function semaineCourante(model, state, sessions, today, anchors, repetition) {
 if (today === null) return weekEffects(sessions,today,false,repetition);
 const posees = semainesPosees(model,state,anchors), lundi = weekStart(today);
 const semaine = weekEffects(sessions,today,posees.includes(lundi),repetition,baremeDe(model,lundi));
 if (!enPreSaison(model,lundi) && !(model.preSaison && today < model.preSaison.ouverture)) return semaine;
 const composees = [...new Set([...posees,...sessions.filter(session=>session.swapped).map(session=>weekStart(session.date))])]
  .filter(l=>l > lundi && l < model.preSaison.ouverture && enPreSaison(model,l)).sort();
 return {...semaine,...(enPreSaison(model,lundi) ? {preparation:true} : {}),
  ...(composees.length ? {preSaison:Object.fromEntries(composees.map(l=>[l,weekEffects(sessions,l,posees.includes(l),repetition,baremeDe(model,l))]))} : {})};
}

// Phases du programme pour l'écran : nom, premier et dernier jour, phase en cours ; stage et jour de reprise.
function vuePreSaison(model, today) {
 const ctx = model.preSaison, phases = [];
 for (const {lundi,phase} of preSaison.plan.semaines(ctx)) {
  const dernier = phases[phases.length-1], fin = dayOffset(lundi,6);
  if (dernier?.id === phase) { dernier.fin = fin; dernier.semaines++; }
  else phases.push({id:phase,...preSaison.REGLES.phases[phase],debut:lundi < ctx.rep ? ctx.rep : lundi,fin,semaines:1});
 }
 return {reprise:ctx.rep,premiereSemaine:ctx.fm,stage:ctx.stage?.date ?? null,
  phases:phases.map(p=>({...p,etat:today > p.fin ? 'passee' : today >= p.debut ? 'encours' : 'avenir'}))};
}
const phaseDe = (model, lundi) => {
 const s = model.preSaison && preSaison.plan.semaines(model.preSaison).find(x=>x.lundi === lundi);
 return s ? {id:s.phase,...preSaison.REGLES.phases[s.phase]} : null;
};

// Jours de la semaine en cours (clubLife.weekProgram) pendant la pré-saison : ce que le programme prévoit vraiment.
function joursPreSaison(model, programme, sessions) {
 const premiere = programme?.weekStart === model.preSaison?.fm;
 if (!model.preSaison || !programme?.days || !premiere && !enPreSaison(model,programme.weekStart)) return programme;
 const amicaux = new Set(model.preSaison.amicaux);
 const days = programme.days.map(jour=>{
  const liste = sessions.filter(session=>session.date === jour.date), {charge,focus,done,...base} = jour;
  if (amicaux.has(jour.date)) return {...base,kind:'match',amical:true,played:jour.past};
  // Semaine de la 1re journée : match et veille restent, les autres jours disent leur séance.
  if (premiere && ['match','veille'].includes(jour.kind)) return jour;
  if (!liste.length) return {...base,kind:'repos'};
  if (liste.every(session=>session.kind === 'recovery')) return {...base,kind:'recuperation'};
  return {...base,kind:'seance',charge:programme.charge,focus:'aucune',done:jour.past || programme.trained,label:liste.map(session=>session.label).join(' · ')};
 });
 const seance = days.findIndex(jour=>jour.kind === 'seance');
 return {...programme,days,sessionDay:seance < 0 ? null : seance,sessionLate:false,...(premiere ? {} : {phase:phaseDe(model,programme.weekStart)})};
}

function project(model, state, date, {anchors = [],vraisChoix = false} = {}) {
 const repetition = vraisChoix ? REPETITION : null;
 const today = dateOf(model,date);
 const stored = activeState(model,state);
 const appliedTemplates = Object.fromEntries(fixturesOf(model)
  .filter(fixture=>!fixture.played && owns(stored,fixture.id))
  .map(fixture=>[fixture.id,stored[fixture.id].template]));
 // Modèle de semaine en vigueur pour chaque rencontre (choisi ou proposé par le staff) : vue Mois de l'entraînement.
 const programmeByFixture = {};
 const sessions = today ? preparation(model,state,today,anchors,programmeByFixture) : [];
 return {
  today,
  sessions,
  // Qualités travaillées par chaque séance du programme (identifiant → {avants, arrieres}), à part : les séances
  // projetées restent au format du planning enregistré.
  sessionQualities:Object.fromEntries(sessions.map(session=>[session.id,qualitesCamp(session)])),
  week:semaineCourante(model,state,sessions,today,anchors,repetition),
  ...(model.preSaison && today ? {preSaison:vuePreSaison(model,today)} : {}),
  appliedTemplates,
  programmeByFixture,
  // Effets de chaque semaine du programme (lundi → effets) et de chaque semaine type (séances J-x… J+1) : lisibles
  // dans Entraînement › Mois avant de choisir.
  weeks:weeksEffects(sessions,semainesPosees(model,state,anchors),repetition,model),
  // Carrière à vrais choix seulement : ce que l'écran doit montrer avant le choix (part gardée par une séance répétée,
  // semaine moyenne du staff autour de laquelle la progression est comptée, programme-semaine.cjs).
  ...(repetition ? {vraisChoix:{parts:[...repetition],moyenneStaff:PROGRESSION.moyenneStaff,
   seances:partsSeances(sessions,semainesPosees(model,state,anchors),repetition),comptes:comptesSeances(sessions)}} : {}),
  sessionEffects:EFFETS,
  sessionCatalogue:CATALOGUE.map(item=>({...item,qualites:qualitesSeance(item)})),
  templates:Object.entries(programmes).map(([id,{label,slots}])=>({id,label,
   slots:slots.map(([offset,kind,name])=>({offset,kind,label:name})),
   effects:effectsOf(Object.fromEntries(Object.keys(EFFETS).map(kind=>[kind,slots.filter(slot=>slot[1]===kind).length])),undefined,repetition)}))
 };
}

function editableFixture(model, fixtureId, today) {
 const fixture = fixturesOf(model).find(item=>item.id === fixtureId);
 if (!fixture || !isDate(today) || fixture.played || fixture.date < today) {
  throw Error('La rencontre ne permet plus de modifier la préparation.');
 }
 return fixture;
}

function previousModel(model, fixtureId, date) {
 return {...model,calendar:model.calendar.map(item=>item.id === fixtureId ? {...item,date} : item)};
}

function changeState(model,state,fixtureId,entry,completed,swaps,weeks) {
 const saved = state?.season === seasonOf(model) ? state : null;
 const history = completed ?? (saved?.through ? {through:saved.through,history:saved.history} : {});
 const kept = swaps ?? saved?.swaps;
 const fixtures = fixtureId ? {...activeState(model,state),[fixtureId]:entry} : {...activeState(model,state)};
 const posees = weeks ?? saved?.weeks;
 const result = {version:1,season:seasonOf(model),fixtures,...history,...(kept && Object.keys(kept).length ? {swaps:kept} : {}),
  ...(posees && Object.keys(posees).length ? {weeks:posees} : {})};
 validateState(result);
 return result;
}

function remember(model,state,today,anchors) {
 const previous = state?.season === seasonOf(model) ? state.through : null;
 const through = previous > today ? previous : today;
 const history = project(model,state,through,{anchors}).sessions
  .filter(session=>session.completed && !session.camp).map(({completed,sourceId,swapped,...session})=>session);
 return {through,history};
}

function lookup(model,state,id) {
 const entries = activeState(model,state);
 return owns(entries,id) ? entries[id] : null;
}

function defaultAt(model,state,fixture) {
 const stored = activeState(model,state);
 const previous = fixturesOf(model)
  .filter(item=>item.id !== fixture.id)
  .map(item=>({anchor:owns(stored,item.id) ? stored[item.id].date : item.date}))
  .filter(item=>item.anchor < fixture.date)
  .sort((a,b)=>b.anchor.localeCompare(a.anchor))[0];
 return defaultProgramme({...fixture,anchor:fixture.date},previous,model);
}

function applyTemplate(model,state,{fixtureId,template},date,{anchors = []} = {}) {
 if (!programmeExists(template)) throw Error('Programme d’entraînement inconnu.');
 const today = dateOf(model,date);
 const fixture = editableFixture(model,fixtureId,today);
 const prior = lookup(model,state,fixtureId);
 const anchor = anchorIndex(anchors).get(fixtureId) ?? prior?.date ?? fixture.date;
 if (anchor < today) throw Error('La rencontre doit être recalée avant de choisir un nouveau programme.');
 const saved = state?.season === seasonOf(model) ? state : null;
 const swaps = Object.fromEntries(Object.entries(saved?.swaps ?? {}).filter(([id])=>!id.startsWith(fixtureId+':')));
 const entry = {date:anchor,template};
 const weeks = saved?.weeks && reposer(model,changeState(model,state,fixtureId,entry,null,swaps),fixtureId,today,anchors);
 return changeState(model,state,fixtureId,entry,remember(model,state,today,anchors),swaps,weeks);
}

// Semaine type choisie ou match recalé : les semaines posées que cette rencontre touche reprennent son programme
// (semaine à venir : de nouveau programme du staff ; semaine en cours : jours passés gardés).
function reposer(model,next,fixtureId,today,anchors) {
 const weeks = {...next.weeks}, courante = weekStart(today);
 const sans = (({weeks:ignored,...rest})=>rest)(next);
 const base = preparation(model,sans,today,anchors);
 const dates = datesMatchs(model,next,anchors);
 for (const [lundi,entry] of Object.entries(weeks)) {
  const nouvelles = base.filter(session=>weekStart(session.date) === lundi);
  const touchee = entry.sessions.some(session=>session.fixtureId === fixtureId && session.date >= today)
   || nouvelles.some(session=>session.fixtureId === fixtureId && session.date >= today);
  if (lundi < courante || !touchee) continue;
  if (lundi > courante) { delete weeks[lundi]; continue; }
  const passees = entry.sessions.filter(session=>session.date < today), ids = new Set(passees.map(session=>session.id));
  weeks[lundi] = {matches:matchsDe(dates,lundi),adjoint:false,
   sessions:[...passees,...nouvelles.filter(session=>session.date >= today && !ids.has(session.sourceId ?? session.id)).map(nue)]};
 }
 return weeks;
}

// Séance au format d'une semaine posée.
function nue({completed,swapped:ignored,camp,sourceId,id,...session}) {
 return {id:sourceId ?? id,...session};
}

// Remplace UNE séance d'un jour (Entraînement › Mois, fiche de séance) : {sessionId (identifiant d'origine), kind,
// label} pris dans le catalogue. Séance du jour ou à venir seulement ; reprendre la séance d'origine annule le
// remplacement. Le choix compte dans la semaine simulée (weekEffects : fatigue, condition, progression, organisation,
// risque de blessure, moral), lue par la séance collective du club (programme-semaine.cjs).
function swapSession(model,state,{sessionId,kind,label} = {},date,{anchors = [],trained = false} = {}) {
 if (typeof sessionId !== 'string' || !inCatalogue(kind,label)) throw Error('Séance inconnue.');
 const today = dateOf(model,date);
 if (!isDate(today)) throw Error('La planification est indisponible.');
 const sessions = project(model,state,today,{anchors}).sessions;
 const target = sessions.find(session=>(session.sourceId ?? session.id) === sessionId);
 if (!target || target.completed) throw Error('Cette séance ne peut plus être changée.');
 if (trained && weekStart(target.date) === weekStart(today)) throw Error('La séance collective de la semaine est déjà faite.');
 const saved = state?.season === seasonOf(model) ? state : null;
 // Semaine posée, ou séance propre à un camp (qui la pose) : la séance change dans la liste de la semaine.
 if (target.camp || estNouvelle(kind,label)) {
  const plan = ouvrirPlan(model,state,today,{anchors,trained});
  const entry = plan.semaine(weekStart(target.date));
  const {forwards,backs} = sessionOption(kind,label);
  entry.sessions = entry.sessions.map(session=>{
   if (session.id !== sessionId) return session;
   const {forwards:avant,backs:arriere,...rest} = session;
   return {...rest,kind,label,...(forwards ? {forwards,backs} : {})};
  });
  return plan.fermer();
 }
 const live = new Set(sessions.filter(session=>!session.completed).map(session=>session.sourceId ?? session.id));
 const swaps = Object.fromEntries(Object.entries(saved?.swaps ?? {}).filter(([id])=>live.has(id) && id !== sessionId));
 const plain = saved ? (({swaps:ignored,...rest})=>rest)(saved) : state;
 const source = project(model,plain,today,{anchors}).sessions.find(session=>session.id === sessionId);
 if (!source || source.kind !== kind || source.label !== label) swaps[sessionId] = {kind,label};
 return changeState(model,state,null,null,remember(model,state,today,anchors),swaps);
}

function describeChange(model,state,change,date) {
 const {fixtureId,fromDate,toDate} = change;
 const today = dateOf(model,date);
 const fixture = editableFixture(model,fixtureId,today);
 if (!isDate(fromDate) || fixture.date !== toDate) throw Error('La date de la rencontre a changé.');
 const prior = lookup(model,state,fixtureId);
 const oldModel = previousModel(model,fixtureId,fromDate);
 return {today,fixtureId,toDate,prior,oldModel,template:prior?.template ?? defaultAt(oldModel,state,{...fixture,date:fromDate})};
}

function keepSchedule(model,state,change,date) {
 const {fixtureId,prior,template} = describeChange(model,state,change,date);
 if (prior) return state;
 return changeState(model,state,fixtureId,{date:change.fromDate,template});
}

function reschedule(model,state,change,date,{anchors = []} = {}) {
 const {today,fixtureId,toDate,prior,oldModel,template} = describeChange(model,state,change,date);
 if (prior?.date === toDate) return state;
 const entry = {date:toDate,template};
 const apres = [...anchors.filter(anchor=>anchor?.fixtureId !== fixtureId),{fixtureId,date:toDate}];
 const weeks = state?.season === seasonOf(model) && state.weeks && reposer(model,changeState(model,state,fixtureId,entry),fixtureId,today,apres);
 return changeState(model,state,fixtureId,entry,remember(oldModel,state,today,anchors),null,weeks || undefined);
}

function validateState(state) {
 if (state === undefined) return;
 const invalid = ()=>{ throw Error('Planning des entraînements invalide.'); };
 if (!isRecord(state) || state.version !== 1 || !Number.isSafeInteger(state.season) || state.season < 1
  || !isRecord(state.fixtures) || Object.keys(state.fixtures).length > 200
  || Object.keys(state).some(key=>!['version','season','fixtures','through','history','swaps','weeks'].includes(key))) invalid();
 if (state.weeks !== undefined) {
  if (!isRecord(state.weeks) || Object.keys(state.weeks).length > 80) invalid();
  for (const [lundi,entry] of Object.entries(state.weeks)) {
   if (!isDate(lundi) || weekStart(lundi) !== lundi || !isRecord(entry) || typeof entry.matches !== 'string' || typeof entry.adjoint !== 'boolean'
    || Object.keys(entry).some(key=>!['matches','adjoint','sessions'].includes(key)) || !Array.isArray(entry.sessions) || entry.sessions.length > 42) invalid();
   const vus = new Set();
   for (const session of entry.sessions) {
    if (!isRecord(session) || !validFixtureId(session.id) || vus.has(session.id) || !isDate(session.date) || weekStart(session.date) !== lundi
     || !inCatalogue(session.kind,session.label) || (session.fixtureId !== undefined && !validFixtureId(session.fixtureId))
     || Object.keys(session).some(key=>!['id','fixtureId','date','kind','label','forwards','backs'].includes(key))) invalid();
    vus.add(session.id);
   }
  }
 }
 if (state.swaps !== undefined) {
  if (!isRecord(state.swaps) || Object.keys(state.swaps).length > 400) invalid();
  for (const [id,swap] of Object.entries(state.swaps)) {
   if (!validFixtureId(id) || !isRecord(swap) || Object.keys(swap).some(key=>!['kind','label'].includes(key))
    || !inCatalogue(swap.kind,swap.label)) invalid();
  }
 }
 for (const [id,entry] of Object.entries(state.fixtures)) {
  if (!validFixtureId(id) || !isRecord(entry) || !isDate(entry.date) || !programmeExists(entry.template)
   || Object.keys(entry).some(key=>!['date','template'].includes(key))) invalid();
 }
 if (state.through === undefined && state.history === undefined) return;
 if (!isDate(state.through) || !Array.isArray(state.history) || state.history.length > 1800) invalid();
 const ids = new Set();
 for (const session of state.history) {
  if (!isRecord(session) || typeof session.id !== 'string' || ids.has(session.id)
   || !isDate(session.date) || session.date >= state.through || !kinds.has(session.kind)
   || typeof session.label !== 'string' || !session.label || session.label.length > 80
   || Object.keys(session).some(key=>!['id','fixtureId','date','kind','label','forwards','backs'].includes(key))) invalid();
  const suffix = `${session.date}:${session.kind}`;
  if (session.fixtureId === undefined) {
   if (session.id !== 'club:'+suffix) invalid();
  } else {
   if (!validFixtureId(session.fixtureId)) invalid();
   const prefix = `${session.fixtureId}:${suffix}:`;
   if (!session.id.startsWith(prefix) || !/^\d$/.test(session.id.slice(prefix.length))) invalid();
  }
  if (session.forwards !== undefined || session.backs !== undefined) {
   if (session.kind !== 'team' || ![session.forwards,session.backs].every(label=>typeof label === 'string' && label.length > 0 && label.length <= 80)) invalid();
  }
  ids.add(session.id);
 }
}

// ---------------------------------------------------------------- calendrier à deux lignes (commandes de camp)
// La première commande sur une semaine la « pose » : liste des séances affichées alors, que le manager modifie ensuite.

function ouvrirPlan(model,state,date,{anchors = [],trained = false} = {}) {
 const today = dateOf(model,date);
 if (!isDate(today)) throw Error('La planification est indisponible.');
 const saved = state?.season === seasonOf(model) ? state : null;
 const sessions = project(model,state,today,{anchors}).sessions;
 const dates = datesMatchs(model,state,anchors), appliquees = new Set(semainesPosees(model,state,anchors));
 const matchs = new Set([...dates,...fixturesOf(model).map(fixture=>fixture.date)]);
 const weeks = {...saved?.weeks};
 function modifiable(jour) {
  if (!isDate(jour) || jour < today) throw Error('Ce jour est passé.');
  if (model.preSaison && jour < model.preSaison.rep) throw Error('Le groupe est encore en congés.');
  if (trained && weekStart(jour) === weekStart(today)) throw Error('La séance collective de la semaine est déjà faite.');
  if (dayGap(today,jour) > 7*SEMAINES_VUE) throw Error('Cette semaine est trop lointaine.');
 }
 function semaine(lundi) {
  if (!appliquees.has(lundi)) {
   weeks[lundi] = {matches:matchsDe(dates,lundi),adjoint:false,sessions:sessions.filter(session=>weekStart(session.date) === lundi).map(nue)};
   appliquees.add(lundi);
  } else weeks[lundi] = {...weeks[lundi],adjoint:false,sessions:[...weeks[lundi].sessions]};
  return weeks[lundi];
 }
 function trouver(sessionId) {
  const target = sessions.find(session=>(session.sourceId ?? session.id) === sessionId);
  if (!target || target.completed) throw Error('Cette séance ne peut plus être changée.');
  modifiable(target.date);
  return target;
 }
 // Pose `session` le jour `jour` : ligne permise, jour de match réservé à l'activation, au plus deux séances par case.
 function placer(session,jour,camp) {
  modifiable(jour);
  const lignes = lignesDe(session);
  if (camp !== undefined && camp !== null && !lignes.includes(camp)) throw Error('Cette séance ne va pas sur cette ligne.');
  if (matchs.has(jour) && session.label !== 'Activation') throw Error('Jour de match : seule l’activation est possible.');
  const entry = semaine(weekStart(jour)), duJour = entry.sessions.filter(item=>item.date === jour);
  if (duJour.some(item=>item.kind === session.kind && item.label === session.label)) throw Error('Cette séance est déjà prévue ce jour.');
  if (lignes.some(ligne=>duJour.filter(item=>lignesDe(item).includes(ligne)).length >= MAX_PAR_CASE)) throw Error('Ce jour est déjà complet.');
  let rang = 0;
  const libre = () => `plan:${jour}:${session.kind}:${rang}`;
  while (Object.values(weeks).some(week=>week.sessions.some(item=>item.id === libre()))) rang++;
  entry.sessions.push({...session,id:libre(),date:jour});
 }
 const fermer = () => changeState(model,state,null,null,remember(model,state,today,anchors),null,weeks);
 return {today,sessions,semaine,trouver,placer,modifiable,fermer,matchs};
}

function addSession(model,state,{date:jour,kind,label,camp} = {},date,options) {
 const option = sessionOption(kind,label);
 if (!option) throw Error('Séance inconnue.');
 const plan = ouvrirPlan(model,state,date,options);
 plan.placer({...option},jour,camp);
 return plan.fermer();
}

function removeSession(model,state,{sessionId} = {},date,options) {
 const plan = ouvrirPlan(model,state,date,options);
 const target = plan.trouver(sessionId), entry = plan.semaine(weekStart(target.date));
 entry.sessions = entry.sessions.filter(session=>session.id !== sessionId);
 return plan.fermer();
}

function moveSession(model,state,{sessionId,date:jour,camp} = {},date,options) {
 const plan = ouvrirPlan(model,state,date,options);
 const target = plan.trouver(sessionId);
 if (camp !== undefined && camp !== null && !lignesDe(target).includes(camp)) throw Error('Cette séance ne va pas sur cette ligne.');
 if (target.date === jour) return state;
 const entry = plan.semaine(weekStart(target.date));
 const source = entry.sessions.find(session=>session.id === sessionId);
 entry.sessions = entry.sessions.filter(session=>session !== source);
 plan.placer(source,jour,camp);
 return plan.fermer();
}

// Meilleur membre du staff capable de conduire l'entraînement : niveau le plus haut, l'adjoint puis l'identifiant à égalité.
const FONCTIONS_ENTRAINEMENT = ['assistant','forwards','backs','defence','fitnessLead','conditioning'];
const completion = require('./staff-completion.cjs');
function chooseAssistant(people,clubId,season) {
 return (people ?? []).flat().filter(p=>p && p.clubId === clubId && Number.isFinite(p.level) && !(Number.isFinite(p.contractEnd) && p.contractEnd < season)
   && completion.capabilities(p.roleLabel || p.role).some(key=>FONCTIONS_ENTRAINEMENT.includes(key)))
  .sort((a,b)=>b.level-a.level || (b.role === 'assistant')-(a.role === 'assistant') || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0))[0] ?? null;
}

// L'adjoint travaille par camp : chaque atelier par poste devient une séance d'avants et une de trois-quarts (ses deux
// moitiés), et une semaine avec atelier reçoit en plus la touche (ou la mêlée) un autre jour. Semaine sans atelier
// (matchs rapprochés) : laissée légère.
function composerCamps(jours,matchs) {
 let rang = 0;
 const poser = (source,label) => {
  const option = [...CATALOGUE,...NOUVELLES].find(item=>item.label === label);
  return {...option,id:`adjoint:${source.date}:${rang++}`,date:source.date,...(source.fixtureId ? {fixtureId:source.fixtureId} : {})};
 };
 const ateliers = jours.filter(session=>natureOf(session) === 'deux');
 const semaine = jours.flatMap(session=>natureOf(session) !== 'deux' ? [session]
  : [poser(session,session.forwards === 'Touche' ? 'Atelier touche' : session.forwards ?? 'Conquête'),poser(session,session.backs ?? 'Circulation')]);
 if (!ateliers.length) return semaine;
 const label = semaine.some(session=>session.label === 'Atelier touche') ? 'Mêlée' : 'Atelier touche';
 const prises = new Set(ateliers.map(session=>session.date));
 const hote = semaine.find(session=>!prises.has(session.date) && !matchs.has(session.date) && !matchs.has(dayOffset(session.date,1))
  && session.kind !== 'recovery' && semaine.filter(item=>item.date === session.date && lignesDe(item).includes('avants')).length < MAX_PAR_CASE);
 return hote ? [...semaine,poser(hote,label)] : semaine;
}

// Semaine de l'adjoint : le programme du staff pour la semaine, allégé quand un camp est fatigué (un meilleur adjoint le
// voit plus tôt) : la force devient de la mobilité, et le camp fatigué perd ses séances propres. Aucun tirage.
function semaineAdjoint(jours,{niveau = 60,fatigue = {}} = {}) {
 const seuil = niveau >= 70 ? 35 : 50;
 const fatigues = LIGNES.filter(camp=>(fatigue[camp] ?? 0) >= seuil);
 return jours.filter(session=>!fatigues.includes(campOf(session))).map(session=>{
  if (!fatigues.length || session.kind !== 'strength') return session;
  const {forwards,backs,...rest} = session;
  return {...rest,kind:'recovery',label:'Mobilité'};
 });
}

function followAssistant(model,state,{weekStart:lundi} = {},date,{anchors = [],trained = false,staff} = {}) {
 const plan = ouvrirPlan(model,state,date,{anchors,trained});
 if (!isDate(lundi) || weekStart(lundi) !== lundi || lundi < weekStart(plan.today)) throw Error('Semaine inconnue.');
 plan.modifiable(lundi < plan.today ? plan.today : lundi);
 const entry = plan.semaine(lundi);
 const passees = entry.sessions.filter(session=>session.date < plan.today), ids = new Set(passees.map(session=>session.id));
 let propose = preparation(model,undefined,null,anchors).filter(session=>weekStart(session.date) === lundi).map(nue);
 // Semaine sans match proche (avant-saison, longue coupure) : la semaine de travail libre du staff.
 if (!propose.length && !enPreSaison(model,lundi)) propose = REGULAR.map(slot=>nue(makeSession(null,dayOffset(lundi,slot[0]),slot,0))).filter(session=>!plan.matchs.has(session.date));
 const programme = propose.filter(session=>session.date >= plan.today && !ids.has(session.id));
 entry.sessions = [...passees,...semaineAdjoint(staff?.brouillon ? programme : composerCamps(programme,plan.matchs),staff)];
 entry.adjoint = true;
 return plan.fermer();
}

// « Recopier la semaine d'avant » : les jours à venir de la semaine reprennent les séances du même jour sept jours plus tôt
// (ligne comprise). Un jour de match garde les siennes ; les jours passés ne bougent pas.
function copyWeek(model,state,{weekStart:lundi} = {},date,{anchors = [],trained = false} = {}) {
 const plan = ouvrirPlan(model,state,date,{anchors,trained});
 if (!isDate(lundi) || weekStart(lundi) !== lundi || lundi < weekStart(plan.today)) throw Error('Semaine inconnue.');
 plan.modifiable(lundi < plan.today ? plan.today : lundi);
 const source = plan.sessions.filter(session=>weekStart(session.date) === dayOffset(lundi,-7));
 if (!source.length) throw Error('La semaine d’avant n’a aucune séance.');
 const entry = plan.semaine(lundi);
 const gardees = entry.sessions.filter(session=>session.date < plan.today || plan.matchs.has(session.date));
 const ids = new Set(gardees.map(session=>session.id));
 let rang = 0;
 const copies = source.map(session=>{
  const {id,date:ancien,fixtureId,...seance} = nue(session);
  return {...seance,date:dayOffset(ancien,7)};
 }).filter(session=>session.date >= plan.today && !plan.matchs.has(session.date)).map(session=>{
  while (ids.has(`copie:${session.date}:${rang}`)) rang++;
  return {id:`copie:${session.date}:${rang++}`,...session};
 });
 entry.sessions = [...gardees,...copies];
 return plan.fermer();
}

// Modèle de vue du calendrier à deux lignes : lecture pure, aucun chiffre d'effet.
function vueCamps(model,state,date,{anchors = [],trained = false} = {}) {
 const today = dateOf(model,date);
 if (!isDate(today)) return null;
 const sessions = project(model,state,today,{anchors}).sessions;
 const saved = state?.season === seasonOf(model) ? state : null;
 const posees = new Set(semainesPosees(model,state,anchors));
 const club = model?.club?.id, rencontres = fixturesOf(model), amicaux = new Set(model.preSaison?.amicaux ?? []);
 const affiches = new Map((model.amicaux ?? []).map(fixture=>[fixture.date,fixture]));
 const carte = session=>({id:session.sourceId ?? session.id,date:session.date,kind:session.kind,label:session.label,
  camp:campOf(session),cibles:lignesDe(session),
  modifiable:!session.completed && !(trained && weekStart(session.date) === weekStart(today))});
 const courante = weekStart(today);
 const semaines = Array.from({length:SEMAINES_VUE},(_,n)=>{
  const lundi = dayOffset(courante,7*n), faite = trained && n === 0;
  const phase = phaseDe(model,lundi), conges = !!model.preSaison && dayOffset(lundi,6) < model.preSaison.rep;
  return {weekStart:lundi,...(phase ? {phase} : {}),current:n === 0,modifiable:!faite && !conges,personnalisee:posees.has(lundi),
   adjointSuivi:posees.has(lundi) && saved.weeks[lundi].adjoint,
   recopiable:!faite && sessions.some(session=>weekStart(session.date) === dayOffset(lundi,-7)),
   jours:Array.from({length:7},(_,i)=>{
    const jour = dayOffset(lundi,i), amical = amicaux.has(jour), match = amical ? affiches.get(jour) : rencontres.find(fixture=>fixture.date === jour);
    const duJour = sessions.filter(session=>session.date === jour);
    return {date:jour,passe:jour < today,aujourdhui:jour === today,...(model.preSaison && jour < model.preSaison.rep ? {conge:true} : {}),
     match:match ? {fixtureId:match.id,domicile:match.home?.id === club,adversaireId:match.home?.id === club ? match.away?.id : match.home?.id,...(amical ? {amical:true} : {})} : amical ? {fixtureId:null,domicile:null,adversaireId:null,amical:true} : null,
     ...Object.fromEntries(LIGNES.map(camp=>[camp,duJour.filter(session=>lignesDe(session).includes(camp)).map(carte)]))};
   })};
 });
 return {lignes:[...LIGNES],maxParCase:MAX_PAR_CASE,
  seances:[...CATALOGUE,...NOUVELLES].map(item=>({kind:item.kind,label:item.label,camp:campOf(item),cibles:lignesDe(item),jourDeMatch:item.label === 'Activation'})),
  semaines};
}

module.exports = {project,joursPreSaison,applyTemplate,swapSession,reschedule,keepSchedule,validateState,weekEffects,EFFETS,REPETITION,CATALOGUE,partsSeances,comptesSeances,
 addSession,removeSession,moveSession,followAssistant,copyWeek,chooseAssistant,vueCamps,qualitesCamp,CAMPS_SEANCES,NOUVELLES,weekStart};
