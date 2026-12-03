'use strict';
const assert = require('node:assert/strict');
const { seedAller, ligneAllerBase, atelier, marque, retourTactique } = require('./helpers/journal-banc.cjs');

// Ligne notée par le jeu de base (sans marque `banc`) : la journée du barrage aller de l'IA est rejouée avec les
// anciennes règles de remplacement (quatre retours tactiques), et retrouve la graine notée à l'origine.
const a = atelier('journal-banc-non-marque');
try {
  const base = a.rejouer([ligneAllerBase], jeu => retourTactique(jeu, true));
  assert.equal(base.notice?.alert, false, base.notice?.text);
  assert.equal(base.notice.replayed, 1, base.notice.text);
  assert.equal(base.seed, seedAller, 'graine notée par le jeu de base');
  assert.deepEqual(base.suite, [0, true], 'rencontre de l’ancien cadre : retour tactique accepté');

  // Contre-épreuve : la même ligne lue comme écrite avec le banc v1 ne retrouve pas le résultat noté.
  const nouveau = a.rejouer(marque([ligneAllerBase], 1));
  assert.equal(nouveau.notice?.alert, true);
  assert.equal(nouveau.notice.replayed, 0);
  assert.match(nouveau.notice.text, /advance_day : résultat différent de celui noté/);

  // Marque inconnue : ligne refusée proprement, journal conservé à part.
  const inconnue = a.rejouer(marque([ligneAllerBase], 2));
  assert.equal(inconnue.notice?.alert, true);
  assert.equal(inconnue.notice.replayed, 0);
  assert.match(inconnue.notice.text, /advance_day : version des remplacements inconnue ; journal conservé/);
  console.log('Journal non marqué : barrage aller rejoué avec les anciennes règles, même graine ; marque inconnue refusée.');
} finally { a.fin(); }
