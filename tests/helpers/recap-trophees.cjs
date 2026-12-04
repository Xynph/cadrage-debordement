'use strict';

const assert = require('node:assert/strict');

function verifierTrophees(recap, run) {
  const attendus = JSON.parse(run(`JSON.stringify((() => {
    const noms = new Map(nativeModel().leagues.map(competition => [competition.id, competition.name]));
    return Object.entries({ ...S.worldMode.leagues, ...S.worldMode.europe })
      .filter(([, competition]) => competition.champion === S.club).map(([id]) => noms.get(id));
  })())`));
  assert.deepEqual([...recap.trophies].sort(), attendus.sort(), 'Les trophées correspondent aux compétitions réellement gagnées');
}

module.exports = { verifierTrophees };
