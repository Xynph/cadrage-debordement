'use strict';
// Banc des remplaçants sur l'écran 2D du match (chantier banc-remplacants) : tests/godot-banc-2d.gd (Godot réel, sans moteur)
// pose une projection du direct avec des remplaçants dans tous les états et contrôle, ligne par ligne, la pastille de
// disponibilité, la jauge de fraîcheur et les minutes, l'estompé des indisponibles, le marqueur « au poste » du titulaire
// désigné, l'absence de bouton Confirmer et le clic inchangé (fiche). Captures : CD_BANC2D_OUTPUT=<dossier> (affichage graphique).
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = process.env.CD_BANC2D_OUTPUT || '';
test('Banc 2D : pastilles, fraîcheur, estompé, au poste du sortant, sans Confirmer', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 240000 }, () => {
  const graphique = sortie !== '';
  const args = [...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '2560x1440'] : ['--headless']), '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-banc-2d.gd')];
  const result = spawnSync(godot, args, { env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_BANC2D_OUTPUT: sortie }, encoding: 'utf8', windowsHide: true, timeout: 200000 });
  const output = (result.stdout || '') + (result.stderr || '');
  if (result.error) throw result.error;
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/, output.slice(-3000));
  assert.equal(result.status, 0, output.slice(-4000));
  assert.match(output, /BANC_2D_CHECKS \d+ failures=0/);
});
