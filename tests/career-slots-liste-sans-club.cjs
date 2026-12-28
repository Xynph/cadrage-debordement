'use strict';
// Menu des carrières : sans club en mémoire, « list » rend la liste sans modèle. L'interface ne reçoit alors aucun
// nouveau modèle, ne redessine pas l'Accueil et la page « Mes carrières » ne redemande pas la liste en boucle.
// Avec une carrière ouverte, le modèle reste joint comme avant.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const slots = require('../native/engine/career-slots.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-liste-sans-club-'));
const dir = path.join(temp, 'PrototypeGodot');
let jeu = null;
const host = { bridge: null, options: { dataDir: dir }, create: createBridge };
try {
  jeu = ouvrir({ dataDir: temp, testVm: true, leanModel: true });
  host.bridge = jeu.bridge;
  jeu.call('new_career', { mode: 'world-champ', club: 102 });
  let requete = 500;
  const commander = (action, charge = {}) => slots.command({ id: ++requete, payload: { action, ...charge } }, host);

  // Carrière ouverte : modèle joint, club en mémoire.
  const avec = commander('list');
  assert.equal(avec.ok, true, avec.error);
  assert.ok(avec.model?.club, 'modèle de la carrière ouverte joint');
  assert.ok(avec.careerSlots.active, 'carrière en cours listée');

  // « Nouvelle carrière » : la carrière est rangée, le moteur repart sans club.
  const rangement = commander('new');
  assert.equal(rangement.ok, true, rangement.error);
  assert.equal(rangement.model?.club ?? null, null, 'aucun club après le rangement');

  // Accueil (« Nouvelle carrière » puis « ← Accueil ») : la carrière rangée reste proposée à la reprise.
  const propose = slots.proposerReprise(dir, host.bridge.handle({ id: ++requete, command: 'snapshot', payload: {} }));
  const modele = require('../native/engine/model-delta.cjs').materialize(propose).model;
  assert.equal(modele.meta.derniereCarriere?.id, rangement.careerSlots.saved[0].id, 'carrière rangée proposée à la reprise');

  // Sans club : la liste répond sans modèle, plusieurs fois de suite la même.
  for (let fois = 0; fois < 3; fois++) {
    const liste = commander('list');
    assert.equal(liste.ok, true, liste.error);
    assert.equal(liste.model, null, 'liste sans club : aucun modèle joint');
    assert.equal(liste.careerSlots.active, null);
    assert.equal(liste.careerSlots.saved.length, 1, 'carrière rangée listée');
  }
  console.log('Menu des carrières : sans club, la liste répond sans modèle ; avec une carrière ouverte, le modèle reste joint.');
} finally {
  try { host.bridge?.close(); } catch {}
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
