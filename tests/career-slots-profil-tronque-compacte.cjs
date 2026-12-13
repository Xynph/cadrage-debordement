'use strict';
// Menu des carrières : un ancien profil de plus de 64 Mio que le compactage de sa copie d'avant import ramène sous le
// plafond, mais dont la fin est tronquée, est refusé comme « illisible », jamais comme « trop volumineux ». Le même
// profil complet, mais impossible à ramener sous le plafond, reste « trop volumineux ». Le disque n'est pas modifié.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

const ILLISIBLE = 'Sauvegarde illisible : la dernière sauvegarde est conservée.';
const VOLUMINEUSE = 'Sauvegarde trop volumineuse : la dernière sauvegarde est conservée.';
const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-profil-tronque-'));
const dir = path.join(temp, 'PrototypeGodot');
const file = path.join(dir, 'donnees.json');
const refus = () => { try { slots.active(dir); return null; } catch (error) { return error.message; } };
let jeu;
try {
  jeu = ouvrir({ dataDir: temp, testVm: true, leanModel: true });
  jeu.call('new_career', { mode: 'world-champ', club: 102 });
  const raw = jeu.bridge.vm.run('JSON.stringify(createSaveDocument())');
  jeu.fermer();
  jeu = null;
  // Ancien profil : copie brute d'avant import, et des préférences qui portent le tout juste au-delà du plafond.
  const legacy = JSON.parse(fs.readFileSync(file, 'utf8'));
  legacy.store['bdt-before-import'] = raw;
  legacy.store.preferences = '';
  legacy.store.preferences = 'p'.repeat(LIMITS.profile + 1024 - Buffer.byteLength(JSON.stringify(legacy)));
  const complet = JSON.stringify(legacy);
  assert.ok(Buffer.byteLength(complet) > LIMITS.profile);

  fs.writeFileSync(file, complet);
  assert.equal(refus(), null, 'profil complet relu après compactage');

  // Fin du fichier perdue (coupure pendant une copie) : le compactage tient sous le plafond, le JSON est coupé.
  fs.writeFileSync(file, complet.slice(0, -2));
  const tronque = fs.readFileSync(file);
  assert.equal(refus(), ILLISIBLE, 'profil tronqué : cause « illisible »');
  assert.ok(tronque.equals(fs.readFileSync(file)), 'profil tronqué inchangé');

  // Sans copie d'avant import à compacter, le même volume reste refusé pour sa taille.
  legacy.store['x'.repeat('bdt-before-import'.length)] = raw;
  delete legacy.store['bdt-before-import'];
  fs.writeFileSync(file, JSON.stringify(legacy));
  assert.equal(refus(), VOLUMINEUSE, 'profil trop gros : cause « trop volumineuse »');
  console.log('Menu des carrières : profil compacté mais tronqué dit illisible, profil trop gros dit trop volumineux.');
} finally {
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
