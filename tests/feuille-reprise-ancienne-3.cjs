'use strict';
// Composition « comme FM », décisions du 03/12/2026 :
//  A. une partie du joueur d'avant ce réglage passe en « Je fais moi-même » au chargement, sauf délégation permanente de
//     la composition cochée par le joueur (« Le staff fait la composition ») ; la feuille en place ne bouge pas ;
//  B. le maintien « historique » des carrières sans réglage n'est posable que par le harnais de test ;
//  C. preuve sur une VRAIE partie ancienne (code de la base, CD_FEUILLE_BASE=<checkout de la base>), chargée par le
//     vrai chemin du jeu : le moteur lancé comme programme, comme le fait engine_bridge.gd.
// Parties déjà créées (accélère un rejeu) : CD_FEUILLE_ANCIENNES=<dossier> contenant manuel/, durable/ et leurs .json.
// Partie 3/5 (découpe pour le délai CI) ; aides dans helpers/feuille-reprise-commun.cjs.
const { test } = require('node:test');
const { assert, fs, os, path, readline, spawn, spawnSync, RACINE, WORKER, DRAPEAU, temp, moteur, partieAncienne, feuilleDe } = require('./helpers/feuille-reprise-commun.cjs');

// Partie enregistrée en plein match délégué par une version précédente : la composition de ce match (matchLineup) ne
// compte pas ; seule la délégation permanente cochée par le joueur donne « Le staff fait la composition ».
for (const [cas, durable] of [['durable-match', true]]) {
  test(`A/C : partie ancienne enregistrée en plein match délégué, délégation permanente ${durable ? 'cochée → staff' : 'non cochée → manuel'}`, async () => {
    const avant = partieAncienne(cas);
    assert.equal(avant.live, true, 'enregistrée en plein match');
    assert.equal(avant.delegation.matchLineup, true, 'composition de ce match confiée au staff');
    assert.equal(avant.delegation.lineup, durable);
    const [vue] = await moteur(path.join(temp, cas), [['snapshot', {}]]);
    assert.equal(vue.ok, true, vue.error);
    assert.ok(!vue.model.meta.profileError, vue.model.meta.profileError);
    assert.ok(vue.model.live, 'le match reprend');
    assert.equal(vue.model.meta.feuilleMode, durable ? 'staff' : 'manuel');
    assert.equal(vue.model.decisions.delegation.lineup, durable);
  });
}
