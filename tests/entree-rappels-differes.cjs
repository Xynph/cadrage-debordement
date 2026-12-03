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
const failures = [];

function verify(condition, message) {
  if (!condition) failures.push(message);
}

const scheduled = [...dialogs.matchAll(/_fit\.call_deferred\(([^\n]+)/g)];
verify(scheduled.length >= 3 && scheduled.every(call => call[1].startsWith('dialog.get_instance_id()')),
  'Chaque ajustement de fenêtre différé mémorise un identifiant, jamais la fenêtre.');
verify(/owner\.size_changed\.connect\(resize,\s*CONNECT_DEFERRED\)/.test(dialogs)
  && /var dialog_id := dialog\.get_instance_id\(\)\s+var resize := func\(\): _fit\(dialog_id\)/.test(dialogs)
  && !/owner\.size_changed\.connect\([^\r\n]*\.bind\(/.test(dialogs),
  'Chaque fenêtre connecte sa propre fonction anonyme et passe son identifiant au redimensionnement différé.');
verify(/static func _fit\(dialog_id: int\)/.test(dialogs) && /await tree\.process_frame\s+dialog = instance_from_id\(dialog_id\) as AcceptDialog/.test(dialogs),
  'La fenêtre est retrouvée après les attentes et contrôlée avant son redimensionnement.');
verify(/_fit\.call_deferred\(app\.get_instance_id\(\), page\.get_instance_id\(\)\)/.test(inbox)
  && /_fit\(app_id: int, page_id: int\)[\s\S]*?await tree\.process_frame\s+page = instance_from_id\(page_id\) as Control/.test(inbox),
  'Lors d’un changement d’écran, la Réception retrouve sa page par identifiant avant de l’ajuster.');
verify(/principal\.ready\.connect\([^\n]+principal\.get_instance_id\(\)[^\n]+CONNECT_DEFERRED/.test(home) && /retour\.ready\.connect\([^\n]+retour\.get_instance_id\(\)[^\n]+CONNECT_DEFERRED/.test(pages),
  'La prise de focus différée ne capture aucun bouton de l’Accueil.');
assert.deepEqual(failures, []);
console.log('entree-rappels-differes : 5 contrôles statiques réussis');
