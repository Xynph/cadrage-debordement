'use strict';
// Portée « champ » de godot-immersive08 (carrière Champ Rugby, 2560 × 1440), jamais jouée en CI avant le 02/12/2026.
// Sans moteur, la suite se déclare sautée : les illustrations sont déjà contrôlées par godot-immersive08.cjs.
if (process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE) {
  process.env.CD_IMMERSIVE_SCOPE = 'champ';
  require('./godot-immersive08.cjs');
} else require('node:test')('Réception native immersive08 · champ', { skip: 'SDK Godot absent de cet environnement' }, () => {});
