'use strict';

const { nameOf } = require('./competition-identities.cjs');

const id = 'nations-championship-2026';
const name = nameOf('nations-championship') + ' 2026';
const year = 2026;
const hemispheres = {
  north: ['ENG', 'FRA', 'IRE', 'ITA', 'SCO', 'WAL'],
  south: ['ARG', 'AUS', 'FIJ', 'JPN', 'NZL', 'RSA'],
};
const provenance = {
  calendar: 'https://nationschampionshiprugby.com/en',
  rules: 'https://nationschampionshiprugby.com/en/match-centre/stats/hemisphere',
  finals: 'https://nationschampionshiprugby.com/en/finals-weekend',
};

// Local dates and nominal home teams. July kick-off times are omitted.
const leagueSchedule = [
  [
    ['07-04', null, 'NZL', 'FRA', 'Stade du Détroit'],
    ['07-04', null, 'JPN', 'ITA', 'Parc des Ginkgos'],
    ['07-04', null, 'AUS', 'IRE', 'Parc des Estuaires'],
    ['07-04', null, 'FIJ', 'WAL', 'Parc des Docks Charbonniers', true],
    ['07-04', null, 'RSA', 'ENG', 'Stade des Mines d’Or'],
    ['07-04', null, 'ARG', 'SCO', 'Stade des Sierras'],
  ],
  [
    ['07-11', null, 'NZL', 'ITA', 'Parc des Alizés'],
    ['07-11', null, 'AUS', 'FRA', 'Stade des Terrasses'],
    ['07-11', null, 'JPN', 'IRE', 'Stade des Houillères', true],
    ['07-11', null, 'FIJ', 'ENG', 'Stade de la Mersey', true],
    ['07-11', null, 'RSA', 'SCO', 'Stade des Jacarandas'],
    ['07-11', null, 'ARG', 'WAL', 'Stade des Vignes Andines'],
  ],
  [
    ['07-18', null, 'NZL', 'IRE', 'Parc du Phare'],
    ['07-18', null, 'JPN', 'FRA', 'Stade des Cerisiers'],
    ['07-18', null, 'AUS', 'ITA', 'Stade des Jetées'],
    ['07-18', null, 'FIJ', 'SCO', 'Stade du Chardon', true],
    ['07-18', null, 'RSA', 'WAL', 'Stade du Rivage Chaud'],
    ['07-18', null, 'ARG', 'ENG', 'Stade des Guitares'],
  ],
  [
    ['11-06', '20:10', 'IRE', 'ARG', 'Stade de la Harpe'],
    ['11-07', '12:40', 'ITA', 'RSA', 'Stade des Bords du Pô'],
    ['11-07', '14:10', 'SCO', 'NZL', 'Stade du Chardon'],
    ['11-07', '16:40', 'WAL', 'JPN', 'Stade des Jonquilles'],
    ['11-07', '21:10', 'FRA', 'FIJ', 'Stade des Deux Fleuves'],
    ['11-08', '15:10', 'ENG', 'AUS', 'Stade de la Grande Rose'],
  ],
  [
    ['11-13', '21:10', 'FRA', 'RSA', 'Stade de la Basilique'],
    ['11-14', '12:40', 'ITA', 'ARG', 'Stade des Ruelles Marines'],
    ['11-14', '14:10', 'WAL', 'NZL', 'Stade des Jonquilles'],
    ['11-14', '16:40', 'ENG', 'JPN', 'Stade de la Grande Rose'],
    ['11-14', '20:10', 'IRE', 'FIJ', 'Stade de la Harpe'],
    ['11-15', '15:10', 'SCO', 'AUS', 'Stade du Chardon'],
  ],
  [
    ['11-21', '14:10', 'ENG', 'NZL', 'Stade de la Grande Rose'],
    ['11-21', '14:10', 'SCO', 'JPN', 'Stade du Chardon'],
    ['11-21', '16:40', 'IRE', 'RSA', 'Stade de la Harpe'],
    ['11-21', '17:40', 'ITA', 'FIJ', 'Stade de la Colline du Château'],
    ['11-21', '21:10', 'FRA', 'ARG', 'Stade de la Basilique'],
    ['11-21', '20:10', 'WAL', 'AUS', 'Stade des Jonquilles'],
  ],
];

const finalsSchedule = [
  ['11-27', '16:40', 6],
  ['11-27', '20:10', 3],
  ['11-28', '13:10', 5],
  ['11-28', '16:40', 2],
  ['11-29', '13:10', 4],
  ['11-29', '16:40', 1],
];

module.exports = { id, name, year, provenance, hemispheres, leagueSchedule, finalsSchedule };
