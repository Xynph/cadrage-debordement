'use strict';

// Journal de sauvegarde d'une partie de main (eb853747e, avant les règles de renvoi 2) : rejoué par ce moteur, il redonne
// exactement la partie notée. Sans la marque `direction` sur les lignes, le rejeu appliquait les nouvelles règles
// (forme sur 8 matchs, série, écart, un renvoi par saison) et le bilan de direction à sa nouvelle place : deux
// entraîneurs IA renvoyés et une confiance différente, sans que la graine ne trahisse l'écart.
// Fixture : carrière Monde club 102, cadence journalière, sauvegarde « mois », présidents IA impatients (patience 0) et
// objectif 1 posés avant la première sauvegarde, profil publié et journal écrits par le moteur de main (12 décisions
// dont la clôture de la journée 15) ; valeurs attendues relevées par le rejeu du moteur de main lui-même.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { brotliDecompressSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

test('Monde : un journal de main se rejoue avec les règles de direction de main', () => {
  const octets = brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures/journal-direction-main.br')));
  const fin = 4 + octets.readUInt32LE(0);
  const { journal, attendu } = JSON.parse(octets.toString('utf8', 4, fin));
  const profil = octets.subarray(fin);
  const lignes = journal.trimEnd().split('\n').map(JSON.parse);
  assert.equal(J.sha256(profil), lignes[0].base, 'profil publié par le moteur de main');
  assert.ok(lignes.slice(1).every(l => l.direction === undefined), 'lignes sans marque de direction');
  assert.ok(lignes.some(l => l.c === 'advance_day'), 'le journal clôt une journée de championnat');

  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-direction-journal-'));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier, { recursive: true });
  fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
  fs.writeFileSync(path.join(dossier, J.FILE), journal);
  const jeu = ouvrir({ testVm: true, leanModel: true, journal: true, deferredCommits: true, savePolicy: 'mois',
    mandatoryPress: false, internationalCareer: false, dataDir });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, lignes.length - 1, notice.text);
    assert.equal(jeu.bridge.vm.seed(), attendu.seed);
    const etat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({trust:S.trust,board:S.careerManagement.boardHistory.slice(0,3),
      clubs:Object.fromEntries(Object.entries(S.clubDirections.clubs).map(([k,x])=>[k,[x.coach.id,x.coach.since,x.confidence,x.marks?.fired??null]]))})`));
    const ecarts = Object.keys(attendu.clubs).filter(k => JSON.stringify(etat.clubs[k]) !== JSON.stringify(attendu.clubs[k]));
    assert.deepEqual(ecarts.map(k => [k, etat.clubs[k]]), [], 'entraîneurs, confiance et renvois des clubs IA de la partie notée');
    assert.equal(etat.trust, attendu.trust, 'confiance du conseil');
    assert.deepEqual(etat.board, attendu.board, 'bilans de direction');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
