'use strict';
// Script jetable (revue des écrans, agent E). CD_REVUEE_PARTIE=creation|resultats|reprise ; CD_REVUEE_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = path.resolve(process.env.CD_REVUEE_OUTPUT);
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-revue-e-'));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-revue-e.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profil, CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_REVUEE_OUTPUT: sortie },
  encoding: 'utf8', windowsHide: true, timeout: 2100000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^REVUE|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /REVUE : [1-9]\d* captures/.test(journal) ? 0 : 1);
