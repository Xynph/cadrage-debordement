'use strict';
// Audit du 28/12/2026 (match P3 et P4) : diriger son match sans rien toucher ne coûte rien face au même match confié au
// staff, ni face à la même équipe tenue par l'ordinateur ; le premier match de la carrière n'est pas une déroute une fois
// sur deux. Matchs appariés (même feuille, même coup d'envoi, mêmes graines) : seul change qui mène.
// Bornes larges (environ 3 écarts types à cette taille) : un vrai handicap de 8 points, celui de l'audit, les franchit.
// Mesure large et par club : scripts/mesure-direct-passif.cjs, docs/direct-passif-20261229.md.
const assert = require('node:assert/strict');
const { mesurer, bilan } = require('../scripts/mesure-direct-passif.cjs');

const ECART_MAX = 6, DEROUTES_MAX = .35;
const r = bilan(mesurer({ club: 102, graine: 4242, journee: 1, coups: 4, reprises: 30 }));
const texte = JSON.stringify(r);
assert.equal(r.passif.matchs, 120);
assert.ok(r.delegue.apparie < ECART_MAX, 'diriger sans intervenir coûte trop face au staff : ' + texte);
assert.ok(r.ia.apparie < ECART_MAX, 'le manager passif est handicapé face à la même équipe tenue par l’ordinateur : ' + texte);
assert.ok(r.passif.deroutes < DEROUTES_MAX, 'premier match : trop de déroutes : ' + texte);
console.log(`PASS premier match, ${r.passif.matchs} fois : déléguer ${r.delegue.apparie.toFixed(1)}, ordinateur ${r.ia.apparie.toFixed(1)} point face à « je dirige » passif ; déroutes ${(100 * r.passif.deroutes).toFixed(0)} %`);
