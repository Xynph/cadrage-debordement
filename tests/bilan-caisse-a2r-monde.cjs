'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const recap = require('../native/engine/season-recap.cjs')();

test('Monde : le bilan décrit le versement A2R quand la caisse a augmenté malgré une perte', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 15);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const compte = { ...S.clubBudget.clubs[S.club], type: 'mecene', reserve: 1000000,
        enveloppe: 1000000, depart: 1000000, recettes: 10000000, masse: 3000000, apportExceptionnel: 900000 };
      const r = nativeClubBudget.cloture({ division: compte.division, compte,
        tresorerie: 1092900, rang: 9, taille: 16, joue: true });
      return { resultat: r.resultat, caisse: 1092900 + r.prime - r.amende, messages: r.messages };
    })())`));
    assert.equal(bilan.resultat, -250000);
    assert.equal(bilan.caisse, 1650000);
    assert.doesNotMatch(bilan.messages.at(-1), /prises sur la réserve|rien eu à verser/);
    assert.match(bilan.messages.at(-1), /A2R/);
    const faits = { verdict: { code: 'maintained', regularRank: 9 }, leagueSize: 16,
      launched: [], targetMet: false, result: bilan.caisse - 1000000 };
    assert.equal(recap.quotes(faits, {}, '5:15').fin, 'Objectif financier manqué.');
    const recette = fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual/recap_saison_ecran_finances.gd'), 'utf8');
    assert.doesNotMatch(recette, /"Résultat"/, 'le champ result de ce récap mesure la variation de caisse');
  } finally { jeu.fermer(); }
});
