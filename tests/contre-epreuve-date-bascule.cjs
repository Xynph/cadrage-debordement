'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { compileFunction } = require('node:vm');
const { test } = require('node:test');

// Exécute la sonde existante avec un seul défaut injecté en mémoire. La carrière,
// le calendrier et les autres dépendances restent ceux du test Monde.
function executerSuite(nom, dependances) {
  const fichier = path.join(__dirname, nom);
  const verifier = (_titre, corps) => corps();
  verifier.test = verifier;
  const charger = id => id === 'node:test' ? verifier : dependances[id] || require(id);
  compileFunction(fs.readFileSync(fichier, 'utf8'), ['require', '__dirname'], { filename: fichier })(
    charger, __dirname);
}

test('La sonde du Bureau détecte un retour vide après le calcul du samedi', () => {
  const lecture = (fichier, options) => {
    const source = fs.readFileSync(fichier, options);
    if (path.basename(fichier) !== 'office_affiche.gd') return source;
    const retour = 'return "%s, DANS %d JOURS" % [nom, jours]';
    assert.ok(source.includes(retour), 'retour de l’info-bulle à éprouver');
    return source.replace(retour, 'return ""');
  };
  assert.throws(() => executerSuite('bureau-info-bulle-date.cjs', {
    'node:fs': { ...fs, readFileSync: lecture },
  }), erreur => erreur.code === 'ERR_ASSERTION' && erreur.actual === '' && erreur.expected === 'SAMEDI, DANS 2 JOURS');
});

test('La sonde de reprise atteint la commande publique de changement de saison', () => {
  const monde = require('./helpers/carriere-monde.cjs');
  const bascule = new Error('next_season confirmée');
  const ouvrir = options => {
    const jeu = monde.ouvrir(options);
    const call = (commande, payload) => {
      if (commande === 'next_season' && payload?.confirmed === true) throw bascule;
      return jeu.call(commande, payload);
    };
    return { ...jeu, call };
  };
  assert.throws(() => executerSuite('reprise-date-bascule.cjs', {
    './helpers/carriere-monde.cjs': { ...monde, ouvrir },
  }), erreur => erreur === bascule);
});
