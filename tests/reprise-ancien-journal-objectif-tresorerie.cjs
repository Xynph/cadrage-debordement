'use strict';
// Objectif de trésorerie du conseil (dist/board-calendar.js) : à l’échéance, le jeu actuel garde aussi le montant atteint
// (récap de fin de saison), le jeu de base ne gardait que le verdict. Une journée d’un ancien journal (lignes sans la
// marque `objectifMontant`) qui clôt la semaine d’échéance se rejoue comme dans la base : même verdict, même confiance,
// aucun montant ajouté, sauvegarde identique. Une ligne du jeu actuel garde le montant, comme en jouant.
// Carrière Monde (`world-champ`, club 30), cadence hebdomadaire, journal d’actions.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const journal = require('../native/engine/action-journal.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const preuve = jeu => jeu.call('export', { proof: true }).meta.exportRoundTripSha256;
const objectif = jeu => JSON.parse(jeu.bridge.vm.run(
  'JSON.stringify([S.nativeBoardCalendar.objectives.find(o=>o.type==="cash"),S.nativeBoardCalendar.trust])'));

// Objectif de trésorerie dû à la semaine suivante, sauvegarde, puis clôture de la semaine notée au journal. La copie
// reçoit la sauvegarde et les lignes, sans la marque `objectifMontant` si `ancien`. Rend la copie et l’état joué.
function partie(racine, ancien) {
  const dossier = path.join(racine, 'partie'), copie = path.join(racine, 'copie');
  const jeu = M.ouvrir({ ...options, dataDir: dossier });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' }));
    const context = JSON.parse(jeu.bridge.vm.run('JSON.stringify({season:S.season,week:S.worldMode.week,club:S.club})'));
    jeu.call('club_board_objective', { context, type: 'cash', target: 0, deadline: context.week + 1 });
    jeu.call('save');
    fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
    fs.copyFileSync(profil(dossier), profil(copie));
    jeu.regler(jeu.call('finish_round'));
    const [cash, trust] = objectif(jeu);
    assert.notEqual(cash.status, 'pending', 'la clôture de la semaine a jugé l’objectif');
    assert.equal(typeof cash.achieved, 'number', 'le jeu actuel garde le montant atteint');
    const joue = { cash, trust, preuve: preuve(jeu) };
    // Même carrière sans le montant : ce que la base aurait sauvegardé.
    jeu.bridge.vm.run('delete S.nativeBoardCalendar.objectives.find(o=>o.type==="cash").achieved');
    joue.preuveBase = preuve(jeu);
    const lignes = fs.readFileSync(path.join(path.dirname(profil(dossier)), journal.FILE), 'utf8').trim().split('\n');
    const actions = lignes.slice(1).map(l => JSON.parse(l));
    assert.ok(actions.some(a => a.c === 'finish_round'), 'la clôture est notée au journal');
    if (ancien) for (const a of actions) delete a.objectifMontant;
    journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, actions);
    return { copie, joue, total: actions.length };
  } finally { jeu.fermer(); }
}

function reprendre({ copie, total }, suite) {
  const jeu = M.ouvrir({ ...options, dataDir: copie });
  try {
    const notice = jeu.call('snapshot').meta.autosave?.notice ?? null;
    assert.equal(notice?.replayed, total, notice?.text);
    assert.equal(notice.alert, false, notice.text);
    return suite(jeu);
  } finally { jeu.fermer(); }
}

test('Monde : ancien journal, la clôture d’échéance de trésorerie se rejoue comme dans la base', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancien-journal-tresorerie-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const p = partie(racine, true);
  reprendre(p, jeu => {
    const [cash, trust] = objectif(jeu);
    assert.equal(cash.status, p.joue.cash.status, 'même verdict');
    assert.equal(trust, p.joue.trust, 'même confiance');
    assert.equal(Object.hasOwn(cash, 'achieved'), false, 'la base ne gardait pas le montant atteint');
    assert.equal(preuve(jeu), p.joue.preuveBase, 'sauvegarde identique à celle de la base');
  });
});

test('Monde : journal actuel, la clôture d’échéance garde le montant atteint', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-tresorerie-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const p = partie(racine, false);
  reprendre(p, jeu => {
    const [cash, trust] = objectif(jeu);
    assert.deepEqual(cash, p.joue.cash);
    assert.equal(trust, p.joue.trust);
    assert.equal(preuve(jeu), p.joue.preuve, 'sauvegarde identique à la partie jouée');
  });
});
