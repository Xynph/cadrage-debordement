'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { compileFunction } = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const fichier = path.join(__dirname, '../native/godot/ui/agenda_calendrier.gd');

// Le corps du clic se réduit à des appels et des dictionnaires. Exécuter le
// corps lu dans le jeu, avec des doublures pour la fenêtre et la navigation.
function clicCompetition() {
  const agenda = fs.readFileSync(fichier, 'utf8');
  const clic = agenda.match(/Visuel\._pilule\("Compétition", r\.couleur, func\(\):\r?\n([\s\S]*?), "AgendaDetailCompetition", "trophy", 20\)/u);
  assert.ok(clic, 'le clic sur la pastille Compétition est présent');
  const corps = clic[1].replace(/\bvar (\w+): Dictionary = /gu, 'const $1 = ');
  return compileFunction(corps, ['app', 'r', '_fermer', '_iv'], { filename: fichier });
}

test('la pastille Compétition ouvre l’édition du match avec sa propre année et sa première page', () => {
  const jeu = ouvrir();
  try {
    const model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'JPN' });
    const { editions, nation, role } = model.international;
    assert.equal(nation, 'JPN');
    assert.equal(role, 'nation');
    const precedente = editions.find(e => e.id === 'nations-championship-2026');
    assert.ok(precedente);
    const cliquer = clicCompetition();
    for (const annee of [2026, 2027]) {
      const edition = editions.find(e => e.id === 'pacific-nations-cup-' + annee);
      assert.ok(edition && edition.year === annee);
      const match = edition.fixtures.find(f => f.homeId === nation || f.awayId === nation);
      assert.ok(match, 'un match de la sélection est proposé dans cette édition');
      const app = {
        route: 'Calendrier',
        management_ui: {
          international_editions: {
            edition: precedente.id, year: precedente.year, page: 2, pool: 1, mode: 1,
            get(cle, defaut) { return this[cle] ?? defaut; },
          },
          get(cle, defaut) { return this[cle] ?? defaut; },
        },
        _navigate(route) { this.route = route; },
      };
      app.navigation_controller = {
        open_entity(cible) {
          assert.equal(cible.kind, 'menu');
          app.management_ui.international_section = cible.section;
          app.management_ui.international_editions = cible.edition;
          app._navigate(cible.route);
        },
      };
      let fermee = false;
      cliquer(app, { edition, brut: match }, () => { fermee = true; }, () => ({
        _edition_year: e => e.year,
      }));
      assert.equal(fermee, true);
      assert.equal(app.route, 'Sélections');
      assert.equal(app.management_ui.international_section, 'editions');
      const etat = app.management_ui.international_editions;
      assert.equal(etat.edition, edition.id, 'l’édition mémorisée ne prend pas la place de celle du match');
      assert.equal(etat.year, annee);
      assert.equal(etat.page, 0);
      assert.equal(etat.pool, 0);
      assert.equal(etat.mode, 1, 'le choix de lire les rencontres demeure');
    }
  } finally {
    jeu.fermer();
  }
});
