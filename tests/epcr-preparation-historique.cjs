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
  };
  const rejouer = (expression) => runInNewContext('(' + expression
    .replaceAll('not ', '!')
    .replaceAll(' or ', ' || ') + ')', donnees);
  const etat = rejouer(garde) ? rejouer(initialisation) : brouillon;
  return { season: etat.season, competition: etat.competition, pret: etat.pret };
}

let modele, brouillon;
before(() => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    modele = creer(jeu, 0);
    const projection = modele.epcrPreparation;
    assert.equal(projection.competitionId, 'champions');
    assert.equal(projection.season, '2026/27');
    brouillon = { competition: 'champions', season: '2026/27', selected: {}, ordre: [], refus: '', pret: true };
  } finally {
    jeu.fermer();
  }
});

test('Monde : le retour garde le brouillon de la coupe et de la saison courantes seulement', () => {
  assert.deepEqual(reconstruire(brouillon, modele.epcrPreparation), { season: '2026/27', competition: 'champions', pret: true });
  const challenge = project({
    ...modele,
    leagues: modele.leagues.filter(coupe => coupe.id !== 'champions').map(coupe => coupe.id === 'challenge'
      ? { ...coupe, pools: [{ rows: [{ id: modele.club.id }] }] }
      : coupe),
  });
  assert.equal(challenge.competitionId, 'challenge');
  assert.deepEqual(reconstruire(brouillon, challenge), { season: '2026/27', competition: 'challenge', pret: false });
});

test('Monde : la saison suivante, la liste est à refaire', () => {
  assert.match(navigation, /U\.apply_reading\(app, entry\.reading\)[\s\S]*?app\._navigate\(entry\.route, false, true\)/);
  const projection = project({ ...modele, meta: { ...modele.meta, season: 2 } });
  assert.equal(projection.competitionId, 'champions');
  assert.equal(projection.validated, null);
  assert.deepEqual(reconstruire(brouillon, projection), { season: '2027/28', competition: 'champions', pret: false });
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
