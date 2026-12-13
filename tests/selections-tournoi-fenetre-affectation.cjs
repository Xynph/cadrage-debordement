'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Monde : le choix du tournoi dans la branche de la fenêtre est une instruction exécutable', () => {
  const jeu = ouvrir({ testVm: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0 });
    assert.equal(jeu.bridge.vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
    const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/selections_vue.gd'), 'utf8');
    const donnees = source.slice(source.indexOf('static func donnees('), source.indexOf('static func famille('));
    assert.match(donnees,
      /^\t\tif not fenetre\.is_empty\(\):\r?\n\t\t\tchoisi = par_edition\.get\(str\(fenetre\.get\("competitionId", ""\)\), \{\}\)\r?$/m,
      'la fenêtre doit remplacer le tournoi du prochain match par sa propre édition');
  } finally {
    jeu.fermer();
  }
});
