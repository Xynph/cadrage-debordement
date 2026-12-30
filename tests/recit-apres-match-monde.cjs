'use strict';
// Récit d'après-match sur de vrais matchs du Monde (scripts/sonde-recit-apres-match.cjs, chemin complet du jeu : coup d'envoi,
// match confié, bilan, validation) : chaque fait affirmé par la phrase-titre et le souvenir est recontrôlé contre le fil des
// marques, l'historique, le classement et les journaux APRÈS validation (tests/helpers/recit-verite.cjs). Aucune phrase fausse,
// aucune tournure répétée sur la série jouée. Saison entière : lancer la sonde (--matchs 40).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { jouer } = require('../scripts/sonde-recit-apres-match.cjs');
const { variete } = require('./helpers/recit-verite.cjs');

test('Trois vrais matchs : un titre à chaque bilan, tous vrais, tous différents', () => {
  const { lignes, fautes } = jouer({ club: 29, graine: 4242, matchs: 3 });
  assert.deepEqual(fautes, []);
  assert.equal(lignes.length, 3);
  assert.equal(variete(lignes.map(l => l.titre?.texte)).max, 1, JSON.stringify(lignes.map(l => l.titre?.texte)));
});
