'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  run(`const horsFeuille = club().players.find(p => !p.injury && ![...S.lineup, ...S.reserves].includes(p.id) && slotEligible(p, 0));
    chooseSheet(3, horsFeuille.id);`);
  jouerLeMatch(jeu, model, { delegue: false });
  run(`const departChrono = JSON.stringify(S.live);
    function historiqueImpossible(carence) {
      const l = S.live = JSON.parse(departChrono), side = l.userSide, sh = l.sheets[side];
      const pilier = sh.on[3];
      sh.on.forEach(id => { matchPlayer(l, side, id).condition = 100; });
      matchPlayer(l, side, pilier).condition = 20;
      if (carence) matchPlayer(l, side, sh.on[4]).condition = 1;
      l.minute = 10;
      giveMatchCard(l, side, sh.on[0]);
      prepareFrontRows(l);
      const premierSortant = { ...sh.front.held[0] };
      l.minute = 12;
      giveMatchCard(l, side, sh.on[0]);
      prepareFrontRows(l);
      validateFrontRowState(l, S, side);
      const valide = JSON.stringify(l);
      migrateRecalledFrontDonor(l);
      if (JSON.stringify(l) !== valide) throw Error('direct valide modifié');
      if (carence) {
        const h = sh.front.held.find(x => x.mode === 'carence' && x.id === pilier);
        if (!h) throw Error('sortie du troisième pilier pour carence attendue');
        const e = sh.front.exclusions[h.caseIndex], donneur = frontDonor(l, side, pilier, 0);
        sh.on[donneur.slot] = null;
        sh.bench = sh.bench.filter(id => id !== pilier);
        sh.bench.push(donneur.id);
        sh.on[0] = pilier;
        e.releaseSlot = donneur.slot;
        sh.front.held.push({ id: donneur.id, slot: donneur.slot, caseIndex: h.caseIndex, mode: 'cover' });
        recordFrontMove(l, side, donneur.id, pilier, 'frontcover');
        sh.front.uncontested = false;
        l.subs.at(-1).minute = 11; // Ce rappel précéderait la sortie pour carence à la 12e.
      } else {
        if (premierSortant.id !== pilier || sh.on[0] !== pilier) throw Error('rappel du troisième pilier attendu');
        sh.front.held.unshift(premierSortant);
        l.subs.find(s => s.side === side && s.out === pilier && s.reason === 'frontcover').minute = 9;
      }
    }`);
  const corrigesSansPreuve = [];
  for (const carence of [false, true]) {
    run('historiqueImpossible(' + carence + ')');
    assert.throws(() => run('validateFrontRowState(S.live, S, S.live.userSide)'), /incohérentes/);
    const intact = run(`(() => {
      const avant = JSON.stringify(S.live);
      migrateRecalledFrontDonor(S.live);
      return JSON.stringify(S.live) === avant;
    })()`);
    if (!intact) corrigesSansPreuve.push(carence ? 'rappel de carence antérieur au second carton' : 'sortie antérieure au premier carton');
  }
  assert.deepEqual(corrigesSansPreuve, [], 'la migration doit conserver les incohérences sans preuve pour le validateur');
  console.log('Deux chronologies impossibles refusées, deux directs valides intacts.');
} finally {
  jeu.fermer();
}
