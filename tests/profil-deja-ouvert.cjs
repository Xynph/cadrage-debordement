'use strict';
// Jeu lancé une 2e fois sur le même profil : le moteur refuse avec une phrase claire côté manager,
// sans nom de fichier ni code technique.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');

test('Deuxième lancement : message clair en français', () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-deja-ouvert-'));
  const premier = createBridge({ dataDir: profil, seed: 1, now: 1794315600000 });
  try {
    assert.throws(() => createBridge({ dataDir: profil, seed: 1, now: 1794315600000 }), e => {
      assert.equal(e.message, 'Le jeu est déjà ouvert sur cet ordinateur. Ferme l’autre fenêtre, puis relance-le.');
      assert.doesNotMatch(e.message, /EEXIST|lock|verrou|[A-Z]:[\\/]/i);
      return true;
    });
  } finally { premier.close(); fs.rmSync(profil, { recursive: true, force: true }); }
});
