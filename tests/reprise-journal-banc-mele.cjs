'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { seedAller, ligneAllerBase, atelier, sansMarque, marque } = require('./helpers/journal-banc.cjs');

// Mise à jour entre les deux barrages : l'aller a été noté par le jeu de base (ligne sans marque), le reste de la
// semaine, retour compris, par le moteur actuel (lignes marquées). Le journal mêlé est rejoué à l'identique.
const a = atelier('journal-banc-mele');
// Empreinte de tout l'état sans la version du banc des rencontres du calendrier (seul écart attendu de « toutAncien »).
const sansVersionBanc = jeu => createHash('sha256').update(jeu.bridge.vm.run(`JSON.stringify({ ...S, worldMode: { ...S.worldMode,
  fixtures: S.worldMode.fixtures.map(({ bancVersion, ...f }) => f) } }, (key, value) => key === 'interclubWorld' ? undefined : value)`)).digest('hex');
try {
  const partie = a.jouer([ligneAllerBase]);
  assert.equal(partie.notice?.alert, false, partie.notice?.text);
  assert.equal(partie.notice.replayed, 1, 'aller du jeu de base repris avant la mise à jour');
  assert.ok(partie.lignes.length >= 7, 'semaine du retour notée après la mise à jour');
  assert.ok(partie.lignes.every(l => l.banc === 1));
  assert.equal(partie.lignes[0].s, seedAller, 'la suite part de l’état laissé par le jeu de base');
  const lignes = [ligneAllerBase, ...partie.lignes];

  const rejeu = a.rejouer(lignes, sansVersionBanc);
  assert.equal(rejeu.notice?.alert, false, rejeu.notice?.text);
  assert.equal(rejeu.notice.replayed, lignes.length, rejeu.notice.text);
  assert.equal(rejeu.seed, partie.seed, 'graine de la partie');
  assert.equal(rejeu.empreinte, partie.empreinte, 'carrière identique à la partie jouée');

  // Journal ouvert par une ligne sans marque `banc` : carrière d'avant le lot, ses rencontres déjà au calendrier perdent
  // la version du banc au chargement (worker.cjs, demarqueBanc) et se jouent en ancien banc, quelle que soit la marque
  // des lignes suivantes. Toutes sans marque, les lignes retrouvent donc les résultats notés ; seules les rencontres
  // mises au calendrier pendant la semaine (phase suivante) n'y reçoivent pas la version du banc.
  const toutAncien = a.rejouer(sansMarque(lignes), sansVersionBanc);
  assert.equal(toutAncien.notice?.alert, false, toutAncien.notice?.text);
  assert.equal(toutAncien.notice.replayed, lignes.length, toutAncien.notice.text);
  assert.equal(toutAncien.seed, partie.seed, 'résultats notés retrouvés : rencontres déjà au calendrier en ancien banc');
  assert.notEqual(toutAncien.empreinte, partie.empreinte, 'rencontres ajoutées par les lignes sans marque : ancien banc');
  assert.equal(toutAncien.suite, rejeu.suite, 'seul écart : la version du banc des rencontres ajoutées');
  // Contre-épreuve : la 1re ligne marquée, la carrière garde le banc v1 et l'aller ne retrouve pas le résultat noté.
  const toutNouveau = a.rejouer(marque(lignes, 1));
  assert.equal(toutNouveau.notice?.alert, true);
  assert.equal(toutNouveau.notice.replayed, 0, toutNouveau.notice.text);
  console.log('Journal mêlé : 1 ligne du jeu de base puis ' + partie.lignes.length + ' lignes du banc v1, rejouées à l’identique.');
} finally { a.fin(); }
