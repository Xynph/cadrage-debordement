'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function jouerResultat(run, points) {
  return JSON.parse(run(`(() => {
    const f = CDWorldCareer.userFixture(S);
    if (f?.phase !== 'league' || f.round !== S.round) throw Error('Journée de championnat attendue');
    const pair = [f.homeId, f.awayId];
    const score = pair[0] === S.club ? [${points}, 12] : [12, ${points}];
    S.live = { pair, score, tries: [0, 0], stats: [{}, {}], minute: 80, weather: 'Sec', finished: true };
    CDWorldCareer.finishWeek();
    return JSON.stringify(f);
  })()`));
}

let replay;
function rejouerJ3() {
  if (replay) return replay;
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 88);
    const run = jeu.bridge.vm.run;
    // On garde le vrai calendrier du club, sans simuler les rencontres des autres clubs.
    run('S.worldMode.fixtures = S.worldMode.fixtures.filter(f => f.week >= 4 || [f.homeId, f.awayId].includes(S.club))');
    jouerResultat(run, 24);
    jouerResultat(run, 12);
    const publicAvant = run('nativeSystems.domain("clubStrategy").humeur()');
    const j3 = jouerResultat(run, 3);
    const bilan = JSON.parse(run('JSON.stringify(S.careerManagement.boardHistory[0])'));
    const publicApres = run('nativeSystems.domain("clubStrategy").humeur()');
    const noteJ3 = run('nativeSystems.domain("conseilJeu").noteBilan()');
    const historyJ3 = JSON.parse(run('JSON.stringify(S.history.at(-1))'));
    jouerResultat(run, 30);
    const noteAncienneJ4 = run(`(() => {
      const current = S.round;
      try { S.round = ${j3.week + 1}; return nativeSystems.domain('conseilJeu').noteBilan(); }
      finally { S.round = current; }
    })()`);
    replay = { j3, historyJ3, bilan, publicAvant, publicApres, noteJ3, noteAncienneJ4 };
    return replay;
  } finally { jeu.fermer(); }
}

test('Monde : le bilan de J3 évalue les résultats, le public et le jeu sur le même état', () => {
  const { bilan, publicAvant, publicApres, noteJ3, noteAncienneJ4 } = rejouerJ3();
  console.log(`Graine 4242, club 88 : public avant ${publicAvant}, bilan ${bilan.supporters}, après ${publicApres} ; jeu bilan ${bilan.jeu}, après J3 ${noteJ3}, ancien calcul avec J4 ${noteAncienneJ4}`);
  assert.equal(bilan.results, 50, 'une victoire, un nul, une défaite');
  assert.notEqual(publicAvant, publicApres, 'fixture discriminante pour les réactions du public');
  assert.deepEqual({ public: bilan.supporters, jeu: bilan.jeu }, { public: publicApres, jeu: noteJ3 });
});

test('Monde : la date et le lien du bilan désignent la rencontre de J3', () => {
  const { j3, historyJ3, bilan } = rejouerJ3();
  assert.equal(historyJ3.fixtureId, j3.id);
  assert.deepEqual({ fixtureId: bilan.fixtureId, journee: bilan.competitionRound + 1 }, { fixtureId: j3.id, journee: 3 });
  const code = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/club_conseil.gd'), 'utf8');
  assert.match(code, /dernier bilan après %s[^\n]*ConseilLettre\.periode_bilan\(dernier/);
  const lettre = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/conseil_lettre.gd'), 'utf8');
  assert.match(lettre, /periode = "J%s" % G\.n\(journee_bilan\(bilan\)\)/);
  assert.match(code, /bilan\.get\("fixtureId"[^\n]*[\s\S]*rencontre\.get\("id"[^\n]*== fixture_id/);
  assert.match(code, /score_reading_target\(app, rencontre\)/);
});
