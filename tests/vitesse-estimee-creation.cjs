'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { costTable, SEASON_MATCHES } = require('../native/engine/league-detail.cjs');

const monde = Object.keys(SEASON_MATCHES);
const machine = { serialMs: 8.7, computeMs: 20.8, cores: 32, memoryGb: 61.6 };

// Calcul du cran dans la jauge de création à partir du tableau envoyé par le moteur.
function jauge(couts, suivis) {
  const saison = suivis.reduce((ms, id) => ms + couts.leagues[id].extraDetailedMs, couts.baseSeasonMs);
  const semaine = saison / couts.weeks;
  const cran = couts.levels.find(l => l.belowWeekMs === null || semaine < l.belowWeekMs);
  const fourchette = couts.weekBands?.find(bande => semaine < bande.belowWeekMs)?.label;
  return { semaine, etoiles: cran.stars, fourchette };
}

test('La jauge de création correspond au coût observé d’une semaine avec match', () => {
  // Monde, club 102, graine 827381 : 16,70 à 18,50 s (semaines 5 à 7, premier passage).
  const seul = jauge(costTable(machine), ['elite']);
  assert.ok(seul.semaine >= 15000 && seul.semaine < 20000, `semaine estimée à ${seul.semaine} ms`);
  assert.equal(seul.etoiles, 1);
});

test('Un championnat et les neuf championnats se distinguent à la précision de la jauge', () => {
  const couts = costTable(machine);
  const seul = jauge(couts, ['elite']);
  const tous = jauge(couts, monde);
  assert.ok(tous.semaine - seul.semaine >= 3000, `écart estimé à ${tous.semaine - seul.semaine} ms`);
  assert.equal(seul.fourchette, '≈ 15–20 s');
  assert.equal(tous.fourchette, '≈ 20–25 s');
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
