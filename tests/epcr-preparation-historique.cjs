'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { before, test } = require('node:test');
const { runInNewContext } = require('node:vm');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');
const { project } = require('../native/engine/epcr-preparation.cjs');

const godot = (name) => fs.readFileSync(path.join(__dirname, '../native/godot', name), 'utf8');
const europe = godot('ui/immersive08/europe_canvas.gd');
const navigation = godot('ui/navigation_controller.gd');
const routeEurope = europe.match(/^const ROUTE := "([^"]+)"/m)[1];
const routesCoque = JSON.parse(godot('ui/immersive08/shell.gd').match(/^const SHELL_ROUTES := (\[.*\])/m)[1]);
const construction = europe.match(/^func _construire\([\s\S]+?(?=^func )/m)[0];
const routesAutorisees = navigation.match(/^func _allowed_route\([\s\S]+?(?=^func )/m)[0];

function dictionnaire(elements) {
  return {
    ...elements,
    get: (cle, repli = null) => elements[cle] ?? repli,
    has: (cle) => Object.hasOwn(elements, cle),
  };
}

// Exécute les seules expressions du garde du brouillon, avec les deux modèles
// Monde. Le parcours des nœuds, le focus et le rendu restent à vérifier dans Godot.
function reconstruire(brouillon, projection) {
  const [, garde, initialisation] = construction.match(/^\tif ([^\r\n]+):\r?\n\t\t(?:app\.management_ui\.europe|etat) = ({[^\r\n]+})/m);
  const donnees = {
    app: { management_ui: dictionnaire({ europe: dictionnaire(brouillon) }) },
    data: dictionnaire(projection),
    etat: dictionnaire(brouillon),
    str: String,
  };
  const rejouer = (expression) => runInNewContext('(' + expression
    .replace(/(data\.get\("[^"]+", ""\)) if data is Dictionary else ""/g, '(data !== null ? $1 : "")')
    .replaceAll('not ', '!')
    .replaceAll(' or ', ' || ') + ')', donnees);
  const etat = rejouer(garde) ? rejouer(initialisation) : brouillon;
  assert.match(construction, /preview = \(etat\.preview if not etat\.preview\.is_empty\(\) else/);
  const preview = Object.keys(etat.preview).length ? etat.preview : projection;
  return { season: preview.season, competitionId: preview.competitionId, supported: preview.supported, result: etat.result };
}

let modele, brouillon;
before(() => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    modele = creer(jeu, 0);
    const projection = modele.epcrPreparation;
    assert.equal(projection.competitionId, 'champions');
    assert.equal(projection.season, '2026/27');
    const apercu = jeu.call('epcr_preview', {
      competitionId: projection.competitionId,
      registeredIds: projection.registeredIds.slice(0, 22),
    }).epcrPreparation;
    brouillon = {
      competition: apercu.competitionId, season: apercu.season, preview: apercu,
      pret: true, pending: false, requested: apercu.registeredIds,
      result: 'Rapport du brouillon 2026/27', rapport: true,
    };
  } finally {
    jeu.fermer();
  }
});

test('Monde : le retour au brouillon garde le rapport de la coupe et de la saison courantes', () => {
  assert.deepEqual(reconstruire(brouillon, modele.epcrPreparation), {
    season: '2026/27', competitionId: 'champions', supported: true, result: brouillon.result,
  });
  const challenge = project({
    ...modele,
    leagues: modele.leagues.filter(coupe => coupe.id !== 'champions').map(coupe => coupe.id === 'challenge'
      ? { ...coupe, pools: [{ rows: [{ id: modele.club.id }] }] }
      : coupe),
  });
  assert.equal(challenge.competitionId, 'challenge');
  assert.deepEqual(reconstruire(brouillon, challenge), {
    season: '2026/27', competitionId: 'challenge', supported: true, result: '',
  });
});

test('Monde : Précédent reconstruit le brouillon de la même coupe en 2027/28', () => {
  assert.match(navigation, /U\.apply_reading\(app, entry\.reading\)[\s\S]*?app\._navigate\(entry\.route, false, true\)/);
  const projection = project({ ...modele, meta: { ...modele.meta, season: 2 } });
  assert.equal(projection.competitionId, 'champions');
  assert.deepEqual(reconstruire(brouillon, projection), {
    season: '2027/28', competitionId: 'champions', supported: false, result: '',
  });
});

test('Monde : Précédent saute la préparation européenne si le club ne participe plus', () => {
  const projection = project({
    ...modele, meta: { ...modele.meta, season: 2 },
    leagues: modele.leagues.filter(coupe => !['champions', 'challenge'].includes(coupe.id)),
  });
  assert.equal(projection, null);
  const avantRoutesCoque = routesAutorisees.split('if route in app.Immersive.SHELL_ROUTES: return true')[0];
  assert.ok(routesCoque.includes(routeEurope));
  assert.match(navigation, /if not _allowed_route\(entry\.route\): return false/);
  assert.match(navigation, /if _valid_entry\(history\[next\]\): return next\r?\n\t\tnext \+= direction/);
  const gardeEurope = /if route == app\.Immersive\.EuropePage\.ROUTE: return app\.model\.get\("epcrPreparation"\) is Dictionary/;
  const prepareEuropeAccessible = gardeEurope.test(avantRoutesCoque)
    ? projection !== null
    : routesCoque.includes(routeEurope);
  assert.equal(prepareEuropeAccessible, false, 'la page en historique reste accessible à un club non qualifié');
});
