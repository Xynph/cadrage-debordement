'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');

const source = fichier => fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08', fichier), 'utf8');

function lireBilan() {
  const jeu = ouvrir({ rapide: true, testVm: true });
  try {
    creer(jeu, 0);
    // Trois résultats sur le calendrier officiel de la carrière Monde, sans simuler les autres clubs.
    const bilanCalcule = jeu.bridge.vm.run(`(() => {
      const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), s => CDWorldCareer.active(s),
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const championnat = CDWorldCareer.leagueId(S);
      const matchs = S.worldMode.fixtures.filter(f => f.phase === 'league' && f.competitionId === championnat &&
        f.round < 3 && [f.homeId, f.awayId].includes(S.club));
      const stats = [4, 3].map(goals => ({ ...makeStats(), goals, goalAttempts: goals }));
      for (const f of matchs) {
        S.round = f.week;
        S.history.push(CDWorldCareer.multiplex(S).entry(f, {
          pair: [f.homeId, f.awayId], score: [12, 9], tries: [0, 0], stats, weather: 'Sec', duration: 80
        }));
      }
      S.worldMode.week = matchs.at(-1).week + 1;
      calendrier.sync(S);
      return careerBoardWeekReview(S.history.at(-1));
    })()`);
    assert.equal(bilanCalcule, true);
    const model = jeu.call('snapshot');
    const [bilan] = model.clubLife.clubStrategy.finance.boardHistory;
    return { bilan, calendrier: model.calendar };
  } finally {
    jeu.fermer();
  }
}

test('Monde : un ancien bilan de J3 se présente comme une semaine, un nouveau ouvre sa rencontre', () => {
  const { bilan, calendrier } = lireBilan();
  const match = calendrier.find(rencontre => rencontre.id === bilan.fixtureId);
  assert.ok(match?.played && match.score.length === 2);
  assert.equal(match.competitionRound, 2);
  assert.match(match.label, / · J3$/);
  assert.equal(bilan.round, match.week);
  assert.notEqual(bilan.round, bilan.competitionRound, 'la semaine et la journée du championnat diffèrent');
  // Forme des bilans enregistrés avant la présence de l’identifiant et de la journée du championnat.
  const { fixtureId, competitionRound, ...ancien } = bilan;
  assert.equal(calendrier.find(rencontre => rencontre.played && rencontre.label === `Journée ${ancien.round}`), undefined);

  // Contrats de lecture des libellés et du lien. L’affichage Godot se vérifie séparément.
  const club = source('club_conseil.gd');
  const lettre = source('conseil_lettre.gd');
  assert.match(lettre, /"semaine %s"\s*%\s*G\.n\([^\n]*\+\s*1\)/i,
    'le bilan ancien affiche la semaine numérotée à partir de 1');
  assert.match(club, /ConseilLettre\.periode_bilan\(dernier, false, int\(app\.model\.meta\.get\("season", 0\)\)\)[^\n]*"ClubLastReview"/,
    'le titre du dernier bilan reprend ce libellé');
  assert.match(lettre, /static func fenetre_lettre[\s\S]*"critere":\s*periode_bilan\(b, false, int\(app\.model\.get\("meta", \{\}\)\.get\("season", 0\)\)\)/);
  assert.match(lettre, /static func bilans[\s\S]*periode_bilan\(b, false, saison\)[\s\S]*"ClubTrustRow%d"/,
    'la période est aussi lue dans la liste des bilans');
  const lien = club.match(/static func _rencontre_du_bilan\([\s\S]*?(?=\r?\nstatic func)/)?.[0];
  assert.ok(lien, 'le Club cherche la rencontre associée au bilan');
  assert.match(lien, /if fixture_id\.is_empty\(\):\s*return \{\}/, 'la semaine seule ne désigne pas un match');
  assert.match(lien, /str\(rencontre\.get\("id", ""\)\) == fixture_id:\s*return rencontre/);
  // Destination du clic : la rencontre du bilan (même identifiant), lue comme la fiche du match.
  assert.match(club, /var rencontre := _rencontre_du_bilan\(app, bilan, [^\n]*\)[\s\S]*?var cible: Dictionary = [^\n]*score_reading_target\(app, rencontre\)[\s\S]*?EntityLink\.bind\(rangee, app, cible,/,
    'le clic ouvre la rencontre du bilan, pas l’écran des objectifs');
  // Bilan d’une saison passée : le résultat archivé de la même saison, quand le jeu l’a encore.
  assert.match(lien, /if saison_bilan == saison:[\s\S]*app\.model\.get\("calendar"/, 'calendrier seulement pour la saison en cours');
  assert.match(lien, /app\.model\.get\("history", \[\]\)[\s\S]*str\(resultat\.get\("fixtureId", ""\)\) != fixture_id[\s\S]*int\(resultat\.get\("season", -1\)\) != saison_bilan/);
  assert.match(lien, /_target_fixture\(app, fixture_id\)[\s\S]*trouvee\.get\("score"\) == resultat\.score: return trouvee/);
});

test('Monde : le bilan d’une saison passée affiche la saison avec la journée', () => {
  const lettre = source('conseil_lettre.gd');
  const periode = lettre.match(/static func periode_bilan\([\s\S]*?(?=\r?\nstatic func)/)?.[0];
  assert.ok(periode);
  assert.match(periode, /if not court and saison_passee\(bilan, saison\): return "%s %s" % \[G\.season_label\(bilan\.get\("season"\)\), periode\]/,
    'format existant « 2026-2027 J3 »');
  assert.match(lettre, /static func saison_passee\(bilan: Dictionary, saison: int\) -> bool:\s*\r?\n\s*return saison > 0 and int\(bilan\.get\("season", saison\)\) != saison/);
  assert.match(lettre, /if saison_passee\(b, saison\):[\s\S]*G\.season_label\(b\.get\("season"\)\)[\s\S]*periode_bilan\(b, true\)/,
    'liste des bilans : saison au-dessus de la journée');
});
