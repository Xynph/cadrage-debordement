'use strict';
// Le premier match d'une carrière dans le vrai jeu (Godot réel + moteur réel, carrière Monde) : tests/godot-premier-match.gd.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE, captures = process.env.CD_PREMIER_MATCH_CAPTURES || '';
test('Premier match : grand terrain, essais fêtés, bandeau jamais vide, soirée avant le bilan', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 2600000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-premier-match-'));
  if (captures) fs.mkdirSync(captures, { recursive: true });
  try {
    const r = spawnSync(godot, [...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--fixed-fps', '30', '--disable-vsync'] : ['--headless', '--max-fps', '120']), '--audio-driver', 'Dummy',
      '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-premier-match.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '12345', CD_MATCH_TEMPS_FORTS_VITESSE: captures ? '1' : '4' },
      encoding: 'utf8', windowsHide: true, timeout: 2500000, maxBuffer: 1 << 27 });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /contrôles|FAIL|ERROR|DIAG|FETES|SOIREE|RAISON|^\s+at: /.test(l)).slice(0, 80).join('\n'));
    if (r.error) throw r.error;
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.doesNotMatch(sortie, /SCRIPT ERROR|SHADER ERROR|Parse Error/);
    assert.match(sortie, /PREMIER MATCH : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
