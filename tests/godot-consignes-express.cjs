'use strict';
// Consignes en un clic pendant le match (bouton « Express ») : carrière Monde préparée côté Node au jour d'un match puis
// au jour du suivant, puis le vrai direct à vitesse maximale : allumer, changer, recliquer, réglage changé à la main,
// commandes envoyées, arrêt de jeu, temps fort 3D, mi-temps, liste (✕, clic à côté, Échap, « Cris »), nouveau match.
// CD_CAPTURES_EXPRESS=<dossier> reçoit final-*.png. Jeu rendu : à lancer sur le bureau caché (godot-slot.ps1).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-consignes-express : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {ouvrir, creer, jusquAuMatch, jouer} = require('./helpers/carriere-monde.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-consignes-express-'));
const dossier = process.env.CD_CAPTURES_EXPRESS || path.join(directory, 'captures');
fs.mkdirSync(dossier, {recursive: true});
{
  const jeu = ouvrir({seed: 7});
  try {
    const exporter = (model, nom) => {
      model = jusquAuMatch(jeu, model);
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      if (!model.selection.valid) model = jeu.call('promote_cover', {confirmed: true});
      fs.writeFileSync(path.join(directory, nom), jeu.call('export').meta.exportText);
      return model;
    };
    let model = exporter(creer(jeu, 0), 'monde.json');
    model = jouer(jeu, model, 1);
    exporter(model, 'monde2.json');
  } finally { jeu.fermer?.(); }
}
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_CAPTURES_EXPRESS: dossier, CD_EXPRESS_CARRIERES: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'cles', CD_GODOT_SEED: '3'};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE', 'CD_VARIANTE_VISUELLE']) delete env[name];
const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-consignes-express.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 900000});
const output = (result.stdout || '') + (result.stderr || '');
console.log(output.split(/\r?\n/).filter(l => /CONSIGNES_EXPRESS|ECHEC|SCRIPT ERROR|^  - |^\s+at: /.test(l)).join('\n'));
fs.rmSync(directory, {recursive: true, force: true});
process.exit(result.status !== 0 || /SCRIPT ERROR/.test(output) ? 1 : 0);
