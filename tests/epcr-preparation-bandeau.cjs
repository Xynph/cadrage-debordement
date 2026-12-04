'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');
const { project } = require('../native/engine/epcr-preparation.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/europe_canvas.gd'), 'utf8');

test('Europe Monde : le bandeau décrit ce que le manager peut faire pendant sa saison', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    const modele = creer(jeu, 0);
    // Lit la chaîne ou la branche que le canevas transmet au libellé existant.
    const bandeau = source.match(/^\tvar notice := Kit\.texte\(self, 0, 170, (.*), Charte\.IVOIRE_2, 1700, 19\)$/m);
    assert.ok(bandeau, 'bandeau de la page Europe');
    const [couvert, brouillonSeul = couvert] = bandeau[1].split(' if preview.get("supported", false) else ');
    const texte = preview => JSON.parse(preview.supported ? couvert : brouillonSeul);
    const texteCouvert = 'Prépare une liste pour vérifier ses limites et la présence de ta feuille actuelle. Ce brouillon ne vaut pas inscription officielle et reste local.';
    const texteBrouillon = 'Prépare une liste de joueurs. Ce brouillon ne vaut pas inscription officielle et reste local.';

    assert.equal(modele.epcrPreparation.season, '2026/27');
    assert.equal(modele.epcrPreparation.supported, true);
    assert.equal(texte(modele.epcrPreparation), texteCouvert);
    for (const [season, annee] of [[2, '2027/28'], [10, '2035/36']]) {
      const preview = project({ ...modele, meta: { ...modele.meta, season } });
      assert.equal(preview.season, annee);
      assert.equal(preview.supported, false);
      assert.equal(texte(preview), texteBrouillon, annee);
    }
  } finally {
    jeu.fermer();
  }
});
