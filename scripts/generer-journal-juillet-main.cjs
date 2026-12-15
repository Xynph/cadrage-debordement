'use strict';
// Base figée du rejeu d'ancien journal (mouvements du 1er juillet, 15/12/2026) : carrière Monde écrite par le moteur de MAIN
// (donc sans la marque `juillet`). À lancer dans un dépôt au commit de main (le moteur lu est celui du dossier) :
//   node scripts/generer-journal-juillet-main.cjs <dossier jetable>
// Castres (club 9), cadence hebdomadaire : vente, achat, pré-contrat et prêt posés au début ; une sauvegarde complète à la
// semaine 42, puis la fin de saison est jouée (28 juin → 5 juillet : le 1er juillet est franchi). Le disque est copié à ce moment
// (journal = lignes depuis la sauvegarde) avec l'empreinte de la carrière continue. Sortie : tests/fixtures/journal-juillet-main-<commit>.json.br.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { execFileSync } = require('node:child_process');
const E = require('../tests/helpers/effets-simules.cjs');
const M = require('../tests/helpers/carriere-monde.cjs');
const J = require('../tests/helpers/mouvements-juillet.cjs');

const racine = path.resolve(process.argv[2] || fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'rl27-juillet-main-')));
const commit = execFileSync('git', ['rev-parse', '--short=9', 'HEAD'], { cwd: path.join(__dirname, '..') }).toString().trim();
const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
fs.rmSync(partie, { recursive: true, force: true });
const jeu = E.ouvrir(partie, { hebdomadaire: true, savePolicy: 'mois' });
const L = J.lire(jeu);
M.creer(jeu, 9);
const pose = J.poser(jeu, ['vente', 'achat', 'precontrat', 'pret']);
console.log('posé : ' + JSON.stringify(pose));
for (let k = 0; k < 60 && L('S.round') < 42; k++) J.semaine(jeu);
jeu.call('save');
const base = E.lignes(partie).length - 1;
for (let k = 0; k < 8 && L('S.phase') !== 'ended'; k++) J.semaine(jeu);
if (L('S.phase') !== 'ended') throw Error('la saison n’est pas terminée');
const journal = E.lignes(partie);
console.log('journal : ' + (journal.length - 1) + ' lignes après la sauvegarde (' + base + ' juste après)');
if (journal.length - 1 < 3) throw Error('journal trop court');
if (journal.slice(1).some(l => l.juillet !== undefined)) throw Error('une ligne porte déjà la marque juillet (ce dépôt n’est pas main)');
E.couper(partie, coupure);
const continu = J.empreinte(jeu), pris = {
  vendu: pose.vente ? L(`S.clubs[S.club].players.some(p=>p.id==='${pose.vente.id}')`) : null,
  achete: pose.achat ? L(`S.clubs[S.club].players.some(p=>p.id==='${pose.achat.id}')`) : null };
console.log('à la fin de saison (main) : ' + JSON.stringify(pris));
const fichiers = Object.fromEntries(fs.readdirSync(E.profil(coupure)).filter(f => f !== 'donnees-precedentes.json').map(f => [f, fs.readFileSync(path.join(E.profil(coupure), f), 'utf8')]));
// Même carrière après « Saison suivante » (bascule : retours de prêt, salaires du directeur sportif, arrivées restantes) : empreinte seule
// (la bascule remet le journal à zéro, une coupure après elle ne rejouerait rien).
const modele = jeu.regler(jeu.call('snapshot'));
if (modele.meta.phase !== 'ended') throw Error('saison non terminée');
jeu.regler(jeu.call('next_season', { confirmed: true }));
const continu2 = J.empreinte(jeu);
console.log('après la bascule (main) : ' + continu2.jour);
jeu.bridge.close();
const sortie = path.join(__dirname, '..', 'tests', 'fixtures', 'journal-juillet-main-' + commit + '.json.br');
fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ commit, pose, fichiers, continu, lignes: journal.length - 1, continu2 })), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }));
console.log('écrit : ' + sortie + ' (' + fs.statSync(sortie).size + ' octets)');
