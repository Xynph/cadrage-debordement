'use strict';
// Base figée des preuves du lot 1 « amicaux » : carrière Monde écrite par le moteur de main.
// À lancer sur un dépôt au commit de main (le moteur lu est celui du dossier courant) :
//   node scripts/generer-amicaux-main.cjs <dossier jetable> [club programme date-de-coupure]
// Avec les trois derniers arguments : la décision de programme reste dans le journal (coupure avant la sauvegarde du
// 1er août), sans « Continuer » ; le bloc des amicaux est joint (tests/amicaux-choix-rejeu-base.cjs, Bath « relevé »,
// base 1e7bf192b : node scripts/generer-amicaux-main.cjs <dossier> 30 releve 2026-07-30).
// Carrière world-champ, club 9, départ « Reprise des premiers clubs », graine et horloge du harnais (4242), autres
// championnats suivis de loin. Programme équilibré, avance jour par jour jusqu'au 04/08, puis un « Continuer » :
// le journal, remis à zéro par la sauvegarde mensuelle du 1er août, contient les amicaux suivants et l'ouverture du
// calendrier. Sortie : tests/fixtures/amicaux-main-<commit>.json.br.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { execFileSync } = require('node:child_process');
const A = require('../tests/helpers/amicaux.cjs');

const racine = path.resolve(process.argv[2] || fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'rl27-amicaux-main-')));
const commit = execFileSync(process.env.GIT || 'git', ['rev-parse', '--short=9', 'HEAD'], { cwd: path.join(__dirname, '..') }).toString().trim();
const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
const [club, programme, fin] = process.argv.length > 3 ? [Number(process.argv[3]), process.argv[4], process.argv[5]] : [9, 'equilibre', null];
fs.rmSync(partie, { recursive: true, force: true });
const jeu = A.ouvrir(partie);
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs', detailedLeagues: [] }));
model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: programme }));
model = A.jusqua(jeu, model, fin ?? '2026-08-04');
// Un « Continuer » : jours différés jusqu'à fin août (amicaux du 15 et du 29, ouverture du calendrier).
if (!fin) model = A.jour(jeu, model, true);
A.couper(partie, coupure);
const continu = A.empreinte(jeu), journal = A.lignes(coupure);
const courriers = A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical'));
const amicaux = fin ? A.lire(jeu, 'S.reprise.amicaux') : undefined;
const fichiers = Object.fromEntries(fs.readdirSync(A.profil(coupure)).filter(f => f !== 'donnees-precedentes.json').map(f => [f, fs.readFileSync(path.join(A.profil(coupure), f), 'utf8')]));
for (const [f, t] of Object.entries(fichiers)) if (!Buffer.from(t, 'utf8').equals(fs.readFileSync(path.join(A.profil(coupure), f)))) throw Error('fichier non texte : ' + f);
console.log('coupure au ' + model.meta.calendarToday + ' : ' + (journal.length - 1) + ' lignes ; ' + courriers.length + ' courriers d’amical');
console.log(journal.slice(1).map(l => l.c).join(' '));
jeu.bridge.close();
const sortie = path.join(__dirname, '..', 'tests', 'fixtures', 'amicaux-main-' + commit + (fin ? '-' + club + '-' + programme : '') + '.json.br');
fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ commit, fichiers, continu, lignes: journal.length - 1, courriers, amicaux })), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }));
console.log('écrit : ' + sortie + ' (' + fs.statSync(sortie).size + ' octets)');
