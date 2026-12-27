'use strict';
// Condition remontée jour par jour (recuperation-semaine.cjs) : blessures et fraîcheur du club du manager sur une saison Monde
// jouée jour par jour avec les règles d'une vraie partie, matchs confiés au staff. À comparer avec l'ancienne règle, même graine.
// Usage : node --max-old-space-size=3000 scripts/sonde-recuperation-semaine.cjs --graine 7 [--club 29] [--ancien] [--semaines 60] [--minutes 0]
//   --minutes n : s'arrête proprement après n minutes (relevé partiel, à comparer par match joué).
// Une ligne JSON : matchs, blessures (nombre, semaines, au match / à la séance), condition du XV la veille et au coup d'envoi,
// dilemmes et courriers de fatigue, victoires.
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), CLUB = Number(opt('--club', 29)), SEMAINES = Number(opt('--semaines', 60)), ANCIEN = args.includes('--ancien'), MINUTES = Number(opt('--minutes', 0)) || Infinity;
const jeu = ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: GRAINE });
const run = src => jeu.bridge.vm.run(src), lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
if (ANCIEN) run('globalThis.nativeAncienRecupSemaine=true');
// Nouveaux blessés du club, comptés autour de la séance et de l'après-match.
run(`globalThis.__bless={trainWeek:0,applyMatchInjuries:0};for(const nom of Object.keys(__bless)){const o=globalThis[nom];globalThis[nom]=function(){const c=S.clubs[S.club],a=new Set(c.players.filter(p=>p.injury>0).map(p=>p.id)),r=o.apply(this,arguments);
 __bless[nom]+=c.players.filter(p=>p.injury>0&&!a.has(p.id)).length;return r;};}0`);
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
const XV = "(()=>{const x=S.clubs[S.club].players.filter(p=>!(p.injury>0)).sort((a,b)=>b.rating-a.rating).slice(0,23);return x.reduce((n,p)=>n+p.condition,0)/x.length;})()";
const veille = [], matin = [], premiers = [], courriers = new Map();
const relever = () => { for (const [id, type] of lire('(S.clubMail?.mails||[]).map(m=>[m.id,m.type])')) courriers.set(id, type); };
let hier = null, blesses = 0, semaine = -1;
for (let k = 0; k < 500 && run('S.phase') !== 'ended' && run('S.worldMode.week') < SEMAINES && process.uptime() < MINUTES * 60; k++) {
  model = jeu.regler(model);
  if (run('S.phase') === 'ended') break;
  const xv = run(XV);
  if (model.meta.calendarCadence?.matchReady && model.next) {
    if (!run('!!CDReprise.rencontre(S)')) {
      if (hier !== null) veille.push(hier);
      matin.push(xv);
      if (premiers.length < 4) premiers.push(run("S.clubs[S.club].players.reduce((h,p)=>(Math.imul(h,31)+Math.round(p.condition*100)*7+Math.round((p.physicalLoad?.fatigue||0)*100)+Math.ceil(p.injury||0))|0,7)"));
    }
    model = jouerLeMatch(jeu, model);
  } else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  hier = xv;
  const w = run('S.worldMode.week');
  if (w !== semaine) { semaine = w; blesses += run('S.clubs[S.club].players.filter(p=>p.injury>0).length'); relever(); }
}
relever();
const moyenne = l => l.length ? Math.round(l.reduce((a, b) => a + b, 0) / l.length * 10) / 10 : null, types = {};
for (const t of courriers.values()) types[t] = (types[t] || 0) + 1;
const b = lire('S.blessuresSaison');
console.log('SONDE ' + JSON.stringify({ graine: GRAINE, club: CLUB, regle: ANCIEN ? 'avant' : 'apres', semaines: semaine, matchs: matin.length, blessures: b.nombre, semainesBlessure: b.semaines, ...lire('({seance:__bless.trainWeek,match:__bless.applyMatchInjuries})'),
  blessesParSemaine: Math.round(blesses / Math.max(1, semaine) * 100) / 100, conditionVeille: moyenne(veille), conditionMatch: moyenne(matin), premiersMatins: premiers,
  victoires: run('S.history.filter(h=>h.pair.includes(S.club)&&h.score[h.pair.indexOf(S.club)]>h.score[1-h.pair.indexOf(S.club)]).length'), dilemmes: lire('(S.dilemmes?.historique||S.dilemmes?.passes||[]).map(d=>d.type??d.id)'), courriers: types, minutes: Math.round(process.uptime() / 6) / 10 }));
jeu.fermer();
