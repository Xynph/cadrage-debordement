'use strict';

// Pyramide stable (marque pyramideStable) : hors des grands championnats, jeunes moins forts et progression freinée
// au-dessus du niveau de la division ; grands championnats et anciennes carrières inchangés.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La règle ne touche que les petites divisions, et rien dans une ancienne carrière', t => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 71);

  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const clubDe = ligue => S.clubs.find(c => CDWorldCareer.leagueId(S, c.id) === ligue);
    const mesurer = (ligue, ancien) => {
      globalThis.nativeAncienPyramideStable = ancien;
      try {
        const c = clubDe(ligue), p = c.players[0], note = p.rating;
        p.rating = 70;
        const frein = freinPyramide(p);
        p.rating = note;
        const jeunes = [];
        for (let i = 0; i < 30; i++) {
          const j = academyPlayer(c.id, i % 15, 2, 500 + i, false, c);
          // Comme à la promotion annuelle d'un centre (academy-groups.cjs) : potentiel à l'échelle du championnat.
          const potentiel = CDWorldSeniorCalibration.youthPotential(S, c, j, 0);
          jeunes.push([j.rating, potentiel]);
        }
        return { frein, jeunes };
      } finally { delete globalThis.nativeAncienPyramideStable; }
    };
    return Object.fromEntries(['elite', 'nationale'].map(l => [l, { avant: mesurer(l, true), apres: mesurer(l, false) }]));
  })())`));

  const moyenne = (l, i) => l.reduce((n, j) => n + j[i], 0) / l.length;
  assert.equal(r.elite.apres.frein, 1, 'aucun frein en première division');
  assert.equal(r.nationale.avant.frein, 1, 'aucun frein dans une ancienne carrière');
  assert.ok(r.nationale.apres.frein < 1, 'frein au-dessus du niveau de la Nationale');
  assert.ok(moyenne(r.nationale.apres.jeunes, 0) < moyenne(r.nationale.avant.jeunes, 0) - 4, 'jeunes moins forts');
  assert.ok(moyenne(r.nationale.apres.jeunes, 1) < moyenne(r.nationale.avant.jeunes, 1), 'potentiels plus bas');
  assert.ok(r.elite.apres.jeunes.every(([note], i) => note === r.elite.avant.jeunes[i][0]), 'niveaux inchangés en haut');

  // Renforts créés par le jeu (depth-…, secours) : note au poste = niveau, sinon ils deviennent des vedettes en grandissant.
  const renforts = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({
    signes: S.clubs.flatMap(c => c.players).filter(p => p.id.startsWith('depth-')).map(p => roleNote(p) - p.rating),
    avant: (() => {
      const creer = () => { const p = academyPlayer(S.clubs[0].id, 7, 2, 900, true); p.rating = 56; delete p.skills; ensureSkills(p); return p; };
      const neuf = creer(), vieux = creer();
      renfortAuNiveau(neuf);
      globalThis.nativeAncienPyramideStable = true;
      try { renfortAuNiveau(vieux); } finally { delete globalThis.nativeAncienPyramideStable; }
      return [roleNote(neuf) - neuf.rating, roleNote(vieux) - vieux.rating];
    })(),
  })`));
  assert.ok(renforts.signes.length > 0, 'des joueurs de complément existent');
  assert.ok(renforts.signes.every(ecart => ecart <= 1), 'compléments notés au plus à leur niveau');
  assert.ok(Math.abs(renforts.avant[0]) <= 1, 'renfort de secours à son niveau');
  assert.ok(renforts.avant[1] > 5, 'ancienne carrière : renfort inchangé');
});
