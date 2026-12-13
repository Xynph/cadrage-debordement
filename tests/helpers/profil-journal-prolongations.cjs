'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { brotliDecompressSync, gunzipSync } = require('node:zlib');
const J = require('../../native/engine/action-journal.cjs');

const options = { testVm: true, leanModel: true, journal: true, deferredCommits: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };

// Profils et journaux produits sur main 23bf99028. Pour le parent, profils produits
// sur dd91b1d76, journaux marqués sous 7ba3d4e77 et seconde coupure du cadre sous df727dc1a.
// L’archive Brotli commence par la longueur de l’index JSON (uint32 LE), puis
// l’index et les blocs bruts partagés. Chaque profil liste ses plages dans l’ordre.
const dossierFixtures = path.join(__dirname, '../fixtures');
const fixture = JSON.parse(gunzipSync(fs.readFileSync(path.join(dossierFixtures, 'journal-prolongations.json.gz'))));
function lignes(journalBrut) {
  return journalBrut.trimEnd().split('\n').map(JSON.parse);
}
for (const origine of Object.values(fixture)) origine.journal = lignes(origine.journalBrut);

let archive;
function chargerProfil(nom) {
  const octets = archive ??= brotliDecompressSync(fs.readFileSync(path.join(dossierFixtures, 'profils-prolongations.br')));
  const debut = 4 + octets.readUInt32LE(0);
  const index = JSON.parse(octets.toString('utf8', 4, debut));
  return Buffer.concat(index[nom].map(([offset, longueur]) => octets.subarray(debut + offset, debut + offset + longueur)));
}

function installer(dataDir, origine, journalBrut = origine.journalBrut) {
  const profil = chargerProfil(origine.profil);
  assert.equal(J.sha256(profil), lignes(journalBrut)[0].base, 'empreinte du profil publié par le moteur historique');
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier, { recursive: true });
  fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
  fs.writeFileSync(path.join(dossier, J.FILE), journalBrut);
}

module.exports = { options, installer, fixture };
