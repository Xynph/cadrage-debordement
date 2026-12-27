'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');

test('Le courrier hôte archivé quitte la fiche nationale et sélectionne l’Accueil de son édition', t => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);
  const id = 'rugby-world-cup-2031';
  let edition = competitions.createEdition(id);
  const scores = {};
  for (const match of edition.fixtures) {
    const result = competitions.simulateResult(edition, match.id, { seed: 'courrier-hote-archive-monde' });
    edition = competitions.recordResult(edition, match.id, result);
    scores[match.id] = result;
  }
  const mail = { id: 'host/' + id, kind: 'international_host', action: 'international', date: '2027-11-13',
    title: 'Accueil', body: 'Pays hôte' };
  jeu.bridge.vm.run(`
    S = { ...S, season: 10, national: JSON.parse(JSON.stringify(S.national)) };
    S.national.career.date = '2035-09-01';
    S.national.career.results[2031] = ${JSON.stringify(scores)};
    S.national.mail.push(${JSON.stringify(mail)});
  `);
  const model = jeu.call('snapshot');
  const event = model.international.mail.find(item => item.id === mail.id);
  assert.ok(event);
  const archive = model.international.archivedEditions.find(item => item.id === event.id.split('/')[1] && item.hasHost);
  assert.ok(archive);
  assert.equal(model.international.editions.some(item => item.id === id), false);
  assert.ok(model.international.teams.some(team => team.id === 'FRA'));

  const uiPath = path.join(__dirname, '../native/godot/ui');
  const vue = fs.readFileSync(path.join(uiPath, 'international_view.gd'), 'utf8');
  const reception = fs.readFileSync(path.join(uiPath, 'immersive08/reception_reponses.gd'), 'utf8');
  assert.match(reception, /Selections\.open_host\.bind\(app, edition\)/);
  const navigation = fs.readFileSync(path.join(uiPath, 'navigation_controller.gd'), 'utf8');
  assert.match(navigation, /"menu":\s+destination = str\(target\.route\)\s+if destination == "Sélections" and target\.has\("section"\): app\.Immersive\.Selections\.preparer_lecture\(app, target\)/);

  // Exécute le corps de la fonction d'ouverture, commun à GDScript et JavaScript.
  // Le contrôleur simulé applique le contrat des lectures de menu, sans lancer Godot.
  const corps = vue.match(/^static func open_host\([^\r\n]+\r?\n((?:\t[^\r\n]+\r?\n)+)/m)?.[1];
  assert.ok(corps);
  const ui = { international: { navigation_id: 'FRA' }, international_section: 'callups' };
  let route = 'Réception';
  const app = {
    management_ui: ui,
    _navigate: destination => { route = destination; },
    navigation_controller: {
      open_entity(cible) {
        assert.equal(cible.kind, 'menu');
        ui.international.navigation_id = '';
        ui.international_section = cible.section;
        ui.international_editions = cible.edition;
        app._navigate(cible.route);
      }
    }
  };
  vm.runInNewContext(corps, { app, edition: archive, _edition_year: item => item.year });
  assert.equal(route, 'Sélections');
  assert.equal(ui.international.navigation_id, '', 'Une fiche nationale mémorisée court-circuitait la lecture de l’édition');
  assert.equal(ui.international_section, 'editions');
  assert.equal(ui.international_editions.year, 2031);
  assert.equal(ui.international_editions.edition, id);
  assert.equal(ui.international_editions.mode, 2);
  assert.match(vue, /if not host\.is_empty\(\): modes\.append\("Accueil"\)[\s\S]*?if mode == 2: Classement\.accueil\(app, view, host, titre, couleur\)/);
  assert.ok(jeu.call('national_edition', { editionId: ui.international_editions.edition }).nationalEdition.host);
});
