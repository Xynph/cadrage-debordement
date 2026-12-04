'use strict';
// Composition « comme FM », décisions du 03/12/2026 :
//  A. une partie du joueur d'avant ce réglage passe en « Je fais moi-même » au chargement, sauf délégation permanente de
//     la composition cochée par le joueur (« Le staff fait la composition ») ; la feuille en place ne bouge pas ;
//  B. le maintien « historique » des carrières sans réglage n'est posable que par le harnais de test ;
//  C. preuve sur une VRAIE partie ancienne (code de la base, CD_FEUILLE_BASE=<checkout de la base>), chargée par le
//     vrai chemin du jeu : le moteur lancé comme programme, comme le fait engine_bridge.gd.
// Parties déjà créées (accélère un rejeu) : CD_FEUILLE_ANCIENNES=<dossier> contenant manuel/, durable/ et leurs .json.
// Partie 1/5 (découpe pour le délai CI) ; aides dans helpers/feuille-reprise-commun.cjs.
const { test } = require('node:test');
const { assert, fs, os, path, readline, spawn, spawnSync, RACINE, WORKER, DRAPEAU, temp, moteur, partieAncienne, feuilleDe } = require('./helpers/feuille-reprise-commun.cjs');

test('A/C : partie ancienne du joueur → « Je fais moi-même », feuille intacte, jour de match bloqué vers la Composition', async () => {
  const avant = partieAncienne('manuel');
  assert.equal(avant.delegation.lineup, false);
  assert.equal(avant.delegation.matchLineup, true, 'case d’un seul match cochée, pas la délégation permanente');
  assert.equal(avant.feuille.filter(Boolean).length, 22);
  const dossier = path.join(temp, 'manuel');
  const [vue, pause, direct, delegue] = await moteur(dossier, [
    ['snapshot', {}],
    ['advance_until_event', { fromDate: avant.aujourdhui }],
    ['begin_match', {}],
    ['begin_match', { delegated: true, composition: true }],
  ]);
  assert.equal(vue.ok, true, vue.error);
  assert.equal(vue.model.meta.feuilleMode, 'manuel');
  assert.equal(vue.model.decisions.delegation.lineup, false);
  assert.deepEqual(feuilleDe(vue.model), avant.feuille, 'feuille ni vidée ni modifiée');
  assert.deepEqual(vue.model.meta.feuille, { complete: false, compte: 22, requis: 23 });
  assert.equal(pause.ok, true, pause.error);
  assert.equal(pause.model.meta.advanceUntilEvent.stop.kind, 'match');
  assert.match(pause.model.meta.advanceUntilEvent.stop.detail, /Feuille 22\/23/u, 'Continuer s’arrête et mène à la Composition');
  for (const r of [direct, delegue]) {
    assert.equal(r.ok, false, 'coup d’envoi refusé');
    assert.match(r.error, /Complète la feuille\./u);
  }
  // La partie reste lisible et garde son réglage au chargement suivant.
  const [relue] = await moteur(dossier, [['snapshot', {}]]);
  assert.equal(relue.ok, true, relue.error);
  assert.ok(!relue.model.meta.profileError, relue.model.meta.profileError);
  assert.equal(relue.model.meta.feuilleMode, 'manuel');
  assert.deepEqual(feuilleDe(relue.model), avant.feuille);
});
