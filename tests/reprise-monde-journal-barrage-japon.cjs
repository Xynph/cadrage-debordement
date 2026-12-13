'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const { brotliDecompressSync } = require('node:zlib');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { createStore } = require('../native/engine/profile-safety.cjs');

// Profil figé avec le générateur et la validation japonais de main (e1a6d6e49).
// Les deux manches retour ont été jouées en clôturant une journée après
// la sauvegarde. La commande et ses graines viennent du journal.
const attendu = require('./fixtures/monde-barrages-japon-s3-rejeu.json');
const ancienneFenetre = ['2027-05-21', '2027-05-30'];
const fenetreSaison2 = ['2028-05-19', '2028-05-28'];
const fenetreSaison3 = ['2029-05-18', '2029-05-27'];
const avecFenetre = (barrages, dateWindow) => ({
  ...barrages,
  pairs: barrages.pairs.map(pair => ({ ...pair, dateWindow })),
});

test('Monde : le journal reprend les manches retour japonaises avant que la fermeture ne publie le secours', t => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-japon-journal-'));
  t.after(() => fs.rmSync(dataDir, { recursive: true, force: true }));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier);
  const profil = path.join(dossier, 'donnees.json');
  const ancien = brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'monde-barrages-japon-s3.json.br')));
  assert.equal(sha256(ancien), attendu.profilSha256);
  const etat = JSON.parse(JSON.parse(ancien).store['bdt-v1']);
  assert.equal(etat.season, 3);
  assert.equal(etat.round + 1, attendu.tour);
  assert.equal(etat.worldMode.japan.legs.length, 2, 'seules les manches aller sont sauvegardées');
  assert.equal(etat.worldMode.japan.movement, null);
  assert.deepEqual(etat.worldMode.japan.pairs.map(p => p.dateWindow), [ancienneFenetre, ancienneFenetre]);
  assert.deepEqual(etat.worldMode.yearbook[1].japan.pairs.map(p => p.dateWindow), [ancienneFenetre, ancienneFenetre]);
  fs.writeFileSync(profil, ancien);
  const journal = createJournal(dossier);
  journal.reset(attendu.profilSha256, attendu.actions);

  let exports = 0;
  const createContext = vm.createContext;
  t.mock.method(vm, 'createContext', (...args) => {
    const contexte = createContext(...args);
    // Crochet de preuve existant, appelé par l'export après validation.
    contexte.nativeSaveProof = () => { exports++; };
    return contexte;
  });
  const jeu = ouvrir({ dataDir, hebdomadaire: true, leanModel: true, testVm: true, journal: true, savePolicy: 'mois' });
  try {
    const model = jeu.call('snapshot');
    assert.equal(model.meta.profileError, '');
    assert.equal(model.meta.season, 3);
    assert.equal(model.meta.week, attendu.tour);
    const notice = model.meta.autosave.notice;
    assert.deepEqual([notice?.alert, notice?.replayed, notice?.total], [false, 1, 1], notice?.text);
    const lire = expression => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expression})`));
    const barrages = lire('S.worldMode.japan');
    assert.equal(barrages.legs.length, 4);
    assert.ok(barrages.movement, 'les deux séries sont tranchées après les manches retour');
    assert.deepEqual(barrages, avecFenetre(attendu.japon, fenetreSaison3));
    assert.deepEqual(lire('S.worldMode.yearbook[1].japan'), avecFenetre(attendu.archive, fenetreSaison2));
    assert.equal(sha256(jeu.bridge.vm.run('JSON.stringify(S.worldMode.fixtures)')), attendu.calendrierSha256);
    assert.equal(sha256(jeu.bridge.vm.run('JSON.stringify(S.history)')), attendu.resultatsSha256);
    assert.equal(jeu.bridge.vm.seed(), attendu.actions.at(-1).e);
    assert.equal(journal.read(attendu.profilSha256).status, 'rejouer');
    assert.equal(sha256(fs.readFileSync(profil)), attendu.profilSha256, 'ouvrir conserve le profil original');
    assert.equal(exports, 0, 'le rejeu à l’ouverture ne prépare aucun export de secours');
  } finally { jeu.fermer(); }

  const publie = fs.readFileSync(profil);
  const repris = JSON.parse(JSON.parse(publie).store['bdt-v1']);
  assert.equal(repris.round, attendu.tour, 'la fermeture enregistre le barrage rejoué');
  assert.deepEqual(repris.worldMode.japan, avecFenetre(attendu.japon, fenetreSaison3));
  assert.equal(journal.read(sha256(publie)).status, 'vide');
  const copies = createStore(dossier);
  const secours = copies.project().entries.find(entry => entry.reason === 'adaptation-reprise');
  assert.equal(secours?.profileHash, attendu.profilSha256);
  assert.equal(secours.round, etat.round);
  assert.ok(copies.load(secours.id).text, 'le profil avant reprise garde un secours vérifié');
  assert.equal(exports, 1, 'l’export est préparé quand la fermeture publie la carrière rejouée');
});
