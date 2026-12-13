'use strict';
// Écran de match 2D (nuit du 10/12) : postes du banc en deux lettres, touches du match, (i) du jeu
// dans le panneau d'arrêt. Carrière Monde préparée côté Node au jour d'un match, puis le vrai direct 2D.
// CD_CAPTURES_NUIT10=<dossier> reçoit arret-*.png et banc-*.png. Jeu rendu : bureau caché (godot-slot.ps1).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-nuit10-match : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {ouvrir, creer, jusquAuMatch} = require('./helpers/carriere-monde.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nuit10-match-'));
{
  const jeu = ouvrir({seed: 7});
  try {
    let model = jusquAuMatch(jeu, creer(jeu, 0));
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    if (!model.selection.valid) model = jeu.call('promote_cover', {confirmed: true});
    fs.writeFileSync(path.join(directory, 'monde.json'), jeu.call('export').meta.exportText);
  } finally { jeu.fermer?.(); }
}
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_NUIT10_CARRIERES: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: '3'};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE', 'CD_VARIANTE_VISUELLE']) delete env[name];
const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-nuit10-match.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 900000});
const output = (result.stdout || '') + (result.stderr || '');
console.log(output.split(/\r?\n/).filter(l => /NUIT10_MATCH|ECHEC|SCRIPT ERROR|Parse Error|^  - |^\s+at: /.test(l)).join('\n'));
fs.rmSync(directory, {recursive: true, force: true});
process.exit(result.status !== 0 || /SCRIPT ERROR|Parse Error/.test(output) || !/NUIT10_MATCH checks=\d+ failures=0/.test(output) ? 1 : 0);
