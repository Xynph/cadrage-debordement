'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/europe_canvas.gd'), 'utf8');
const fonction = nom => {
  const corps = source.match(new RegExp(`^(?:static )?func ${nom}\\([\\s\\S]*?(?=^(?:static )?func |(?![\\s\\S]))`, 'm'));
  assert.ok(corps, nom);
  return corps[0];
};

test('Europe : reconstruire pendant l’envoi garde la liste verrouillée', () => {
  assert.match(fonction('_construire'), /pending = is_same\(requete\.get\("brouillon"\), etat\)\r?\n\t_actualiser\(\)/);
  const actualiser = fonction('_actualiser');
  assert.match(actualiser, /verify\.disabled = pending or validee/);
  assert.match(actualiser, /for b in _commandes: b\.disabled = pending/);
  for (const action of ['basculer', 'avis_du_staff', '_remplacer']) assert.match(fonction(action), /\r?\n\tif pending: return/, action);
  assert.match(fonction('valider'), /if pending or est_validee\(\): return[\s\S]*?app\.set_meta\(REQUETE, \{"brouillon": etat\}\)[\s\S]*?pending = true/);
});
