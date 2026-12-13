'use strict';
// Réglage d'arrêt `courrier` de « Continuer » (règle du courrier) : un jour qui apporte du courrier ne se passe pas.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const continuer = require('../native/engine/continuer.cjs');

const jour = extra => ({ today: '2026-09-01', canAdvance: true, matchReady: false, serial: 0, inbox: [], national: [], nationalTitles: {}, pressIds: [], sceneIds: [], fixtures: '', starters: [], injured: [], tired: [], squad: '', window: null, offers: [], courrier: [], boite: [], actualites: [], ...extra });
const avant = jour({ actualites: ['Reprise.'] });
const arrets = (apres, stops) => continuer.arrets(avant, apres, continuer.validate({ fromDate: '2026-09-01', stops }));

test('courrier du club ou actualité du jour : arrêt, seulement avec le réglage', () => {
  const club = jour({ today: '2026-09-02', actualites: ['Reprise.'], boite: [{ id: 'mail-9', sujet: 'Bilan du kiné' }] });
  assert.equal(arrets(club, { courrier: true }).stop.kind, 'message');
  assert.equal(arrets(club, { courrier: true }).stop.detail, 'Bilan du kiné');
  assert.equal(arrets(club, {}).stop, null);
  const actu = jour({ today: '2026-09-02', actualites: ['Reprise.', 'Reprise.'] });
  assert.equal(arrets(actu, { courrier: true }).stop.detail, 'Reprise.');
  assert.equal(arrets(actu, {}).stop, null);
});

test('jour sans courrier : l’avance continue ; « aucun message » ne désactive pas la règle', () => {
  assert.equal(arrets(jour({ today: '2026-09-02', actualites: ['Reprise.'] }), { courrier: true }).stop, null);
  const presse = jour({ today: '2026-09-02', actualites: ['Reprise.'], boite: [{ id: 'mail-9', sujet: 'X' }] });
  assert.equal(arrets(presse, { courrier: true, messages: 'aucun', ignorer: ['message'] }).stop.kind, 'message');
});

test('réglage invalide refusé', () => {
  assert.throws(() => continuer.validate({ fromDate: '2026-09-01', stops: { courrier: 'oui' } }), /invalides/);
});
