'use strict';
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');

// Photo monochrome de test, utilisée pour la ville et le stade.
const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAUAAAACgAQAAAABV2IgxAAAAHUlEQVR4nO3BMQEAAADCoPVPbQsvoAAAAAAAAHgaGaAAAccaauMAAAAASUVORK5CYII=', 'base64');
const asset = { id: 'vue', path: 'vue.png', bytes: image.length, sha256: crypto.createHash('sha256').update(image).digest('hex') };
const mode = 'world-champ';
const jeu = ouvrir({ simulation: true, testVm: true });

try {
  const club = 30;
  const modele = jeu.call('new_career', { mode, club });
  const photo = { asset: asset.id, credit: 'Atelier des lampions' };
  const source = 'https://example.org/vue', license = 'https://example.org/droits';
  const zip = archivePack(path.join(jeu.dataDir, 'vues.zip'), {
    schema: 'cd-identity-pack-v3', id: 'vues-club', name: 'Vues du club', version: '1',
    databaseId: modele.meta.champDatabase.id, rightsStatus: 'test-local', players: [], staff: [],
    assets: [asset], clubs: [{ id: club, photos: { stadium: photo, city: { ...photo, source, license } } }],
  }, [[asset.path, image]]);
  const { digest, id } = jeu.call('pack_inspect', { path: zip, mode }).packs.preview;
  jeu.call('pack_install', { path: zip, digest, mode });
  const { photos } = jeu.call('pack_select', { scope: 'career', id, mode }).club.presentation;
  assert.deepEqual(Object.keys(photos.stadium).sort(), ['credit', 'path']);
  assert.equal(photos.stadium.credit, photo.credit);
  assert.equal(photos.city.source, source);
  assert.equal(photos.city.license, license);

  // Contrat statique du libellé de la vue compacte ; le survol se vérifie dans Godot.
  const gd = fs.readFileSync(path.join(__dirname, '../native/godot/ui/club_views.gd'), 'utf8').replace(/\r/g, '');
  const bloc = gd.split('credit.name = "VenuePhotoCredit_" + kind')[1].split('content.add_child(credit)')[0];
  assert.doesNotMatch(bloc, /^\t{3}credit\.tooltip_text = "Source :/m,
    'avec le seul crédit du stade, la vue compacte affiche Source et Licence vides');
  assert.match(bloc, /^\t{3}credit\.tooltip_text = str\(photo\.get\("credit", ""\)\)/m);
  assert.match(bloc, /if photo\.has\("source"\) and photo\.has\("license"\):\n\t{4}credit\.tooltip_text = "Source : %s\\nLicence : %s" % \[photo\.source, photo\.license\]/);
  console.log('pack-infobulle-photo-club PASS');
} finally {
  jeu.fermer();
}
