'use strict';
// Attributs d'un joueur jamais observé (toujours visibles, Léo, 01/01/2027) : liste, fiche, dossier, relève, rapport, comparateur, carte au
// survol, en 1280 × 720 et 1920 × 1080. Outil à la demande : bash ci/en-ligne.sh --captures visibles ; CD_VISIBLES_MODE=fourchette : option.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_VISIBLES_OUTPUT || 'temp/captures-attributs-visibles');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-captures-attributs-visibles-'));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-attributs-visibles.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1',
    CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profil, CD_VISIBLES_OUTPUT: sortie },
  encoding: 'utf8', windowsHide: true, timeout: 2700000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^VISIBLES|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /VISIBLES : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
