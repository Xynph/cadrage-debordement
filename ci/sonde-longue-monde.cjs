'use strict';
// Sonde longue du mode Monde (audit du 22/12/2026, points W1, X7, X8) : joue UNE carrière Monde saison après saison et
// relève à chaque fin de saison ce que devient le monde (notes, âges, effectifs, joueurs libres, jeunes, argent des
// clubs), le poids de la sauvegarde et sa distance aux plafonds durs, la mémoire du processus et la durée de la saison.
// Mesure seule : rien n'est corrigé, aucun attendu de test. Trop lourde pour une demande de fusion : lancée à la main
// ou par .github/workflows/sonde-longue.yml, jamais par la batterie.
//
//   node --max-old-space-size=6000 ci/sonde-longue-monde.cjs --graine 7 --saisons 12 --sortie g7.json
//   node ci/sonde-longue-rapport.cjs g7.json g4242.json > rapport.md
//
// Le manager (mêmes décisions pour toutes les graines) : club 29, cadence hebdomadaire, matchs délégués, feuille
// automatique, rendez-vous réglés au plus neutre, prolongations laissées au directeur sportif (réglage par défaut du
// jeu). Une seule décision propre : au début de chaque saison, il signe des joueurs libres pour retrouver, poste par
// poste, la composition de son effectif de départ (au plus RECRUES_MAX, jamais meilleurs que son 15e joueur).
//
// Options : --club 29, --budget-minutes N (arrêt propre avant le délai de la CI), --controle-semaines 4 (cadence du
// contrôle de sauvegarde en cours de saison), --garde (code de sortie 1 si un garde-fou large est franchi : carrière
// bloquée, sauvegarde refusée ou au-delà de --garde-plafond 0.9 d'un plafond, mémoire au-delà de --garde-memoire-mo).
// --conditions jeu : sans le mode rapide du harnais, donc comme le jeu (sauvegarde écrite et validée à chaque commande,
// copie d'annulation, connaissance projetée) ; à lancer avec la mémoire du jeu (--max-old-space-size=2048
// --max-semi-space-size=32, native/godot/engine_bridge.gd) pour savoir si elle suffit. Plus lent ; cadence hebdomadaire dans les deux cas.
// L'état de la sonde est écrit après chaque saison : un arrêt brutal garde les saisons déjà relevées.
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 1800000) });
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { execFileSync } = require('node:child_process');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');

const args = process.argv.slice(2);
const opt = (nom, defaut) => { const i = args.indexOf(nom); return i >= 0 ? args[i + 1] : defaut; };
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 12)), CLUB = Number(opt('--club', 29));
const SORTIE = opt('--sortie', null), BUDGET_MIN = Number(opt('--budget-minutes', 0)), CADENCE = Number(opt('--controle-semaines', 4));
const GARDE = args.includes('--garde'), GARDE_PLAFOND = Number(opt('--garde-plafond', 0.9)), GARDE_MEMOIRE_MO = Number(opt('--garde-memoire-mo', 0));
const CONDITIONS = opt('--conditions', 'rapide');
if (!['rapide', 'jeu'].includes(CONDITIONS)) { console.error('--conditions rapide|jeu'); process.exit(2); }
// Tableaux que le moteur découpe lui-même en blocs de 2000 (player-knowledge.cjs, BLOCK) : un bloc plein est normal.
const ANNEAUX = ['potentialEvolution.records[]', 'playerKnowledge.records[]'];
// « octets » : texte brut contre le plafond de l'export (24 Mio) ; dépassé dès la saison 1, l'export se compresse alors
// (« exportCompresse » est la vraie distance). Ce n'est pas la sauvegarde du jeu (« profil », 64 Mio) : pas une alerte.
// « centre » : le moteur remplit les centres jusqu'à 75 puis s'arrête de lui-même, la saturation est normale.
const SANS_ALERTE = ['octets', 'centre'];
const RECRUES_MAX = 8, REFUS_MAX = 6;
// Plafonds durs de la validation (dist/saves.js, safeTree) qui ne sont pas portés par l'édition.
// libres et marché : min(1900, clubs × 20) ; profil : fichier donnees.json écrit par le jeu (native/engine/profile-safety.cjs).
const PLAFONDS = { connaissance: 460000, evolution: 600000, tableau: 2000, cles: 2000, chaine: 6000, profondeur: 35, effectif: 100, centre: 75, planning: 1800, profilOctets: 64 * 1024 * 1024 };

const t0 = Date.now();
const minutes = () => Math.round((Date.now() - t0) / 6000) / 10;
const mo = n => Math.round(n / 1048576 * 10) / 10;
let sha = null; try { sha = execFileSync('git', ['rev-parse', 'HEAD'], { cwd: path.join(__dirname, '..'), encoding: 'utf8' }).trim(); } catch { /* hors dépôt */ }
const rapport = {
  schema: 'sonde-longue-monde-v1', graine: GRAINE, conditions: CONDITIONS, memoireNode: process.execArgv.join(' '), club: CLUB, saisonsDemandees: SAISONS, source: sha, node: process.version,
  plateforme: process.platform + ' ' + process.arch, debut: new Date(t0).toISOString(), etat: 'en cours', arret: null,
  plafonds: null, creation: null, saisons: [], refusSauvegarde: [], alertes: [],
};
const ecrire = () => { if (SORTIE) { fs.writeFileSync(SORTIE + '.tmp', JSON.stringify(rapport)); fs.renameSync(SORTIE + '.tmp', SORTIE); } };

// ------------------------------------------------------------------ code évalué dans le moteur (lecture seule de S)
const OUTILS = `
globalThis.__sl={
 q(l){const v=l.filter(x=>Number.isFinite(x)).sort((a,b)=>a-b),n=v.length;if(!n)return null;const p=f=>v[Math.min(n-1,Math.floor(f*(n-1)+0.5))],r=x=>Math.round(x*10)/10;
  return {n,moy:r(v.reduce((s,x)=>s+x,0)/n),min:v[0],p10:p(0.1),med:p(0.5),p90:p(0.9),max:v[n-1]};},
 tranches(l){const b=[50,60,70,75,80,85,90],o=new Array(b.length+1).fill(0);for(const x of l){let i=0;while(i<b.length&&x>=b[i])i++;o[i]++;}return o;},
 ages(l){const o={m21:0,a22_25:0,a26_29:0,a30_32:0,p33:0};for(const a of l){if(a<=21)o.m21++;else if(a<=25)o.a22_25++;else if(a<=29)o.a26_29++;else if(a<=32)o.a30_32++;else o.p33++;}return o;},
 jeunes(c){try{return __JEUNES__;}catch(e){return null;}},
 plafond(c){try{return __PLAFOND__;}catch(e){return null;}},
 limite(c){try{return __LIMITE__;}catch(e){return null;}},
 releve(){
  this._lim=null;const q=this.q,f=budgetForces(),rec=nativeClubBudget.recettes(f),div={},tous=[];
  for(const c of S.clubs){const d=budgetLigue(c.id);if(!nativeClubBudget.DIVISIONS[d])continue;(div[d]=div[d]||[]).push(c);}
  const moy=l=>l.length?l.reduce((s,x)=>s+x,0)/l.length:null;
  const out={saison:S.season,phase:S.phase,semaine:S.round,semaineEco:S.economy?.week??null,divisions:{}};
  let jeunesTotal=0,jeunesConnus=true;
  for(const [d,clubs] of Object.entries(div)){
   const P=clubs.flatMap(c=>c.players||[]);tous.push(...P);
   const masses=clubs.map(c=>Math.round(budgetMasse(c)*52)),recs=clubs.map(c=>Math.round(rec.get(c.id)||0));
   const dettes=clubs.map(c=>Math.round((typeof worldClub==='function'?worldClub(c.id)?.debt:0)||0));
   const plaf=clubs.map(c=>this.plafond(c)),lim=clubs.map(c=>this.limite(c)),jn=clubs.map(c=>this.jeunes(c));
   if(jn.some(x=>x===null))jeunesConnus=false;else jeunesTotal+=jn.reduce((s,x)=>s+x,0);
   out.divisions[d]={clubs:clubs.length,joueurs:P.length,
    notes:q(P.map(p=>p.rating)),tranches:this.tranches(P.map(p=>p.rating)),
    potentiel:q(P.map(p=>p.dev?.potential??p.potential)),
    note23:q(clubs.map(c=>moy([...c.players].sort((a,b)=>b.rating-a.rating).slice(0,23).map(p=>p.rating)))),
    ages:q(P.map(p=>p.age)),agesTranches:this.ages(P.map(p=>p.age)),
    effectif:q(clubs.map(c=>c.players.length)),
    blesses:P.filter(p=>p.injury>0).length,
    salaireHebdo:q(P.map(p=>p.salary)),
    caisse:q(clubs.map(c=>Math.round(c.cash))),caisseNegative:clubs.filter(c=>c.cash<0).length,
    dette:q(dettes),endettes:dettes.filter(x=>x>0).length,netNegatif:clubs.filter((c,i)=>c.cash-dettes[i]<0).length,
    masse:q(masses),recettes:q(recs),masseSurRecettes:q(masses.map((m,i)=>recs[i]>0?Math.round(m/recs[i]*1000)/1000:NaN)),
    plafond:q(plaf.filter(x=>x!==null)),sansPlafond:plaf.filter(x=>x===Infinity).length,horsPlafond:plaf.some(x=>x===null)?null:masses.filter((m,i)=>m>plaf[i]).length,
    horsLimiteClub:lim.some(x=>x===null)?null:masses.filter((m,i)=>m>lim[i]).length,
    jeunes:jn.some(x=>x===null)?null:q(jn)};
  }
  const L=S.economy?.freeAgents||[];
  out.monde={clubs:S.clubs.length,joueurs:tous.length,notes:q(tous.map(p=>p.rating)),tranches:this.tranches(tous.map(p=>p.rating)),
   ages:q(tous.map(p=>p.age)),agesTranches:this.ages(tous.map(p=>p.age)),
   libres:L.length,libresNotes:q(L.map(p=>p.rating)),libresTranches:this.tranches(L.map(p=>p.rating)),libresAges:q(L.map(p=>p.age)),libresAgesTranches:this.ages(L.map(p=>p.age)),
   marche:(S.market||[]).length,jeunes:jeunesConnus?jeunesTotal:null,
   transferts:(S.economy?.transfers||[]).length,evenementsIA:(S.aiRoster?.events||[]).length,histoire:(S.history||[]).length};
  const me=S.clubs.find(c=>c.id===S.club),d=budgetLigue(me.id),rang=[...div[d]].sort((a,b)=>b.points-a.points||(b.pf-b.pa)-(a.pf-a.pa)).indexOf(me)+1;
  const tri=[...me.players].sort((a,b)=>b.rating-a.rating);
  out.joue={id:me.id,nom:me.name,division:d,rang,sur:div[d].length,points:me.points,v:me.won,n:me.drawn,d:me.lost,
   caisse:Math.round(me.cash),masse:Math.round(budgetMasse(me)*52),recettes:Math.round(rec.get(me.id)||0),effectif:me.players.length,
   note23:Math.round(moy(tri.slice(0,23).map(p=>p.rating))*10)/10,note15:Math.round(moy(tri.slice(0,15).map(p=>p.rating))*10)/10,
   age:Math.round(moy(me.players.map(p=>p.age))*10)/10,confiance:S.trust,jeunes:this.jeunes(me),
   enveloppe:S.budgetTransferts?.enveloppe??S.budgetTransferts?.total??null,depense:S.budgetTransferts?.depense??null,
   prolongationsDS:(S.manager?.contractDesk?.season===S.season?S.manager.contractDesk.decisions||[]:[]).length};
  return JSON.stringify(out);
 },
 // Parcours de l'état comme safeTree : nœuds (hors connaissance et évolution, comptées à part), plus grands tableaux,
 // objets et chaînes, profondeur. Ne valide rien : c'est la jauge, la validation est nativeValidateSaved(true).
 jauge(){
  const K=S.playerKnowledge,E=S.potentialEvolution;let n=0,k=0,e=0,prof=0,chaine=0,chaineOu='';
  const tabs=new Map(),objs=new Map(),note=(l,len,ou)=>{if(!(l.get(ou)>=len))l.set(ou,len);},haut=l=>[...l].map(([ou,len])=>[len,ou]).sort((a,b)=>b[0]-a[0]).slice(0,5);
  const visite=(v,p,ou,z)=>{
   if(z===1)k++;else if(z===2)e++;else n++;if(p>prof)prof=p;
   if(typeof v==='string'){if(v.length>chaine){chaine=v.length;chaineOu=ou;}}
   else if(Array.isArray(v)){note(tabs,v.length,ou);for(let i=0;i<v.length;i++)visite(v[i],p+1,p<3?ou+'[]':ou,z);}
   else if(v&&typeof v==='object'){const ks=Object.keys(v);note(objs,ks.length,ou);for(const c of ks){const x=v[c];visite(x,p+1,p<3?(ou?ou+'.':'')+(p===1&&/^\\d+$/.test(c)?'*':c):ou,z||(x===K&&K!==undefined?1:x===E&&E!==undefined?2:0));}}
  };
  visite(S,0,'',0);
  return JSON.stringify({noeuds:n,connaissance:k,evolution:e,profondeur:prof,chaine:[chaine,chaineOu],tableaux:haut(tabs),objets:haut(objs),
   rencontres:Math.max((S.worldMode?.fixtures||[]).length,(S.history||[]).length),libres:(S.economy?.freeAgents||[]).length,marche:(S.market||[]).length,
   effectifMax:Math.max(...S.clubs.map(c=>c.players.length)),centreMax:Math.max((S.development?.academy||[]).length,...(S.aiRoster?.academies||[]).map(a=>a.players.length)),
   planning:(S.calendarPlanning?.history||[]).length,plafondLibres:Math.min(1900,S.clubs.length*20)});
 },
 valider(){try{nativeValidateSaved(true);return JSON.stringify({ok:true});}catch(err){return JSON.stringify({ok:false,erreur:String(err&&err.message||err).slice(0,600)});}},
 sections(){return JSON.stringify(Object.entries(S).map(([c,v])=>[c,(JSON.stringify(v)||'').length]).sort((a,b)=>b[1]-a[1]).slice(0,14));},
 // Poids des champs des joueurs (tous clubs) : dit quel champ grossit avec les saisons.
 champsJoueurs(){const o={};let n=0;for(const c of S.clubs)for(const p of c.players){n++;for(const [c2,v] of Object.entries(p))o[c2]=(o[c2]||0)+(JSON.stringify(v)||'').length;}
  return JSON.stringify({joueurs:n,champs:Object.entries(o).sort((a,b)=>b[1]-a[1]).slice(0,10)});},
 effectif(){const me=S.clubs.find(c=>c.id===S.club),o={};for(const p of me.players)o[p.pos]=(o[p.pos]||0)+1;const t=[...me.players].sort((a,b)=>b.rating-a.rating);
  return JSON.stringify({n:me.players.length,postes:o,note15:t[Math.min(14,t.length-1)]?.rating??0});}
};`
  .replace('__JEUNES__', 'c.id===S.club?(S.development?.academy||[]).length:((S.aiRoster?.academies||[]).find(a=>a.clubId===c.id)?.players.length??0)')
  .replace('__PLAFOND__', '(()=>{const d=budgetLigue(c.id),p=budgetPlafondLigue(d);return p===null||p===undefined?Infinity:p+nativeClubBudget.creditAcademie(d,c.players,c.id);})()')
  .replace('__LIMITE__', '(this._lim||(this._lim=budgetLimites(false))).get(c.id)?.limite??Infinity');

// ------------------------------------------------------------------ la carrière
let jeu = null, model = null, dernier = { commande: 'ouvrir', saison: 0 };
const run = src => jeu.bridge.vm.run(src);
const lire = src => JSON.parse(run(src));
let picRss = 0, picTas = 0;
const memoire = () => { const m = process.memoryUsage(); if (m.rss > picRss) picRss = m.rss; if (m.heapUsed > picTas) picTas = m.heapUsed; return m; };

// Contrôle de sauvegarde : validation complète du jeu, taille du texte, jauge des plafonds. Toujours juste après une
// clôture de semaine ou « Saison suivante », là où le jeu fait lui-même cette validation complète (elle peut retoucher S :
// la carrière de la sonde suit donc le jeu, pas le harnais rapide au bit près).
function controle(saison, moment) {
  const tv = Date.now(), validation = lire('__sl.valider()'); validation.ms = Date.now() - tv; // l'horloge du moteur est figée : chrono pris ici
  const jauge = lire('__sl.jauge()');
  const texte = run('JSON.stringify(S)'), octets = Buffer.byteLength(texte, 'utf8');
  // Le profil du jeu range l'état comme une chaîne JSON dans donnees.json : même texte, échappé une fois de plus.
  const profilOctets = Buffer.byteLength(JSON.stringify(texte), 'utf8');
  const gzip = zlib.gzipSync(texte, { level: 6 }).length;
  const c = {
    saison, moment, semaine: run('S.round'), phase: run('S.phase'), valide: validation.ok, validationMs: validation.ms, erreur: validation.erreur || null,
    octets, mo: mo(octets), profilMo: mo(profilOctets), gzipMo: mo(gzip), ...jauge,
  };
  const L = rapport.plafonds;
  c.parts = {
    octets: octets / L.saveBytes, noeuds: jauge.noeuds / L.maxSaveNodes, connaissance: jauge.connaissance / PLAFONDS.connaissance,
    evolution: jauge.evolution / PLAFONDS.evolution, tableau: (jauge.tableaux.find(t => !ANNEAUX.includes(t[1])) || [0])[0] / PLAFONDS.tableau,
    exportCompresse: gzip * 4 / 3 / L.saveBytes, chaine: jauge.chaine[0] / PLAFONDS.chaine,
    profondeur: jauge.profondeur / PLAFONDS.profondeur, rencontres: jauge.rencontres / L.maxMatches,
    libres: jauge.libres / jauge.plafondLibres, marche: jauge.marche / jauge.plafondLibres, effectif: jauge.effectifMax / PLAFONDS.effectif,
    centre: jauge.centreMax / PLAFONDS.centre, planning: jauge.planning / PLAFONDS.planning, profil: profilOctets / PLAFONDS.profilOctets,
  };
  for (const cle of Object.keys(c.parts)) c.parts[cle] = Math.round(c.parts[cle] * 1000) / 1000;
  if (!validation.ok) rapport.refusSauvegarde.push({ saison, moment, semaine: c.semaine, erreur: validation.erreur });
  memoire();
  return c;
}

// La seule décision propre du manager : retrouver, poste par poste, la composition de l'effectif de départ.
function recruter(gabarit) {
  const journal = { signes: [], refus: [] };
  for (let tour = 0; tour < 40 && journal.signes.length < RECRUES_MAX && journal.refus.length < REFUS_MAX; tour++) {
    const e = lire('__sl.effectif()');
    const manques = Object.entries(gabarit).map(([pos, n]) => [pos, n - (e.postes[pos] || 0)]).filter(x => x[1] > 0).sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1));
    if (!manques.length) break;
    const vus = new Set([...journal.refus.map(r => r.id)]);
    let cible = null;
    for (const [pos] of manques) {
      cible = (model.market || []).filter(p => p.available && p.pos === pos && p.rating <= e.note15 && !vus.has(p.id)).sort((a, b) => b.rating - a.rating || (a.id < b.id ? -1 : 1))[0];
      if (cible) break;
    }
    if (!cible) break;
    dernier = { commande: 'recruit', saison: run('S.season') };
    const r = jeu.brut('recruit', { playerId: cible.id, salary: cible.salaireOuverture || cible.salary, years: 2, confirmed: true });
    const signe = r.ok && run(`S.clubs.find(c=>c.id===S.club).players.some(x=>x.id===${JSON.stringify(cible.id)})`);
    if (r.ok) model = jeu.regler(r.model);
    if (signe) journal.signes.push({ pos: cible.pos, age: cible.age, note: cible.rating, salaire: cible.salaireOuverture || cible.salary, prime: cible.fee ?? null });
    else journal.refus.push({ id: cible.id, pos: cible.pos, note: cible.rating, raison: r.ok ? 'non signé (' + (r.model?.negotiation?.status || 'négociation') + ')' : String(r.error).slice(0, 200) });
  }
  return journal;
}

function jouerSaison(n) {
  const controles = [];
  let tours = 0;
  for (let g = 0; g < 220; g++) {
    if (run('S.phase') === 'ended') return { tours, controles };
    dernier = { commande: 'rendez-vous', saison: n };
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') return { tours, controles };
    dernier = { commande: model.next ? 'match' : 'finish_round', saison: n };
    model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
    tours++; memoire();
    if (CADENCE > 0 && tours % CADENCE === 0 && run('S.phase') !== 'ended') controles.push(controle(n, 'semaine'));
  }
  throw Error('Saison sans fin : 220 semaines jouées sans atteindre la fin de saison.');
}

function arreter(etat, arret) { rapport.etat = etat; rapport.arret = arret; }

try {
  jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: CONDITIONS === 'rapide', seed: GRAINE });
  dernier = { commande: 'new_career', saison: 1 };
  model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB }));
  run(OUTILS);
  rapport.plafonds = { ...lire('JSON.stringify(CDWorldCareer.edition(S).limits)'), ...PLAFONDS };
  const gabarit = lire('__sl.effectif()').postes;
  rapport.creation = { minutes: minutes(), gabarit, releve: lire('__sl.releve()'), controle: controle(1, 'création'), sections: lire('__sl.sections()'), champsJoueurs: lire('__sl.champsJoueurs()'), rssMo: mo(memoire().rss) };
  ecrire();
  for (let n = 1; n <= SAISONS; n++) {
    const tSaison = Date.now(); picRss = 0; picTas = 0;
    const s = { n, recrutement: n > 1 ? recruter(gabarit) : null };
    s.debut = n > 1 ? lire('__sl.releve()') : rapport.creation.releve;
    const jouee = jouerSaison(n);
    s.tours = jouee.tours; s.controles = jouee.controles;
    s.fin = lire('__sl.releve()');
    s.controleFin = controle(n, 'fin de saison');
    s.sections = lire('__sl.sections()'); s.champsJoueurs = lire('__sl.champsJoueurs()');
    s.minutesSaison = Math.round((Date.now() - tSaison) / 6000) / 10;
    const tPassage = Date.now();
    dernier = { commande: 'next_season', saison: n };
    model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    s.minutesPassage = Math.round((Date.now() - tPassage) / 6000) / 10;
    s.controleApres = controle(n + 1, 'après « Saison suivante »');
    s.apres = lire('__sl.releve()');
    memoire();
    s.picRssMo = mo(picRss); s.picTasMo = mo(picTas); s.minutesCumul = minutes();
    rapport.saisons.push(s);
    ecrire();
    console.log(`graine ${GRAINE} (${CONDITIONS}) saison ${n} : ${s.minutesSaison} min (+${s.minutesPassage} passage), sauvegarde ${s.controleFin.mo} Mo, ${s.controleFin.noeuds} nœuds, ` +
      `pic RSS ${s.picRssMo} Mo, libres ${s.apres.monde.libres}, note monde ${s.apres.monde.notes.moy}` + (s.controleFin.valide ? '' : ' — SAUVEGARDE REFUSÉE : ' + s.controleFin.erreur));
    if (BUDGET_MIN > 0 && n < SAISONS && minutes() + (s.minutesSaison + s.minutesPassage) * 1.25 > BUDGET_MIN) {
      arreter('budget', { raison: 'Budget de temps atteint : ' + minutes() + ' min sur ' + BUDGET_MIN + ', la saison suivante ne tiendrait pas.', saison: n });
      break;
    }
  }
  if (rapport.etat === 'en cours') arreter('terminee', null);
} catch (erreur) {
  let ou = {}; try { ou = { saison: run('S.season'), semaine: run('S.round'), phase: run('S.phase') }; } catch { /* moteur indisponible */ }
  arreter('bloquee', { raison: String(erreur?.message || erreur).slice(0, 1500), commande: dernier.commande, ...ou, pile: String(erreur?.stack || '').split('\n').slice(1, 6).join(' | ').slice(0, 800) });
  console.log(`graine ${GRAINE} : CARRIÈRE BLOQUÉE (saison ${ou.saison}, semaine ${ou.semaine}, ${dernier.commande}) : ${rapport.arret.raison}`);
}
rapport.minutes = minutes();
rapport.picRssProcessusMo = Math.round(process.resourceUsage().maxRSS / 1024 * 10) / 10 || null;

// Garde-fous larges (version de nuit) : aucune valeur d'équilibre, seulement « la carrière va au bout sans approcher un mur ».
const tousControles = [rapport.creation?.controle, ...rapport.saisons.flatMap(s => [...s.controles, s.controleFin, s.controleApres])].filter(Boolean);
const pire = {};
for (const c of tousControles) for (const [cle, part] of Object.entries(c.parts)) if (!(pire[cle]?.part >= part)) pire[cle] = { part, saison: c.saison, moment: c.moment };
rapport.pires = pire;
if (rapport.etat === 'bloquee') rapport.alertes.push('Carrière bloquée : ' + rapport.arret.raison);
if (rapport.refusSauvegarde.length) rapport.alertes.push('Sauvegarde refusée ' + rapport.refusSauvegarde.length + ' fois, la première en saison ' + rapport.refusSauvegarde[0].saison + ' : ' + rapport.refusSauvegarde[0].erreur);
for (const [cle, p] of Object.entries(pire)) if (p.part >= GARDE_PLAFOND && !SANS_ALERTE.includes(cle)) rapport.alertes.push(`Plafond « ${cle} » à ${Math.round(p.part * 100)} % (saison ${p.saison}, ${p.moment})`);
if (GARDE_MEMOIRE_MO > 0 && rapport.picRssProcessusMo > GARDE_MEMOIRE_MO) rapport.alertes.push(`Mémoire : pic de ${rapport.picRssProcessusMo} Mo, au-delà de ${GARDE_MEMOIRE_MO} Mo`);
ecrire();
try { jeu?.fermer(); } catch { /* déjà fermé */ }
console.log(`graine ${GRAINE} : ${rapport.etat}, ${rapport.saisons.length} saison(s) en ${rapport.minutes} min` + (rapport.alertes.length ? '\nAlertes :\n - ' + rapport.alertes.join('\n - ') : ''));
process.exit(GARDE && rapport.alertes.length ? 1 : 0);
