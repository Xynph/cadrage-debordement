'use strict';
// Bilan d'équilibre d'une carrière Monde sur plusieurs saisons, avec les règles de la vraie partie (`partieJoueur` : renvoi du
// manager, règlement officiel, suspensions, joker médical…), jour par jour, sélections comprises. Le manager délègue tout :
// feuille composée par le staff, prolongations confiées au staff, aucun achat, aucune promotion. Lecture seule : aucun tirage ajouté.
// Relevés : blessés et durées, notes par maillot, progression par âge, confiance du conseil, finances, plafonds, mouvements, libres.
// Usage : node --max-old-space-size=3000 scripts/mesure-equilibre-saisons.cjs --graine 7 [--club 29] [--saisons 2] [--sortie m.json]
// Tableaux de plusieurs carrières : node scripts/tableau-equilibre.cjs m1.json m2.json …
// Mode d'emploi et premiers chiffres : docs/bilan-equilibre-20261224.md. Environ 1,5 Go : une carrière à la fois sur 8 Go.
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const fs = require('node:fs');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), CLUB = Number(opt('--club', 29)), SAISONS = Number(opt('--saisons', 2)), SORTIE = opt('--sortie', null);
const T0 = Date.now(), MINUTES = Number(opt('--minutes', Infinity)); // arrêt propre au-delà : les relevés faits sont gardés
const SEMAINES = Number(opt('--semaines', Infinity)); // essai court
// Championnats suivis en détail : ceux que le jeu propose pour un club français (world-model.cjs, defaultDetailedLeagues).
const LIGUES = opt('--ligues', 'elite,accession,nationale').split(',');
const jeu = ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: GRAINE });
const run = src => jeu.bridge.vm.run(src), lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: LIGUES }));

// Notes de match : lues au moment où le moteur les pose (même crochet que tests/homme-du-match-postes.cjs).
run(`globalThis.__notes=Array.from({length:15},()=>[0,0,0,0]);globalThis.__hdm=new Array(15).fill(0);(()=>{const o=CDMatchNotesMoteur.noter;CDMatchNotesMoteur.noter=function(j,c){const r=o.apply(this,arguments);
 if(c&&c.fini&&!c.journalReduit&&c.postes)for(const [id,n] of Object.entries(r.joueurs)){const k=c.postes[id]??-1;if(k<0||k>14)continue;if(r.hommeDuMatch===id)__hdm[k]++;if(n.minutes>=40){const t=__notes[k];t[0]++;t[1]+=n.note;t[2]+=n.note*n.note;if(n.note<5.5)t[3]++;}}
 return r;};})();0`);

const JOUEURS = `(()=>{const o={};for(const c of S.clubs)for(const p of c.players)o[p.id]=[c.id,Math.round(roleNote(p)*100)/100,p.rating,p.age,Math.max(0,Math.ceil(p.injury||0)),p.dev?.potential??null];for(const p of S.economy.freeAgents)o[p.id]=[-1,Math.round(roleNote(p)*100)/100,p.rating,p.age,Math.max(0,Math.ceil(p.injury||0)),p.dev?.potential??null];return o;})()`;
const SEMAINE = `(()=>{const f=[];for(const c of S.clubs)if(c.cash<0||c.id===S.club)f.push([c.id,Math.round(c.cash)]);const l=CDWorldCareer.leagueId(S,S.club),t=l==='guest'?[]:CDWorldCareer.rows(S,l);
 return {semaine:S.worldMode.week,date:CDWorldCareer.calendarToday(S),trust:S.trust,etape:S.national?.role?.club===false?'sans_club':S.renvoi?.etape??null,club:S.club,rang:t.findIndex(r=>r.clubId===S.club)+1,joues:t.find(r=>r.clubId===S.club)?.played??0,caisse:f};})()`;
const CLUBS = `(()=>{const F=budgetForces(),R=nativeClubBudget.recettes(F),L=budgetLimites(false),out=[];for(const c of S.clubs){const d=budgetLigue(c.id),lid=CDWorldCareer.leagueId(S,c.id);if(!nativeClubBudget.DIVISIONS[d])continue;
 const t=lid==='guest'?[]:CDWorldCareer.rows(S,lid),n=c.players.map(p=>roleNote(p)).sort((a,b)=>b-a),pl=budgetPlafondLigue(d),cr=nativeClubBudget.creditAcademie(d,c.players,c.id);
 out.push({id:c.id,nom:c.name,ligue:lid,cash:Math.round(c.cash),dette:Math.round(worldClub(c.id).debt||0),recettes:Math.round(R.get(c.id)||0),masse:Math.round(budgetMasse(c)*52),limite:L.get(c.id)?.limite??null,plafond:pl===null?null:pl+(cr||0),effectif:c.players.length,
  niveau:Math.round(n.reduce((a,b)=>a+b,0)/n.length*100)/100,niveau23:Math.round(n.slice(0,23).reduce((a,b)=>a+b,0)/Math.min(23,n.length)*100)/100,rang:t.findIndex(r=>r.clubId===c.id)+1,sur:t.length,objectif:S.clubDirections?.clubs?.[c.id]?.objective??null});}return out;})()`;
const LIBRES = `(()=>{const L=S.economy.freeAgents.map(p=>[Math.round(roleNote(p)*10)/10,p.age]);return {date:CDWorldCareer.calendarToday(S),n:L.length,n70:L.filter(x=>x[0]>=70).length,n75:L.filter(x=>x[0]>=75).length,n75jeunes:L.filter(x=>x[0]>=75&&x[1]<30).length};})()`;

const rapport = { graine: GRAINE, club: CLUB, regles: lire('{renvoi:!!S.renvoi,officielles:!!S.reglesOfficielles,joker:!!S.jokerMedical,feuille:S.manager.delegation.feuille,contrats:S.manager.delegation.contracts??null,difficulte:S.difficulty}'), saisons: [] };
const t0 = Date.now();
let avant = lire(JOUEURS), saison;
const etat = () => {
  const j = lire(JOUEURS), s = lire(SEMAINE), blesses = {}, effectif = {};
  for (const [id, x] of Object.entries(j)) {
    const a = avant[id];
    if (x[0] >= 0) { effectif[x[0]] = (effectif[x[0]] || 0) + 1; if (x[4] > 0) blesses[x[0]] = (blesses[x[0]] || 0) + 1; }
    // Nouvelle blessure : valide au relevé précédent, blessé maintenant ; ou blessé et reparti pour nettement plus long.
    if (x[4] > 0 && x[0] >= 0 && a && a[4] === 0) (saison.blessures[x[0]] ||= []).push(x[4]);
    if (a && a[0] !== x[0]) saison.mouvements[a[0] < 0 ? 'libreVersClub' : x[0] < 0 ? 'clubVersLibre' : 'clubVersClub']++;
  }
  avant = j;
  s.blesses = blesses;
  if (saison.semaines.at(-1)?.semaine !== s.semaine) saison.semaines.push(s); else saison.semaines[saison.semaines.length - 1] = s;
  if (!saison.libres.some(l => l.date.slice(0, 7) === s.date.slice(0, 7))) saison.libres.push(lire(LIBRES)); // une fois par mois
};
const ecrire = () => { if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport)); };
for (let n = 1; n <= SAISONS; n++) {
  saison = { saison: n, blessures: {}, mouvements: { libreVersClub: 0, clubVersLibre: 0, clubVersClub: 0 }, semaines: [], libres: [lire(LIBRES)], debut: lire(CLUBS), objectifs: lire('S.nativeBoardCalendar?.objectives??[]') };
  rapport.saisons.push(saison);
  const joueursDebut = lire(JOUEURS); avant = joueursDebut;
  let semaine = run('S.worldMode.week');
  for (let garde = 0; garde < 500 && run('S.phase') !== 'ended' && semaine < SEMAINES && Date.now() - T0 < MINUTES * 60000; garde++) {
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') break;
    if (model.meta.calendarCadence?.matchReady && model.next) model = jouerLeMatch(jeu, model);
    else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    const w = run('S.worldMode.week');
    if (w !== semaine) { semaine = w; etat(); if (w % 5 === 0) process.stderr.write(`g${GRAINE} c${CLUB} s${n} sem. ${w}, ${Math.round((Date.now() - t0) / 1000)} s\n`); }
  }
  etat();
  saison.fin = lire(CLUBS); saison.renvoi = lire('S.renvoi??null'); saison.bilans = lire('(S.careerManagement?.boardHistory||[]).map(b=>[b.season,b.round,b.before??null,b.after??null])');
  saison.blessuresClubJoue = lire('S.blessuresSaison??null');
  saison.notes = lire('__notes'); saison.hdm = lire('__hdm'); run('__notes.forEach(t=>t.fill(0));__hdm.fill(0);0');
  const joueursFin = lire(JOUEURS); ecrire();
  if (run('S.phase') !== 'ended') { saison.incomplete = true; ecrire(); break; }
  model = jeu.regler(jeu.call('snapshot')); // conférence ou rendez-vous né avec la fin de saison
  // Intersaison jour par jour, jusqu'au jour où « Nouvelle saison » s'ouvre (le modèle réduit ne porte pas ce bouton).
  for (let j = 0; j < 120 && run('S.national.career.date<CDReprise.jourOuverture(S)'); j++) model = jeu.regler(jeu.call('advance_day', { fromDate: run('S.national.career.date') }));
  model = jeu.regler(jeu.call('next_season', { confirmed: true }));
  saison.apresBascule = lire(CLUBS); saison.libres.push(lire(LIBRES));
  const apres = lire(JOUEURS);
  saison.bascule = { libreVersClub: 0, clubVersLibre: 0, clubVersClub: 0, partis: 0, nouveaux: 0 };
  for (const [id, a] of Object.entries(joueursFin)) { const x = apres[id]; if (!x) saison.bascule.partis++; else if (a[0] !== x[0]) saison.bascule[a[0] < 0 ? 'libreVersClub' : x[0] < 0 ? 'clubVersLibre' : 'clubVersClub']++; }
  saison.bascule.nouveaux = Object.keys(apres).filter(id => !joueursFin[id]).length;
  // Progression : joueurs présents au début de la saison et après la bascule ; âge au début de la saison.
  saison.ages = {}; // âge → [joueurs, note avant, note en fin de saison, note après la bascule] (sommes)
  for (const [id, x] of Object.entries(joueursDebut)) if (apres[id] && joueursFin[id] && x[0] >= 0) { const a = saison.ages[x[3]] ||= [0, 0, 0, 0]; a[0]++; a[1] += x[1]; a[2] += joueursFin[id][1]; a[3] += apres[id][1]; }
  const debut = Object.values(joueursDebut).filter(x => x[0] >= 0), fin = Object.values(apres).filter(x => x[0] >= 0), moyenne = v => v.reduce((a, b) => a + b, 0) / v.length;
  saison.monde = { avant: { n: debut.length, note: moyenne(debut.map(x => x[1])), age: moyenne(debut.map(x => x[3])), n80: debut.filter(x => x[1] >= 80).length, n85: debut.filter(x => x[1] >= 85).length }, apres: { n: fin.length, note: moyenne(fin.map(x => x[1])), age: moyenne(fin.map(x => x[3])), n80: fin.filter(x => x[1] >= 80).length, n85: fin.filter(x => x[1] >= 85).length } };
  saison.minutes = Math.round((Date.now() - t0) / 60000); ecrire();
  console.log(`graine ${GRAINE} club ${CLUB} saison ${n} : ${saison.minutes} min, confiance ${saison.semaines.at(-1).trust}, renvois ${saison.renvoi?.renvois?.length ?? '-'}`);
}
ecrire();
jeu.fermer();
