'use strict';
// Base figée du rejeu d'une carrière EN COURS (fins de contrat et prêts au 1er juillet, 16/12/2026) : carrière Monde écrite par le
// moteur de MAIN d'avant ce lot (lignes marquées `juillet`, sans `finsJuillet`). À lancer dans un dépôt à ce commit :
//   node scripts/generer-journal-fins-main.cjs <dossier jetable>
// Castres (club 9), cadence hebdomadaire : prêt du centre et prêt de pro posés au début ; sauvegarde complète à la semaine 42, puis
// fin de saison jouée (le 1er juillet est franchi, les fins de contrat et les prêts du centre ou des clubs gérés restent).
// Sortie : tests/fixtures/journal-fins-main-<commit>.json.br.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { execFileSync } = require('node:child_process');
const E = require('../tests/helpers/effets-simules.cjs');
const M = require('../tests/helpers/carriere-monde.cjs');
const J = require('../tests/helpers/mouvements-juillet.cjs');

const racine = path.resolve(process.argv[2]);
const commit = execFileSync('git', ['rev-parse', '--short=9', 'HEAD'], { cwd: path.join(__dirname, '..') }).toString().trim();
const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
fs.rmSync(partie, { recursive: true, force: true });
const jeu = E.ouvrir(partie, { hebdomadaire: true, savePolicy: 'mois' });
const L = J.lire(jeu);
let model = M.creer(jeu, 9);
const centre = (c, q = {}) => { model = jeu.call(c, { ...model.clubLife.academyPathways.context, ...q, confirmed: true }); };
centre('academy_activate');
// Un jeune du centre passé à l'effectif puis prêté par le centre (academy_loan).
const jeune = L("(()=>{const c=club(),p=S.development.academy.find(q=>q.age>=18);S.development.academy=S.development.academy.filter(q=>q!==p);Object.assign(p,{academy:false,age:20,salary:1200,contractEnd:S.season+2});c.players.push(p);return p.id;})()");
jeu.call('save');
model = jeu.regler(jeu.call('snapshot'));
J.semaine(jeu);
model = jeu.regler(jeu.call('snapshot'));
let prete = null;
for (const h of model.clubLife.academyPathways.loanClubs) { try { centre('academy_loan', { playerId: jeune, to: h.id }); prete = { id: jeune, club: h.id }; break; } catch (e) { model = jeu.call('snapshot'); } }
if (!prete) throw Error('aucun prêt du centre');
const pose = J.poser(jeu, ['pret']);
pose.centre = prete;
console.log('posé : ' + JSON.stringify(pose));
for (let k = 0; k < 60 && L('S.round') < 42; k++) J.semaine(jeu);
jeu.call('save');
for (let k = 0; k < 8 && L('S.phase') !== 'ended'; k++) J.semaine(jeu);
if (L('S.phase') !== 'ended') throw Error('la saison n’est pas terminée');
const journal = E.lignes(partie);
if (journal.length - 1 < 3) throw Error('journal trop court');
if (journal.slice(1).some(l => l.finsJuillet !== undefined)) throw Error('ce dépôt n’est pas main');
E.couper(partie, coupure);
const continu = J.empreinte(jeu);
const vue = L("({centre:S.clubs[S.club].players.some(p=>p.id==='" + prete.id + "'),finsClub:club().players.filter(p=>p.contractEnd<=S.season).length,pretsIA:S.clubDirections?.loans.length||0})");
console.log('à la fin de saison (main) : ' + JSON.stringify(vue));
const fichiers = Object.fromEntries(fs.readdirSync(E.profil(coupure)).filter(f => f !== 'donnees-precedentes.json').map(f => [f, fs.readFileSync(path.join(E.profil(coupure), f), 'utf8')]));
const m2 = jeu.regler(jeu.call('snapshot'));
if (m2.meta.phase !== 'ended') throw Error('saison non terminée');
jeu.regler(jeu.call('next_season', { confirmed: true }));
const continu2 = J.empreinte(jeu);
console.log('après la bascule (main) : ' + continu2.jour);
jeu.bridge.close();
const sortie = path.join(__dirname, '..', 'tests', 'fixtures', 'journal-fins-main-' + commit + '.json.br');
fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ commit, pose, vue, fichiers, continu, lignes: journal.length - 1, continu2 })), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }));
console.log('écrit : ' + sortie + ' (' + fs.statSync(sortie).size + ' octets)');
