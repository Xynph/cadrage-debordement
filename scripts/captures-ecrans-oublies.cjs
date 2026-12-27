'use strict';
// Écrans peu revus (Accueil, Paramètres, « Sélection seule », Réglages, Sélections, calendrier, compte rendu de presse) en
// 1280 × 720, 1440 × 900, 1920 × 1080 et 2560 × 1440. Outil à la demande : bash ci/en-ligne.sh --captures oublies
// CD_OUBLIES_OUTPUT=<dossier>, CD_OUBLIES_PARTIES=accueil,nation,club,selectionneur,presse (vide : toutes).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_OUBLIES_OUTPUT || 'temp/captures-oublies');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-captures-oublies-'));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-ecrans-oublies.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profil, CD_OUBLIES_OUTPUT: sortie },
  encoding: 'utf8', windowsHide: true, timeout: 2700000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^OUBLIES|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /OUBLIES : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
