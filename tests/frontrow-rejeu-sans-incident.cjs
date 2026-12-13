'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function rejouer(graines) {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
  const vm = jeu.bridge.vm;
  try {
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false });
    vm.run('globalThis.coupEnvoi = JSON.stringify(S)');
    return graines.map(graine => {
      vm.run('S = JSON.parse(coupEnvoi)');
      vm.setSeed(graine);
      const etats = createHash('sha256');
      const journaux = createHash('sha256');
      vm.ctx.releverMinute = (etat, journal) => {
        etats.update(etat + '\n');
        journaux.update(journal + '\n');
      };
      const resultat = vm.run(`(() => {
        const l = S.live;
        do {
          l.paused = false;
          advanceRugby(l);
          const {events, ...etat} = l;
          releverMinute(JSON.stringify(etat), JSON.stringify(events));
        } while (!l.finished);
        const premiereLigne = l.sheets.some(s => s.front.exclusions.length)
          || [...(l.incidents || []), ...(l.hia || [])].some(x => x.slot < 3);
        return {premiereLigne, minute: l.minute, score: l.score.join('-')};
      })()`);
      return { graine, ...resultat, etats: etats.digest('hex'), journaux: journaux.digest('hex') };
    });
  } finally {
    jeu.fermer();
  }
}

module.exports = rejouer;
