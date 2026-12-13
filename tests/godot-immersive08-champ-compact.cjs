'use strict';
// Portée « champ-compact » de godot-immersive08 (carrière Champ Rugby, 1280 × 720), jamais jouée en CI avant le 02/12/2026.
// Sans moteur, la suite se déclare sautée : les illustrations sont déjà contrôlées par godot-immersive08.cjs.
if (process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE) {
  process.env.CD_IMMERSIVE_SCOPE = 'champ-compact';
  require('./godot-immersive08.cjs');
} else require('node:test')('Réception native immersive08 · champ-compact', { skip: 'SDK Godot absent de cet environnement' }, () => {});
