'use strict';
// Tranche 1/2 du retour en club du sélectionneur seul dans le vrai Godot (voir tests/helpers/godot-retour-club.cjs) : les deux
// tranches ensemble jouent tous les contrôles de l'ancien tests/godot-retour-club.cjs, réparti pour tenir sous la limite d'une suite.
require('./helpers/godot-retour-club.cjs').lancer(1, process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE);
