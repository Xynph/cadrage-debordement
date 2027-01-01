'use strict';
// Fin de saison page 1 (champion, montée, milieu de tableau, relégué, saison maigre) et Accueil › Mes carrières (zéro, une,
// plusieurs carrières), en 1280 × 720, 1440 × 900 et 1920 × 1080. Outil à la demande : bash ci/en-ligne.sh --captures fin-saison
// CD_SAISON_OUTPUT=<dossier>, CD_SAISON_PARTIES=soiree,carrieres (vide : les deux).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_SAISON_OUTPUT || 'temp/captures-saison');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-captures-saison-'));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-saison.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profil, CD_SAISON_OUTPUT: sortie },
  encoding: 'utf8', windowsHide: true, timeout: 1800000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^SAISON|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /SAISON : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error|SAISON-ALERTE/.test(journal) ? 0 : 1);
