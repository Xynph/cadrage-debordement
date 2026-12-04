'use strict';
// Menu des carrières : refus du rangement de la carrière ouverte (profil trop volumineux) et refus d'enregistrer
// avant de changer de carrière pour une autre cause que la taille. Textes lus par le joueur.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

const VOLUMINEUSE = 'Écriture de sauvegarde impossible : la carrière est trop volumineuse. La dernière sauvegarde est conservée.';

test('réouverture d’une carrière rangée trop volumineuse alors qu’une autre carrière est ouverte : message complet', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  const host = { bridge: jeu.bridge, options: { dataDir: jeu.dataDir }, create: createBridge };
  let requete = 200;
  const commander = (action, id) => slots.command({ id: ++requete, payload: { action, id } }, host);
  const stat = fs.statSync;
  let tropGros = '';
  try {
    creer(jeu);
    const rangement = commander('new');
    assert.equal(rangement.ok, true, rangement.error);
    const id = rangement.careerSlots.saved[0].id;
    const seconde = host.bridge.handle({ id: ++requete, command: 'new_career', payload: { mode: 'world-champ', club: 103 } });
    assert.equal(seconde.ok, true, seconde.error);
    fs.statSync = (file, ...options) => {
      const result = stat(file, ...options);
      if (tropGros && path.basename(String(file)).startsWith(tropGros)) result.size = LIMITS.profile + 1;
      return result;
    };
    tropGros = 'donnees.json.tmp-'; // écriture du profil par le rangement de la carrière ouverte
    const reouverture = commander('open', id);
    assert.equal(reouverture.ok, false);
    assert.equal(reouverture.error, VOLUMINEUSE);
    tropGros = '';
    // Rangement annulé : la carrière ouverte n'est pas dédoublée dans les carrières rangées.
    const ranges = fs.readdirSync(path.join(jeu.dataDir, 'PrototypeGodot', 'Carrieres')).filter(nom => !nom.startsWith('.'));
    assert.deepEqual(ranges, [id], 'seule la carrière rangée au départ reste dans Carrieres');
  } finally {
    fs.statSync = stat;
    try { host.bridge.close(); } finally { jeu.fermer(); }
  }
});

test('refus avant de changer de carrière : la vraie cause est gardée, « trop volumineuse » seulement pour la taille', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    creer(jeu);
    const refus = cause => {
      const host = { options: { dataDir: jeu.dataDir }, bridge: { handle: ({ command }) => command === 'save' ? { ok: false, error: cause } : { ok: true, model: {} } } };
      const reponse = slots.command({ id: 1, payload: { action: 'new' } }, host);
      assert.equal(reponse.ok, false);
      return reponse.error;
    };
    assert.equal(refus(VOLUMINEUSE), 'Changement de carrière impossible : la carrière est trop volumineuse. La dernière sauvegarde est conservée.');
    assert.equal(refus('Écriture de sauvegarde impossible : disque plein.'), 'Changement de carrière impossible : disque plein.');
    assert.equal(refus('Écriture de sauvegarde impossible : accès refusé'), 'Changement de carrière impossible : accès refusé.');
    assert.equal(refus('erreur de disque'), 'Changement de carrière impossible : erreur de disque.');
    assert.equal(refus(''), 'Changement de carrière impossible : erreur inconnue.');
    for (const texte of [refus('disque plein.'), refus('erreur de disque')]) {
      assert.doesNotMatch(texte, /Carrières|volumineuse|\.\./);
      assert.equal(texte.split(' : ').length, 2, 'un seul deux-points : ' + texte);
    }
  } finally { jeu.fermer(); }
});
