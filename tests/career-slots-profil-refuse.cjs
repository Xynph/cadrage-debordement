'use strict';
// Menu des carrières : un profil refusé (plus de 64 Mio, rien à compacter) n'empêche pas de lister les carrières
// rangées ; le profil reste tel quel et le refus est dit au joueur.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-menu-refuse-'));
const dir = path.join(temp, 'PrototypeGodot');
const file = path.join(dir, 'donnees.json');
let jeu;
try {
  jeu = ouvrir({ dataDir: temp, testVm: true, leanModel: true });
  jeu.call('new_career', { mode: 'world-champ', club: 102 });
  jeu.fermer();
  jeu = null;
  const id = slots.stash(dir);
  assert.ok(id, 'carrière Monde rangée');
  // Profil sans carrière ouverte, porté au-delà du plafond par des espaces JSON valides.
  fs.appendFileSync(file, ' '.repeat(LIMITS.profile + 1 - fs.statSync(file).size));
  const before = fs.readFileSync(file);
  assert.ok(before.length > LIMITS.profile);
  const host = { options: { dataDir: dir }, bridge: { handle: () => ({ ok: true, model: {} }) } };
  const reply = slots.command({ id: 1, payload: { action: 'list' } }, host);
  // Décision du directeur (04/12, option A) : la liste répond sans erreur, sans carrière en cours ; le refus du
  // profil n'est dit qu'à « Ouvrir » ou « Nouvelle carrière » (tests/career-slots-profil-refuse-liste.cjs).
  assert.equal(reply.ok, true, reply.error);
  assert.equal(reply.careerSlots.active, null, 'aucune carrière en cours sur un profil refusé');
  assert.deepEqual(reply.careerSlots.saved.map(slot => slot.id), [id], 'la carrière rangée reste listée');
  assert.ok(before.equals(fs.readFileSync(file)), 'profil refusé inchangé');
  assert.ok(fs.existsSync(path.join(dir, 'Carrieres', id, 'carriere.json')), 'emplacement rangé conservé');
  console.log('Menu des carrières : profil refusé, carrière rangée toujours listée.');
} finally {
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
