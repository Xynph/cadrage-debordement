'use strict';
// Le journal garde le texte écrit à l'époque (rejeu à l'identique) ; l'écran Finances affiche le libellé de la présentation.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Finances : le titre d\'écriture ancien est affiché avec le nom de la Ligue, le reste est inchangé', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
}, () => {
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', require('node:path').resolve(__dirname, 'godot-finance-titre-affiche.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0' }, encoding: 'utf8', windowsHide: true, timeout: 120000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.match(output, /5 cas ; 0 échec/);
});
