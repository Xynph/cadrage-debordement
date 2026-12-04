'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createStore } = require('../native/engine/profile-safety.cjs');

test('des marqueurs Monde discordants ouvrent la récupération et conservent chaque copie', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  let reprise;
  try {
    const dir = jeu.call('new_career', { mode: 'world-champ', club: 102 }).meta.dataDir;
    const principal = path.join(dir, 'donnees.json');
    const precedent = path.join(dir, 'donnees-precedentes.json');
    jeu.bridge.close();
    const profil = JSON.parse(fs.readFileSync(principal));
    const sain = profil.store['bdt-v1'];
    const etat = JSON.parse(sain);
    etat.commonDatabase.version++;
    profil.store['bdt-v1'] = JSON.stringify(etat);
    profil.store['bdt-backup-v1'] = sain;
    const brut = Buffer.from(JSON.stringify(profil));
    fs.writeFileSync(principal, brut);
    fs.writeFileSync(precedent, brut);
    const copies = createStore(dir);
    const copie = copies.checkpoint({ profile: brut, text: JSON.stringify({ state: etat }),
      reason: 'import', club: etat.clubs[etat.club].name, season: etat.season, round: etat.round });

    reprise = ouvrir({ dataDir: jeu.dataDir, hebdomadaire: true });
    const { meta } = reprise.call('snapshot');
    assert.equal(meta.recoveryRequired, true, 'le démarrage doit proposer de récupérer la carrière Monde');
    assert.match(meta.profileError, /illisible/i);
    assert.equal(meta.legacyPurgeNotice, '');
    assert.ok(brut.equals(fs.readFileSync(principal)), 'profil et sauvegarde interne conservés');
    assert.ok(brut.equals(fs.readFileSync(precedent)), 'profil précédent conservé');
    assert.equal(copies.load(copie.id).id, copie.id, 'copie de sécurité intacte');

    // Avec une carrière active saine, le nettoyage examine aussi les secours indépendamment.
    reprise.fermer();
    profil.store['bdt-backup-v1'] = profil.store['bdt-v1'];
    profil.store['bdt-v1'] = sain;
    const retabli = Buffer.from(JSON.stringify(profil));
    fs.writeFileSync(principal, retabli);
    reprise = ouvrir({ dataDir: jeu.dataDir, hebdomadaire: true });
    assert.equal(reprise.call('snapshot').meta.edition, 'world-champ');
    assert.ok(retabli.equals(fs.readFileSync(principal)));
    assert.ok(brut.equals(fs.readFileSync(precedent)));
    assert.equal(copies.load(copie.id).id, copie.id);
  } finally {
    try { reprise?.fermer(); } finally { jeu.fermer(); }
  }
});
