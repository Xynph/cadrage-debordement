'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Le Bilan projette les notes de reprise et l’historique conserve celles de fin de saison', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    // Courbe d'âge d'avant la piste D (22/12/2026) : ce test porte sur le Bilan et la reprise, pas sur la courbe.
    jeu.bridge.vm.run('globalThis.nativeAncienCourbeAge = true;');
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const own = S.clubs[S.club];
      const donor = S.clubs.find(c => c.id !== S.club && c.players.some(p => p.id.startsWith('depth-')));
      const compact = donor.players.splice(donor.players.findIndex(p => p.id.startsWith('depth-')), 1)[0];
      const detaille = own.players.find(p => p.worldRatingsVersion === 1 && p.gameplayPosition === 'Demi de mêlée');
      if (!compact || compact.attributesV2 || !detaille?.attributesV2) throw Error('Deux profils distincts attendus');
      own.players.push(compact);
      S.matchNotes = { version: 2, saison: S.season, joueurs: {}, detail: {}, passees: {}, confiance: {},
        semaine: null, recompenses: [], dernier: null, reg: {}, regJ: {}, equipes: {}, saisons: [] };
      for (const [p, rating] of [[compact, 50], [detaille, 80]]) {
        Object.assign(p, { age: 36, rating, skillBase: rating });
        Object.assign(p.dev, { potential: rating, seasonStart: rating, xp: 0, minutes: 0, appearances: 0 });
        S.matchNotes.joueurs[p.id] = { s: [10, 700, 800, ...Array(11).fill(0)], f: [] };
      }
      detaille.attributesV2 = Object.fromEntries(Object.keys(detaille.attributesV2).map(key => [key, 80]));
      detaille.skills = lnrProjectV12(detaille);
      detaille.dev.etale = { s: S.season, t: 0 };
      S.phase = 'ended';
      const avant = JSON.stringify([compact, detaille]);
      const { seasonRecap } = nativeModel();
      const projectionEnLectureSeule = avant === JSON.stringify([compact, detaille]);
      const joueurs = [compact, detaille].map(p => {
        const mur = seasonRecap.players.list.find(row => row.id === p.id);
        const progression = seasonRecap.youth.progressions.find(row => row.id === p.id);
        ageDevelopmentPlayer(p);
        return {
          mur: [mur.ratingStart, mur.rating],
          progression: progression ? [progression.ratingStart, progression.rating] : null,
          historique: [p.dev.history.at(-1).start, p.dev.history.at(-1).end],
          reprise: p.rating,
        };
      });
      return { projectionEnLectureSeule, joueurs };
    })())`));
    assert.deepEqual(bilan, {
      projectionEnLectureSeule: true,
      joueurs: [
        { mur: [50, 48], progression: [50, 48], historique: [50, 50], reprise: 48 },
        { mur: [80, 79], progression: [80, 79], historique: [80, 80], reprise: 79 },
      ],
    });
  } finally {
    jeu.fermer();
  }
});
