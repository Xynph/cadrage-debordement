'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/europe_canvas.gd'), 'utf8');

test('Europe Monde : ni notice, ni adresse, ni feuille de match à l’écran, aucun joueur coché d’office', () => {
  // Chaînes entre guillemets du canevas, commentaires retirés.
  const chaines = source.split(/\r?\n/).map(l => l.replace(/##?.*$/, '')).join('\n').match(/"(?:[^"\\]|\\.)*"/g);
  for (const interdit of [/feuille/i, /qualif/i, /https?:/, /officiel/i, /brouillon\./i]) {
    assert.deepEqual(chaines.filter(c => interdit.test(c)), [], String(interdit));
  }
  assert.ok(!/preview\.get\("(notice|source|teamSheet)"/.test(source));
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    const preparation = creer(jeu, 0).epcrPreparation;
    assert.equal(Object.hasOwn(preparation, 'notice'), false);
    assert.deepEqual(preparation.registeredIds, []);
    assert.equal(preparation.validated, null);
  } finally {
    jeu.fermer();
  }
});
