'use strict';
// Composition « comme FM », décisions du 03/12/2026 :
//  A. une partie du joueur d'avant ce réglage passe en « Je fais moi-même » au chargement, sauf délégation permanente de
//     la composition cochée par le joueur (« Le staff fait la composition ») ; la feuille en place ne bouge pas ;
//  B. le maintien « historique » des carrières sans réglage n'est posable que par le harnais de test ;
//  C. preuve sur une VRAIE partie ancienne (code de la base, CD_FEUILLE_BASE=<checkout de la base>), chargée par le
//     vrai chemin du jeu : le moteur lancé comme programme, comme le fait engine_bridge.gd.
// Parties déjà créées (accélère un rejeu) : CD_FEUILLE_ANCIENNES=<dossier> contenant manuel/, durable/ et leurs .json.
// Partie 2/5 (découpe pour le délai CI) ; aides dans helpers/feuille-reprise-commun.cjs.
const { test } = require('node:test');
const { assert, fs, os, path, readline, spawn, spawnSync, RACINE, WORKER, DRAPEAU, temp, moteur, partieAncienne, feuilleDe } = require('./helpers/feuille-reprise-commun.cjs');

test('A/C : délégation permanente cochée par le joueur → « Le staff fait la composition », feuille intacte au chargement', async () => {
  const avant = partieAncienne('durable');
  assert.equal(avant.delegation.lineup, true);
  const [vue] = await moteur(path.join(temp, 'durable'), [['snapshot', {}]]);
  assert.equal(vue.ok, true, vue.error);
  assert.equal(vue.model.meta.feuilleMode, 'staff');
  assert.equal(vue.model.decisions.delegation.lineup, true);
  assert.deepEqual(feuilleDe(vue.model), avant.feuille, 'le chargement ne recompose pas');
  assert.equal(vue.model.meta.feuille.complete, true);
});
