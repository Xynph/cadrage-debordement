'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Générations du centre 55 en carrière Monde', async t => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 55);

  await t.test('Rentrée 2027-28 sans Crabos : 12 à 20 dossiers, toutes les familles couvertes', () => {
    const result = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const state = {
        ...S, season: 2, aiRoster: { ...S.aiRoster, academies: [] },
        development: { ...S.development, academy: S.development.academy.filter(player => player.age >= 18) },
      };
      CDNativeAcademyGroups.afterSeason(state, state.club);
      const candidates = CDNativeAcademyGroups.intakeProject(state).players;
      const covered = new Set(candidates.map(player => FAMILIES[POS.indexOf(player.pos)]));
      return { count: candidates.length, missing: [...new Set(FAMILIES)].filter(family => !covered.has(family)) };
    })())`));

    assert.ok(result.count >= 12 && result.count <= 20, `${result.count} dossiers proposés au club 55 en 2027-28`);
    assert.deepEqual(result.missing, [], 'chaque famille sans Crabos a au moins un dossier');
  });

  await t.test('Une sauvegarde antérieure à 21 dossiers se recharge et permet un choix', () => {
    const before = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const club = S.clubs[S.club];
      const players = Array.from({ length: 21 }, (_, index) => {
        const player = academyPlayer(S.club, index % POS.length, S.season, 70000 + index, false, club);
        player.age = 16;
        return player;
      });
      S.academyIntake = { version: 1, season: S.season, players };
      S.development.intakeSeason = S.season;
      return players.map(player => player.id);
    })())`));
    const text = jeu.call('export').meta.exportText;
    jeu.call('import', { text });
    const restored = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({
      ids: S.academyIntake.players.map(player => player.id),
      context: { season: S.season, week: S.worldMode.week, club: S.club },
    })`));
    assert.deepEqual(restored.ids, before);
    jeu.call('academy_intake_confirm', { context: restored.context, confirmed: true, keep: [before.at(-1)], release: [] });
    assert.equal(jeu.bridge.vm.run(`S.development.academy.some(player => player.id === 'youth-55-1-70020')`), true);
    assert.equal(jeu.bridge.vm.run('S.academyIntake'), undefined);
  });
});
