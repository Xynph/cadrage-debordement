'use strict';
// Feuille de match de la sélection « comme FM » (04/12/2026), partie 2/2 : double poste (club + sélection).
// Même réglage que le club : « Je fais moi-même » bloque le match de sélection avec une feuille vide ;
// « Le staff comble les blessés et postes vides » garde les choix du manager et comble seulement les trous.
const { test } = require('node:test');
const { assert, VIDE_XV, VIDE_BANC, selectionneur, jusqua, completer, poser, jouee } = require('./helpers/feuille-selection-commun.cjs');

test('Double poste : feuille vide refusée en « Je fais moi-même », trous comblés par le staff en « vides »', () => {
  const { jeu, model: depart, nation } = selectionneur('dual', 'manuel');
  try {
    let model = jusqua(jeu, depart, m => !!m.international.choicesBySlot, 'rassemblement');
    const f = model.international.feuille;
    assert.ok(f, 'model.international.feuille exposée');
    assert.deepEqual([f.mode, f.compte, f.complete], ['manuel', 0, false]);
    const cinq = completer(model.international.choicesBySlot).map((id, i) => i < 5 ? id : null);

    model = jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'jour du match');
    const match = model.international.currentManagedFixture;
    let r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, false, 'feuille vide refusée');
    assert.match(r.error, /Feuille 0\/23/);
    assert.deepEqual([...model.international.feuille.lineup, ...model.international.feuille.reserves], [...VIDE_XV, ...VIDE_BANC]);

    // Cinq choix puis « Le staff comble » : les cinq restent à leur place, le staff complète les 18 autres.
    r = poser(jeu, cinq);
    assert.equal(r.ok, true, r.error);
    r = jeu.brut('set_delegation', { key: 'feuille', mode: 'vides' });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.international.feuille.complete, true, 'le staff complète au coup d’envoi');
    r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, true, r.error);
    const entres = jouee(jeu, match.id, nation);
    assert.ok(entres && entres.length > 15 && new Set(entres).size === entres.length, 'XV complet joué');
    assert.deepEqual(entres.slice(0, 5), cinq.slice(0, 5), 'choix du manager gardés à leur place');
  } finally { jeu.fermer(); }
});
