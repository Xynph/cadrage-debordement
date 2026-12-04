'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { isDeepStrictEqual } = require('node:util');
const { crc32 } = require('../native/engine/media-packs.cjs');
const { ouvrir, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function ecrirePack(fichier, manifeste) {
  const nom = Buffer.from('pack.json');
  const contenu = Buffer.from(typeof manifeste === 'string' ? manifeste : JSON.stringify(manifeste));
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
const journal = [];
const options = { dataDir: path.join(racine, 'profil'), hebdomadaire: true, onEvent: evenement => journal.push(evenement) };
const mode = 'world-champ';
const club = 102;
const clubCommun = 0;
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
    clubs: [{ id: club, name: nomPack }, { id: clubCommun, name: 'Club de recette Brume Carrée' }], players: [], assets: [],
  });
  const pack = jeu.call('pack_inspect', { path: fichier, mode }).packs.preview;
  jeu.call('pack_install', { path: fichier, digest: pack.digest, mode });
  jeu.call('pack_select', { id: pack.id, scope: 'creation', mode });
  const avant = jeu.call('new_career', { mode, club });
  assert.equal(avant.packs.career, pack.id, 'pack lié dès la création');
  assert.equal(avant.club.name, nomPack, 'nom du pack affiché avant retrait');
  const exporter = () => jeu.call('export').meta.exportText;
  const sauvegarde = () => JSON.parse(exporter()).state;
  const avantRetrait = sauvegarde();
  assert.equal(avantRetrait.identityPack.id, pack.id);
  jeu.call('shutdown');
  jeu.fermer();

  const dossierPack = path.join(avant.meta.dataDir, 'packs', pack.id);
  fs.renameSync(dossierPack, path.join(racine, 'pack-retire'));
  jeu = ouvrir(options);
  const reprise = jeu.call('snapshot');
  assert.equal(reprise.club.name, base.name, 'nom de base à la reprise');
  assert.deepEqual(sauvegarde(), avantRetrait, 'la reprise conserve toute la carrière, y compris le lien du pack');
  jeu.call('pack_select', { id: 'base', scope: 'creation', mode });
  jeu.call('pack_select', { id: 'base', scope: 'career', mode });
  assert.ok(isDeepStrictEqual(sauvegarde(), avantRetrait), 'un choix redondant de la base conserve toute la carrière, liaison comprise');
  const avantMatch = jusquAuMatch(jeu, reprise);
  const apresMatch = jouerLeMatch(jeu, avantMatch);
  assert.ok(apresMatch.meta.week > avantMatch.meta.week, 'match joué et journée validée sans le pack');
  assert.equal(apresMatch.club.name, base.name, 'nom de base après le match');
  const partieJouee = exporter();
  const etatPartieJouee = JSON.parse(partieJouee).state;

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

  const reinstallation = jeu.call('pack_install', { path: fichier, digest: pack.digest, mode });
  assert.equal(reinstallation.meta.champPackCreation, pack.id, 'la préférence de création revient avec le pack');
  assert.equal(jeu.call('import', { text: partieJouee }).packs.career, pack.id, 'la carrière jouée retrouve aussi le pack');

  const manifesteInstalle = path.join(dossierPack, 'manifest.json');
  const manifesteOriginal = fs.readFileSync(manifesteInstalle, 'utf8');
  const manifesteAltere = JSON.parse(manifesteOriginal);
  manifesteAltere.meta.databaseId = accueil.meta.nationaleDatabase.id;
  delete manifesteAltere.clubs[club];
  fs.writeFileSync(manifesteInstalle, JSON.stringify(manifesteAltere));
  const repli = jeu.call('snapshot');
  assert.equal(repli.packs.installed.find(p => p.id === pack.id)?.databaseId, manifesteAltere.meta.databaseId,
    'le manifeste altéré reste lisible et son club existe dans les deux éditions');
  assert.equal(repli.packs.career, 'base');
  assert.equal(repli.meta.champPackCreation, 'base');
  const baseCommune = catalogue.find(c => c.id === clubCommun);
  assert.deepEqual(repli.meta.champCatalogue.find(c => c.id === clubCommun), baseCommune);
  const creee = jeu.call('new_career', { mode, club: clubCommun });
  assert.equal(creee.club.name, baseCommune.name);
  assert.equal(creee.packs.career, 'base');
  assert.ok(!Object.hasOwn(sauvegarde(), 'identityPack'));
  const importee = jeu.call('import', { text: partieJouee });
  assert.equal(importee.club.name, base.name);
  assert.equal(importee.packs.career, 'base');
  assert.ok(isDeepStrictEqual(sauvegarde(), etatPartieJouee), 'import sans perte, liaison comprise');
  const repare = jeu.call('pack_install', { path: fichier, digest: pack.digest, mode });
  assert.equal(fs.readFileSync(manifesteInstalle, 'utf8'), manifesteOriginal, 'le ZIP restaure le manifeste installé');
  assert.equal(repare.packs.career, pack.id);
  assert.equal(repare.club.name, nomPack);
  assert.equal(repare.meta.champPackCreation, pack.id);
  assert.ok(isDeepStrictEqual(sauvegarde(), etatPartieJouee), 'la réparation conserve la carrière');
  console.log('Manifeste altéré : création et import Monde en repli, liaison préservée et réinstallation réparatrice PASS');

  const archiveInvalide = path.join(racine, 'invalide.zip');
  ecrirePack(archiveInvalide, 'TRACE_ARCHIVE_TEST');
  for (const commande of ['pack_inspect', 'pack_install']) {
    const avantRefus = journal.length;
    const refus = jeu.brut(commande, { path: archiveInvalide, digest: pack.digest, mode });
    assert.equal(refus.ok, false);
    assert.equal(refus.error, 'Le manifeste de l’archive est illisible.');
    assert.ok(!JSON.stringify(refus).includes('TRACE_ARCHIVE_TEST'));
    assert.ok(journal.slice(avantRefus).some(e => e.event === 'pack_import_error' && e.detail.includes('TRACE_ARCHIVE_TEST')),
      'le détail de lecture est réservé au journal technique');
  }
  console.log('Import ZIP : refus lisible et détail réservé au journal technique PASS');

  // Le second fichier passe après le premier même si son nom le précède dans l’alphabet.
  const second = path.join(racine, 'second.zip');
  ecrirePack(second, {
    schema: 'cd-identity-pack-v1', id: 'second-fichier', name: 'Aaa recette', version: '1',
    databaseId: accueil.meta.champDatabase.id, rightsStatus: 'test-local', clubs: [{ id: club, name: 'Autre nom de recette' }], players: [], assets: [],
  });
  const apercuSecond = jeu.call('pack_inspect', { path: second, mode }).packs.preview;
  const deux = jeu.call('pack_install', { path: second, digest: apercuSecond.digest, mode });
  assert.deepEqual(deux.packs.installed.map(p => p.id), [pack.id, apercuSecond.id], 'fichiers rangés par ordre d’installation');
  console.log('Fichiers installés : ordre d’installation conservé PASS');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
