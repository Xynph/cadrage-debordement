'use strict';
// Fréquence des retraites marquantes : par graine, à chaque fin de saison, cadres qui raccrochent et hommages retenus.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) { const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', __filename, ...process.argv.slice(2)], { stdio: 'inherit' }); process.exit(r.status ?? 1); }
const { ouvrirSaison } = require('../tests/helpers/carriere-reprise.cjs');
const H = require('../native/engine/hommage-retraite.cjs');
const [graine, club, saisons] = process.argv.slice(2).map(Number);
ouvrirSaison({ graine, saison: saisons + 1, carriere: { club }, surSaison: (jeu, _m, n) => {
  const model = jeu.call('snapshot'), L = model.legendesClub, R = model.clubLife.memoireJoueurs;
  const retraites = R.effectif.filter(e => e[3] === R.saison).length;
  const cadres = L.adieux.filter(a => a.motif === 'retraite').map(a => ({ nom: a.nom, age: a.age, matchs: a.matchs, toi: a.avecToi, cap: a.capitaine, p: H.poids(a) }));
  console.log('HOMMAGE ' + JSON.stringify({ graine, club, n, dernier: R.dernierDomicile?.dernier, retraites, cadres, hommages: L.scenes.filter(s => s.hommage).map(s => ({ nom: s.joueur.nom, ...s.hommage })) }));
} }).jeu.fermer();
