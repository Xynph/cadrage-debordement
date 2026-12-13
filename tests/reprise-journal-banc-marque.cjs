'use strict';
const assert = require('node:assert/strict');
const { seedAvant, seedAller, atelier, sansMarque, retourTactique } = require('./helpers/journal-banc.cjs');

// Lignes notées par le moteur actuel (marque `banc`) : les deux journées de barrage de l'IA, simulées avec les huit
// remplacements définitifs, sont rejouées à l'identique (graine et carrière) avec les mêmes règles.
const a = atelier('journal-banc-marque');
try {
  const partie = a.jouer([]);
  assert.ok(partie.lignes.length >= 8, 'journées et rendez-vous notés au journal');
  assert.ok(partie.lignes.every(l => l.banc === 1), 'chaque ligne porte la marque du banc');
  assert.deepEqual([partie.lignes[0].c, partie.lignes[0].s], ['advance_day', seedAvant]);
  assert.notEqual(partie.lignes[0].e, seedAller, 'le barrage aller ne se joue pas comme dans le jeu de base');

  const rejeu = a.rejouer(partie.lignes, jeu => retourTactique(jeu, false));
  assert.equal(rejeu.notice?.alert, false, rejeu.notice?.text);
  assert.equal(rejeu.notice.replayed, partie.lignes.length, rejeu.notice.text);
  assert.equal(rejeu.seed, partie.seed, 'graine de la partie');
  assert.equal(rejeu.empreinte, partie.empreinte, 'carrière identique à la partie jouée');
  assert.deepEqual(rejeu.suite, [1, false], 'rencontre du banc v1 : retour tactique refusé');

  // Contre-épreuve : sans marque, les mêmes lignes suivent l'ancien cadre et ne retrouvent pas les résultats notés.
  const ancien = a.rejouer(sansMarque(partie.lignes));
  assert.equal(ancien.notice?.alert, true);
  assert.equal(ancien.notice.replayed, 0, ancien.notice.text);
  assert.match(ancien.notice.text, /advance_day : résultat différent de celui noté/);
  console.log('Journal marqué : ' + partie.lignes.length + ' lignes rejouées avec le banc v1, graine et carrière identiques.');
} finally { a.fin(); }
