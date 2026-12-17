'use strict';
// Barre de pause du match (choix C de Léo, 08/12/2026) : carrière Monde préparée côté Node au jour d'un match, puis le
// vrai direct 2D sans temps fort ; Échap, Espace, T, flèches et clics de souris réels sur les sept boutons, « Confier la
// fin » dans la même barre, trois largeurs sans coupe. CD_CAPTURES_PAUSE=<dossier> reçoit final-*.png.
// Jeu rendu : à lancer sur le bureau caché (godot-slot.ps1).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-pause-barre : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {ouvrir, creer, jusquAuMatch} = require('./helpers/carriere-monde.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-pause-barre-'));
const dossier = process.env.CD_CAPTURES_PAUSE || path.join(directory, 'captures');
fs.mkdirSync(dossier, {recursive: true});
{
  const jeu = ouvrir({seed: 7});
  try {
    let model = jusquAuMatch(jeu, creer(jeu, 0));
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    if (!model.selection.valid) model = jeu.call('promote_cover', {confirmed: true});
    fs.writeFileSync(path.join(directory, 'monde.json'), jeu.call('export').meta.exportText);
  } finally { jeu.fermer?.(); }
}
// Horloge « Posée » (3 s par minute) : depuis #1906 le 2D ne retient plus de faits pour un temps fort qui ne vient pas, donc le match joue à la
// vraie cadence de l'horloge ; en « Éclair » (0,25 s par minute) il finissait en ~20 s de jeu, avant la fin de cet essai sur un runner lent
// (rendu logiciel), et chaque attente de « match en cours » courait jusqu'à son délai (1200 s au total).
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_CAPTURES_PAUSE: dossier, CD_PAUSE_CARRIERES: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'lente', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: '3'};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE', 'CD_VARIANTE_VISUELLE']) delete env[name];
const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-pause-barre.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 1500000});
const output = (result.stdout || '') + (result.stderr || '');
if (process.env.CD_PAUSE_JOURNAL) fs.writeFileSync(process.env.CD_PAUSE_JOURNAL, output);
console.log(output.split(/\r?\n/).filter(l => /MATCH_PAUSE_BARRE|ECHEC|SCRIPT ERROR|^  - |^\s+at: /.test(l)).join('\n'));
fs.rmSync(directory, {recursive: true, force: true});
process.exit(result.status !== 0 || /SCRIPT ERROR/.test(output) ? 1 : 0);
