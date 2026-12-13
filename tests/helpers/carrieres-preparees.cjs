'use strict';
// Carrières préparées une fois par lot pour les suites de la composition « comme FM » (03/12/2026) : leur préparation
// (semaines ou journées jouées avant le premier match, saison entière) coûtait seule plus que le délai de 180 s par
// fichier en CI. `node scripts/preparer-carrieres-feuille.cjs <liste des suites>` (ci/run-shard-suites.sh, avant les
// suites et hors de leur délai) les écrit dans CD_FEUILLE_PREP (défaut <tmp>/rl27-feuille-prep), sous une empreinte
// du moteur et de ces aides : jamais périmées. Une suite qui ne les trouve pas les prépare elle-même, par le même chemin.
// Chaque suite reçoit une COPIE du dossier préparé, chargée par le moteur comme une partie rouverte par le joueur.
//   league-one : club 70 (League One, inscription des joueurs), « Je fais moi-même », jour de son premier match ;
//   fin-saison : club 102, « Je fais moi-même », saison jouée jusqu'à la fin (phase « ended ») ;
//   anciennes  : parties d'avant la composition « comme FM » (tests/helpers/ancienne-partie.cjs), au format de
//                CD_FEUILLE_ANCIENNES : manuel/, durable/, manuel-match/, durable-match/ et leurs .json.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { createHash } = require('node:crypto');

const RACINE = path.join(__dirname, '..', '..');
const SOURCES = ['dist', 'native/engine', 'tests/helpers/carriere-monde.cjs', 'tests/helpers/club-meetings.cjs',
  'tests/helpers/scene-match-talks.cjs', 'tests/helpers/ancienne-partie.cjs', 'tests/helpers/carrieres-preparees.cjs'];
// Suites servies par chaque préparation (scripts/preparer-carrieres-feuille.cjs ne prépare que celles du lot).
const SUITES = {
  'league-one': ['tests/feuille-fm-4.cjs', 'tests/feuille-fm-5.cjs'],
  'fin-saison': ['tests/feuille-fm-8.cjs'],
  anciennes: ['tests/feuille-reprise-ancienne.cjs', 'tests/feuille-reprise-ancienne-2.cjs', 'tests/feuille-reprise-ancienne-3.cjs',
    'tests/feuille-reprise-ancienne-4.cjs'],
};
const CAS_ANCIENS = ['manuel', 'durable', 'manuel-match', 'durable-match'];

function fichiers(rel, out = []) {
  const abs = path.join(RACINE, rel);
  if (!fs.existsSync(abs)) return out;
  if (fs.statSync(abs).isFile()) { out.push(rel); return out; }
  for (const e of fs.readdirSync(abs, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
    if (e.isDirectory()) fichiers(path.join(rel, e.name), out); else out.push(path.join(rel, e.name));
  }
  return out;
}
let empreinteCalculee = null;
function empreinte() {
  if (empreinteCalculee) return empreinteCalculee;
  const h = createHash('sha256');
  for (const s of SOURCES) for (const f of fichiers(s)) { h.update(f.split(path.sep).join('/')); h.update(fs.readFileSync(path.join(RACINE, f))); }
  return (empreinteCalculee = h.digest('hex').slice(0, 16));
}
const base = () => process.env.CD_FEUILLE_PREP || path.join(os.tmpdir(), 'rl27-feuille-prep');
const dossierDe = nom => path.join(base(), nom + '-' + empreinte());

// Préparations : écrites dans `dossier` (vide au départ), par le code de ce dépôt, vraie règle de la composition.
function lancer(args, env = {}) {
  const r = spawnSync(process.execPath, ['--max-old-space-size=4096', ...args], {
    encoding: 'utf8', windowsHide: true, maxBuffer: 1 << 26, env: { ...process.env, CD_HARNAIS_FEUILLE_HISTORIQUE: '0', ...env },
  });
  if (r.status !== 0) throw new Error('préparation en échec : ' + args.join(' ') + '\n' + r.stdout + r.stderr);
  return r.stdout;
}
const PREPARER = {
  'league-one': dossier => lancer([__filename, '--carriere', dossier, 'league-one']),
  'fin-saison': dossier => lancer([__filename, '--carriere', dossier, 'fin-saison']),
  anciennes: dossier => {
    // Une seule carrière menée au jour du match, puis un réglage par cas, chacun dans son propre processus.
    const depart = path.join(dossier, '_depart');
    fs.mkdirSync(depart);
    lancer([path.join(__dirname, 'ancienne-partie.cjs'), RACINE, depart, 'depart']);
    for (const cas of CAS_ANCIENS) {
      fs.cpSync(depart, path.join(dossier, cas), { recursive: true });
      const sortie = lancer([path.join(__dirname, 'ancienne-partie.cjs'), RACINE, path.join(dossier, cas), cas, '--depuis-depart']);
      fs.writeFileSync(path.join(dossier, cas + '.json'), sortie.trim().split('\n').pop() + '\n');
    }
    fs.rmSync(depart, { recursive: true, force: true });
  },
};

// Dossier préparé (créé s'il manque) : écrit à côté puis renommé, jamais lu à moitié écrit.
function preparer(nom) {
  if (!PREPARER[nom]) throw new Error('préparation inconnue : ' + nom);
  const cible = dossierDe(nom);
  if (fs.existsSync(path.join(cible, 'pret.json'))) return cible;
  fs.mkdirSync(base(), { recursive: true });
  const travail = fs.mkdtempSync(cible + '.en-cours-');
  try {
    const t0 = Date.now();
    PREPARER[nom](travail);
    fs.writeFileSync(path.join(travail, 'pret.json'), JSON.stringify({ nom, empreinte: empreinte(), secondes: Math.round((Date.now() - t0) / 1000) }) + '\n');
    try { fs.renameSync(travail, cible); } catch (e) { if (!fs.existsSync(path.join(cible, 'pret.json'))) throw e; }
  } finally { fs.rmSync(travail, { recursive: true, force: true }); }
  return cible;
}

// Copie jetable du dossier préparé (ou d'un de ses sous-dossiers), supprimée à la sortie du processus.
const copies = [];
process.on('exit', () => { for (const c of copies) fs.rmSync(c, { recursive: true, force: true }); });
function copie(nom, sous = '') {
  const source = path.join(preparer(nom), sous);
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-feuille-copie-'));
  copies.push(dossier);
  fs.cpSync(source, dossier, { recursive: true });
  fs.rmSync(path.join(dossier, 'pret.json'), { force: true });
  return dossier;
}

module.exports = { SUITES, CAS_ANCIENS, empreinte, preparer, copie, dossierDe };

// Processus de préparation d'une carrière (node carrieres-preparees.cjs --carriere <dossier> <nom>).
if (require.main === module && process.argv[2] === '--carriere') {
  const assert = require('node:assert/strict');
  const M = require('./carriere-monde.cjs');
  const [dossier, nom] = process.argv.slice(3);
  if (nom === 'league-one') {
    const jeu = M.ouvrir({ testVm: true, leanModel: true, hebdomadaire: true, dataDir: dossier });
    try {
      const model = M.jusquAuMatch(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 70, feuille: 'manuel' })));
      assert.ok(model.next, 'jour du premier match');
      jeu.call('save');
    } finally { jeu.fermer(); }
  } else if (nom === 'fin-saison') {
    // Comme l'ancienne suite (ouverture « simulation » de carriere-monde.cjs : écritures différées, journal, sauvegarde
    // mensuelle, aucune sauvegarde du jeu à chaque semaine) : saison jouée dans la VM sans projection à chaque semaine.
    // La sauvegarde du jeu, seulement mise de côté, est rendue pour l'écriture finale de la carrière.
    const jeu = M.ouvrir({ testVm: true, leanModel: true, hebdomadaire: true, deferredCommits: true, journal: true, savePolicy: 'mois', dataDir: dossier });
    try {
      jeu.bridge.vm.run('globalThis.rl27Sauver=save;save=()=>{}');
      jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, feuille: 'manuel' }));
      for (let semaine = 0; semaine < 48 && jeu.bridge.vm.run('S.phase!=="ended"'); semaine++) jeu.bridge.vm.run('finishRound()');
      assert.equal(jeu.bridge.vm.run('S.phase'), 'ended');
      jeu.bridge.vm.run('save=globalThis.rl27Sauver;delete globalThis.rl27Sauver');
      jeu.call('save');
    } finally { jeu.fermer(); }
  } else throw new Error('carrière inconnue : ' + nom);
}
