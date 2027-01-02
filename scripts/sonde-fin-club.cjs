'use strict';
// Quand le club a-t-il fini sa saison ? Première semaine où saisonFinie est vraie, match suivant éventuel, courriers d'adieux.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) { const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', __filename, ...process.argv.slice(2)], { stdio: 'inherit' }); process.exit(r.status ?? 1); }
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const [graine, club] = process.argv.slice(2).map(Number);
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine });
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
const run = s => jeu.bridge.vm.run(s), lire = () => JSON.parse(run("JSON.stringify((()=>{const d=nativeSystems.domain('memoireJoueurs'),h=S.history.filter(r=>r.pair.includes(S.club));return {w:S.worldMode.week,p:S.phase,fini:d.saisonFinie(S),dom:d.dernierDomicile(S)?.dernier,n:h.length,dern:h.at(-1)?.competitionId+'/'+h.at(-1)?.phase,ligue:CDWorldCareer.leagueId(S)}})())"));
let avant = '', fini = null, faux = 0;
for (let g = 0; g < 200 && run('S.phase') !== 'ended'; g++) {
  model = jeu.regler(model); if (run('S.phase') === 'ended') break;
  const e = lire(); if (fini !== null && (e.n > fini || !e.fini)) faux++; if (e.fini && fini === null) fini = e.n;
  const s = [e.fini, e.dom].join(); if (s !== avant) { console.log('FIN ' + JSON.stringify({ graine, club, ...e })); avant = s; }
  model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
}
console.log('FIN ' + JSON.stringify({ graine, club, bilan: true, ...lire(), faux, retraites: JSON.parse(run("JSON.stringify(S.clubs[S.club].players.filter(p=>p.dev&&p.age+1>=p.dev.retireAge).map(p=>p.dev.annonceRetraite===S.season))")) }));
