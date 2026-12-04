'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const lire = nom => fs.readFileSync(path.join(__dirname, '../native/godot/ui', nom + '.gd'), 'utf8');
const corps = (source, nom) => source.match(new RegExp(`^(?:static )?func ${nom}\\([^\\n]*\\n((?:\\t[^\\n]*\\n|\\r?\\n)*)`, 'm'))?.[1];

test('Monde : Précédent conserve le filtre de Disponibilités observé au départ', () => {
  const jeu = ouvrir({ simulation: true, testVm: true });
  try {
    const { international } = jeu.call('new_career', { mode: 'world-champ', club: 102 });
    assert.equal(international.availability.clubManaged, true);
    assert.ok(international.teams.some(team => team.id === 'FRA') && international.teams.some(team => team.id === 'ENG'));
  } finally {
    jeu.fermer();
  }

  // Contrat de lecture du parcours GDScript, de « Tous » jusqu’à la restauration.
  // La capture doit conserver l’état visible, notamment si l’utilisateur garde le filtre initial.
  const vue = lire('selections_visuel');
  assert.match(corps(vue, 'disponibilites'), /_filtre_pastille\(app, etat, "dispo", "tous", "Tous"/);
  assert.match(corps(vue, '_filtre_pastille'), /etat\.filtre = cle/);
  const navigation = lire('navigation_controller');
  const ouverture = corps(navigation, 'open_entity');
  assert.match(ouverture, /capture_current\(\)[\s\S]*?Selections\.open_target\(app, id\)/);
  assert.match(corps(navigation, 'capture_current'), /history\[cursor\]\.reading = U\.reading_snapshot\(app\)/);
  const memoire = lire('management_state');
  assert.match(corps(memoire, 'reading_snapshot'), /"ui":app\.management_ui\.duplicate\(true\)/);
  assert.match(corps(memoire, 'apply_reading'), /app\.management_ui = reading\.ui\.duplicate\(true\)/);

  const restauration = corps(navigation, '_travel');
  assert.match(restauration, /U\.apply_reading\(app, entry\.reading\)[\s\S]*?_navigate\(entry\.route, false, true\)/);
  assert.doesNotMatch(restauration, /\.filtrer_nation\(app,/, 'Précédent écrase le filtre capturé avec celui de la destination initiale');
});
