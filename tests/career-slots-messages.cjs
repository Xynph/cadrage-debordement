'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

test('les deux refus de changement de carrière Monde ont le texte du directeur : un seul deux-points, sans « Carrières : »', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  const host = { bridge: jeu.bridge, options: { dataDir: jeu.dataDir }, create: createBridge };
  let requete = 100;
  const commander = (action, id) => slots.command({ id: ++requete, payload: { action, id } }, host);
  const stat = fs.statSync;
  let tropGros = '';
  try {
    creer(jeu);
    fs.statSync = (file, ...options) => {
      const result = stat(file, ...options);
      if (tropGros && path.basename(String(file)).startsWith(tropGros)) result.size = LIMITS.profile + 1;
      return result;
    };

    tropGros = 'donnees.tmp-';
    const changement = commander('new');
    assert.equal(changement.ok, false);

    tropGros = '';
    const rangement = commander('new');
    assert.equal(rangement.ok, true, rangement.error);
    const id = rangement.careerSlots.saved[0].id;

    tropGros = 'donnees.json.tmp-';
    const reouverture = commander('open', id);
    assert.equal(reouverture.ok, false);
    assert.equal(reouverture.careerSlots.saved[0].id, id);
    const erreur = 'Écriture de sauvegarde impossible : la carrière est trop volumineuse. La dernière sauvegarde est conservée.';
    assert.deepEqual([changement.error, reouverture.error], [
      'Changement de carrière impossible : la carrière est trop volumineuse. La dernière sauvegarde est conservée.', // texte du directeur, 04/12
      erreur,
    ]);
  } finally {
    fs.statSync = stat;
    try { host.bridge.close(); } finally { jeu.fermer(); }
  }
});
