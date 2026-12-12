'use strict';
// Sous-ensemble de godot-transferts-ecrans : seulement les pages Réponse du club, Offre reçue et Vente conclue, dont le corps
// doit occuper la hauteur utile à 1280x720 et 2560x1440 (pas de grand vide au-dessus des boutons du pied).
process.env.CD_TRANSFERTS_SOUS_ENSEMBLE = 'remplissage';
require('./godot-transferts-ecrans.cjs');
