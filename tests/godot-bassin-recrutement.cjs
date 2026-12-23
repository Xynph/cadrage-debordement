'use strict';
// Recruteurs des jeunes : viser un bassin de recrutement (lot 2 des origines). Centre › Générations : ligne « Recruteurs »
// et petite fenêtre « Bassin visé » (native/godot/ui/immersive08/bassin_recrutement.gd). Godot réel + worker réel,
// carrière Monde (Toulouse, club 0), à 2560×1440, 1920×1080 et 1280×720. Voir godot-bassin-recrutement.gd.
// CD_BASSINS_CAPTURES=<dossier> : captures B-<taille>-depart, -choisi, B-1080-notre-bassin, B-1080-generations.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Bassin de recrutement : la ligne Recruteurs ouvre la fenêtre, un clic choisit', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 1500000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bassins-'));
  const captures = process.env.CD_BASSINS_CAPTURES;
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-bassin-recrutement.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_BASSINS_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 1400000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /BASSINS|FAIL/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /BASSINS : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
