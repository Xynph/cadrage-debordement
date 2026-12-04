'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');
const { project } = require('../native/engine/epcr-preparation.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/europe_canvas.gd'), 'utf8');

// Suit dans leur ordre les écritures du statut et du bouton à la reconstruction.
// Les chaînes viennent du canevas et la couverture de la projection Monde.
function reconstruction(preview, pending, texteConserve) {
  const construction = source.match(/^\tpending = is_same\(requete\.get\("brouillon"\), etat\)\r?\n([\s\S]+?)^func _ids\(/m);
  assert.ok(construction, 'restauration du résultat du brouillon');
  assert.match(construction[1], /^\tif pending:\r?\n\t\tverify\.disabled = true\r?\n\t\tfor box in choices: box\.disabled = true\r?\n\t\tresult\.text = /m);
  const lignes = construction[1].trimEnd().split(/\r?\n/);
  const horsReference = JSON.parse(source.match(/^const SAISON_NON_COUVERTE := (.+)$/m)[1]);
  let disabled, texte;
  for (const ligne of lignes) {
    if (ligne === '\tverify.disabled = not preview.get("supported", false)') {
      disabled = !preview.supported;
    } else if (ligne === '\t\tverify.disabled = true' && pending) {
      disabled = true;
    } else if (ligne === '\tif not texte_conserve.is_empty(): result.text = texte_conserve' && texteConserve) {
      texte = texteConserve;
    } else if (ligne === '\tif verify.disabled: result.text = SAISON_NON_COUVERTE' && disabled) {
      texte = horsReference;
    } else if (ligne.startsWith('\t\tresult.text = ') && pending) {
      texte = JSON.parse(ligne.split(' = ')[1]);
    }
  }
  return { disabled, texte };
}

test('Europe Monde : reconstruire pendant la requête garde le statut de vérification', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    const modele = creer(jeu, 0);
    const preview = modele.epcrPreparation;
    assert.equal(preview.season, '2026/27');
    assert.equal(preview.supported, true);
    const verification = 'Vérification du brouillon…';
    const _verify = source.match(/^func _verify\([\s\S]*?(?=^static func )/m)[0];
    assert.ok(_verify.includes('app.set_meta(REQUETE, {"brouillon": etat, "ids": requested_ids})'));
    assert.ok(_verify.includes('result.text = ' + JSON.stringify(verification)));
    assert.deepEqual(reconstruction(preview, true, ''), { disabled: true, texte: verification });
    const verdict = 'Brouillon modifié : relance la vérification.';
    assert.deepEqual(reconstruction(preview, false, verdict), { disabled: false, texte: verdict });

    const suivante = project({ ...modele, meta: { ...modele.meta, season: 2 } });
    assert.equal(suivante.supported, false);
    assert.deepEqual(reconstruction(suivante, false, ''), {
      disabled: true,
      texte: 'La référence 2026/27 ne permet pas de vérifier cette saison.',
    });
  } finally {
    jeu.fermer();
  }
});
