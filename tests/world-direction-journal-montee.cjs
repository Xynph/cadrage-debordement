'use strict';

// Journal de main (eb853747e) écrit après une montée : rejoué par ce moteur, il redonne la partie notée, courrier du
// président compris. Sans la marque `direction` sur les lignes, le rejeu ajoutait au courrier le jalon du conseil
// (« Objectif du conseil : Top 4 · en retard. ») absent de la partie de main.
// Fixture (moteur de main, rien de forcé) : graine 3, club 21 (Pro D2, « Top 4 » au catalogue), saison 1 jouée par
// ouvrirSaison (cadence hebdomadaire), montée en Top 14. Début de la saison 2 importé en cadence journalière avec le
// journal (profil publié par main), puis matchs délégués jusqu'au courrier du président du lundi 13/09/2027 : 3 décisions
// notées depuis la dernière sauvegarde complète. « Saison suivante » est une commande synchrone (sauvegarde complète,
// jamais notée) : le jalon de l'intersaison (« Top 4 » du catalogue, sans division) est dans le profil, pas au journal.
// Valeurs attendues relevées par le rejeu du moteur de main lui-même. Après le rejeu, la reprise corrige ce jalon
// (resumePresidentObjective : Top 12, division elite), comme pour toute ancienne partie promue.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { brotliDecompressSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

test('Monde : un journal de main après une montée se rejoue avec le courrier du président de main', () => {
  const octets = brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures/journal-direction-montee.br')));
  const fin = 4 + octets.readUInt32LE(0);
  const { journal, attendu } = JSON.parse(octets.toString('utf8', 4, fin));
  const profil = octets.subarray(fin);
  const lignes = journal.trimEnd().split('\n').map(JSON.parse);
  assert.equal(J.sha256(profil), lignes[0].base, 'profil publié par le moteur de main');
  assert.ok(lignes.slice(1).every(l => l.direction === undefined), 'lignes sans marque de direction');
  assert.ok(lignes.some(l => l.c === 'advance_day'), 'le journal passe des journées');
  const S0 = JSON.parse(JSON.parse(profil.toString('utf8')).store['bdt-v1']);
  assert.equal(S0.season, 2);
  assert.ok(S0.worldMode.leagues.elite.members.includes(S0.club), 'club du manager monté en Top 14');
  assert.ok(S0.worldMode.yearbook.at(-1).standings.accession.includes(S0.club), 'saison 1 en Pro D2');
  assert.equal(S0.clubs[S0.club].goal, 'Top 4');
  assert.deepEqual(S0.nativeBoardCalendar.objectives.filter(o => o.type === 'rank').map(o => [o.target, o.division]), [[4, undefined]],
    'jalon de l’intersaison de main : Top 4 du catalogue, sans division');

  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-direction-montee-'));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier, { recursive: true });
  fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
  fs.writeFileSync(path.join(dossier, J.FILE), journal);
  const jeu = ouvrir({ testVm: true, leanModel: true, journal: true, deferredCommits: true, savePolicy: 'mois',
    mandatoryPress: false, internationalCareer: false, dataDir, seed: 3 });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.notEqual(notice?.alert, true, notice?.text);
    assert.equal(jeu.bridge.vm.seed(), attendu.seed, 'graine de la dernière décision notée : tout le journal est rejoué');
    const etat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({trust:S.trust,board:S.careerManagement.boardHistory.slice(0,3),
      courrier:(S.clubMail?.mails||[]).filter(m=>m.type==='president').map(m=>[m.date,m.vars.message]),
      objectif:S.nativeBoardCalendar.objectives.filter(o=>o.type==='rank').map(o=>[o.target,o.division]),
      clubs:Object.fromEntries(Object.entries(S.clubDirections.clubs).map(([k,x])=>[k,[x.coach.id,x.coach.since,x.confidence,x.marks?.fired??null]]))})`));
    // Le texte du président suit les deux derniers résultats depuis la revue des dialogues (10/12/2026) : mêmes lettres aux
    // mêmes dates, et toujours sans le jalon du conseil ajouté au courrier.
    assert.deepEqual(etat.courrier.map(([date]) => date), attendu.courrier.map(([date]) => date), 'courrier du président de la partie notée');
    assert.ok(etat.courrier.every(([, texte]) => !texte.includes('Objectif du conseil')), 'courrier sans jalon ajouté au rejeu');
    assert.ok(etat.courrier.some(([date]) => date === '2027-09-13'), 'courrier du président rejoué');
    const ecarts = Object.keys(attendu.clubs).filter(k => JSON.stringify(etat.clubs[k]) !== JSON.stringify(attendu.clubs[k]));
    assert.deepEqual(ecarts.map(k => [k, etat.clubs[k]]), [], 'entraîneurs, confiance et renvois des clubs IA de la partie notée');
    assert.equal(etat.trust, attendu.trust, 'confiance du conseil');
    assert.deepEqual(etat.board, attendu.board, 'bilans de direction');
    assert.deepEqual(etat.objectif, [[12, 'elite']], 'jalon corrigé par la reprise, après le rejeu');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
