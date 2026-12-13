'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Carrière Monde 2032-33 : une dernière saison jouable, en mars comme à la bascule', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    M.creer(jeu, 0);
    const parcours = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      // Reconstituer l'échéance en saison 7 sans simuler les rencontres des six premières saisons.
      S.season = 7;
      const c = club();
      const p = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a))[0];
      for (const q of c.players) {
        q.contractEnd = S.season + 1;
        if (q !== p) q.salary = 1000;
      }
      p.age = 34;
      p.dev.retireAge = 36;
      p.contractEnd = S.season;
      const id = p.id;
      const memeCarriere = JSON.stringify(S);

      const resultat = () => ({
        age: club().players.find(q => q.id === id)?.age ?? null,
        fin: club().players.find(q => q.id === id)?.contractEnd ?? null,
        decision: S.manager.contractDesk?.decisions.find(x => x.id === id)?.d ?? null,
      });
      dsContratsTrancher(false); // décision ordinaire de mars à juin
      const mars = resultat();

      S = JSON.parse(memeCarriere);
      S.phase = 'ended';
      // Même ordre qu'en carrière Monde, lorsqu'on n'active la délégation qu'à la rentrée.
      rollDevelopmentYear();
      settleContracts();
      return { mars, filet: resultat() };
    })())`));
    assert.deepEqual(parcours.mars, { age: 34, fin: 8, decision: 'prolonge' });
    assert.deepEqual(parcours.filet, { age: 35, fin: 8, decision: 'prolonge' });
  } finally {
    jeu.fermer();
  }
});
