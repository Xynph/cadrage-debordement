'use strict';
// Carte joueur au survol sur les écrans joueurs (Effectif, Composition, Recrutement, Entraînement, Vestiaire), note au
// poste chiffrée + familiarité en Tactique (pastille chiffrée, « 2e poste » / « Dépanne » hors poste naturel) et danger chiffré en
// Préparation (Léo, 21/11/2026 : plus d'étoiles hors carte joueur). Jeu rendu : à lancer sur le bureau caché
// (godot-slot.ps1). CD_ETOILES_FICHE_CAPTURES=<dossier> reçoit les captures 2560 et 1920.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-etoiles-fiche-partout : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-poste-carte-'));
const sortie = process.env.CD_ETOILES_FICHE_CAPTURES || path.join(directory, 'captures');
fs.mkdirSync(sortie, {recursive: true});
{
  // Carrière Monde arrêtée la veille du match : dossier adverse (joueurs à surveiller) publié.
  require('./helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(sortie, 'monde.json'));
}
const journal = path.join(sortie, 'journal.log'), erreurs = path.join(sortie, 'journal-erreurs.log');
let echec = false;
for (const variante of ['A']) {
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
    CD_GODOT_DATA_DIR: path.join(process.env.CD_ETOILES_FICHE_PROFIL || directory, 'jeu-' + variante, 'PrototypeGodot'), CD_ETOILES_FICHE_CAPTURES: sortie, CD_GODOT_SEED: '3',
    CD_POSTE_SEUL: process.env.CD_POSTE_SEUL || '0'};
  delete env.CD_VARIANTE_VISUELLE;
  const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-poste-carte-survol.gd')],
    {env, stdio: ['ignore', fs.openSync(journal, 'w'), fs.openSync(erreurs, 'w')], windowsHide: true, timeout: 900000});
  const output = fs.readFileSync(journal, 'utf8') + fs.readFileSync(erreurs, 'utf8');
  console.log(variante + '\n' + output.split(/\r?\n/).filter(l => /ETOILES_FICHE|ECHEC|SCRIPT ERROR|ERROR:|^  - /.test(l)).join('\n'));
  if (result.status !== 0 || /SCRIPT ERROR/.test(output)) echec = true;
}
fs.rmSync(path.join(sortie, 'monde.json'), {force: true});
fs.rmSync(directory, {recursive: true, force: true});
process.exit(echec ? 1 : 0);
