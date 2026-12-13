'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

// Simule la taille mesurée sur le fichier réellement écrit, sans créer un profil de 64 Mio.
function profilTropGros(action) {
  const stat = fs.statSync;
  fs.statSync = (file, ...options) => {
    const result = stat(file, ...options);
    if (typeof file === 'string' && /^donnees(?:\.json)?\.tmp-/.test(path.basename(file))) {
      assert.ok(result.isFile() && result.size > 0);
      result.size = LIMITS.profile + 1;
    }
    return result;
  };
  try { return action(); }
  finally { fs.statSync = stat; }
}

test('un profil Monde trop gros préserve la sauvegarde, le secours, le journal et la carrière en mémoire', () => {
  const jeu = ouvrir({ journal: true, savePolicy: 'mois', hebdomadaire: true });
  try {
    const dir = creer(jeu).meta.dataDir;
    jeu.call('save');
    jeu.call('set_tactics', { attack: 'conquete', defense: 'equilibre' });
    const lire = name => fs.readFileSync(path.join(dir, name));
    const noms = ['donnees.json', 'donnees-precedentes.json', 'journal-actions.jsonl'];
    const avant = noms.map(lire);
    assert.ok(jeu.call('snapshot').meta.autosave.pending > 0);
    const carriere = jeu.call('export').meta.exportText;

    const refus = profilTropGros(() => jeu.brut('save'));
    assert.equal(refus.ok, false, 'la sauvegarde surdimensionnée doit être refusée');
    assert.match(refus.error, /^Écriture de sauvegarde impossible : la carrière est trop volumineuse\. La dernière sauvegarde est conservée\.$/);
    assert.equal(refus.model.meta.saveError, true);
    assert.equal(refus.model.meta.edition, 'world-champ');
    assert.deepEqual(noms.map(lire), avant);
    assert.ok(jeu.call('export').meta.exportText === carriere, 'carrière en mémoire intacte');
    assert.ok(!fs.readdirSync(dir).some(name => /\.tmp-|\.rollback-/.test(name)));

    profilTropGros(() => jeu.call('set_tactics', { attack: 'equilibre', defense: 'equilibre' }));
    assert.deepEqual(noms.slice(0, 2).map(lire), avant.slice(0, 2));
    assert.equal(jeu.call('save').meta.saveError, false);
    assert.equal(jeu.call('snapshot').meta.autosave.pending, 0);
    assert.deepEqual(lire('donnees-precedentes.json'), avant[0]);
  } finally { jeu.fermer(); }
});

test('rouvrir un emplacement Monde trop gros conserve le profil, les secours et la carrière rangée', () => {
  const jeu = ouvrir({ journal: true, hebdomadaire: true });
  try {
    const dir = creer(jeu).meta.dataDir;
    jeu.call('save');
    jeu.bridge.close();
    const id = slots.stash(dir);
    const noms = ['donnees.json', 'donnees-precedentes.json', 'journal-actions.jsonl'];
    const emplacement = path.join(dir, 'Carrieres', id);
    const lire = dossier => noms.map(name => fs.readFileSync(path.join(dossier, name)));
    const backup = fs.readFileSync(path.join(emplacement, noms[1]));
    const journal = fs.readFileSync(path.join(emplacement, noms[2]));
    fs.writeFileSync(path.join(dir, noms[1]), backup);
    fs.writeFileSync(path.join(dir, noms[2]), journal);
    const avant = lire(dir);
    const carriere = fs.readFileSync(path.join(emplacement, 'carriere.json'));

    assert.throws(() => profilTropGros(() => slots.restore(dir, id)), /carrière est trop volumineuse/);
    assert.deepEqual(lire(dir), avant);
    assert.deepEqual(fs.readFileSync(path.join(emplacement, 'carriere.json')), carriere);
    assert.ok(!fs.readdirSync(dir).some(name => name.includes('.tmp-')));
    assert.equal(slots.restore(dir, id), id);
    assert.ok(slots.active(dir).club);
  } finally { jeu.fermer(); }
});
