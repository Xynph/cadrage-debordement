'use strict';
// Journal écrit par le vrai moteur de main (4984663c5, lignes marquées vMarche 1), rejoué par la PR qui porte la marque
// à 2 : ces lignes restent acceptées et se rejouent avec les règles de main (retours de prêt prêt par prêt, examinés à la
// semaine 0). Effectifs, salaires, contrats, caisses, prêts, agents libres, compteurs et graine doivent être ceux de la
// partie continue de main.
// Fixture régénérable : scripts/fixture-retours-pret-journal-main.cjs (git archive du commit de main, carrière Monde du
// club 102, fin de saison par résultats fixés, prêts au plafond posés, « Saison suivante » puis semaines jouées).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { FILE } = require('../native/engine/action-journal.cjs');
const M = require('./helpers/carriere-monde.cjs');

const LIRE = `JSON.stringify({ cash: S.clubs.map(c => c.cash), effectifs: S.clubs.map(c => c.players.map(p => p.id + ':' + p.salary + ':' + p.contractEnd)),
  prets: S.clubDirections.loans, libres: S.economy.freeAgents.map(p => p.id), tally: S.clubDirections.tally, saison: S.season })`;
const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'retours-pret-journal-main-4984663c5.json.br'))).toString('utf8'));
const lignes = fixture.journal.trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
assert.ok(lignes.length > 0 && lignes.every(l => l.vMarche === 1), 'journal de main, lignes vMarche 1');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-retourspret-journal-'));
try {
  const profil = path.join(racine, 'PrototypeGodot');
  fs.mkdirSync(profil, { recursive: true });
  fs.writeFileSync(path.join(profil, 'donnees.json'), fixture.donnees);
  fs.writeFileSync(path.join(profil, FILE), fixture.journal);
  const jeu = M.ouvrir({ dataDir: racine, ...fixture.options });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.ok(notice, 'la reprise du journal est signalée');
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [lignes.length, lignes.length, false], notice.text);
    const etat = JSON.parse(jeu.bridge.vm.run(LIRE));
    etat.graine = jeu.bridge.vm.seed();
    assert.deepEqual(etat.prets, fixture.continue.prets, 'prêts de main');
    assert.deepEqual(etat.cash, fixture.continue.cash, 'caisse des clubs de main');
    assert.deepEqual(etat, fixture.continue);
    // La reprise réécrit le journal : chaque ligne garde sa marque 1 (règles de main au rejeu suivant).
    const reecrit = fs.readFileSync(path.join(profil, FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
    assert.deepEqual(reecrit.map(l => l.vMarche), lignes.map(() => 1));
  } finally { jeu.fermer(); }
  console.log('Journal de main (vMarche 1) : ' + lignes.length + ' actions rejouées selon les règles de main.');
} finally { fs.rmSync(racine, { recursive: true, force: true }); }
