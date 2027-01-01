'use strict';
// Captures des écrans du match refaits (fenêtres du direct, menu Plus, après-match). CD_BM_PARTIE=direct|apres ; CD_BM_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = path.resolve(process.env.CD_BM_OUTPUT);
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-beaux-match-'));
if (process.env.CD_BM_PARTIE === 'direct') require('../tests/helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(profil, 'monde.json'));
const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: process.env.CD_BM_PARTIE === 'direct' ? '3' : '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
  CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_BM_OUTPUT: sortie, CD_BM_MONDE: path.join(profil, 'monde.json') };
if (process.env.CD_BM_PARTIE === 'direct') Object.assign(env, { CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'cles' });
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '60',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-beaux-match.gd')], { env, encoding: 'utf8', windowsHide: true, timeout: 2100000, maxBuffer: 1 << 28 });
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^BM|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 200).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /BM : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
