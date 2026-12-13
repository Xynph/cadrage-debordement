'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const bilan = (jeu, club) => jeu.call('club_sheet', { club }).clubSheet.headToHead;

let jeu;
after(() => jeu?.fermer());

function monde() {
  if (!jeu) {
    jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
    creer(jeu, 0);
    jeu.bridge.vm.run('globalThis.duelsReference = JSON.stringify(S)');
  } else {
    jeu.bridge.vm.run('S = JSON.parse(duelsReference)');
  }
  return jeu;
}

function allerRetour(jeu, club) {
  return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const aller = S.worldMode.fixtures.find(f => f.phase === 'league' && [f.homeId, f.awayId].includes(${club}));
    const retour = S.worldMode.fixtures.find(f => f.phase === 'league' && f.competitionId === aller.competitionId &&
      f.homeId === aller.awayId && f.awayId === aller.homeId);
    return [aller, retour];
  })())`));
}

function enregistrer(jeu, rencontre, score, gagnant) {
  jeu.bridge.vm.run(`(() => {
    const f = ${JSON.stringify(rencontre)};
    S.round = f.week;
    const r = CDWorldCareer.multiplex(S).entry(f, { score: ${JSON.stringify(score)}, tries: [0, 0], pair: [f.homeId, f.awayId],
      winner: ${gagnant === undefined ? 'undefined' : JSON.stringify(gagnant)} });
    S.history.push(r);
    worldRecordResult(r);
  })()`);
}

test('Un aller dans une reprise sans cumul et un retour enregistré comptent une seule fois chacun', () => {
  const jeu = monde();
  const [aller, retour] = allerRetour(jeu, 0);
  const rival = [aller.homeId, aller.awayId].find(id => id !== 0);
  enregistrer(jeu, aller, [21, 21]);
  // Reprise de l'état d'une ancienne sauvegarde, au moment où le registre n'existait pas.
  jeu.bridge.vm.run('delete S.interclubWorld; S = JSON.parse(JSON.stringify(S))');
  assert.equal(bilan(jeu, rival).played, 1);
  enregistrer(jeu, retour, [10, 23]);
  assert.equal(jeu.bridge.vm.run('S.interclubWorld.seen.length'), 1);
  const h = bilan(jeu, rival);
  assert.deepEqual([h.played, h.won, h.drawn, h.lost], [2, Number(retour.awayId === 0), 1, Number(retour.homeId === 0)]);
  assert.deepEqual(h.last.map(r => [r.fixtureId, r.outcome]), [[retour.id, retour.awayId === 0 ? 'V' : 'D'], [aller.id, 'N']]);
});

test('Une petite finale japonaise au score égal suit le vainqueur officiel aussi dans les confrontations', () => {
  const jeu = monde();
  const ligue = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.worldMode.leagues["jlo-d1"].members)'));
  const club = ligue[0];
  jeu.bridge.vm.run(`S.club = ${club}`);
  const [aller] = allerRetour(jeu, club);
  const rival = [aller.homeId, aller.awayId].find(id => id !== club);
  enregistrer(jeu, aller, [16, 16]);
  const petiteFinale = { id: 'jlo:2027:third-place:0', competitionId: 'jlo-d1', phase: 'third-place', round: 0,
    homeId: club, awayId: rival, neutral: true, week: aller.week + 1, date: '2027-06-13' };
  enregistrer(jeu, petiteFinale, [24, 24], club);
  // Depuis #1491, la petite finale japonaise est inscrite au registre comme phase d'historique (historyOnly).
  assert.equal(jeu.bridge.vm.run('S.interclubWorld.seen.length'), 2);
  const h = bilan(jeu, rival);
  assert.deepEqual([h.played, h.won, h.drawn, h.lost], [2, 1, 1, 0]);
  assert.deepEqual(h.last.map(r => [r.for, r.against, r.outcome]), [[24, 24, 'V'], [16, 16, 'N']]);
});

test('En S10 après un changement de club, la précédente saison donne les scores et la prochaine date', () => {
  const jeu = monde();
  const { vm } = jeu.bridge;
  // Prépare une fin de S9 ciblée ; l'intersaison reconstruit le vrai calendrier S10.
  vm.run('S.season = 9; for (const f of S.worldMode.fixtures) f.date = (+f.date.slice(0, 4) + 8) + f.date.slice(4)');
  const [aller, retour] = allerRetour(jeu, 1);
  const rival = [aller.homeId, aller.awayId].find(id => id !== 1);
  enregistrer(jeu, aller, [22, 18]);
  vm.run('delete S.interclubWorld');
  enregistrer(jeu, retour, [15, 15]);
  vm.run(`S.phase = 'ended';
    S.staffCareer.lastAdvancedSeason = 9;
    S.managerMobilityVersion = 1;
    S.managerMobility = {version:1, originClub:0, enabledSeason:9, currentFrom:9,
      pending:{offerId:'job-9-1',fromClub:0,toClub:1,season:9,coachChanges:0},
      applications:[{id:'job-9-1',season:9,fromClub:0,clubId:1,status:'accepted',reason:'offer',
        reputation:50,risk:50,affinity:50,coachChanges:0}], archives:[],history:[]};
    advanceSeason();
    S = JSON.parse(JSON.stringify(S));`);

  const fiche = jeu.call('club_sheet', { club: rival });
  assert.equal(fiche.meta.season, 10);
  assert.equal(fiche.club.id, 1);
  assert.equal(vm.run('S.managerMobility.history.at(-1).arrivalSeason'), 10);
  assert.equal(vm.run('nativeSystems.domain("clubSheet").validate(S)'), true);
  const h = fiche.clubSheet.headToHead;
  assert.equal(h.played, 2);
  assert.deepEqual(h.last.map(r => [r.fixtureId, r.season, r.date, r.for, r.against]), [
    [retour.id, 9, retour.date, 15, 15],
    [aller.id, 9, aller.date, ...(aller.homeId === 1 ? [22, 18] : [18, 22])],
  ]);
  const [prochain, suivant] = allerRetour(jeu, 1);
  assert.equal(h.upcoming.fixtureId, prochain.id);
  assert.match(h.upcoming.date, /^2035-/u);
  const prochainHorsDirect = vm.run(`(() => {
    S.live = {worldContext:{id:${JSON.stringify(prochain.id)}}};
    try { return nativeSystems.domain('clubSheet').sheet(${rival}).headToHead.upcoming.fixtureId; }
    finally { S.live = null; }
  })()`);
  assert.equal(prochainHorsDirect, suivant.id, 'la rencontre du direct ne passe pas pour la prochaine');
});

test('Le panneau des confrontations utilise aussi le rendez-vous quand le bilan contient des matchs', () => {
  const ui = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/club_sheet_canvas.gd'), 'utf8');
  const panneau = ui.match(/func _rivalry_panel\(\)[\s\S]*?(?=\nfunc )/u)[0];
  const conditionSansMatch = panneau.indexOf('if played == 0');
  const rendezVous = panneau.indexOf('h2h.get("upcoming"');
  assert.ok(rendezVous >= 0 && rendezVous < conditionSansMatch, 'le rendez-vous est lu aussi avec un cumul positif');
  // Ligne sous le bilan : date, heure et lieu du rendez-vous (texte fixé par main, #1520).
  assert.match(panneau, /played > 0 and upcoming is Dictionary:\s*var stade: Variant = upcoming\.get\("stadium"\)\s*pied = _date\(upcoming\.get\("date"\), upcoming\.get\("kickoffLocal"\)\)/u);
});
