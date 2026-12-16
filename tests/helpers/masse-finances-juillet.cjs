'use strict';
// Masse salariale de l'écran Finances (prévision annuelle) = effectif × 52, chaque semaine avant le 1er juillet, avec un joueur
// pro prêté (et d'autres signatures). Écrit pour comparer main et la branche des mouvements du 1er juillet : un écart vu par un
// relecteur sur certaines séquences est-il préexistant ? Le test affiche l'écart de chaque semaine et échoue au premier écart.
// Carrière Monde, Castres (club 9), cadence hebdomadaire, mode `simulation` (journal, écritures différées).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./carriere-monde.cjs');
const J = require('./mouvements-juillet.cjs');
const { preparerFin } = require('./fin-de-saison-monde.cjs');

// Variante choisie par le nom du fichier : masse-finances-pret-avant-juillet-1.cjs (prêt seul), -2.cjs (prêt + libre + achat).
// Jouer les quarante et quelques semaines une à une dépasse le délai d'une suite en CI. On joue donc de vraies semaines par
// paliers (début, milieu, automne de l'autre moitié, dernière semaine et passage du 1er juillet) ; entre deux paliers les
// journées sont posées d'un coup (preparerFin). La masse est contrôlée après chaque semaine jouée et après chaque saut.
function variante(quoi) {
  test('Finances : masse annuelle = effectif × 52 avant et après le 1er juillet, par paliers (' + quoi.join('+') + ')', { timeout: 1500000 }, () => {
    const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
    try {
      creer(jeu, 9);
      const pose = J.poser(jeu, quoi);
      assert.ok(pose.pret, 'un prêt posé');
      const L = J.lire(jeu), ecarts = [], controles = [];
      const controler = etape => {
        const c = J.controler(jeu, etape);
        assert.notEqual(c.annuelle, null, etape + ' : prévision annuelle absente');
        controles.push(L('S.round'));
        if (c.ecart !== 0) ecarts.push({ etape, semaine: L('S.round'), jour: L('CDWorldCareer.calendarToday(S)'), masse52: c.masse * 52, ecran: c.annuelle, ecart: c.ecart });
      };
      const jouer = n => { for (let k = 0; k < n; k++) { J.semaine(jeu); controler('semaine jouée'); } };
      jouer(4);
      for (const jusqua of [18, 32]) { preparerFin(jeu, { jusqua }); controler('saut'); jouer(2); }
      preparerFin(jeu, { derniereSemaine: true });
      controler('dernière semaine');
      jouer(1);
      assert.ok(L('CDWorldCareer.calendarToday(S)') > (2026 + L('S.season')) + '-07-01', '1er juillet franchi');
      assert.equal(L(`S.pretsPros.prets.find(l=>l.joueur==='${pose.pret.id}').statut`), 'termine', 'prêt rentré le 1er juillet');
      console.log('# ' + quoi.join('+') + ' : ' + controles.length + ' contrôles (journées ' + controles.join(',') + '), ' + ecarts.length + ' écart(s) ' + JSON.stringify(ecarts.slice(0, 6)));
      assert.deepEqual(ecarts, [], 'masse de Finances ≠ effectif × 52');
    } finally { jeu.fermer(); }
  });
}

module.exports = { variante };
