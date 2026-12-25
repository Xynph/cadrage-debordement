'use strict';
// Tous les écrans du jeu à des tailles choisies, 16:10 compris (1440 × 900, 1920 × 1200) : captures et liste des défauts
// de mise en page, avec les vues et les règles de tests/godot-plancher-tous-ecrans.gd. Outil à la demande, pas une suite :
//   bash ci/en-ligne.sh --captures ecrans               (écrans principaux, le direct et l'après-match en 16:10)
//   bash ci/en-ligne.sh --captures finances-recrutement (Finances et Recrutement, données pleines comprises, de 1280 × 720 à 2560 × 1440)
//   bash ci/en-ligne.sh --captures espacements          (tous les écrans en 1280 × 720, 1440 × 900 et 1920 × 1080)
// En 16:10, les défauts déjà relevés aux tailles 16:9 voisines ne sont pas répétés : la liste dit ce que le 16:10 ajoute.
// CD_ECRANS_TAILLE=720|900|1080|1200|1440, CD_ECRANS_VUES=nom,nom (vide : toutes), CD_ECRANS_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_ECRANS_OUTPUT || 'temp/captures-ecrans');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-captures-ecrans-'));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, '../tests/godot-plancher-tous-ecrans.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '12345', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_NEGO_CLASSIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profil, CD_PLANCHER_CAPTURES: sortie,
    CD_PLANCHER_TAILLE: process.env.CD_ECRANS_TAILLE || '900', CD_PLANCHER_VUES: process.env.CD_ECRANS_VUES || '' },
  encoding: 'utf8', windowsHide: true, timeout: 2300000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^PLANCHER-TOUS(-DEFAUT|-PETIT| :)|SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
const images = fs.readdirSync(sortie).filter(f => f.endsWith('.png')).length;
console.log(`${images} capture(s) dans ${sortie}`);
// Les défauts se lisent dans la liste et sur les images ; seul un parcours inachevé est un échec.
process.exit(!r.error && images && /PLANCHER-TOUS : \d+ vues/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
