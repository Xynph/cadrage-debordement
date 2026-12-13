'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const lire = nom => fs.readFileSync(path.join(__dirname, '../native/godot/ui', nom + '.gd'), 'utf8');
const corps = (source, nom) => source.match(new RegExp(`^(?:static )?func ${nom}\\([^\\n]*\\n((?:\\t[^\\n]*\\n|\\r?\\n)*)`, 'm'))?.[1];

test('Monde : les raccourcis de l’agenda et du courrier passent par la navigation qui ferme une ancienne fiche nationale', () => {
  const jeu = ouvrir({ simulation: true, testVm: true });
  try {
    const { international } = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'NZL' });
    assert.equal(international.role, 'nation');
    assert.ok(international.teams.some(team => team.id === 'RSA'), 'Fiche consultable avant d’ouvrir l’agenda');
    assert.ok(international.nextManagedFixture && international.choicesBySlot?.lineup.length, 'Feuille accessible depuis l’agenda');
  } finally {
    jeu.fermer();
  }

  // Contrat de câblage GDScript. Le rendu donne priorité à navigation_id. Avant ce rendu,
  // une destination d’onglet doit donc passer par preparer_lecture, seul le menu le fait.
  const vue = lire('international_view');
  assert.match(corps(vue, 'build'), /if not target\.is_empty\(\): return _nation_details/);
  assert.match(corps(vue, 'preparer_lecture'), /etat\.navigation_id = ""/);
  assert.match(corps(lire('navigation_controller'), 'open_entity'), /"menu":[\s\S]*?preparer_lecture\(app, target\)/);

  const raccourcis = corps(lire('agenda_calendrier'), 'nation');
  const feuille = raccourcis.split('"Feuille de match"')[1].split('"InternationalSheetOpen"')[0];
  const competitions = raccourcis.split('"Compétitions"')[1].split('"InternationalCalendarCompetitions"')[0];
  const clic = section => new RegExp(`open_entity\\(\\{\\s*"kind"\\s*:\\s*"menu",\\s*"route"\\s*:\\s*"Sélections",\\s*"section"\\s*:\\s*"${section}"`);
  assert.match(feuille, clic('sheet'), 'La fiche mémorisée est encore prioritaire sur le raccourci Feuille de match');
  assert.match(competitions, clic('editions'), 'La fiche mémorisée est encore prioritaire sur le raccourci Compétitions');
  const accueil = corps(vue, 'open_host');
  assert.match(accueil, clic('editions'), 'La fiche mémorisée est encore prioritaire sur le courrier d’accueil');
  assert.match(accueil, /"year"\s*:\s*_edition_year\(edition\).*"edition"\s*:\s*edition\.id.*"mode"\s*:\s*2/);
});
