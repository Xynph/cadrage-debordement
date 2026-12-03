'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function rejouer(graines) {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
  const vm = jeu.bridge.vm;
  try {
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 0)), { delegue: false });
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

// Référence e58e59833, trois rencontres Monde sans incident en première ligne.
// Chaque empreinte inclut toutes les minutes, y compris les arrêts de jeu.
const references = [
  [202, '072fb27381b29df3fc2f9eb484feeb74ce3ac0890d23ad9f5ed58ec91ca7c263', 'f87cd1b023c1ff16a8bf259c05ab768424a41a5278a653e06a905ce7c372c00e'],
  [303, '2aae970d6305d1d7772713eccfaf136ad908b528b289b8ecb536051f7a04ff47', 'f16a2a4b49d855da6fdda418a4a04cd51cbd27d49a945e37032c161a316b2933'],
  [404, '11f9396e62402a25d198971863a6a431cdd68d1469957cf21729f226f1cf7bfa', '8c349c34934f8cb4d0ca99cf69a0731d9aa591970c762c91e2e75f48bdad2406'],
];
const resultats = rejouer(references.map(([graine]) => graine));
for (const [i, match] of resultats.entries()) {
  const [graine, etats, journaux] = references[i];
  assert.equal(match.premiereLigne, false, 'Incident en première ligne, graine ' + graine);
  assert.equal(match.etats, etats, 'État du direct, graine ' + graine);
  assert.equal(match.journaux, journaux, 'Journal du direct, graine ' + graine);
  console.log('Graine ' + graine + ' : ' + match.score + ' à la ' + match.minute + 'e, état et journal identiques à chaque minute.');
}
