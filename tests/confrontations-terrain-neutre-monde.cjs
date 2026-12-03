'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La fiche du rival indique le lieu neutre avant et après le match, y compris au retour des archives', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    const model = creer(jeu, 60);
    const site = 'Stade du Détroit';
    const rival = 67;
    const retour = model.calendar.find(f => f.neutral && f.away.id === rival);
    assert.ok(retour, 'le Super Round publié figure au calendrier Monde');
    assert.equal(retour.venue, site);
    const aller = model.calendar.find(f => !f.neutral && f.home.id === rival);
    assert.ok(aller && aller.date < retour.date, 'les deux clubs ont un premier duel');
    const { vm } = jeu.bridge;
    vm.run(`globalThis.enregistrerDuelNeutre = id => {
      const fixture = S.worldMode.fixtures.find(f => f.id === id);
      S.round = fixture.week;
      const ligne = CDWorldCareer.multiplex(S).entry(fixture, {
        pair: [fixture.homeId, fixture.awayId], score: [21, 14], tries: [3, 2]
      });
      S.history.push(ligne);
      worldRecordResult(ligne);
    };`);
    const bilan = () => jeu.call('club_sheet', { club: rival }).clubSheet.headToHead;

    vm.run(`enregistrerDuelNeutre(${JSON.stringify(aller.id)})`);
    let h = bilan();
    assert.equal(h.played, 1);
    assert.deepEqual([h.upcoming.fixtureId, h.upcoming.neutral, h.upcoming.home, h.upcoming.stadium],
      [retour.id, true, false, site], 'le prochain duel utilise le site officiel');

    vm.run(`enregistrerDuelNeutre(${JSON.stringify(retour.id)})`);
    h = bilan();
    assert.deepEqual(h.last.map(r => [r.fixtureId, r.neutral, r.home, r.stadium ?? null]), [
      [retour.id, true, false, site], [aller.id, false, false, null]
    ]);

    // Finale expressément neutre sans site publié, pour exercer le repli du modèle.
    const finale = 'srp:2027:final:0:0';
    vm.run(`S.worldMode.fixtures.push({ id: ${JSON.stringify(finale)}, competitionId: 'srp',
      date: '2027-06-19', phase: 'final', round: 0, week: S.round + 1, homeId: 60, awayId: 67, neutral: true });`);
    h = bilan();
    // Lieu du calendrier Monde (main, #1520) : un terrain neutre sans site publié est « Terrain désigné ».
    assert.deepEqual([h.upcoming.fixtureId, h.upcoming.neutral, h.upcoming.home, h.upcoming.stadium],
      [finale, true, false, 'Terrain désigné'], 'un terrain neutre non désigné garde son statut');
    vm.run(`enregistrerDuelNeutre(${JSON.stringify(finale)})`);
    assert.deepEqual(bilan().last.slice(0, 2).map(r => [r.fixtureId, r.neutral, r.stadium]),
      [[finale, true, null], [retour.id, true, site]]);

    // Même archivage qu'à l'intersaison, puis disparition du calendrier et des scores de la S1.
    vm.run(`S.season++; nativeSystems.domain('clubSheet').archiverConfrontations(S);
      S.history = []; S.worldMode.fixtures = []; S.clubSheet = JSON.parse(JSON.stringify(S.clubSheet));`);
    assert.deepEqual(bilan().last.slice(0, 2).map(r => [r.fixtureId, r.neutral, r.stadium]),
      [[finale, true, null], [retour.id, true, site]]);
  } finally {
    jeu.fermer();
  }
});

test('Les trois libellés de rencontre de Tes confrontations donnent la priorité au terrain neutre', () => {
  const ui = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/club_sheet_canvas.gd'), 'utf8');
  const lieu = ui.match(/func _lieu_neutre\([^\n]*\n([\s\S]*?)(?=\n(?:func|##|static func) )/u)?.[1];
  assert.ok(lieu, 'le libellé de terrain neutre est partagé');
  assert.match(lieu, /get\("stadium"\)[\s\S]*?"Terrain neutre"/u);
  const panneau = ui.match(/func _rivalry_panel\(\)[\s\S]*?(?=\nfunc )/u)[0];
  const prochain = ui.match(/func _upcoming_meeting\([^\n]*\n[\s\S]*?(?=\nfunc )/u)[0];
  assert.match(prochain, /if upcoming\.get\("neutral", false\):[\s\S]*?_lieu_neutre\(upcoming\)/u);
  // La ligne sous le bilan reprend le lieu publié par le moteur (site neutre compris), comme le veut main (#1520).
  assert.match(panneau, /if played > 0 and upcoming is Dictionary:\s*var stade: Variant = upcoming\.get\("stadium"\)/u);
  assert.match(panneau, /if r\.get\("neutral", false\): lieu = _lieu_neutre\(r\)/u);
});
