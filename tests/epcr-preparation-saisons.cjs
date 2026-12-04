'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { before, after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { project } = require('../native/engine/epcr-preparation.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/europe_canvas.gd'), 'utf8');
const construction = source.match(/^func _construire\(.*?[\s\S]*?(?=^func )/m)?.[0] ?? '';
const modification = source.match(/^func _changed\(.*?[\s\S]*?(?=^func )/m)?.[0] ?? '';
const compte = source.match(/^func _texte_compte\(.*?[\s\S]*?(?=^func )/m)?.[0] ?? '';
const horsReference = 'La référence 2026/27 ne permet pas de vérifier cette saison.';
const relancer = 'Brouillon modifié : relance la vérification.';

// Rejoue uniquement les expressions de texte du canevas, sans charger Godot.
function texte(expression, preview) {
  const [couvert, horsCouverture] = expression.split(' if preview.get("supported", false) else ');
  const valeur = horsCouverture !== undefined && !preview.supported ? horsCouverture : couvert;
  return JSON.parse(valeur === 'SAISON_NON_COUVERTE'
    ? source.match(/^const SAISON_NON_COUVERTE := (.+)\r?$/m)[1]
    : valeur);
}

let jeu, modele, brouillon;
before(() => {
  jeu = ouvrir({ hebdomadaire: true });
  modele = creer(jeu, 0);
  assert.equal(modele.epcrPreparation.season, '2026/27');
  brouillon = modele.epcrPreparation.registeredIds.slice(0, 23);
  assert.equal(brouillon.length, 23);
});
after(() => jeu?.fermer());

for (const [saison, annee, message, suffixe] of [
  [1, '2026/27', relancer, ' · plafond initial : 42'],
  [2, '2027/28', horsReference, ''],
  [10, '2035/36', horsReference, ''],
]) {
  test(`Europe · ${annee} · le message après un clic correspond à l’action proposée`, () => {
    const preview = project({ ...modele, meta: { ...modele.meta, season: saison } }, {
      competitionId: modele.epcrPreparation.competitionId,
      registeredIds: brouillon,
    });
    assert.equal(preview.season, annee);
    assert.deepEqual(preview.registeredIds, brouillon);

    assert.match(construction, /^\tverify\.disabled = not preview\.get\("supported", false\)\r?$/m);
    assert.match(construction, /^\t\tbox\.toggled\.connect\(func\(value: bool\):\r?\n\t\t\tif value: selected\[id\] = true\r?\n\t\t\telse: selected\.erase\(id\)\r?\n\t\t\t_changed\(\)\)/m);
    const boutonDesactive = !preview.supported;
    if (boutonDesactive) {
      const ouverture = construction.match(/^\tif verify\.disabled: result\.text = (.+)\r?$/m);
      assert.equal(texte(ouverture[1], preview), horsReference);
    }

    assert.match(modification, /^\tcount\.text = _texte_compte\(\)\r?$/m);
    const base = compte.match(/^\tvar texte := (".+") % \[selected\.size\(\), "s" if selected\.size\(\) > 1 else ""\]\r?$/m);
    const plafond = compte.match(/^\treturn texte \+ (".+") if preview\.get\("supported", false\) else texte\r?$/m);
    const resultat = modification.match(/^\tif effacer:\r?\n\t\tresult\.text = (.+)\r?$/m);
    const joueurs = brouillon.length - 1;
    assert.deepEqual({
      boutonDesactive,
      compteur: JSON.parse(base[1]).replace('%d', joueurs).replace('%s', joueurs > 1 ? 's' : '') + (preview.supported ? JSON.parse(plafond[1]) : ''),
      message: texte(resultat[1], preview),
    }, {
      boutonDesactive: saison !== 1,
      compteur: `${joueurs} joueurs dans le brouillon${suffixe}`,
      message,
    });
  });
}
