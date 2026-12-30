'use strict';
// Tenue de l'élite mondiale : relevé de tous les joueurs (note au poste, âge, potentiel, origine) au début de chaque saison d'une carrière Monde.
// Usage : node --max-old-space-size=3000 scripts/mesure-elite.cjs --graine 7 --saisons 19 --sortie dossier/prefixe [--vite] [--reprise]
// --reprise : repart de l'état gardé au début de la dernière saison relevée (<sortie>-etat.json) après un arrêt.
const fs = require('node:fs');
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 19)), CLUB = Number(opt('--club', 29)), SORTIE = opt('--sortie', null);
// --detail : tous les championnats au moteur complet (3 fois plus long) ; défaut : les autres championnats suivis de loin.
// --options '{"cle":true}' : options du pont (règles des nouvelles carrières).
const OPTIONS = JSON.parse(opt('--options', '{}'));
let { jeu, model } = ouvrirSaison({ graine: GRAINE, carriere: { club: CLUB, ...(args.includes('--detail') ? {} : { detailedLeagues: [] }) }, options: { projectionMinimale: true, ...OPTIONS } });
const run = src => jeu.bridge.vm.run(src);
const RELEVE = `JSON.stringify((()=>{const o=[];const v=(p,l)=>o.push([p.id,p.age,Math.round(roleNote(p)*100)/100,p.rating,p.dev?.potential??null,p.attributesV2?1:0,l,p.gameplayPosition||p.pos]);
 for(const c of S.clubs)for(const p of c.players)v(p,CDWorldCareer.leagueId(S,c.id));for(const p of S.economy.freeAgents)v(p,'libre');return o;})())`;
// --vite : semaines closes directement dans le moteur (matchs du club compris), sans commande ni modèle d'interface (rapport du centre
// retiré : sans manager, le centre du club peut dépasser les 75 noms que sa validation accepte).
const VITE = args.includes('--vite');
// Contournement propre à la mesure : un club japonais géré, trop court en joueurs formés sur place pour sa feuille, arrête la semaine
// (« plafond de 100 joueurs atteint », graine 7, saison 7 ; défaut signalé sur #591). Ses blessés reviennent alors plus tôt.
const JAPON = `for(const c of S.clubs)if(c.id!==S.club&&/^jlo/.test(CDWorldCareer.leagueId(S,c.id)||'')&&c.players.some(p=>p.injury)){const f=buildSheet(c);if([...f.lineup,...f.bench].filter(Boolean).length<23){for(const p of c.players)p.injury=0;globalThis.retoursJapon=(globalThis.retoursJapon||0)+1}}`;
function jouerVite() {
  for (let g = 0; g < 60 && run('S.phase') !== 'ended'; g++) run(JAPON + 'S.live=null;finishRound();delete S.academyReport;save=()=>{};');
  return null;
}
const ETAT = SORTIE && SORTIE + '-etat.json', depart = new Set();
let premiere = 1;
if (ETAT && args.includes('--reprise') && fs.existsSync(ETAT)) {
  jeu.bridge.vm.reprendre(JSON.parse(fs.readFileSync(ETAT, 'utf8')));
  model = jeu.regler(jeu.call('snapshot'));
  premiere = run('S.season');
  for (const j of JSON.parse(fs.readFileSync(SORTIE + '-s1.json', 'utf8'))) depart.add(j[0]);
}
for (let n = premiere; n <= SAISONS; n++) {
  if (n > premiere) { model = VITE ? jouerVite() : jouerSaison(jeu, model); model = saisonSuivante(jeu); }
  const J = JSON.parse(run(RELEVE));
  if (n === 1) for (const j of J) depart.add(j[0]);
  if (SORTIE) { fs.writeFileSync(SORTIE + '-s' + n + '.json', JSON.stringify(J)); fs.writeFileSync(ETAT, JSON.stringify(jeu.bridge.vm.etat())); }
  const nb = (a, b = 200) => J.filter(j => j[2] >= a && j[2] < b).length;
  console.log(JSON.stringify({ g: GRAINE, s: n, joueurs: J.length, n90: nb(90), n85: nb(85, 90), n80: nb(80, 85), n75: nb(75, 80), n70: nb(70, 75), n60: nb(60, 70), bas: nb(0, 60), crees90: J.filter(j => j[2] >= 90 && !depart.has(j[0])).length,
    age90: (v => v.length ? Math.round(v.reduce((a, j) => a + j[1], 0) / v.length * 10) / 10 : null)(J.filter(j => j[2] >= 90)), moy: Math.round(J.reduce((a, j) => a + j[2], 0) / J.length * 100) / 100 }));
}
const retours = run('globalThis.retoursJapon||0');
if (retours) console.error('Contournement japonais : ' + retours + ' semaine(s) de club.');
jeu.fermer?.();
