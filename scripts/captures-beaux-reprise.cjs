'use strict';
// Outil jetable (branche -cap) : La reprise, trois parties, trois tailles. CD_BR_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE, sortie = path.resolve(process.env.CD_BR_OUTPUT);
fs.mkdirSync(sortie, { recursive: true });
let mauvais = 0;
for (const partie of ['division', 'elite', 'identites']) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-br-')), pack = partie === 'identites' ? require('../tests/helpers/pack-complet.cjs').packComplet(profil).file : '';
  const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
    '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-beaux-reprise.gd')],
  { env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0',
    CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_BR_OUTPUT: sortie, CD_BR_PARTIE: partie, CD_BR_PACK: pack }, encoding: 'utf8', timeout: 900000, maxBuffer: 1 << 28 });
  const journal = (r.stdout || '') + (r.stderr || '');
  console.log('== ' + partie + '\n' + journal.split('\n').filter(l => /^BR|ERROR|Parse Error|^\s+at: |GDScript/.test(l)).slice(0, 120).join('\n'));
  if (!/BR : [1-9]\d* captures/.test(journal) || /SCRIPT ERROR|Parse Error/.test(journal)) mauvais = 1;
}
process.exit(mauvais);
