'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

function ecran(model) {
  const { mode, edition, leagueId, season, week, roundLabel, calendarToday } = model.meta;
  assert.equal(edition, 'world-champ');
  return {
    meta: { mode, edition, leagueId, season, week, roundLabel, calendarToday },
    club: model.club, leagues: model.leagues, calendar: model.calendar, history: model.history,
  };
}

test('Compétitions Monde : ouverture, prochains matchs, archives et club non engagé', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE requis');
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-competitions-limites-'));
  try {
    const jeu = ouvrir({ dataDir: dossier, testVm: true });
    const entree = path.join(dossier, 'competitions.json');
    try {
      const proD2 = ecran(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
      assert.equal(proD2.meta.leagueId, 'accession');
      const juillet = ecran(jeu.call('new_career', { mode: 'world-champ', club: 0 }));
      assert.equal(juillet.meta.leagueId, 'elite');
      // Rejoue l’état après un premier résultat d’élite, sans avancer le calendrier ni jouer des matchs.
      jeu.bridge.vm.run(`(() => {
        const fixture = S.worldMode.fixtures.find(f => f.competitionId === 'elite' && f.phase === 'league' && (f.homeId === S.club || f.awayId === S.club));
        S.history.push({ fixtureId: fixture.id, competitionId: fixture.competitionId, competitionRound: fixture.round,
          phase: fixture.phase, season: S.season, pair: [fixture.homeId, fixture.awayId], score: [24, 12], tries: [3, 0],
          date: fixture.date, week: fixture.week, round: fixture.week });
      })()`);
      const septembre = ecran(JSON.parse(jeu.bridge.vm.run('JSON.stringify(nativeModel())')));
      const elite = septembre.leagues.find(league => league.id === 'elite');
      assert.ok(elite.rows.find(row => row.id === septembre.club.id)?.standingsOpen, 'le championnat de ce club est ouvert');
      proD2.leagues = proD2.leagues.map(league => league.id === 'elite' ? elite : league);
      fs.writeFileSync(entree, JSON.stringify({ juillet, septembre, proD2 }));
    } finally {
      jeu.fermer();
    }
    const resultat = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.join(__dirname, 'godot-competitions-limites.gd'),
    ], { encoding: 'utf8', windowsHide: true, timeout: 60000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_COMPETITIONS_LIMITES: entree } });
    const sortie = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(sortie.trim());
    if (resultat.error) throw resultat.error;
    assert.equal(resultat.status, 0, sortie);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error|ERROR:|instances were leaked/);
    assert.match(sortie, /COMPETITIONS LIMITES : [1-9][0-9]* contrôles ; 0 échec/);
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
