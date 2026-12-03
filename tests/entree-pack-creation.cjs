'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-entree-pack-'));
const profileDir = path.join(dataDir, 'PrototypeGodot');
const mode = 'world-champ';
const pack = 'temoin-monde-' + 'a'.repeat(64);
const alert = 'Pack de création absent : ' + pack + '. Présentation de base.';

try {
  // Profil sans carrière, laissé par un pack de création désormais absent du disque.
  fs.mkdirSync(profileDir);
  fs.writeFileSync(path.join(profileDir, 'donnees.json'), JSON.stringify({
    protocol: 1, seed: 4242, clock: 1794315600000,
    store: { 'identity-pack-champ-creation': pack },
  }));
  const jeu = ouvrir({ dataDir });
  try {
    const accueil = jeu.call('snapshot');
    assert.equal(accueil.meta.hasCareer, false);
    assert.equal(accueil.meta.champPackCreation, pack);
    assert.ok(accueil.packs.missing.includes(alert), "L'Accueil signale le pack Monde absent");

    const base = jeu.call('pack_select', { scope: 'creation', id: 'base', mode });
    assert.equal(base.meta.champPackCreation, 'base');
    assert.deepEqual(base.packs.missing, []);
    const carriere = jeu.call('new_career', { mode, club: 102 });
    assert.equal(carriere.club.id, 102);
    assert.equal(carriere.meta.database.id, carriere.meta.champDatabase.id);
    assert.deepEqual(carriere.packs.missing, []);
  } finally {
    jeu.fermer();
  }
} finally {
  fs.rmSync(dataDir, { recursive: true, force: true });
}
console.log('Pack de création Monde : alerte à l’Accueil, retour à la base et carrière OK.');
