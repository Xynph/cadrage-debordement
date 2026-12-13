'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const creerMoteur = require('../native/engine/world-career.cjs');

test('Monde : le palmarès de S1 survit à la sortie du quinzième dossier détaillé', t => {
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  Monde.creer(jeu, 0);

  // Scores fixes, puis vrais tirages, tableaux, phases finales et archivage du Monde.
  const run = src => jeu.bridge.vm.run(src);
  run(`
    const editionPalmares = CDWorldCareer.edition(S);
    const saisonsPalmares = (${creerMoteur})(editionPalmares, etat => CDWorldCareer.edition(etat) === editionPalmares,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const passerSaisonPalmares = () => {
      const dejaJoues = new Set();
      while (S.worldMode.fixtures.some(f => !dejaJoues.has(f.id))) {
        for (const f of S.worldMode.fixtures.filter(f => !dejaJoues.has(f.id))) {
          const pair = [f.homeId, f.awayId];
          const gagne = S.season === 1 ? Math.min(...pair) : Math.max(...pair);
          const tries = pair.map(id => id === gagne ? 2 : 1);
          const r = { pair, tries, score: tries.map(n => 7 * n), duration: 80, weather: 'Sec',
            season: S.season, competitionId: f.competitionId, leagueId: f.competitionId,
            fixtureId: f.id, phase: f.phase, week: f.week, round: f.week, competitionRound: f.round,
            date: f.date, poolId: f.poolId ?? null, neutral: f.neutral,
            stats: tries.map(n => ({...makeStats(), conversions: n, conversionAttempts: n})) };
          if (!['league', 'pool', 'promotion'].includes(f.phase)) {
            r.winner = gagne;
            r.decision = {method: 'score', extraTime: false, redCards: [0, 0]};
          }
          S.history.push(r);
          dejaJoues.add(f.id);
        }
        saisonsPalmares.planStages(S);
      }
      S.season++;
      saisonsPalmares.newSeason(S);
      S.history = [];
    };
    for (let i = 0; i < 15; i++) passerSaisonPalmares();
  `);

  const lire = () => jeu.call('snapshot');
  const avant = lire();
  const faitsS1 = p => p.timeline.filter(ligne => ligne.year === 2027 && ligne.source === 'carriere');
  assert.equal(avant.meta.season, 16);
  assert.equal(avant.archives.seasons[0].season, 1);
  assert.ok(faitsS1(avant.club.palmares).some(ligne => ligne.kind === 'titre' && ligne.competition === 'elite'));
  assert.ok(faitsS1(avant.club.palmares).some(ligne => ligne.kind === 'rang' && ligne.competition === 'elite'));

  run('passerSaisonPalmares(); S = JSON.parse(JSON.stringify(S));');
  const apres = lire();
  assert.equal(apres.meta.season, 17);
  assert.deepEqual(apres.archives.seasons.map(y => y.season), Array.from({ length: 15 }, (_, i) => i + 2));
  assert.deepEqual(faitsS1(apres.club.palmares), faitsS1(avant.club.palmares), 'rang et titres de S1 dans la frise');
  assert.deepEqual(apres.archives.annualResults.map(y => Object.keys(y)), [['season', 'standings', 'champions', 'finalists']],
    'le relevé sorti du dossier détaillé conserve uniquement les faits sportifs');
  assert.equal(apres.club.palmares.careerSeasons, 16);
  assert.equal(apres.club.palmares.totalTitles, avant.club.palmares.totalTitles, 'les titres de S1 restent comptés');
  assert.equal(apres.club.palmares.totalFinals, avant.club.palmares.totalFinals, 'les finales gagnées de S1 restent comptées');
  run('safeTree(S); void CDWorldCareer.validate(S)');
});
