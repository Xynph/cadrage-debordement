'use strict';
// Mesure : répétition des lettres de routine sur une saison Monde (moteur seul), avant et après les tournures variées
// (club-mail-routine.json). La tournure d'avant (`f`) est toujours calculée : une seule carrière donne les deux.
//   node scripts/mesure-variete-routine.cjs [--graine 3] [--club 29] [--duree 1500] [--textes]
const M = require('../tests/helpers/carriere-monde.cjs');
const opt = (nom, defaut) => { const i = process.argv.indexOf('--' + nom); return Number(i < 0 ? defaut : process.argv[i + 1]); };
const TYPES = ['meteo', 'pelouse', 'affluence', 'rivaux', 'echos_mercato', 'rapport_centre'];
const jeu = M.ouvrir({ testVm: true, simulation: true, partieJoueur: true, seed: opt('graine', 3) });
const vus = new Map(), t0 = Date.now(), fini = () => Date.now() - t0 > opt('duree', 1500) * 1000;
const lire = () => {
  const lettres = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.clubMail?nativeSystems.domain('clubMail').project(S).mails.filter(m=>${JSON.stringify(TYPES)}.includes(m.type)).map(m=>{const x=S.clubMail.mails.find(y=>y.id===m.id);return {id:m.id,type:m.type,date:m.date,f:x.f,t:x.t,cas:x.vars.cas||'',sujet:m.sujet,corps:m.corps}}):[])`));
  for (const m of lettres) vus.set(m.id, m);
};
let model = jeu.call('new_career', { mode: 'world-champ', club: opt('club', 29), start: 'veille' }), arret = '';
const debut = model.meta.calendarToday;
try {
  for (let i = 0; i < 700 && !fini(); i++) {
    model = jeu.regler(model);
    if (i % 5 === 0) lire();
    if (model.meta.canAdvanceSeason) break;
    model = model.meta.calendarCadence?.matchReady ? M.jouerLeMatch(jeu, model) : jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
} catch (e) { arret = String(e.message).slice(0, 300); }
lire();
const bilan = (suite) => {
  const n = {}, dernier = {}; let ecart = Infinity;
  suite.forEach((x, i) => { n[x] = (n[x] || 0) + 1; if (dernier[x] !== undefined) ecart = Math.min(ecart, i - dernier[x]); dernier[x] = i; });
  return { lettres: suite.length, tournures: Object.keys(n).length, repetition: Math.max(0, ...Object.values(n)), ecart: ecart === Infinity ? null : ecart };
};
const lettres = [...vus.values()].sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0);
console.log('VARIETE ' + JSON.stringify({ du: debut, au: model.meta.calendarToday, arret, secondes: Math.round((Date.now() - t0) / 1000),
  types: Object.fromEntries(TYPES.map(type => { const L = lettres.filter(m => m.type === type); return [type, { avant: bilan(L.map(m => m.f)), apres: bilan(L.map(m => m.cas + m.t)), corps: new Set(L.map(m => m.corps)).size }]; })) }));
if (process.argv.includes('--textes')) for (const m of lettres) console.log(m.date + ' ' + m.type + ' | ' + m.sujet + ' | ' + m.corps.replace(/\n+/g, ' / ').slice(0, 260));
process.exit(0);
