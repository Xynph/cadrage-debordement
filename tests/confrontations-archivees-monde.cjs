'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La fiche conserve les dix duels archivés à la rentrée en saison 6', async t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    const model = creer(jeu, 0);
    const rival = model.leagues.find(l => l.id === 'elite').rows.find(r => r.id !== 0).id;
    const resultats = [[26, 13], [22, 16], [25, 10], [19, 17], [29, 12], [20, 15], [12, 12], [13, 26], [10, 25], [17, 19]];
    jeu.bridge.vm.run(`(() => {
      for (const [index, pointsDuClub] of ${JSON.stringify(resultats)}.entries()) {
        const exterieur = index % 2 === 1;
        S.round = exterieur ? 2 : 1;
        const rencontre = {
          pair: exterieur ? [${rival}, 0] : [0, ${rival}],
          score: exterieur ? pointsDuClub.slice().reverse() : pointsDuClub,
          week: S.round, season: S.season, competitionId: 'elite', phase: 'league',
          fixtureId: 'elite:duel-' + S.round
        };
        if (!CDInterclubWorld.accept(S, rencontre)) throw Error('Duel non enregistré');
        if (exterieur) {
          S.season++;
          CDInterclubWorld.season(S, S.season - 1);
        }
      }
      S.round = 0;
    })()`);
    assert.equal(jeu.bridge.vm.run('S.season === 6 && S.history.length === 0 && S.interclubWorld.years.length === 5'), true);

    function bilan(adversaire) {
      const { played, won, drawn, lost } = jeu.call('club_sheet', { club: adversaire }).clubSheet.headToHead;
      return { played, won, drawn, lost };
    }

    await t.test('depuis le club de départ', () => {
      assert.deepEqual(bilan(rival), { played: 10, won: 6, drawn: 1, lost: 3 });
    });
    await t.test('depuis le club adverse', () => {
      jeu.bridge.vm.run(`S.club = ${rival}`);
      assert.deepEqual(bilan(0), { played: 10, won: 3, drawn: 1, lost: 6 });
    });
    await t.test('sans cumul interclubs, la fiche reste lisible et reprend les matchs disponibles', () => {
      jeu.bridge.vm.run(`S.club = 0; delete S.interclubWorld; S.history = [{ pair: [${rival}, 0], score: [14, 28], season: 6 }]`);
      assert.deepEqual(bilan(rival), { played: 1, won: 1, drawn: 0, lost: 0 });
    });
  } finally {
    jeu.fermer();
  }
});

test('Carrière Monde : le changement de saison archive les rivalités, sauf au rejeu d’un ancien journal', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    const model = creer(jeu, 0);
    const rival = model.leagues.find(l => l.id === 'elite').rows.find(r => r.id !== 0).id;
    // Un premier match joué ouvre le suivi des rivalités, comme en jeu.
    jeu.bridge.vm.run(`S.round = 1; if (!CDInterclubWorld.accept(S, { pair: [0, ${rival}], score: [26, 13], week: 1, season: S.season,
      competitionId: 'elite', phase: 'league', fixtureId: 'elite:duel-1' })) throw Error('Duel non enregistré'); S.round = 0;`);
    const archiver = ancien => jeu.bridge.vm.run(`(() => { const avant = JSON.stringify(S);
      try { globalThis.nativeAncienArchivesRivalites = ${ancien}; S.season++; worldNewSeason();
        return S.interclubWorld.lastSeason + '/' + S.interclubWorld.years.length; }
      finally { delete globalThis.nativeAncienArchivesRivalites; S = JSON.parse(avant); } })()`);
    assert.equal(archiver(false), '1/1');
    assert.equal(archiver(true), '0/0');
  } finally {
    jeu.fermer();
  }
});
