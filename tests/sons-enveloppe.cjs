'use strict';
// Sons de l'enveloppe de l'ancien coach (scripts/build-sons-enveloppe.cjs) : fichiers publiés égaux au générateur, discrets, sans
// saturation ni claquement aux bords, durées qui tiennent entre deux gestes ; chaque son de la partition existe.
const { test } = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { fabriquer, ecrire, RATE } = require('../scripts/build-sons-enveloppe.cjs');

test('Sons de l’enveloppe : reproductibles, doux, bornés', () => {
  ecrire(true);
  const sons = fabriquer();
  for (const [nom, d] of Object.entries(sons)) {
    const x = Array.from({ length: (d.length - 44) / 2 }, (_, i) => d.readInt16LE(44 + i * 2) / 32768), crete = Math.max(...x.map(Math.abs));
    assert.equal(d.readUInt32LE(24), RATE); assert.ok(crete > 0.05 && crete <= 0.30, nom + ' : crête ' + crete);
    assert.ok(Math.abs(x.reduce((a, b) => a + b, 0) / x.length) < 0.001, nom + ' : centré');
    assert.ok(Math.abs(x[0]) < 0.002 && Math.abs(x.at(-1)) < 0.002, nom + ' : bords à zéro'); assert.ok(x.length / RATE <= 0.9, nom + ' : durée');
  }
  const gd = fs.readFileSync(path.join(__dirname, '../native/godot/audio/soundscape.gd'), 'utf8').match(/const GESTES := \{(.*)\}/)[1];
  const scene = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/reception_enveloppe.gd'), 'utf8').match(/const SONS := \[([\s\S]*?)\]\]/)[1];
  for (const nom of Object.keys(sons)) for (const t of [gd, scene]) assert.ok(t.includes('"' + nom.replace('.wav', '') + '"'), nom);
});
