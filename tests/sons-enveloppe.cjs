'use strict';
// Sons de l'enveloppe de l'ancien coach : enregistrements réels CC0 (provenance dans audio/assets/lettre/manifest.json),
// fichiers égaux au manifeste, discrets, sans saturation ni claquement aux bords, durées qui tiennent entre deux gestes ;
// chaque son de la partition existe.
const { test } = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const lire = p => fs.readFileSync(path.join(__dirname, '..', p));
const DOSSIER = 'native/godot/audio/assets/lettre/', manifeste = JSON.parse(lire(DOSSIER + 'manifest.json'));

test('Sons de l’enveloppe : sourcés, doux, bornés', () => {
  assert.equal(manifeste.licence, 'CC0 1.0');
  const noms = manifeste.sons.map(s => s.fichier);
  assert.deepEqual(fs.readdirSync(path.join(__dirname, '..', DOSSIER)).filter(f => f.endsWith('.wav')).sort(), [...noms].sort());
  for (const s of manifeste.sons) {
    const d = lire(DOSSIER + s.fichier), nom = s.fichier;
    assert.ok(s.auteur && s.ensemble && /^https:\/\//.test(s.source) && s.fichier_source, nom + ' : provenance');
    assert.equal(crypto.createHash('sha256').update(d).digest('hex'), s.sha256, nom + ' : fichier du manifeste');
    const x = Array.from({ length: (d.length - 44) / 2 }, (_, i) => d.readInt16LE(44 + i * 2) / 32768), crete = Math.max(...x.map(Math.abs));
    assert.equal(d.readUInt32LE(24), 44100); assert.equal(d.readUInt16LE(22), 1); assert.ok(crete > 0.05 && crete <= 0.5, nom + ' : crête ' + crete);
    assert.ok(Math.abs(x.reduce((a, b) => a + b, 0) / x.length) < 0.001, nom + ' : centré');
    assert.ok(Math.abs(x[0]) < 0.002 && Math.abs(x.at(-1)) < 0.002, nom + ' : bords à zéro'); assert.ok(x.length / 44100 <= 0.9, nom + ' : durée');
  }
  const gd = lire('native/godot/audio/soundscape.gd').toString().match(/const GESTES := \{(.*)\}/)[1];
  const scene = lire('native/godot/ui/immersive08/reception_enveloppe.gd').toString().match(/const SONS := \[([\s\S]*?)\]\]/)[1];
  for (const nom of noms) for (const t of [gd, scene]) assert.ok(t.includes('"' + nom.replace('.wav', '') + '"'), nom);
});
