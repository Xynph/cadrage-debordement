'use strict';
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE;
const sortie = path.resolve(process.env.CD_REVUED_OUTPUT);
fs.mkdirSync(sortie, { recursive: true });
let total = 0;
for (const partie of ['confirmations', 'sponsor', 'conseil', 'ficheclub', 'conversations', 'staff']) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-revue-d-'));
  const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
    '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-revue-d.gd')], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
      CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_REVUED_OUTPUT: sortie, CD_REVUED_PARTIE: partie },
    encoding: 'utf8', timeout: 700000, maxBuffer: 1 << 28,
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  console.log('== ' + partie + '\n' + journal.split('\n').filter(l => /REVUED|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 60).join('\n'));
  total += (journal.match(/REVUED image/g) || []).length;
  fs.rmSync(profil, { recursive: true, force: true });
}
console.log('total', total);
process.exit(total ? 0 : 1);
