'use strict';
// Masse salariale de l'écran Finances (prévision annuelle) = effectif × 52, chaque semaine avant le 1er juillet, avec un joueur
// pro prêté (et d'autres signatures). Écrit pour comparer main et la branche des mouvements du 1er juillet : un écart vu par un
// relecteur sur certaines séquences est-il préexistant ? Le test affiche l'écart de chaque semaine et échoue au premier écart.
// Carrière Monde, Castres (club 9), cadence hebdomadaire, mode `simulation` (journal, écritures différées).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./carriere-monde.cjs');
const J = require('./mouvements-juillet.cjs');

// Variante choisie par le nom du fichier : masse-finances-pret-avant-juillet-1.cjs (prêt seul), -2.cjs (prêt + libre + achat).
// Chaque variante joue 30 semaines (≈ 8 s chacune) : le délai de 900 s de la CI interdit la saison entière dans un seul fichier.
function variante(quoi) {
  test('Finances : masse annuelle = effectif × 52 chaque semaine avant juillet (' + quoi.join('+') + ')', { timeout: 1500000 }, () => {
    const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
    try {
      creer(jeu, 9);
      const pose = J.poser(jeu, quoi);
      assert.ok(pose.pret, 'un prêt posé');
      const L = J.lire(jeu), ecarts = [];
      for (let k = 0; k < 60 && L('S.round') < 30; k++) {
        J.semaine(jeu);
        const c = J.controler(jeu, 'semaine ' + L('S.round'));
        if (c.ecart !== 0) ecarts.push({ semaine: L('S.round'), jour: L('CDWorldCareer.calendarToday(S)'), masse52: c.masse * 52, ecran: c.annuelle, ecart: c.ecart });
      }
      console.log('# ' + quoi.join('+') + ' : ' + ecarts.length + ' semaine(s) en écart ' + JSON.stringify(ecarts.slice(0, 6)));
      assert.deepEqual(ecarts, [], 'masse de Finances ≠ effectif × 52');
    } finally { jeu.fermer(); }
  });
}

module.exports = { variante };
