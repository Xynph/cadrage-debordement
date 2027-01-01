'use strict';
// Captures jetables : Rivalités (Échos, Palmarès, Carnet), Archives, Revue de presse ; avant-saison, puis en saison.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = path.resolve(process.env.CD_COMPET_OUTPUT || 'temp/captures-competitions');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-rivalites-cap-'));
const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
try { M.jouer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' })), 3); jeu.call('save'); } finally { jeu.fermer(); }
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-competitions.gd')],
  { env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_MEDENC_OUTPUT: sortie }, encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 28 });
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^MEDENC|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /MEDENC : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error|MEDENC-ALERTE/.test(journal) ? 0 : 1);
