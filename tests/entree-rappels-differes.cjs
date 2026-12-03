'use strict';
// Vérification statique des arguments Godot mis en file. La recette Godot couvre le comportement à l'écran.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const ui = path.join(__dirname, '../native/godot/ui');
const source = name => fs.readFileSync(path.join(ui, name), 'utf8');
const dialogs = source('immersive08/dialogs.gd');
const inbox = source('immersive08/reception_canvas.gd');
const home = source('immersive08/accueil_canvas.gd');
const pages = source('immersive08/accueil_pages.gd');
const confirmation = source('confirmation_en_place.gd');
const failures = [];

function verify(condition, message) {
  if (!condition) failures.push(message);
}

const scheduled = [...dialogs.matchAll(/_fit\.call_deferred\(([^\n]+)/g)];
verify(scheduled.length >= 3 && scheduled.every(call => call[1].startsWith('dialog.get_instance_id()')),
  'Chaque ajustement de fenêtre différé mémorise un identifiant, jamais la fenêtre.');
verify(/owner\.size_changed\.connect\(resize,\s*CONNECT_DEFERRED\)/.test(dialogs) && /var resize := _fit\.bind\(dialog\.get_instance_id\(\)\)/.test(dialogs),
  'Le redimensionnement différé de la fenêtre dépend de son identifiant.');
verify(/static func _fit\(dialog_id: int\)/.test(dialogs) && /await tree\.process_frame\s+dialog = instance_from_id\(dialog_id\) as AcceptDialog/.test(dialogs),
  'La fenêtre est retrouvée après les attentes et contrôlée avant son redimensionnement.');
verify(/_fit\.call_deferred\(app\.get_instance_id\(\), page\.get_instance_id\(\)\)/.test(inbox) && /_restore_reading\.call_deferred\(page\.get_instance_id\(\), state\)/.test(inbox) && /_focus\.call_deferred\(action\.get_instance_id\(\)\)/.test(inbox),
  'Les rappels différés de la Réception passent les identifiants de leurs contrôles.');
verify(/principal\.ready\.connect\([^\n]+principal\.get_instance_id\(\)[^\n]+CONNECT_DEFERRED/.test(home) && /retour\.ready\.connect\([^\n]+retour\.get_instance_id\(\)[^\n]+CONNECT_DEFERRED/.test(pages),
  'La prise de focus différée ne capture aucun bouton de l’Accueil.');
verify(/var reprise := _[a-z_]+\.bind\(annuler\.get_instance_id\(\)\)/.test(confirmation),
  'La prise de focus de la confirmation à l’image suivante ne capture aucun bouton.');
verify(/if fait == "delete":[\s\S]*?ouverture\.grab_focus\(\)[\s\S]*?_retour\.grab_focus\(\)/.test(pages),
  'La suppression rend le focus à la première ouverture possible ou au retour Accueil.');

assert.deepEqual(failures, []);
console.log('entree-rappels-differes : 7 contrôles statiques réussis');
