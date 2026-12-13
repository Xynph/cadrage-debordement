'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

test('la prévention annule des blessures du club sans toucher aux joueurs adverses', () => {
  const jeu = context(4242, { club: 7, console: false, bridge: { leanModel: true } }).toMatch();
  try {
    jeu.command('staff_services_target', { service: 'fitness', cible: 3 });
    const bonus = jeu.run("nativeSystems.domain('staffServices').project().services.find(s => s.id === 'fitness').bonus.total");
    assert.equal(bonus, 0.15);
    jeu.run('beginMatch()');
    const manager = jeu.run('S.live.userSide');
    const blessures = JSON.parse(jeu.run(`(() => {
      const match = JSON.stringify(S.live);
      const incidents = nativeSystems.domain('matchIncidents');
      function relever(cible) {
        S.staffServices.cibles.fitness = cible;
        const resultat = [];
        // Rejeux de la première minute : blessures des deux camps, dont un ancien report.
        for (const graine of [20213, 20769, 21375, 23500, 32540, 34489, 35081, 35748]) {
          S.live = JSON.parse(match);
          S.live.minute = 1;
          S.careerVariation.seed = graine;
          incidents.minute(S.live);
          for (const incident of S.live.incidents) {
            if (incident.kind === 'blessure') resultat.push([graine, incident.side, incident.id]);
          }
        }
        return resultat;
      }
      return JSON.stringify([relever(0), relever(3)]);
    })()`));
    const [sans, avec] = blessures;
    const duCamp = (liste, camp) => liste.filter(([, side]) => side === camp);
    const adverses = duCamp(sans, 1 - manager);
    assert.ok(adverses.length > 0, 'le témoin contient des blessures adverses');
    assert.deepEqual(duCamp(avec, 1 - manager), adverses, 'mêmes adversaires blessés aux mêmes graines');
    const temoins = new Map(duCamp(sans, manager).map(([graine, , id]) => [graine, id]));
    const protegees = duCamp(avec, manager);
    assert.ok(protegees.length > 0 && protegees.length < temoins.size, 'une partie des blessures du club est annulée');
    for (const [graine, , id] of protegees) assert.equal(id, temoins.get(graine), 'même blessé à la graine ' + graine);
  } finally {
    jeu.close();
  }
});
