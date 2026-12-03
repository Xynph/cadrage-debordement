'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

// Vérification du raccord Godot sans lancer le jeu. Le rejeu moteur vérifie l'écriture en mode Monde.
const godot = name => fs.readFileSync(path.join(__dirname, '../native/godot', name), 'utf8');
const main = godot('main.gd');
const moteur = godot('main_moteur.gd');
const pont = godot('engine_bridge.gd');
const corps = (source, name) => source.match(new RegExp(`^(?:static )?func ${name}\\([^\\n]*\\n((?:\\t[^\\n]*\\n|\\r?\\n)*)`, 'm'))?.[1] ?? '';
const close = corps(main, '_close');
const receive = corps(moteur, 'receive');
const send = corps(moteur, 'send_command');
const progression = corps(moteur, 'continue_progressed');
const accept = corps(pont, '_accept');
const io = corps(pont, '_io_loop');
const echecs = [];

function verifie(ok, message) {
  if (!ok) echecs.push(message);
}

verifie(/while [^\n]*\(waiting or not queued_action\.is_empty\(\)\)[^\n]*\s+await get_tree\(\)\.process_frame[\s\S]*bridge\.stop\(/.test(close),
  'La fermeture attend la réponse courante et les décisions déjà en file avant de demander l’arrêt.');
verifie(/send_command\(m, next\.command, next\.payload, next\.get\("target_route", ""\), true\)/.test(receive) && /if m\.closing and not from_queue: return false/.test(send),
  'Pendant la fermeture, seules les décisions déjà en file restent admises.');
verifie(/if m\.closing or m\.continue_progress\.stopping: m\.bridge\.send\([^\n]*"stop": true/.test(progression),
  'Une avance en tranches en cours reçoit la demande d’arrêt qui valide les journées écoulées.');
verifie(/if request\.command == "shutdown" and bool\(response\.get\("ok", false\)\):\s+return/.test(io) && /shutdown_confirmed = true[\s\S]*shutdown_error = [^\n]+[\s\S]*_stopping = false/.test(accept),
  'Le pont distingue l’acquittement écrit du refus et reste joignable après le refus.');
verifie(/bridge\.stop\([^\n]*\)[\s\S]*while [^\n]*bridge\.shutdown_error\.is_empty\(\)[\s\S]*?await get_tree\(\)\.process_frame[\s\S]*if not bridge\.shutdown_confirmed/.test(close),
  'La fermeture attend l’acquittement et traite l’absence de réponse comme un refus.');
verifie(/confirm\(self, "Quitter", close_error, _finish_close\.bind\(exit_code\), true, false\)/.test(close) && /get_tree\(\)\.quit\(exit_code\)/.test(corps(main, '_finish_close')),
  'Le refus reste visible, avec une confirmation qui permet de quitter.');

assert.deepEqual(echecs, []);
console.log('entree-revue3-fermeture : 6 contrôles statiques réussis');
