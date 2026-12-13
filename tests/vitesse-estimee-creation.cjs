'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { costTable, SEASON_MATCHES } = require('../native/engine/league-detail.cjs');

const monde = Object.keys(SEASON_MATCHES);
const machine = { serialMs: 8.7, computeMs: 20.8, cores: 32, memoryGb: 61.6 };

// Calcul du cran dans la jauge de création à partir du tableau envoyé par le moteur.
function jauge(couts, suivis) {
  const saison = suivis.reduce((ms, id) => ms + couts.leagues[id].extraDetailedMs, couts.baseSeasonMs);
  const semaine = saison / couts.weeks;
  const cran = couts.levels.find(l => l.belowWeekMs === null || semaine < l.belowWeekMs);
  return { semaine, etoiles: cran.stars };
}

test('La jauge de création correspond au coût observé d’une semaine avec match', () => {
  // Monde, club 102, graine 827381 : 16,70 à 18,50 s (semaines 5 à 7, premier passage).
  const seul = jauge(costTable(machine), ['elite']);
  assert.ok(seul.semaine >= 15000 && seul.semaine < 20000, `semaine estimée à ${seul.semaine} ms`);
  assert.equal(seul.etoiles, 4);
});

test('Un championnat et les neuf championnats se distinguent à la précision de la jauge', () => {
  const couts = costTable(machine);
  const seul = jauge(couts, ['elite']);
  const tous = jauge(couts, monde);
  assert.ok(tous.semaine - seul.semaine >= 3000, `écart estimé à ${tous.semaine - seul.semaine} ms`);
  assert.ok(tous.semaine >= 20000 && tous.semaine < 25000, `semaine à neuf estimée à ${tous.semaine} ms`);
  assert.equal(seul.etoiles, 4);
  assert.equal(tous.etoiles, 3);
  assert.ok(seul.etoiles > tous.etoiles);
});

test('La jauge ne s’accélère ni avec un championnat suivi de plus ni avec un PC plus lent', () => {
  const couts = costTable(machine);
  const coutsPcLent = costTable({ ...machine, serialMs: machine.serialMs * 1.25, computeMs: machine.computeMs * 1.25 });
  let precedent = jauge(couts, ['elite']);
  for (let n = 1; n <= monde.length; n++) {
    const suivis = monde.slice(0, n);
    const courant = jauge(couts, suivis);
    const pcLent = jauge(coutsPcLent, suivis);
    assert.ok(courant.semaine >= precedent.semaine && courant.etoiles <= precedent.etoiles);
    assert.ok(pcLent.semaine > courant.semaine && pcLent.etoiles <= courant.etoiles);
    precedent = courant;
  }
});

test('La jauge ne présente ni durée, ni verdict, ni détail sur la machine', () => {
  const lire = fichier => fs.readFileSync(path.join(__dirname, '../native/godot', fichier), 'utf8');
  const vue = lire('ui/league_detail_view.gd');
  assert.doesNotMatch(vue, /LeagueDetailTiming|LeagueDetailVerdict|\bweekText\b|Ta machine\s*:|Estimation mesurée|%d cœurs|Go de mémoire/);
  assert.doesNotMatch(vue, /par semaine de jeu|par saison|plus il y a d’étoiles/);
  const creation = lire('ui/creation_lignes.gd');
  assert.match(creation, /LeagueDetail\.gauge\(/);
  assert.doesNotMatch(creation, /LeagueDetail\.duration|\b(?:weekMs|weekText|seasonMs)\b|\/ (?:semaine|saison)"/);
  assert.match(creation, /bulle\(mot_gabi\(start\), "CreationGabiSpeech"/);
  assert.doesNotMatch(creation, /\ballure\b/);
});
