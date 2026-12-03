'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  run(`chooseSheet(3, club().players.find(p => !p.injury && ![...S.lineup, ...S.reserves].includes(p.id) && slotEligible(p, 0)).id)`);
  jouerLeMatch(jeu, model, { delegue: false });
  run(`const l = S.live, side = l.userSide, sh = l.sheets[side], pilier = sh.on[3];
    for (const id of sh.on) matchPlayer(l, side, id).condition = 100;
    matchPlayer(l, side, pilier).condition = 20;
    matchPlayer(l, side, sh.on[4]).condition = 1;
    l.minute = 10;
    giveMatchCard(l, side, sh.on[0]);
    prepareFrontRows(l);
    l.minute = 12;
    giveMatchCard(l, side, sh.on[0]);
    prepareFrontRows(l);
    const carence = sh.front.held.find(h => h.mode === 'carence');
    const avant = JSON.stringify(l);
    validateFrontRowState(l, S, side);
    migrateRecalledFrontDonor(l);`);
  assert.equal(run('JSON.stringify(l) === avant'), true, 'la carence valide reste identique');
  assert.equal(run('carence.id'), run('pilier'));

  // État de HEAD~1 à la mêlée suivante : le n°4 rappelé reste enregistré comme sorti pour carence.
  run(`const sortant = frontDonor(l, side, pilier, 0), e = sh.front.exclusions[carence.caseIndex];
    sh.on[sortant.slot] = null;
    sh.bench = sh.bench.filter(id => id !== pilier);
    sh.bench.push(sortant.id);
    sh.on[0] = pilier;
    e.releaseSlot = sortant.slot;
    sh.front.held.push({ id: sortant.id, slot: sortant.slot, caseIndex: carence.caseIndex, mode: 'cover' });
    recordFrontMove(l, side, sortant.id, pilier, 'frontcover');
    sh.front.uncontested = false;`);
  assert.throws(() => run('validateFrontRowState(l, S, side)'), /incohérentes/);
  run(`const doc = { format: SAVE_FORMAT, exportVersion: 1, exportedAt: '2026-12-03T08:00:00Z', checksum: saveChecksum(S), state: S };
    parseSaveObject(doc, null);
    validateCareer(S);`);
  assert.equal(run('activePlayers(l, side).length'), 13, 'deux jaunes, mêlées de nouveau disputées');
  for (const [minute, effectif] of [[20, 14], [22, 15]]) {
    run(`l.minute = ${minute}; sh.cards = sh.cards.filter(c => c.until > l.minute); resolveFrontExpiries(l, side); validateFrontRowState(l, S, side)`);
    assert.equal(run('activePlayers(l, side).length'), effectif, 'retour à la minute ' + minute);
  }
  console.log('Carence historique : import à treize, reprise à quatorze puis quinze');
} finally {
  jeu.fermer();
}
