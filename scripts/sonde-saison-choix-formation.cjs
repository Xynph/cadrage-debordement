'use strict';
// Saison complète jouée par les commandes publiques, cadence journalière (le vrai rythme du jeu), pour mesurer les vrais choix
// (choix-formation.cjs) : une façon de s'entraîner tenue toute la saison, et les décisions du centre de formation.
//   node scripts/sonde-saison-choix-formation.cjs <graine> <plan> [regle=1] [club=102] [sortie.json]
//   plan : staff (programme proposé, intact) | alternance (travail et récupération alternés) | fraicheur | travail
//          | periodise (gros travail les seules semaines sans match, programme du staff sinon)
//   regle : 1 = carrière à vrais choix, 0 = anciennes règles
// Centre (identique d'un plan à l'autre) : trois jeunes accompagnés à tour de rôle (technique, mental, physique), quatre
// spécialisés, stage U20 pour un titulaire et un remplaçant sur deux à la semaine 14, convoités fidélisés un sur deux.
// Après la bascule : 21 jours de la saison suivante (courrier du départ, rien ne se bloque).
// Fichiers temporaires hors du disque C: (ALERTE-DISQUE-C.md, 22/12/2026) quand le dossier E: existe.
if (require('node:fs').existsSync('E:/Cadrage-Debordement/temp/tmp')) { require('node:fs').mkdirSync('E:/Cadrage-Debordement/temp/tmp/formation-entrainement', { recursive: true }); process.env.TMP = process.env.TEMP = process.env.TMPDIR = 'E:\\Cadrage-Debordement\\temp\\tmp\\formation-entrainement'; }
const fs = require('node:fs');
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 180000) });
const H = require('../tests/helpers/carriere-monde.cjs');
const P = require('../native/engine/calendar-planning.cjs');
const { REGLES } = require('../native/engine/choix-formation.cjs');

const [g = '4242', plan = 'staff', r = '1', c = '102', sortie] = process.argv.slice(2);
const graine = Number(g), regle = r !== '0', CLUB = Number(c);
const CYCLES = {
  staff: null,
  alternance: ['team', 'recovery', 'skills', 'recovery', 'strength', 'recovery', 'speed', 'recovery'],
  fraicheur: ['recovery', 'video', 'tactics', 'recovery', 'skills', 'video', 'recovery', 'tactics'],
  periodise: ['strength', 'team', 'skills', 'speed', 'kicking'],
  travail: ['strength', 'team', 'skills', 'speed', 'kicking', 'team', 'strength', 'skills'],
};
if (!(plan in CYCLES)) throw Error('plan inconnu : ' + plan);
const LIBELLE = { strength: 'Force', team: 'Ateliers par poste', skills: 'Passes et appuis', recovery: 'Récupération', video: 'Vidéo', tactics: 'Mise en place', speed: 'Vitesse', kicking: 'Jeu au pied' };
for (const [kind, label] of Object.entries(LIBELLE)) if (!P.CATALOGUE.some(o => o.kind === kind && o.label === label)) throw Error('hors catalogue : ' + kind + ' ' + label);

const t0 = Date.now();
const jeu = H.ouvrir({ testVm: true, rapide: true, seed: graine, choixFormation: regle });
const run = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
const ctx = () => lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})');
const out = { graine, plan, regle, club: CLUB, semaines: [], refus: {}, centre: {}, bloque: null };
const refus = (quoi, rep) => { if (!rep.ok) out.refus[quoi] = (out.refus[quoi] || 0) + 1; return rep; };
const jour = (date, n) => new Date(Date.parse(date) + n * 864e5).toISOString().slice(0, 10);

run(`globalThis.sondeNiveau=ids=>{const L=new Map(S.clubs[S.club].players.map(p=>[p.id,p]));const o={};for(const id of ids){const p=L.get(id);if(!p)continue;
  const a=p.attributesV2||nativeAttributeStore.project(p).attributesV2,v=Object.values(a);o[id]=[p.rating+(p.dev?.xp||0)+(p.dev?.etale?.n||0),v.reduce((x,y)=>x+y,0)/v.length,p.age];}return o;};
 globalThis.sondeXV=()=>{const L=S.clubs[S.club].players,ids=new Set((S.lineup||[]).filter(x=>typeof x==='string')),xv=ids.size>=15?L.filter(p=>ids.has(p.id)):[...L].filter(p=>!p.injury).sort((a,b)=>b.rating-a.rating).slice(0,15);
  return {fatigue:xv.reduce((n,p)=>n+(p.physicalLoad?.fatigue||0),0)/xv.length,condition:xv.reduce((n,p)=>n+p.condition,0)/xv.length,note:xv.reduce((n,p)=>n+p.rating,0)/xv.length};};
 globalThis.sondeJeune=id=>{const p=S.development.academy.find(q=>q.id===id)||S.clubs[S.club].players.find(q=>q.id===id);if(!p)return null;
  return {niveau:p.rating+(p.dev?.xp||0)+(p.dev?.etale?.n||0)+(p.dev?.specialization?.xp||0),minutes:CDNativeAcademy.minutes(S,id),a:{...(p.attributesV2||nativeAttributeStore.project(p).attributesV2)},fatigue:p.youthLoad?.[4]??p.physicalLoad?.fatigue??0,condition:p.condition};};
 globalThis.sondeRang=()=>{const l=S.worldMode?.leagues||{};for(const L of Object.values(l)){const m=L.members||L.clubs||[];if(m.includes(S.club)){const t=m.map(i=>S.clubs[i]).filter(Boolean).sort((a,b)=>b.points-a.points||(b.pf-b.pa)-(a.pf-a.pa));return {rang:t.findIndex(x=>x.id===S.club)+1,sur:t.length};}}return null;};`);

let model = H.creer(jeu, CLUB);
if (regle !== (run('S.choixFormation===1') === true)) throw Error('marque inattendue');
refus('academy_activate', jeu.brut('academy_activate', { ...ctx(), confirmed: true }));
model = jeu.regler(jeu.call('snapshot'));

// Centre : groupes fixés au départ, mêmes jeunes d'un plan à l'autre (tri par identifiant).
const candidats = lire("S.development.academy.filter(p=>!p.injury&&p.age<=19&&p.dev.potential-p.rating>=10).sort((a,b)=>a.id<b.id?-1:1).map(p=>p.id)");
const FOCUS = ['technique', 'mental', 'physique'], SPECS = ['puissance', 'vitesse', 'endurance', 'technique'];
const G = { accompagnes: candidats.slice(0, 3), temoin: candidats.slice(3, 4), specialises: candidats.slice(4, 8) };
const debutJeunes = {};
for (const id of [...G.accompagnes, ...G.temoin, ...G.specialises]) debutJeunes[id] = lire(`sondeJeune(${JSON.stringify(id)})`);
G.specialises.forEach((id, i) => refus('academy_specialize', jeu.brut('academy_specialize', { ...ctx(), playerId: id, kind: SPECS[i], confirmed: true })));
const effectif = lire('S.clubs[S.club].players.map(p=>p.id)');
const debut = lire(`sondeNiveau(${JSON.stringify(effectif)})`), caisseDebut = lire('S.clubs[S.club].cash');

// Programme : chaque lundi, les séances à venir des deux semaines sont remplacées selon le cycle du plan (rang dans sa semaine).
function programmer() {
  const cycle = CYCLES[plan]; if (!cycle) return;
  const today = model.meta.calendarToday, libre = plan === 'periodise', fin = jour(P.weekStart(today), libre ? 6 : 13), rangs = {};
  if (libre) {
    if (!matchs.length || (model.calendarPlanning.fixtures || model.calendar || []).some(x => x.date >= today && x.date <= fin)) return;
    semainesDures++;
    if (!model.meta.trained && !model.calendarPlanning.sessions.some(x => x.date >= today && x.date <= fin)) {
      cycle.forEach((kind, i) => { const rep = refus('calendar_session_add', jeu.brut('calendar_session_add', { date: jour(today, i), kind, label: LIBELLE[kind] })); if (rep.ok) model = rep.model; });
      return;
    }
  }
  for (const s of [...model.calendarPlanning.sessions].sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : a.id < b.id ? -1 : 1)) {
    const lundi = P.weekStart(s.date), rang = rangs[lundi] = (rangs[lundi] ?? -1) + 1;
    if (s.completed || s.date < today || s.date > fin || (model.meta.trained === true && lundi === P.weekStart(today))) continue;
    const kind = cycle[rang % cycle.length];
    if (s.kind === kind) continue;
    const rep = refus('calendar_session', jeu.brut('calendar_session', { sessionId: s.sourceId ?? s.id, kind, label: LIBELLE[kind] }));
    if (rep.ok) model = rep.model;
  }
}

let semainesDures = 0, stage = null, mentors = 0, blesses = new Set(), blessures = 0, matchs = [], convoites = [], lundi = null, semaine = run('S.worldMode.week'), effetsSemaine = [];
function centreSemaine() {
  const w = run('S.worldMode.week');
  // Accompagnement : un jeune par semaine, à tour de rôle.
  // (Une commande refusée arrête la simulation rapide : chaque geste est vérifié avant d'être demandé.)
  const k = mentors % 3;
  if (lire(`!(S.v72Youth?.mentors||[]).some(x=>x.season===S.season&&x.week===(S.franceMode?.week??S.round))&&S.clubs[S.club].cash>200000&&S.development.academy.some(p=>p.id===${JSON.stringify(G.accompagnes[k])})`)) {
    const rep = refus('academy_mentor', jeu.brut('academy_mentor', { ...ctx(), playerId: G.accompagnes[k], focus: FOCUS[k], confirmed: true }));
    if (rep.ok) mentors++;
  }
  // Stage U20 à la semaine 14 : un titulaire et un remplaçant sur deux, les autres servent de témoins.
  if (!stage && w >= 14) {
    const hors = new Set([...G.accompagnes, ...G.temoin, ...G.specialises]);
    const rang = lire("S.development.academy.filter(p=>p.age<=20&&!p.injury&&p.dev.potential-p.rating>=4&&!(S.v78to81?.loans||[]).some(x=>x.id===p.id)).sort((a,b)=>CDNativeAcademy.minutes(S,b.id)-CDNativeAcademy.minutes(S,a.id)||(a.id<b.id?-1:1)).map(p=>p.id)").filter(id => !hors.has(id));
    const titulaires = rang.slice(0, 4), remplacants = rang.slice(-4);
    stage = { semaine: w, groupes: { titulairesStage: titulaires.filter((x, i) => i % 2 === 0), titulairesTemoins: titulaires.filter((x, i) => i % 2), remplacantsStage: remplacants.filter((x, i) => i % 2 === 0), remplacantsTemoins: remplacants.filter((x, i) => i % 2) }, avant: {}, apres: null };
    for (const id of [...titulaires, ...remplacants]) stage.avant[id] = lire(`sondeJeune(${JSON.stringify(id)})`);
    for (const id of [...stage.groupes.titulairesStage, ...stage.groupes.remplacantsStage]) refus('academy_u20', jeu.brut('academy_u20', { ...ctx(), playerId: id, confirmed: true }));
    stage.justeApres = Object.fromEntries(Object.keys(stage.avant).map(id => [id, lire(`sondeJeune(${JSON.stringify(id)})`)]));
  }
  if (stage && !stage.apres && w >= stage.semaine + 12) stage.apres = Object.fromEntries(Object.keys(stage.avant).map(id => [id, lire(`sondeJeune(${JSON.stringify(id)})`)]));
  model = jeu.call('snapshot');
}
function courrier() {
  // Jeune convoité : la lettre du directeur du centre ; on fidélise un jeune sur deux.
  for (const m of lire("(S.clubMail?.mails||[]).filter(m=>m.type==='jeune_convoite'&&!m.reponse&&!m.answered&&!m.choice).map(m=>({id:m.id,player:m.player,date:m.date}))")) {
    if (convoites.some(x => x.id === m.id)) continue;
    const possible = lire(`CDNativeAcademy.fidelisation(S,${JSON.stringify(m.player)}).refus===''`), choix = convoites.length % 2 === 0 && possible ? 'fideliser' : 'laisser', caisse = lire('S.clubs[S.club].cash');
    const prix = lire(`CDNativeAcademy.fidelisation(S,${JSON.stringify(m.player)}).prix??null`);
    const rep = refus('club_mail_reply', jeu.brut('club_mail_reply', { id: m.id, choice: choix }));
    if (rep.ok) model = rep.model;
    convoites.push({ ...m, semaine: run('S.worldMode.week'), choix, prix, paye: caisse - lire('S.clubs[S.club].cash'), ok: rep.ok, erreur: rep.ok ? undefined : rep.error });
  }
}
function releve() {
  const L = lire("S.clubs[S.club].players.filter(p=>p.injury).map(p=>p.id)");
  for (const id of L) if (!blesses.has(id)) blessures++;
  blesses = new Set(L);
}
function avancer(limite) {
  for (let garde = 0; garde < limite && run("S.phase!=='ended'"); garde++) {
    model = jeu.regler(model);
    const today = model.meta.calendarToday, l = P.weekStart(today);
    if (l !== lundi) { lundi = l; programmer(); centreSemaine(); effetsSemaine.push(model.calendarPlanning.week?.effects || null); }
    courrier(); releve();
    if (model.meta.calendarCadence?.matchReady && model.next) {
      const xv = lire('sondeXV()');
      model = H.jouerLeMatch(jeu, model);
      matchs.push({ date: today, ...xv });
    } else if (model.meta.calendarCadence?.canAdvance) model = jeu.call('advance_day', { fromDate: today });
    else if (model.live) model = jeu.regler(jeu.call('finish_round'));
    else throw Error('journée bloquée : ' + today);
  }
}
const moy = (l, k) => l.length ? Math.round(l.reduce((n, x) => n + x[k], 0) / l.length * 10) / 10 : null;
try {
  avancer(Number(process.env.SONDE_JOURS || 450));
  if (process.env.SONDE_ETAT) fs.writeFileSync(process.env.SONDE_ETAT, JSON.stringify(jeu.bridge.vm.etat()));
  if (run("S.phase!=='ended'")) throw Error('saison non terminée en 450 jours');
  const fin = lire(`sondeNiveau(${JSON.stringify(effectif)})`), club = lire('(({won,drawn,lost,points,pf,pa,cash,morale})=>({won,drawn,lost,points,pf,pa,cash,morale}))(S.clubs[S.club])');
  const restes = Object.keys(fin), gain = (k, f = () => true) => { const l = restes.filter(id => f(debut[id][2])); return l.length ? Math.round(l.reduce((n, id) => n + fin[id][k] - debut[id][k], 0) / l.length * 1000) / 1000 : null; };
  out.saison = { jours: null, fin: model.meta.calendarToday, matchs: matchs.length, club, rang: lire('sondeRang()'),
    fatigueXV: moy(matchs, 'fatigue'), conditionXV: moy(matchs, 'condition'), blessures, moralGroupe: lire('S.morale'),
    effectif: { debut: effectif.length, restes: restes.length }, niveauGagneParJoueur: gain(0), qualitesGagneesParJoueur: gain(1), niveauGagneMoins24: gain(0, a => a <= 23), niveauGagne24a29: gain(0, a => a > 23 && a < 30), niveauGagne30etPlus: gain(0, a => a >= 30),
    effetsMoyens: Object.fromEntries(['fatigue', 'condition', 'avants', 'arrieres', 'cohesion', 'blessure', 'moral'].map(a => [a, moy(effetsSemaine.filter(Boolean), a)])) };
  // Niveau gagné par joueur resté au club (les départs faussent une somme).
  // Centre.
  const somme = (d, l) => Math.round(l.reduce((t, k) => t + (d[k] || 0), 0) * 100) / 100;
  const bilanJeune = (id, familles) => { const a = debutJeunes[id], b = lire(`sondeJeune(${JSON.stringify(id)})`); if (!b) return { id, parti: true }; const d = {}; for (const k in b.a) d[k] = b.a[k] - a.a[k];
    return { id, niveau: Math.round((b.niveau - a.niveau) * 100) / 100, minutes: b.minutes, total: somme(d, Object.keys(d)), familles: Object.fromEntries(Object.entries(familles).map(([n, l]) => [n, somme(d, l)])) }; };
  out.centre.accompagnement = { seances: mentors, jeunes: G.accompagnes.map((id, i) => ({ focus: FOCUS[i], ...bilanJeune(id, REGLES.accompagnement.familles) })), temoin: G.temoin.map(id => bilanJeune(id, REGLES.accompagnement.familles)) };
  out.centre.specialisation = G.specialises.map((id, i) => ({ choix: SPECS[i], ...bilanJeune(id, REGLES.specialisation.familles) }));
  if (stage) { const fin = stage.apres || Object.fromEntries(Object.keys(stage.avant).map(id => [id, lire(`sondeJeune(${JSON.stringify(id)})`)]));
    out.centre.stage = { semaine: stage.semaine, mesureApres12: !!stage.apres, groupes: Object.fromEntries(Object.entries(stage.groupes).map(([n, ids]) => { const l = ids.filter(id => fin[id]);
      return [n, { n: l.length, niveau: Math.round(l.reduce((t, id) => t + fin[id].niveau - stage.avant[id].niveau, 0) / l.length * 100) / 100, minutes: Math.round(l.reduce((t, id) => t + fin[id].minutes - stage.avant[id].minutes, 0) / l.length),
        fatigueJusteApres: Math.round(l.reduce((t, id) => t + stage.justeApres[id].fatigue - stage.avant[id].fatigue, 0) / l.length), conditionJusteApres: Math.round(l.reduce((t, id) => t + stage.justeApres[id].condition - stage.avant[id].condition, 0) / l.length) }]; })) }; }
  out.centre.convoites = { lettres: convoites, sansProtection: lire('CDNativeAcademy.convoites(S).map(x=>({id:x.p.id,tir:x.tir,chance:x.chance}))') };
  // Bascule, puis trois semaines de la saison suivante.
  const centreAvant = lire('S.development.academy.map(p=>p.id)'), caisse = lire('S.clubs[S.club].cash');
  // Intersaison : les journées se jouent jusqu'à la réouverture avant « Saison suivante » (international-native.cjs, checkSeason).
  const attente = () => lire("(()=>{const d=S.national?.career?.date??null,o=(typeof CDReprise!=='undefined'?CDReprise.jourOuverture(S):null)??CDWorldCareer.nextOpening(S);return d!==null&&o!==null&&d<o?d:null;})()");
  for (let j = 0, d; j < 90 && (d = attente()); j++) { model = jeu.regler(model); courrier(); model = jeu.call('advance_day', { fromDate: d }); }
  model = jeu.regler(model);
  if (model.meta.canAdvanceSeason !== true) throw Error('bascule refusée : ' + JSON.stringify(model.meta.continuePlan || null).slice(0, 300));
  model = jeu.regler(jeu.call('next_season', { confirmed: true }));
  const apresBascule = lire(`sondeNiveau(${JSON.stringify(effectif)})`), ids2 = Object.keys(apresBascule);
  out.saison.niveauGagneApresBascule = ids2.length ? Math.round(ids2.reduce((n, id) => n + apresBascule[id][0] - debut[id][0], 0) / ids2.length * 1000) / 1000 : null;
  out.saison.qualitesGagneesApresBascule = ids2.length ? Math.round(ids2.reduce((n, id) => n + apresBascule[id][1] - debut[id][1], 0) / ids2.length * 1000) / 1000 : null;
  const centreApres = new Set(lire('S.development.academy.map(p=>p.id)')), pros = new Set(lire('S.clubs[S.club].players.map(p=>p.id)'));
  const ailleurs = id => lire(`(()=>{const a=(S.aiRoster?.academies||[]).find(a=>(a.players||[]).some(p=>p.id===${JSON.stringify(id)}));return a?a.clubId:null;})()`);
  out.bascule = { saison: run('S.season'), centre: { avant: centreAvant.length, apres: centreApres.size },
    partisAilleurs: centreAvant.filter(id => !centreApres.has(id) && !pros.has(id)).map(id => ({ id, club: ailleurs(id) })).filter(x => x.club !== null),
    lettresAnnonceesParties: null, caisse: { avant: caisse, apres: lire('S.clubs[S.club].cash') } };
  const annonces = new Set(convoites.map(x => x.player)), fidelises = new Set(convoites.filter(x => x.choix === 'fideliser' && x.ok).map(x => x.player));
  out.bascule.lettresAnnonceesParties = out.bascule.partisAilleurs.map(x => ({ ...x, annonce: annonces.has(x.id), fidelise: fidelises.has(x.id) }));
  lundi = null;
  for (let j = 0; j < 21; j++) {
    model = jeu.regler(model); courrier();
    if (model.meta.calendarCadence?.matchReady && model.next) model = H.jouerLeMatch(jeu, model);
    else if (model.meta.calendarCadence?.canAdvance) model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    else throw Error('saison suivante bloquée : ' + model.meta.calendarToday);
  }
  out.bascule.courriersDepart = lire("(S.clubMail?.mails||[]).filter(m=>m.type==='jeune_parti').map(m=>({id:m.id,date:m.date,player:m.player}))");
  out.bascule.jourAtteint = model.meta.calendarToday;
  run('validateCareer(S)');
  out.bascule.controleCarriere = 'ok';
} catch (e) { out.bloque = { date: model?.meta?.calendarToday, semaine: run('S.worldMode?.week'), erreur: String(e.message || e).slice(0, 600) }; }
out.partiel = { semainesDures, mentors, convoites, stage: stage && stage.semaine, blessures, effets: effetsSemaine.slice(-6) };
out.duree = Math.round((Date.now() - t0) / 1000);
out.matchs = matchs.map(m => Math.round(m.fatigue) + '/' + Math.round(m.condition)).join(' ');
try { jeu.fermer(); } catch (e) { /* déjà fermé */ }
const texte = JSON.stringify(out, null, 1);
if (sortie) fs.writeFileSync(sortie, texte); else console.log(texte);
