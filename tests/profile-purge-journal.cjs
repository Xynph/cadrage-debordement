'use strict';
// Nettoyage des anciens modes au démarrage (purgeLegacyCareers, worker.cjs) et journal d'actions : une carrière Monde
// dont le profil garde un ancien secours de développement ne perd jamais une décision confirmée (« Jeu au large ») après
// une coupure, que le nettoyage réécrive le profil, attende un journal en attente ou échoue (disque plein, verrou).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { createHash } = require('node:crypto');
const M = require('./helpers/carriere-monde.cjs');

const racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-purge-journal-'));
const dossier = dir => path.join(dir, 'PrototypeGodot');
const profil = dir => path.join(dossier(dir), 'donnees.json');
const KEY = 'bdt-backup-development';
let copies = 0, jeu = null;
// Copie du disque d'un profil, comme après une coupure brutale (le verrou du processus disparu est retiré).
function copie(source) {
  const dir = path.join(racine, 'copie-' + (++copies));
  fs.cpSync(source, dir, { recursive: true });
  fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true });
  return dir;
}
const ouvrir = (dataDir, options = {}) => M.ouvrir({ dataDir, journal: true, hebdomadaire: true, savePolicy: 'mois', ...options });
const secours = dir => JSON.parse(fs.readFileSync(profil(dir), 'utf8')).store[KEY];
const empreinte = dir => createHash('sha256').update(fs.readFileSync(profil(dir))).digest('hex');
// Pose l'ancien secours dans le profil, sans ouvrir le moteur.
function poserSecours(dir, texte) {
  const saved = JSON.parse(fs.readFileSync(profil(dir), 'utf8'));
  saved.store[KEY] = texte;
  fs.writeFileSync(profil(dir), JSON.stringify(saved));
}
// Journal en attente sur un profil qui porte encore l'ancien secours, comme l'écrivait la version précédente (sans
// nettoyage) : le secours est posé dans le profil du disque, puis l'en-tête du journal est relié à ce profil.
function journalSousSecours(dir, texte) {
  const fichier = path.join(dossier(dir), 'journal-actions.jsonl');
  const [entete, ...reste] = fs.readFileSync(fichier, 'utf8').split('\n');
  assert.equal(JSON.parse(entete).base, empreinte(dir), 'journal en attente lié au profil');
  assert.ok(reste.some(ligne => ligne && JSON.parse(ligne).c === 'set_tactics'), 'décision notée au journal');
  poserSecours(dir, texte);
  fs.writeFileSync(fichier, [JSON.stringify({ journal: 1, base: empreinte(dir) }), ...reste].join('\n'));
}
// Décision confirmée au joueur, notée au journal ; renvoie le disque au moment d'une coupure juste après.
function auLarge(dir, options, panne = null) {
  jeu = panne ? avecPanne(panne, () => ouvrir(dir, options)) : ouvrir(dir, options);
  try {
    const model = jeu.call('snapshot');
    assert.equal(model.meta.recoveryRequired, false, model.meta.profileError);
    assert.equal(jeu.call('set_tactics', { attack: 'large', defense: model.tactics.defense }).tactics.attack, 'large');
    return copie(dir);
  } finally { jeu.fermer(); jeu = null; }
}
// Reprise après la coupure : plan d'attaque retrouvé, et disque au moment d'une nouvelle coupure aussitôt après.
function reprise(dir, message) {
  jeu = ouvrir(dir);
  try {
    const { meta, tactics } = jeu.call('snapshot');
    assert.equal(meta.recoveryRequired, false, meta.profileError);
    assert.equal(tactics.attack, 'large', message);
    assert.deepEqual(fs.readdirSync(dossier(dir)).filter(name => /^journal-(?!actions\.jsonl$)|donnees\.tmp-/.test(name)), [], 'aucun journal écarté ni temporaire');
    return copie(dir);
  } finally { jeu.fermer(); jeu = null; }
}
// Pannes simulées sur l'écriture du profil nettoyé (fichier temporaire donnees.tmp-*), pendant le démarrage seulement.
function avecPanne(panne, action) {
  const write = fs.writeFileSync, rename = fs.renameSync;
  const vise = target => typeof target === 'string' && path.basename(target).startsWith('donnees.tmp-');
  if (panne === 'disque') fs.writeFileSync = (target, ...rest) => { if (vise(target)) throw Object.assign(Error('ENOSPC: no space left on device'), { code: 'ENOSPC' }); return write(target, ...rest); };
  else fs.renameSync = (source, ...rest) => { if (vise(source)) throw Object.assign(Error('EPERM: operation not permitted'), { code: 'EPERM' }); return rename(source, ...rest); };
  try { return action(); } finally { fs.writeFileSync = write; fs.renameSync = rename; }
}

try {
  // Texte d'un secours d'ancien mode, lu d'une sauvegarde figée (aucune carrière d'ancien mode n'est créée).
  const ancien = JSON.stringify(JSON.parse(zlib.gunzipSync(fs.readFileSync(path.join(__dirname, 'fixtures/france-long-career-s6.json.gz')))).checkpoint.save);

  // Carrière Monde sans secours, puis la même avec l'ancien secours posé dans le profil.
  const monde = path.join(racine, 'monde');
  jeu = ouvrir(monde);
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
  jeu.fermer();
  jeu = null;
  const base = copie(monde);
  poserSecours(base, ancien);

  // 1. Le nettoyage réécrit le profil : la décision notée ensuite suit le profil réécrit.
  const A = copie(base);
  const coupeA = auLarge(A);
  assert.equal(secours(coupeA), undefined, 'ancien secours retiré du profil');
  reprise(coupeA, 'décision notée après le nettoyage, reprise après coupure');

  // 2. Journal en attente sur le profil qui porte encore l'ancien secours (version précédente) : le nettoyage
  //    attend, le journal est rejoué, et une nouvelle coupure juste après ne le fait pas perdre.
  const coupeB = auLarge(copie(monde));
  journalSousSecours(coupeB, ancien);
  assert.equal(secours(coupeB), ancien, 'ancien secours encore présent sous le journal en attente');
  const avant = fs.readFileSync(profil(coupeB));
  const coupeB2 = reprise(coupeB, 'journal en attente rejoué');
  assert.ok(avant.equals(fs.readFileSync(profil(coupeB2))), 'profil inchangé tant que le journal attend');
  reprise(coupeB2, 'journal toujours repris après une deuxième coupure');

  // 3. Disque plein ou verrou pendant l'écriture du profil nettoyé : carrière ouverte, profil intact, décision reprise.
  for (const panne of ['disque', 'verrou']) {
    const C = copie(base);
    const original = fs.readFileSync(profil(C));
    const coupeC = auLarge(C, {}, panne);
    assert.ok(original.equals(fs.readFileSync(profil(coupeC))), panne + ' : profil intact');
    reprise(coupeC, panne + ' : décision reprise après coupure');
  }
  console.log('Nettoyage des anciens modes : décision du journal reprise après réécriture, attente et panne du profil.');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
