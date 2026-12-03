'use strict';
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');

// PNG monochrome créé pour le test, 320 × 160 pixels.
const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAUAAAACgAQAAAABV2IgxAAAAHUlEQVR4nO3BMQEAAADCoPVPbQsvoAAAAAAAAHgaGaAAAccaauMAAAAASUVORK5CYII=', 'base64');
const asset = { id: 'vue', path: 'vue.png', sha256: crypto.createHash('sha256').update(image).digest('hex'), bytes: image.length };
const credit = 'Création du club';
const mode = 'world-champ';
const club = 30;
const jeu = ouvrir({ simulation: true, testVm: true });

try {
  const creation = jeu.call('new_career', { mode, club });
  const manifest = {
    schema: 'cd-identity-pack-v3', id: 'stade-test', name: 'Stade témoin', version: '1',
    databaseId: creation.meta.champDatabase.id, rightsStatus: 'test-local', players: [], staff: [], assets: [asset],
  };
  const file = path.join(jeu.dataDir, 'stade.zip');
  function inspect(slot, attribution) {
    const photos = { [slot]: { asset: asset.id, ...attribution } };
    archivePack(file, { ...manifest, clubs: [{ id: club, photos }] }, [[asset.path, image]]);
    return jeu.brut('pack_inspect', { path: file, mode });
  }

  for (const [label, slot, attribution, error] of [
    ['source sans licence', 'stadium', { credit, source: 'https://example.org/stade' }, /source ou licence/],
    ['licence sans source', 'stadium', { credit, license: 'https://example.org/licence' }, /source ou licence/],
    ['adresses vides', 'stadium', { credit, source: '', license: '' }, /source ou licence/],
    ['sans crédit', 'stadium', {}, /crédit manquant/],
    ['ville avec crédit seul', 'city', { credit }, /source ou licence/],
  ]) {
    const refus = inspect(slot, attribution);
    assert.equal(refus.ok, false, label);
    assert.match(refus.error, error, label);
  }
  const inspection = inspect('stadium', { credit });
  assert.equal(inspection.ok, true, 'stade avec crédit seul : ' + inspection.error);
  const preview = inspection.model.packs.preview;
  assert.equal(preview.counts.stadiumPhotos, 1);
  jeu.call('pack_install', { path: file, digest: preview.digest, mode });
  const active = jeu.call('pack_select', { scope: 'career', id: preview.id, mode });
  const photo = active.club.presentation.photos.stadium;
  assert.deepEqual(Object.keys(photo).sort(), ['credit', 'path']);
  assert.equal(photo.credit, credit);
  assert.deepEqual(fs.readFileSync(photo.path), image);
  console.log('pack-stade-club-credit-seul PASS');
} finally {
  jeu.fermer();
}
