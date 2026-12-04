'use strict';
// Nettoyage des anciens modes (purgeLegacyCareers, worker.cjs) lors d'un démarrage sans journal (CD_JOURNAL=0) : une
// décision confirmée (« Jeu au large ») encore en attente dans le journal, sur un profil qui garde un ancien secours de
// développement, est toujours reprise au démarrage normal suivant. Le profil n'est pas réécrit tant que le journal attend.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');

const racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-purge-sans-journal-'));
const dossier = dir => path.join(dir, 'PrototypeGodot');
const profil = dir => path.join(dossier(dir), 'donnees.json');
const KEY = 'bdt-backup-development';
let jeu = null;
// Copie du disque, comme après une coupure brutale (le verrou du processus disparu est retiré).
function coupure(source, nom) {
  const dir = path.join(racine, nom);
  fs.cpSync(source, dir, { recursive: true });
  fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true });
  return dir;
}
const ouvrir = (dataDir, options = {}) => M.ouvrir({ dataDir, journal: true, hebdomadaire: true, savePolicy: 'mois', ...options });

try {
  // Ancienne carrière d'essai, seulement pour obtenir le texte d'un secours d'ancien mode (même source que profile-purge-journal).
  jeu = ouvrir(path.join(racine, 'ancien'), { legacyModes: true, testVm: true });
  jeu.call('new_career', { mode: 'common', club: 0 });
  const ancien = jeu.bridge.vm.run('JSON.stringify(S)');
  jeu.fermer();
  jeu = null;

  const base = path.join(racine, 'base');
  jeu = ouvrir(base);
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
  jeu.fermer();
  jeu = null;
  const saved = JSON.parse(fs.readFileSync(profil(base), 'utf8'));
  saved.store[KEY] = ancien;
  fs.writeFileSync(profil(base), JSON.stringify(saved));

  // Décision notée au journal sur le profil qui porte encore l'ancien secours (version précédente), puis coupure.
  jeu = ouvrir(base, { legacyModes: true });
  const model = jeu.call('snapshot');
  assert.equal(model.meta.recoveryRequired, false, model.meta.profileError);
  assert.equal(jeu.call('set_tactics', { attack: 'large', defense: model.tactics.defense }).tactics.attack, 'large');
  const A = coupure(base, 'coupe');
  jeu.fermer();
  jeu = null;

  // Démarrage sans journal (CD_JOURNAL=0), sans aucune décision : le profil sous le journal en attente reste intact.
  const avant = fs.readFileSync(profil(A));
  jeu = ouvrir(A, { journal: false });
  assert.equal(jeu.call('snapshot').meta.recoveryRequired, false);
  jeu.fermer();
  jeu = null;
  const B = coupure(A, 'sans-journal');
  assert.ok(avant.equals(fs.readFileSync(profil(B))), 'profil inchangé tant que le journal attend');

  // Démarrage normal suivant : la décision du journal est reprise.
  jeu = ouvrir(B);
  const { meta, tactics } = jeu.call('snapshot');
  assert.equal(meta.recoveryRequired, false, meta.profileError);
  assert.equal(tactics.attack, 'large', 'décision du journal reprise après un démarrage sans journal');
  assert.deepEqual(fs.readdirSync(dossier(B)).filter(name => /^journal-(?!actions\.jsonl$)/.test(name)), [], 'aucun journal écarté');
  console.log('Nettoyage des anciens modes : démarrage sans journal, décision en attente reprise ensuite.');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
