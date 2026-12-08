'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');

const source = name => fs.readFileSync(path.join(__dirname, '../native/godot', name), 'utf8');
const fonction = (source, nom) => {
  const corps = source.match(new RegExp(`^(?:static )?func ${nom}\\([\\s\\S]*?(?=^(?:static )?func |(?![\\s\\S]))`, 'm'));
  assert.ok(corps, nom);
  return corps[0];
};

// Raccordement des fonctions Godot, sans simuler leurs effets en JavaScript (effets : tests/godot-epcr-preparation).
test('Europe Monde : Précédent relit la réponse arrivée pendant la navigation', () => {
  const page = source('ui/immersive08/europe_canvas.gd');
  const memoire = source('ui/management_state.gd');
  const navigation = source('ui/navigation_controller.gd');
  assert.equal(/etat\.(?:pending|requested)\b/.test(page), false,
    'une attente copiée avec le brouillon peut revenir après la réponse');
  assert.match(fonction(memoire, 'reading_snapshot'), /result\.ui\.europe = app\.management_ui\.europe/);
  assert.match(fonction(navigation, '_travel'), /U\.apply_reading\(app, entry\.reading\)[\s\S]*?app\._navigate\(entry\.route, false, true\)/);
  assert.match(fonction(memoire, 'apply_reading'), /app\.management_ui\.europe = reading\.ui\.europe/);
  assert.match(fonction(page, 'recevoir_modele'), /owner_app\.remove_meta\(REQUETE\)[\s\S]*?donnees\.refus = ""/);
  assert.match(fonction(page, 'recevoir_echec'), /owner_app\.remove_meta\(REQUETE\)[\s\S]*?donnees\.refus = message/);
  const moteur = source('main_moteur.gd');
  assert.match(fonction(moteur, 'receive'), /response_ok and received_command == "epcr_validate": Immersive\.EuropePage\.recevoir_modele\(value, m\)[\s\S]*?if response_ok: _send_queued_action\(m\)/);
  assert.match(fonction(moteur, 'failed'), /m\.last_command == "epcr_validate": Immersive\.EuropePage\.recevoir_echec\(message, m\)/);
});
