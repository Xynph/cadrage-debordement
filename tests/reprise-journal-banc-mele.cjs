'use strict';
const assert = require('node:assert/strict');
const { seedAller, ligneAllerBase, atelier, sansMarque, marque } = require('./helpers/journal-banc.cjs');

// Mise à jour entre les deux barrages : l'aller a été noté par le jeu de base (ligne sans marque), le reste de la
// semaine, retour compris, par le moteur actuel (lignes marquées). Le journal mêlé est rejoué à l'identique.
const a = atelier('journal-banc-mele');
try {
  const partie = a.jouer([ligneAllerBase]);
  assert.equal(partie.notice?.alert, false, partie.notice?.text);
  assert.equal(partie.notice.replayed, 1, 'aller du jeu de base repris avant la mise à jour');
  assert.ok(partie.lignes.length >= 7, 'semaine du retour notée après la mise à jour');
  assert.ok(partie.lignes.every(l => l.banc === 1));
  assert.equal(partie.lignes[0].s, seedAller, 'la suite part de l’état laissé par le jeu de base');
  const lignes = [ligneAllerBase, ...partie.lignes];

  const rejeu = a.rejouer(lignes);
  assert.equal(rejeu.notice?.alert, false, rejeu.notice?.text);
  assert.equal(rejeu.notice.replayed, lignes.length, rejeu.notice.text);
  assert.equal(rejeu.seed, partie.seed, 'graine de la partie');
  assert.equal(rejeu.empreinte, partie.empreinte, 'carrière identique à la partie jouée');

  // Contre-épreuves : un seul cadre pour tout le journal ne retrouve pas les résultats notés.
  const toutAncien = a.rejouer(sansMarque(lignes));
  assert.equal(toutAncien.notice?.alert, true);
  assert.ok(toutAncien.notice.replayed >= 1 && toutAncien.notice.replayed < lignes.length, toutAncien.notice.text);
  assert.match(toutAncien.notice.text, /advance_day : résultat différent de celui noté/);
  const toutNouveau = a.rejouer(marque(lignes, 1));
  assert.equal(toutNouveau.notice?.alert, true);
  assert.equal(toutNouveau.notice.replayed, 0, toutNouveau.notice.text);
  console.log('Journal mêlé : 1 ligne du jeu de base puis ' + partie.lignes.length + ' lignes du banc v1, rejouées à l’identique.');
} finally { a.fin(); }
