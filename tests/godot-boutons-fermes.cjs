'use strict';
// Une commande fermée dit pourquoi : cadenas + mot court, sans bulle (composant commun native/godot/ui/ferme.gd).
// La garde statique tests/boutons-fermes.cjs vérifie que tous les écrans passent par lui ; ici, le composant lui-même.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Commandes fermées : cadenas et mot à la place du bouton, réouverture à l\'identique', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
}, () => {
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', require('node:path').resolve(__dirname, 'godot-boutons-fermes.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0' }, encoding: 'utf8', windowsHide: true, timeout: 120000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.match(output, /BOUTONS FERMÉS : \d+ contrôles ; 0 échec/);
});
