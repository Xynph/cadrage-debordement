'use strict';
// Temps d'une journée de « Continuer » côté moteur, modèle complet (pas le mode rapide des simulations) : jours sans match joués
// jusqu'au septième match du manager, puis taille de l'export. À comparer sur la même machine, une mesure à la fois.
// Usage : node --max-old-space-size=4000 scripts/mesure-temps-continuer.cjs [--etat e.br] [--graine 7] [--club 29]
//   --etat : début de saison gardé par `mesure-equilibre-saisons.cjs --etats` (même graine et même club) ; sans lui, carrière neuve.
const fs = require('node:fs'), zlib = require('node:zlib');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const etat = opt('--etat', null), mediane = v => [...v].sort((a, b) => a - b)[v.length >> 1];
const depart = etat ? JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(etat))) : null;
const jeu = ouvrir({ testVm: true, partieJoueur: true, seed: Number(opt('--graine', 7)) }), run = src => jeu.bridge.vm.run(src);
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: Number(opt('--club', 29)), feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
if (depart) { jeu.bridge.vm.reprendre(depart); model = jeu.regler(jeu.call('snapshot')); }
const jours = [];
for (let matchs = 0; matchs < 7;) {
  model = jeu.regler(model);
  if (model.meta.calendarCadence?.matchReady && model.next) { model = jouerLeMatch(jeu, model); matchs++; continue; }
  const t = Date.now(); model = jeu.call('advance_day', { fromDate: model.meta.calendarToday }); jours.push(Date.now() - t);
}
const e = jeu.brut('export', { proof: true });
console.log(JSON.stringify({ etat, date: run('CDWorldCareer.calendarToday(S)'), jours: jours.length, medianeMs: mediane(jours), maxMs: Math.max(...jours), exportOctets: e.ok ? Buffer.byteLength(e.model.meta.exportText) : e.error }));
jeu.fermer();
