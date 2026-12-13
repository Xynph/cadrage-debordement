'use strict';
// Base figée des preuves du lot F1 (effets des matchs simulés) : carrière Monde écrite par le moteur de main.
// À lancer sur un dépôt au commit de main (le moteur lu est celui du dossier courant) :
//   node scripts/generer-effets-simules-main.cjs <dossier jetable>
// Carrière world-champ, club 102, graine et horloge du harnais (4242), tous les autres championnats suivis de loin
// (detailedLeagues: []). Avance jour par jour jusqu'à un journal de sauvegarde qui contient au moins 20 rencontres
// suivies de loin depuis la dernière sauvegarde complète ; le disque est alors copié (coupure brutale). On garde
// l'empreinte de la carrière continue à cet instant, puis main joue encore 7 jours (« Continuer », match délégué) :
// relevé des matchs suivis de loin et empreinte finale. Sortie : tests/fixtures/effets-simules-main-<commit>.json.br.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { execFileSync } = require('node:child_process');
const E = require('../tests/helpers/effets-simules.cjs');

const racine = path.resolve(process.argv[2] || fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'rl27-effets-main-')));
const commit = execFileSync('git', ['rev-parse', '--short=9', 'HEAD'], { cwd: path.join(__dirname, '..') }).toString().trim();
const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
fs.rmSync(partie, { recursive: true, force: true });
const jeu = E.ouvrir(partie);
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, detailedLeagues: [] }));
if (!E.poserReleve(jeu)) throw Error('relevé non posé');
let base = 0, avant = 0, n = 0;
for (; n < 400; n++) {
  model = E.avancer(jeu, model);
  const enAttente = E.lignes(partie).length - 1, vus = E.lireReleve(jeu).teamMatches;
  if (enAttente <= 0 || enAttente < avant) base = vus;
  avant = enAttente;
  if (enAttente >= 2 && vus - base >= 40 && !model.live) break;
}
if (n >= 400) throw Error('aucun journal avec des rencontres suivies de loin');
E.couper(partie, coupure);
const continu = E.empreinte(jeu), journal = E.lignes(coupure);
// Copie de secours (donnees-precedentes.json) écartée : la reprise lit le profil et son journal.
const fichiers = Object.fromEntries(fs.readdirSync(E.profil(coupure)).filter(f => f !== 'donnees-precedentes.json').map(f => [f, fs.readFileSync(path.join(E.profil(coupure), f), 'utf8')]));
for (const [f, t] of Object.entries(fichiers)) if (!Buffer.from(t, 'utf8').equals(fs.readFileSync(path.join(E.profil(coupure), f)))) throw Error('fichier non texte : ' + f);
console.log('coupure au ' + continu.date + ' : ' + (journal.length - 1) + ' lignes, ' + (E.lireReleve(jeu).teamMatches - base) + ' équipes-matchs de loin dans le journal');
// Suite de main : 7 jours au moins, relevé remis à zéro.
jeu.bridge.vm.run('for(const k of Object.keys(__F1))__F1[k]=0');
const fin = new Date(Date.parse(continu.date) + 7 * 86400000).toISOString().slice(0, 10);
for (let k = 0; k < 40 && model.meta.calendarToday < fin; k++) model = E.avancer(jeu, model, true);
const suite = { releve: E.lireReleve(jeu), empreinte: E.empreinte(jeu) };
console.log('suite de main jusqu’au ' + suite.empreinte.date + ' : ' + JSON.stringify(E.taux(suite.releve)));
jeu.bridge.close();
const sortie = path.join(__dirname, '..', 'tests', 'fixtures', 'effets-simules-main-' + commit + '.json.br');
fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ commit, fichiers, continu, lignes: journal.length - 1, suite })), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }));
console.log('écrit : ' + sortie + ' (' + fs.statSync(sortie).size + ' octets)');
