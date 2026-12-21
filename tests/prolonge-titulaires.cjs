'use strict';
// Piste C (21/12/2026, marque prolongeTitulaires) : à la bascule, un club géré prolonge ses 15 meilleurs au poste comme des
// joueurs indispensables, même sans place sous sa limite de salaires et même si l'âge fait échouer le mérite ; le plafond
// de la ligue n'est jamais franchi. Ligne de journal sans la marque : règle d'avant, le titulaire part libre.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const scenario = ancien => {
  const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
  try {
    creer(jeu);
    return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const c = S.clubs[S.worldMode.leagues.elite.members.find(id => id !== S.club)];
      for (const club of S.clubs) for (const p of club.players) p.contractEnd = S.season + 2;
      const titulaire = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a) || a.id.localeCompare(b.id))[3];
      // Vétéran (le mérite échoue : -13 à 33 ans et plus), loin de la retraite, club riche.
      Object.assign(titulaire, { age: 34, contractEnd: S.season });
      titulaire.dev.retireAge = 40;
      c.cash = 5000000;
      // Masse juste au-dessus de la limite du club une fois le titulaire prolongé, mais sous le plafond de la ligue.
      const limite = aiRosterWageLimit(c), plafond = aiRosterLeagueCap(c), autre = c.players.find(p => p !== titulaire);
      autre.salary += limite - aiRosterPayroll(c) + 100;
      const marge = { limite, plafond, masse: aiRosterPayroll(c) };
      S.aiRoster.lastContracts = S.season - 1;
      ${ancien ? 'globalThis.nativeAncienProlongeTitulaires = true;' : ''}
      try { aiRosterContracts(); } finally { delete globalThis.nativeAncienProlongeTitulaires; }
      const reste = c.players.find(p => p.id === titulaire.id);
      return {
        sousPlafond: marge.masse < marge.plafond && aiRosterPayroll(c) <= plafond, auDessusLimite: marge.masse > marge.limite,
        garde: !!reste, fin: reste?.contractEnd ?? null, libre: S.economy.freeAgents.some(p => p.id === titulaire.id), saison: S.season
      };
    })())`));
  } finally { jeu.fermer(); }
};

const neuf = scenario(false);
assert.equal(neuf.auDessusLimite, true, 'décor : masse au-dessus de la limite du club');
assert.equal(neuf.sousPlafond, true, 'plafond de la ligue jamais franchi');
assert.equal(neuf.garde, true, 'titulaire prolongé malgré la limite et l’âge');
assert.equal(neuf.fin, neuf.saison + 1, 'vétéran : un an de plus');
assert.equal(neuf.libre, false);

const ancien = scenario(true);
assert.equal(ancien.garde, false, 'ligne sans la marque : règle d’avant, le titulaire part');
assert.equal(ancien.libre, true);
console.log('Clubs gérés : titulaire prolongé (règle du 21/12), libre avec l’ancienne règle : OK');
