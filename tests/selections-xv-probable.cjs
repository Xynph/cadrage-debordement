'use strict';
// Fiche d'une sélection (07/12/2026) : commande national_xv (XV probable ou feuille du manager). Lecture seule — état de la
// carrière identique avant et après — et Niveau derrière la frontière de connaissance du joueur.
const { test } = require('node:test');
const { assert, lire, selectionneur, jusqua, completer, poser } = require('./helpers/feuille-selection-commun.cjs');

const etat = jeu => jeu.bridge.vm.run('JSON.stringify(S)');
const INTERDITS = ['attributesV2', 'positionRatings', 'potential', 'niveauLigne', 'connuSelection', 'primaryPositions'];

test('XV d’une sélection : quinze joueurs, état identique, Niveau selon la connaissance, feuille du manager', () => {
  const { jeu, model: depart, nation } = selectionneur('nation', 'manuel');
  try {
    const avant = etat(jeu);
    const nations = depart.international.teams.map(t => t.id);
    const renforts = {};
    for (const id of nations) {
      const r = jeu.brut('national_xv', { nation: id });
      assert.equal(r.ok, true, id + ' : ' + r.error);
      const xv = r.model.nationalXV;
      assert.equal(xv.nation, id);
      if (!xv.players.length) { renforts[id] = 'sans match'; continue; }
      assert.equal(xv.players.length, 15, id);
      const joueurs = xv.players.filter(Boolean);
      for (const p of joueurs) {
        for (const k of INTERDITS) assert.equal(p[k], undefined, id + ' : champ ' + k);
        // Hors de ma sélection et de mon club : jamais le chiffre du moteur.
        if (id !== nation) assert.equal(p.rating ?? null, null, id + ' : Niveau chiffré de ' + p.id);
        if (p.renfort && id !== nation) assert.equal(p.niveauCalcule, undefined, id + ' : renfort sans Niveau connu');
      }
      assert.equal(new Set(joueurs.map(p => p.id)).size, joueurs.length, id + ' : doublon');
      renforts[id] = joueurs.filter(p => p.renfort).length;
    }
    console.log('RENFORTS_DU_XV ' + JSON.stringify(renforts));
    assert.equal(etat(jeu), avant, 'aucune écriture de la carrière');
    assert.equal(jeu.brut('national_xv', { nation: 'ZZZ' }).ok, false);
    assert.equal(jeu.brut('national_xv', {}).ok, false);

    // Ma sélection en rassemblement, « Je fais moi-même » : exactement ma feuille (vide au départ, puis posée).
    let model = jusqua(jeu, depart, m => !!m.international.choicesBySlot, 'rassemblement');
    let xv = jeu.call('national_xv', { nation }).nationalXV;
    assert.equal(xv.source, 'feuille');
    assert.deepEqual(xv.players, Array(15).fill(null));
    const feuille = completer(model.international.choicesBySlot);
    assert.equal(poser(jeu, feuille).ok, true);
    const pose = etat(jeu);
    xv = jeu.call('national_xv', { nation }).nationalXV;
    assert.deepEqual(xv.players.map(p => p.id), feuille.slice(0, 15));
    assert.ok(xv.players.every(p => p.rating !== null && p.knowledge?.exact === true), 'Niveau de mes convoqués connu');
    assert.equal(etat(jeu), pose, 'lecture seule en rassemblement');
  } finally { jeu.fermer(); }
});
