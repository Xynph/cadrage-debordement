'use strict';
// Traits singuliers sur une VRAIE carrière jouée (12 matchs, ~6 min : trop long pour le plafond de rejeu de la CI,
// ci-shard-replay). Lancement à la demande : CD_TRAITS_CARRIERE_JOUEE=1 node tests/traits-singuliers-carriere-jouee.cjs
// Sans la variable, la suite s'annonce ignorée. Les 5 autres contrôles tournent dans tests/traits-singuliers.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Vraie carrière jouée : un trait de plus après ~10 semaines, « nouveau » un moment, lien cliquable, arrivée récente', { timeout: 1800000, skip: process.env.CD_TRAITS_CARRIERE_JOUEE === '1' ? false : 'lancement à la demande (CD_TRAITS_CARRIERE_JOUEE=1)' }, () => {
  const { jouer } = require('./helpers/carriere-monde.cjs');
  const j = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    let model = creer(j, 102);
    const lire = m => m.clubLife.traitsSinguliers.joueurs;
    const total = v => Object.values(v).reduce((n, x) => n + x.traits.length, 0);
    const premier = lire(model);
    for (const x of Object.values(premier)) assert.equal(x.traits.length, 1, 'un seul trait au début');
    let precedent = total(premier), vu2 = false, nouveau = false;
    for (let k = 0; k < 12; k++) {
      model = jouer(j, model, 1);
      const v = lire(model), t = total(v);
      assert.ok(t >= precedent, 'un trait révélé ne disparaît pas');
      precedent = t;
      for (const x of Object.values(v)) if (x.traits.length >= 2) vu2 = true;
      for (const x of Object.values(v)) if (x.traits.some(y => y.nouveau)) nouveau = true;
      // Les trois premiers traits ne changent jamais en cours de route.
      for (const id of Object.keys(premier)) if (v[id]) assert.equal(v[id].traits[0].texte, premier[id].traits[0].texte);
    }
    assert.ok(vu2, 'après une dizaine de semaines, un 2e trait se révèle');
    assert.ok(nouveau, 'pastille « nouveau » vue à la révélation');
    // Jamais de lien vers un joueur qui n'est pas au club ; un joueur d'un autre club n'a aucune entrée.
    const ids = new Set(Object.keys(lire(model)));
    for (const x of Object.values(lire(model))) for (const y of x.traits) if (y.lien) assert.ok(ids.has(y.lien), 'lien vers un coéquipier');
    // Arrivée récente (signature notée à l'instant) : retour au seul premier trait.
    const id = [...ids][0];
    j.bridge.vm.run(`S.memoireJoueurs.mouvements.push([S.season,S.club,1,${JSON.stringify(id)},S.worldMode?.week||S.round||0,null,null,null,null])`);
    const frais = JSON.parse(j.bridge.vm.run("JSON.stringify(nativeSystems.domain('traitsSinguliers').project())"));
    assert.equal(frais.joueurs[id].traits.length, 1);
    assert.ok(frais.joueurs[id].restants >= 1);
  } finally { j.fermer(); }
});
