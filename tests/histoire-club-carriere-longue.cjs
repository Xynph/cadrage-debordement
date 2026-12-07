'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const ui = file => fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08', file), 'utf8');

test('Histoire du club en carrière Monde', async t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 0);
  await t.test('la commande de reprise lit une sauvegarde sans projection de la frise', () => {
    const sauvegarde = jeu.call('export').meta.exportText;
    const etat = JSON.parse(sauvegarde).state;
    assert.equal('timeline' in etat || 'totalFinals' in etat || 'palmares' in etat, false);
    const repris = jeu.call('import', { text: sauvegarde });
    assert.equal(repris.meta.mode, 'world');
    assert.equal(repris.meta.season, 1);
    assert.equal(repris.club.palmares.careerSeasons, 0);
    assert.ok(Array.isArray(repris.club.palmares.timeline));
    assert.ok(Number.isSafeInteger(repris.club.palmares.totalFinals));
  });
  const archives = Array.from({ length: 5 }, (_, i) => ({
    season: i + 1,
    standings: { elite: [1, 0] },
    champions: { elite: i === 4 ? 0 : 1 },
    finalists: { elite: i === 4 ? 1 : 0 },
    movement: { promoted: [], relegated: [] },
    europe: i === 4 ? { challenge: { champion: 0 } } : {},
    draws: {},
  }));
  jeu.bridge.vm.run(`S.season = 6; S.worldMode.yearbook = ${JSON.stringify(archives)};
    S.managerMobility = {version:1, originClub:1, enabledSeason:1, currentFrom:6, pending:null,
      applications:[], archives:[], history:[{fromClub:1, toClub:0, departureSeason:5, arrivalSeason:6, offerId:'prise-de-poste-s6'}]};
    S = JSON.parse(JSON.stringify(S));`);
  const model = jeu.call('snapshot');
  const palmares = model.club.palmares;

  await t.test('deux titres distincts en S5, chacun une seule fois dans la frise triée', () => {
    const frise = ui('histoire_visuels.gd');
    const champion = line => line.kind === 'titre' && line.year === 2031;
    const titres = rows => rows.filter(champion).map(line => line.competition).sort();
    if (!palmares.timeline) {
      // L'ancien rendu juxtapose les lignes du palmarès et un « Champion » générique par année titrée.
      assert.match(frise, /for ligne: Dictionary in recentes:[\s\S]*for year: Dictionary in years:/u);
      const titreAnnuel = model.archives.seasons.find(year => year.season === 5).champions
        .some(line => line.clubId === model.club.id);
      assert.deepEqual([...titres(palmares.recent), ...(titreAnnuel ? ['Champion (archive S5)'] : [])], ['challenge', 'elite']);
    }
    assert.match(frise, /palmares\.get\("timeline"/u);
    assert.deepEqual(titres(palmares.timeline), ['challenge', 'elite']);
    const annees = palmares.timeline.map(line => line.year);
    assert.deepEqual(annees, [...annees].sort((a, b) => a - b));
  });

  await t.test('cinq saisons archivées au moment de la prise de poste en S6', () => {
    assert.equal(model.meta.season, 6);
    assert.equal(model.clubLife.managerCareer.currentFrom, 6);
    assert.equal(palmares.careerSeasons, 5);
    const histoire = ui('club_histoire.gd');
    assert.ok(!histoire.includes('"Saisons jouées avec toi"'), 'le libellé ne doit pas attribuer les saisons au manager');
    // 07/12/2026 : le compteur suit la frise (saisons connues d'avant carrière comprises), plus seulement les archives.
    assert.match(histoire, /"Saisons archivées",Palmares\.count_text\(int\(compteurs\.get\("saisons"/u);
    const club = require('../native/engine/club-history.json');
    const avant = require('../native/engine/histoire-club.cjs').saisonsAvant(club[model.club.id]);
    assert.ok(avant.length > 0);
    assert.equal(model.histoireClub.compteurs.saisons, avant.length + 5);
  });

  await t.test('neuf finales connues en S10 avec huit lignes affichables', () => {
    const neuf = Array.from({ length: 9 }, (_, i) => ({
      ...archives[0], season: i + 1,
    }));
    // Club sans résultats d'avant-carrière, pour mesurer uniquement les neuf finales injectées.
    jeu.bridge.vm.run(`S.season = 10; S.club = 57; S.worldMode.yearbook = ${JSON.stringify(neuf.map(year => ({
      ...year, standings: { elite: [1, 57] }, finalists: { elite: 57 },
    })))}; S = JSON.parse(JSON.stringify(S));`);
    const p = jeu.call('snapshot').club.palmares;
    assert.equal(p.finals.length, 8);
    assert.equal(p.totalFinals ?? p.finals.length, 9);
    assert.match(ui('club_histoire.gd'), /palmares\.get\("totalFinals"/u);
  });

});
