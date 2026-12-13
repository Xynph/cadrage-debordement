'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');

test('Monde : la ligne du Japon lie le tournoi affiché à la fenêtre affichée', () => {
  const jeu = ouvrir({ testVm: true });
  try {
    creer(jeu, 0);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
    const date = '2026-09-20';
    const international = createInternationalCareer(competitions, callups, { players: {} });
    // Reprend avec les résultats de la Pacific Nations Cup déjà enregistrés.
    const reprise = international.initial(date, 4242);
    vm.run(`{
      const cible = ${JSON.stringify(date)};
      const jours = S.round * 7 + S.worldMode.day + (Date.parse(cible) - Date.parse(CDWorldCareer.calendarToday(S))) / 86400000;
      S.round = Math.floor(jours / 7);
      S.worldMode.day = jours % 7;
      S.national.career = ${JSON.stringify(reprise)};
    }`);
    const model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, date);
    const { availability, editions } = model.international;
    const fenetre = availability.nationWindows.JPN;
    assert.match(fenetre.competition, /Coupe des Îles du Pacifique/i);
    assert.ok(fenetre.from <= date && fenetre.through === date, 'rassemblement en cours, retour le lendemain');
    const prochain = editions.flatMap(edition => edition.fixtures
      .filter(match => [match.homeId, match.awayId].includes('JPN') && match.date >= date && !match.result)
      .map(match => ({ date: match.date, edition: edition.id })))
      .sort((a, b) => a.date.localeCompare(b.date))[0];
    assert.equal(prochain.date, '2026-11-07');
    assert.match(prochain.edition, /nations-championship/);
    assert.notEqual(prochain.edition, fenetre.competitionId);

    // Contrat de la vue, lu sur son vrai code sans exécution GDScript : le titre doit
    // être lu après le choix de l'édition de la fenêtre, au lieu de celui du prochain match.
    const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/selections_vue.gd'), 'utf8');
    const donnees = source.slice(source.indexOf('static func donnees('), source.indexOf('static func famille('));
    assert.match(donnees, /choisi = par_edition\.get\(str\(fenetre\.get\("competitionId", ""\)\), \{\}\)[\s\S]*?var edition: Dictionary = choisi\.edition[\s\S]*?ligne\.competition = iv\._edition_title/, 'le titre de la ligne doit suivre la compétition de la fenêtre du Japon, même après son dernier match');
  } finally {
    jeu.fermer();
  }
});
