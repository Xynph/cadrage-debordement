'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32 } = require('../native/engine/media-packs.cjs');
const { ouvrir, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function ecrirePack(fichier, manifeste) {
  const nom = Buffer.from('pack.json');
  const contenu = Buffer.from(JSON.stringify(manifeste));
  const local = Buffer.alloc(30);
  const central = Buffer.alloc(46);
  const fin = Buffer.alloc(22);
  local.writeUInt32LE(0x04034b50);
  local.writeUInt16LE(20, 4);
  local.writeUInt32LE(crc32(contenu), 14);
  local.writeUInt32LE(contenu.length, 18);
  local.writeUInt32LE(contenu.length, 22);
  local.writeUInt16LE(nom.length, 26);
  central.writeUInt32LE(0x02014b50);
  central.writeUInt16LE(20, 4);
  central.writeUInt16LE(20, 6);
  central.writeUInt32LE(crc32(contenu), 16);
  central.writeUInt32LE(contenu.length, 20);
  central.writeUInt32LE(contenu.length, 24);
  central.writeUInt16LE(nom.length, 28);
  fin.writeUInt32LE(0x06054b50);
  fin.writeUInt16LE(1, 8);
  fin.writeUInt16LE(1, 10);
  fin.writeUInt32LE(central.length + nom.length, 12);
  fin.writeUInt32LE(local.length + nom.length + contenu.length, 16);
  fs.writeFileSync(fichier, Buffer.concat([local, nom, contenu, central, nom, fin]));
}

const racine = fs.mkdtempSync(path.join(process.env.CD_TEST_ROOT || os.tmpdir(), 'rl27-pack-repli-'));
const options = { dataDir: path.join(racine, 'profil'), hebdomadaire: true };
const mode = 'world-champ';
const club = 102;
const nomPack = 'Club de recette Rosée Carrée';
let jeu;
try {
  jeu = ouvrir(options);
  const accueil = jeu.call('snapshot');
  const catalogue = accueil.meta.champCatalogue;
  const base = catalogue.find(c => c.id === club);
  assert.ok(base?.playable && base.name, 'club jouable du catalogue Monde');
  const fichier = path.join(racine, 'recette.zip');
  ecrirePack(fichier, {
    schema: 'cd-identity-pack-v1', id: 'recette-repli', name: 'Pack de recette', version: '1',
    databaseId: accueil.meta.champDatabase.id, rightsStatus: 'test-local',
    clubs: [{ id: club, name: nomPack }], players: [], assets: [],
  });
  const pack = jeu.call('pack_inspect', { path: fichier, mode }).packs.preview;
  jeu.call('pack_install', { path: fichier, digest: pack.digest, mode });
  jeu.call('pack_select', { id: pack.id, scope: 'creation', mode });
  const avant = jeu.call('new_career', { mode, club });
  assert.equal(avant.packs.career, pack.id, 'pack lié dès la création');
  assert.equal(avant.club.name, nomPack, 'nom du pack affiché avant retrait');
  const sauvegarde = () => JSON.parse(jeu.call('export').meta.exportText).state;
  const avantRetrait = sauvegarde();
  assert.equal(avantRetrait.identityPack.id, pack.id);
  jeu.call('shutdown');
  jeu.fermer();

  fs.renameSync(path.join(avant.meta.dataDir, 'packs', pack.id), path.join(racine, 'pack-retire'));
  jeu = ouvrir(options);
  const reprise = jeu.call('snapshot');
  assert.equal(reprise.club.name, base.name, 'nom de base à la reprise');
  assert.deepEqual(sauvegarde(), avantRetrait, 'la reprise conserve toute la carrière, y compris le lien du pack');
  const avantMatch = jusquAuMatch(jeu, reprise);
  const apresMatch = jouerLeMatch(jeu, avantMatch);
  assert.ok(apresMatch.meta.week > avantMatch.meta.week, 'match joué et journée validée sans le pack');
  assert.equal(apresMatch.club.name, base.name, 'nom de base après le match');

  const choix = reprise.meta.champCatalogue.find(c => c.id === club);
  assert.deepEqual(choix, base, 'catalogue jouable et nom de base identiques avec une préférence indisponible');
  const apercu = jeu.call('club_preview', { club });
  assert.ok(apercu.meta.clubPreview, 'aperçu du club accessible avec la préférence indisponible');
  const nouvelle = jeu.brut('new_career', { mode, club });
  assert.deepEqual({
    alerte: Object.hasOwn(reprise.packs, 'missing'),
    packReprise: reprise.packs.career,
    packCreation: reprise.meta.champPackCreation,
    creationAcceptee: nouvelle.ok,
  }, { alerte: false, packReprise: 'base', packCreation: 'base', creationAcceptee: true });
  assert.equal(nouvelle.model.club.name, base.name, 'nouvelle carrière avec le nom de base');
  assert.equal(nouvelle.model.packs.career, 'base');
  assert.ok(!Object.hasOwn(sauvegarde(), 'identityPack'), 'aucune liaison inutilisable dans la nouvelle carrière');
  console.log('Pack retiré : reprise, match joué, aperçu et création Monde avec les noms de base, sans alerte PASS');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
