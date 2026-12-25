'use strict';
// Répartition complète et déterministe : toutes les suites sont conservées.
// Poids de planification (secondes) : ci/suite-weights.json, recalculé par
// ci/suite-weights.cjs à partir des CD_CPU_PROFILE wall_s de runs GitHub verts
// (médiane + 15 %). Section « js » pour les shards « Suites i/N », section « godot »
// pour les jobs Godot (suites qui pilotent le SDK via CD_GODOT_EXE/CD_GODOT_EXECUTABLE).
// Le pic simulé ne constitue pas une mesure de gain réel ; reprofiler régulièrement.
const fs = require('node:fs');
const path = require('node:path');
const { legacySuites } = require('./legacy-modes.cjs');
const { GROUPES: GROUPES_GODOT } = require('../tests/helpers/carrieres-godot.cjs');
const { SHARD_COUNT, LOTS_ALLEGES, GODOT_SHARD_COUNT, GODOT_SHARD_COUNT_COMPLET, GODOT_GARDE_COUNT, PHYSICAL_CORES, EXCLUSIVE_CAP, EXCLUSIVE_WEIGHT, RAPIDE_MAX_S, RAPIDE_GODOT_MAX_S, MOBILITE_PREPARATION_S, SUITES_DOUBLES } = require('./ci-jobs.cjs');

const PROFILE = JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights.json'), 'utf8'));
// Mesures locales du 03/12/2026, utilisées pour équilibrer les lots. Le profil
// GitHub reste la référence pour les délais et la sélection du mode rapide.
const plusGrand = (base, mesures) => Object.fromEntries([...new Set([...Object.keys(base), ...Object.keys(mesures)])]
  .map(f => [f, Math.max(base[f] ?? 0, mesures[f] ?? 0)]));
const WEIGHTS_SECONDS = Object.freeze(plusGrand({
  ...PROFILE.js.weights,
  'tests/career-final-fixes.cjs': 98,
  // Horloge du direct répartie en deux : 40 s estimées pour la première ; la seconde (prolongations) mesurée en CI
  // à 150, 176 et 181 s le 03/12/2026.
  'tests/career-final-fixes-clock.cjs': 40,
  'tests/career-final-fixes-clock-2.cjs': 175,
  // Archive des duels répartie en deux (suite entière : 156 à 176 s en CI ; parts estimées).
  'tests/confrontations-sauvegarde-monde.cjs': 115,
  'tests/confrontations-sauvegarde-monde-2.cjs': 60,
  // Suite des copies de sécurité répartie en trois (mesures locales par fichier : 71, 49 et 53 s).
  'tests/profile-safety-worker.cjs': 72,
  'tests/profile-safety-worker-2.cjs': 50,
  'tests/profile-safety-worker-3.cjs': 54,
  // Remesure du 05/12/2026 (ci/suite-weights-planification.json) : le plus grand des deux poids. Planification seule :
  // les limites des suites (2 × poids de ci/suite-weights.json) et le mode rapide lisent toujours PROFILE.js.weights.
}, JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights-planification.json'), 'utf8')).weights));
// Carrières préparées avant les suites d'un lot (scripts/preparer-carrieres-feuille.cjs, hors délai des suites) : une par
// groupe de tests/helpers/carrieres-preparees.cjs présent dans le lot. Mesures des batteries de main du 04-05/12/2026
// (médiane +15 %) : league-one 165 s, fin-saison 334 s, anciennes 138 s. Comme la sauvegarde de mobilité, la préparation
// passe avant les suites : elle compte pour 2 × sa durée, et les suites d'un groupe restent dans un seul lot (une seule
// préparation au lieu d'une par lot qui en accueille une).
const PREPARATION_S = Object.freeze({ 'league-one': 190, 'fin-saison': 384, anciennes: 159 });
const PREPARATION_DEFAUT_S = 384;
const GODOT_WEIGHTS_SECONDS = Object.freeze({
  ...PROFILE.godot.weights,
  // Mesures locales de bout en bout du 03/12/2026 : 140 à 152 s pour le direct, 86 à 98 s pour le Bureau
  // (limite de chaque suite : 300 s).
  'tests/godot-career-final-fixes.cjs': 152,
  'tests/godot-career-final-fixes-office.cjs': 98,
  'tests/godot-entity-navigation.cjs': 43,
  'tests/godot-match-2d-seul.cjs': 150,
  'tests/godot-match-temps-forts.cjs': 642, // Dans le jeu, machine chargée.
  'tests/godot-boutons-fermes.cjs': 2, // Composant seul, sans carrière : 0 à 1 s mesurées le 23/12/2026.
  // Mesures des jobs Godot de main du 17/12/2026 (ci/suite-weights-planification.json, section godot) : 94 suites sans poids
  // comptaient 30 s ; le lot 7/10 atteignait 90 min. Planification seule (limites et mode rapide : ci/suite-weights.json).
  ...JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights-planification.json'), 'utf8')).godot.weights,
});
// Une suite Godot inconnue démarre au moins un moteur : poids par défaut plus élevé.
// DEFAULT_WEIGHT (1 s) ne sert plus qu'au mode rapide (une suite nouvelle y reste) ; la RÉPARTITION des lots compte une
// suite JS sans poids pour PLANIF_DEFAUT_S (21/12/2026) : le plus lourd des poids admis en mode rapide, au lieu de 1 s qui
// entassait les suites nouvelles dans un même lot (#1972 : lot 13 à 36,8 min de suites pour 7 min de médiane).
const DEFAULT_WEIGHT = 1;
const PLANIF_DEFAUT_S = RAPIDE_MAX_S;
const GODOT_DEFAULT_WEIGHT = 30;
const MAX_SHARDS = 64;
const GODOT_SDK = /\bprocess\.env\.CD_GODOT_EXE(?:CUTABLE)?\b/;

const lexical = (a, b) => a < b ? -1 : a > b ? 1 : 0;
function testsDir() { return path.resolve(__dirname, '..', 'tests'); }
// Toutes les suites présentes dans tests/, y compris celles qui portent CD_MODES_HERITES.
function testFilesOnDisk() {
  return fs.readdirSync(testsDir(), { withFileTypes: true })
    .filter(e => e.isFile() && e.name.endsWith('.cjs') && e.name !== 'harness.cjs')
    .map(e => 'tests/' + e.name).sort(lexical);
}
// Suites exclues de toute exécution : mode Monde uniquement (décision de Léo, 13/11/2026). Une suite qui porte
// CD_MODES_HERITES, ou qui charge un module de tests qui le porte, tourne dans un ancien mode de carrière.
function legacyTestFiles() {
  const legacy = legacySuites();
  return testFilesOnDisk().filter(f => legacy.has(f));
}
// Suites exécutées par la CI : toutes celles de tests/ sauf les suites à ancien mode de carrière.
function allTestFiles() {
  const legacy = legacySuites();
  return testFilesOnDisk().filter(f => !legacy.has(f));
}
// Suites qui lancent réellement le moteur : leur source lit process.env.CD_GODOT_EXE ou
// process.env.CD_GODOT_EXECUTABLE. Les autres tests/godot-*.cjs (manifestes, effectifs, imports)
// sont du JavaScript pur et restent couverts par les shards « Suites ».
function godotTestFiles(files = allTestFiles(), read = f => fs.readFileSync(path.join(testsDir(), path.basename(f)), 'utf8')) {
  return files.filter(f => GODOT_SDK.test(read(f))).sort(lexical);
}
// Garde Godot (accord de Léo via le directeur, 01/12/2026) : ci/godot-garde.txt, sections [minimale] puis [elargie]
// (l'élargie s'ajoute à la minimale). Toute anomalie lève une erreur : une suite renommée, retirée, sans pilotage du
// SDK ou à ancien mode de carrière rend le job rouge, jamais une liste vide ou tronquée qui passerait au vert.
const GARDE_FILE = path.join(__dirname, 'godot-garde.txt');
function parseGarde(text) {
  const sections = { minimale: [], elargie: [] };
  let current = null;
  text.split(/\r?\n/).forEach((raw, i) => {
    const line = raw.replace(/#.*/, '').trim();
    if (!line) return;
    const header = /^\[(minimale|elargie)\]$/.exec(line);
    if (header) { current = header[1]; return; }
    if (!current) throw Error('ci/godot-garde.txt ligne ' + (i + 1) + ' : suite avant toute section [minimale] / [elargie]');
    if (!/^tests\/godot-[A-Za-z0-9._-]+\.cjs$/.test(line)) throw Error('ci/godot-garde.txt ligne ' + (i + 1) + ' : chemin de suite invalide : ' + line);
    sections[current].push(line);
  });
  return sections;
}
// level : 'minimale' (PR) ou 'elargie' (push de main : minimale + élargie).
function gardeSuites(level = 'elargie', files = allTestFiles(), text = fs.readFileSync(GARDE_FILE, 'utf8'),
  read = f => fs.readFileSync(path.join(testsDir(), path.basename(f)), 'utf8')) {
  if (level !== 'minimale' && level !== 'elargie') throw Error('Niveau de garde inconnu : ' + level);
  const sections = parseGarde(text);
  if (sections.minimale.length === 0) throw Error('ci/godot-garde.txt : section [minimale] vide');
  const wanted = level === 'minimale' ? sections.minimale : [...sections.minimale, ...sections.elargie];
  if (new Set(wanted).size !== wanted.length) throw Error('ci/godot-garde.txt : suite dupliquée');
  const legacy = legacySuites();
  const sdk = new Set(godotTestFiles(files, read));
  for (const f of wanted) {
    if (legacy.has(f)) throw Error('Suite de garde Godot à ancien mode de carrière (CD_MODES_HERITES) : ' + f);
    if (!files.includes(f)) throw Error('Suite de garde Godot absente de tests/ : ' + f);
    if (!sdk.has(f)) throw Error('Suite de garde Godot qui ne pilote pas le SDK (process.env.CD_GODOT_EXE) : ' + f);
  }
  return wanted.slice().sort(lexical);
}
function shardCount(value) {
  const text = String(value);
  if (!/^[1-9][0-9]*$/.test(text) || Number(text) > MAX_SHARDS) throw Error('Nombre de shards invalide : ' + text);
  return Number(text);
}
// Glouton LPT : suites triées par poids décroissant, chacune au shard le moins chargé
// (égalité : le moins de suites, puis le plus petit indice). Moins de suites que de
// shards : les derniers shards restent vides (couvertures ciblées web/native-art/godot-ui).
function planShards(files, weights = WEIGHTS_SECONDS, count = SHARD_COUNT, fallback = DEFAULT_WEIGHT, initial = []) {
  count = shardCount(count);
  if (!Array.isArray(files) || files.length === 0) throw Error('Liste des suites absente');
  if (files.some(f => typeof f !== 'string' ||
      !/^tests\/[A-Za-z0-9._-]+\.cjs$/.test(f) || f === 'tests/harness.cjs'))
    throw Error('Chemin de suite invalide');
  if (new Set(files).size !== files.length) throw Error('Suite dupliquée');
  const weight = f => {
    const value = Object.prototype.hasOwnProperty.call(weights, f) ? weights[f] : fallback;
    if (!Number.isFinite(value) || value < 1) throw Error('Poids invalide : ' + f);
    return value;
  };
  const ordered = files.slice().sort((a, b) => weight(b) - weight(a) || lexical(a, b));
  const shards = Array.from({ length: count }, (_, i) => ({ weight: initial[i] || 0, files: [] }));
  for (const file of ordered) {
    let target = 0;
    for (let i = 1; i < shards.length; i++) {
      if (shards[i].weight < shards[target].weight ||
          (shards[i].weight === shards[target].weight &&
           shards[i].files.length < shards[target].files.length)) target = i;
    }
    shards[target].files.push(file);
    shards[target].weight += weight(file);
  }
  return shards.map(g => g.files.sort(lexical));
}
// Batterie complète Godot (25/12/2026) : les suites qui partagent une carrière préparée une fois par lot
// (tests/helpers/carrieres-godot.cjs, ci/run-godot-suites.sh) vont de préférence dans le même lot. Même glouton : chaque suite va au
// lot le moins chargé une fois comptée la préparation que ce lot n'aurait pas encore. Poids des suites : sans la préparation.
const PREPARATIONS_GODOT_S = Object.freeze(JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights-planification.json'), 'utf8')).godot.preparations);
const groupeGodot = f => Object.keys(GROUPES_GODOT).find(g => GROUPES_GODOT[g].suites.includes(f));
const poidsGodot = f => GODOT_WEIGHTS_SECONDS[f] ?? GODOT_DEFAULT_WEIGHT;
function chargeGodot(suites) {
  const groupes = [...new Set(suites.map(groupeGodot).filter(Boolean))];
  return suites.reduce((s, f) => s + poidsGodot(f), 0) + groupes.reduce((s, g) => s + PREPARATIONS_GODOT_S[g], 0);
}
function planGodotComplet(suites, count) {
  const lots = Array.from({ length: shardCount(count) }, () => ({ charge: 0, files: [], groupes: new Set() }));
  // Les groupes d'abord (le plus lourd en tête), puis le reste par poids décroissant pour combler les écarts.
  const total = {};
  for (const f of suites) { const g = groupeGodot(f); if (g) total[g] = (total[g] || 0) + poidsGodot(f); }
  const ordre = suites.slice().sort((a, b) => (total[groupeGodot(b)] || 0) - (total[groupeGodot(a)] || 0) || poidsGodot(b) - poidsGodot(a) || lexical(a, b));
  const plafond = chargeGodot(suites) / count;
  for (const f of ordre) {
    const g = groupeGodot(f), p = poidsGodot(f);
    const cout = l => l.charge + p + (g && !l.groupes.has(g) ? PREPARATIONS_GODOT_S[g] : 0);
    // Un lot qui a déjà la carrière, tant qu'il reste sous la charge moyenne ; sinon le lot le moins chargé.
    const dejaPrets = lots.filter(l => g && l.groupes.has(g) && cout(l) <= plafond);
    const cible = (dejaPrets.length ? dejaPrets : lots).reduce((m, l) => cout(l) < cout(m) || (cout(l) === cout(m) && l.files.length < m.files.length) ? l : m);
    cible.charge = cout(cible); cible.files.push(f); if (g) cible.groupes.add(g);
  }
  return lots.map(l => l.files.sort(lexical));
}
function planLoads(groups, weights = WEIGHTS_SECONDS, fallback = DEFAULT_WEIGHT) {
  return groups.map(g => g.reduce((sum, f) =>
    sum + (Object.prototype.hasOwnProperty.call(weights, f) ? weights[f] : fallback), 0));
}

// Mode rapide (CD_RAPIDE=1) : suites courtes (poids ≤ RAPIDE_MAX_S) et suites modifiées par la PR
// (CD_RAPIDE_TESTS, chemins séparés par des espaces), quel que soit leur poids. Une suite inconnue des poids
// (nouvelle) garde le poids par défaut : courte côté JS, 30 s côté Godot, donc conservée.
function rapideOptions(env = process.env) {
  if (env.CD_RAPIDE !== '1') return null;
  return { modifiees: new Set(String(env.CD_RAPIDE_TESTS || '').split(/\s+/).filter(Boolean)) };
}
function rapideSuites(suites, weights = PROFILE.js.weights, fallback = DEFAULT_WEIGHT, modifiees = new Set(), max = RAPIDE_MAX_S) {
  return suites.filter(f => modifiees.has(f) ||
    (Object.prototype.hasOwnProperty.call(weights, f) ? weights[f] : fallback) <= max);
}
// Suites de mobilité (ci/mobilite-suites.txt) qui lisent la sauvegarde : dans le DERNIER lot, qui seul génère la sauvegarde de fin de
// saison. La génération bloque les deux cœurs avant les suites : elle compte pour 2 × MOBILITE_PREPARATION_S.
const mobiliteSuites = () => fs.readFileSync(path.join(__dirname, 'mobilite-suites.txt'), 'utf8').split(/\r?\n/).filter(Boolean);
// Groupes de carrières préparées présents parmi `suites` : { files, charge } (charge = 2 × préparation + poids).
function preparations(suites) {
  const { SUITES } = require('../tests/helpers/carrieres-preparees.cjs');
  return Object.entries(SUITES)
    .map(([nom, liste]) => ({ nom, files: liste.filter(f => suites.includes(f)).sort(lexical) }))
    .filter(g => g.files.length)
    .map(g => ({ ...g, charge: 2 * (PREPARATION_S[g.nom] ?? PREPARATION_DEFAUT_S) + planLoads([g.files], WEIGHTS_SECONDS, PLANIF_DEFAUT_S)[0] }))
    .sort((a, b) => b.charge - a.charge || lexical(a.nom, b.nom));
}
// Seules les suites qui lisent la sauvegarde de fin de saison (tests/helpers/sauvegarde-mobilite.cjs) la font générer
// (étape « Générer la sauvegarde de fin de saison » de tests.yml) : elles restent ensemble dans le dernier lot. Les autres
// suites de ci/mobilite-suites.txt (selection-retour-club-*) ne lisent que le cache des fins de saison du retour en club,
// restauré par tout lot qui en héberge une (clé = générateur seul) : depuis le 21/12/2026 elles sont réparties comme les
// autres suites. Groupées, elles faisaient du dernier lot le plus long d'une PR en mode rapide (13,7 min contre 9 min).
const SAUVEGARDE_MOBILITE = /helpers\/sauvegarde-mobilite/;
const litSauvegarde = f => { try { return SAUVEGARDE_MOBILITE.test(fs.readFileSync(path.join(testsDir(), path.basename(f)), 'utf8')); } catch { return true; } };
function planJs(suites, count) {
  count = shardCount(count);
  const mob = mobiliteSuites().filter(f => suites.includes(f) && litSauvegarde(f));
  if (mob.length && mob.length === suites.length) return planShards(suites, WEIGHTS_SECONDS, count, PLANIF_DEFAUT_S);
  const groupes = preparations(suites.filter(f => !mob.includes(f)));
  const groupees = new Set(groupes.flatMap(g => g.files));
  const autres = suites.filter(f => !mob.includes(f) && !groupees.has(f));
  const initial = Array(count).fill(0);
  const fixes = Array.from({ length: count }, () => []);
  if (mob.length) {
    initial[count - 1] = 2 * MOBILITE_PREPARATION_S + planLoads([mob], WEIGHTS_SECONDS, PLANIF_DEFAUT_S)[0];
    fixes[count - 1].push(...mob);
  }
  // Chaque groupe entier au lot le moins chargé (égalité : le plus petit indice), avant les autres suites.
  for (const g of groupes) {
    let target = 0;
    for (let i = 1; i < count; i++) if (initial[i] < initial[target]) target = i;
    initial[target] += g.charge;
    fixes[target].push(...g.files);
  }
  // Suites doubles (ci/ci-jobs.cjs) : placées d'avance et comptées deux fois, pour les deux cœurs qu'elles occupent. Leur
  // lot ne se complète donc qu'à la fin du glouton, avec de petites suites dont la limite est large devant leur durée.
  const doubles = SUITES_DOUBLES.filter(x => autres.includes(x));
  for (const file of doubles) {
    let target = 0;
    for (let i = 1; i < count; i++) if (initial[i] < initial[target]) target = i;
    initial[target] += PHYSICAL_CORES * planLoads([[file]], WEIGHTS_SECONDS, PLANIF_DEFAUT_S)[0];
    fixes[target].push(file);
  }
  const reste = autres.filter(f => !doubles.includes(f));
  const plan = reste.length ? planShards(reste, WEIGHTS_SECONDS, count, PLANIF_DEFAUT_S, initial) : fixes.map(() => []);
  return plan.map((g, i) => [...g, ...fixes[i]].sort(lexical));
}
// Suites d'un shard pour une couverture donnée. « godot » : suites SDK, poids godot.
function suitesForShard(shard, coverage = 'full', count, files = allTestFiles()) {
  const garde = coverage === 'godot-garde';
  const godot = coverage === 'godot' || garde;
  count = shardCount(count ?? (garde ? GODOT_GARDE_COUNT : godot ? GODOT_SHARD_COUNT : SHARD_COUNT));
  shard = shardCount(shard);
  if (shard > count) throw Error('Shard ' + shard + ' hors de 1..' + count);
  // Couverture godot-ui : les suites modifiées (CD_RAPIDE_TESTS, posé dans tous les modes) font partie de la sélection.
  const modifiees = String(process.env.CD_RAPIDE_TESTS || '').split(/\s+/).filter(Boolean);
  let suites = garde ? gardeSuites('elargie', files) : godot ? godotTestFiles(files) : require('./test-coverage.cjs').suitesForCoverage(coverage, files, { modifiees });
  const rapide = garde ? null : rapideOptions();
  if (rapide) {
    // PR prête : la liste minimale de la garde s'ajoute aux suites courtes et modifiées (accord de Léo, 01/12/2026).
    const modifiees = godot ? new Set([...rapide.modifiees, ...gardeSuites('minimale', files)]) : rapide.modifiees;
    // Côté Godot, une suite sans poids de profil prend son poids de planification (21/12/2026 : 4 suites mesurées à 2-7 s,
    // jusque-là comptées 30 s et sorties du mode rapide ; tests/ci-godot-garde.cjs exige qu'une suite courte y reste).
    // Côté JS, le mode rapide ne lit que ci/suite-weights.json (tests/ci-poids-complets.cjs).
    suites = rapideSuites(suites, godot ? { ...GODOT_WEIGHTS_SECONDS, ...PROFILE.godot.weights } : PROFILE.js.weights, godot ? GODOT_DEFAULT_WEIGHT : DEFAULT_WEIGHT, modifiees,
      godot ? RAPIDE_GODOT_MAX_S : RAPIDE_MAX_S);
  }
  if (suites.length === 0) return [];
  // Couverture allégée en mode rapide : LOTS_ALLEGES lots remplis, les suivants vides (tests.yml saute leurs étapes).
  const remplis = !godot && rapide && coverage !== 'full' ? Math.min(count, LOTS_ALLEGES) : count;
  if (shard > remplis) return [];
  const plan = coverage === 'godot' && !rapide && count === GODOT_SHARD_COUNT_COMPLET ? planGodotComplet(suites, count) : godot ? planShards(suites, GODOT_WEIGHTS_SECONDS, count, GODOT_DEFAULT_WEIGHT) : planJs(suites, remplis);
  // Couverture complète : chaque shard doit recevoir au moins une suite (sauf en mode rapide, sous-ensemble).
  // Garde : aucun job vide (jamais un job vert sans suite).
  if ((coverage === 'full' && !rapide || garde) && plan.some(g => g.length === 0)) throw Error('Il faut au moins une suite par shard');
  return plan[shard - 1];
}

// Réservations mémoire (Mo) : section « memory » de ci/suite-weights.json (ci/suite-weights.cjs).
const MEMORY = Object.freeze({
  defaultMb: PROFILE.memory?.default_mb ?? 1024,
  budgetMb: PROFILE.memory?.budget_mb ?? 12288,
  suites: Object.freeze({ ...(PROFILE.memory?.suites || {}) })
});
const memoryOf = f => MEMORY.suites[f] ?? MEMORY.defaultMb;
// Suite « exclusive » : longue (poids ≥ EXCLUSIVE_WEIGHT s) ou pilotant une machine virtuelle
// node:vm à délai interne (finish_round…). Elle garde un cœur physique : tant qu'une suite
// exclusive tourne, le runner n'en exécute pas plus de EXCLUSIVE_CAP au total.
const VM = /\bfinish_?[rR]ound\b|require\(['"](?:node:)?vm['"]\)|\bvm\.(?:Script|createContext|runInContext|runInNewContext)\b/;
function isExclusive(file, weights = WEIGHTS_SECONDS, read = f => fs.readFileSync(path.join(testsDir(), path.basename(f)), 'utf8')) {
  const w = Object.prototype.hasOwnProperty.call(weights, file) ? weights[file] : DEFAULT_WEIGHT;
  if (w >= EXCLUSIVE_WEIGHT) return true;
  try { return VM.test(read(file)); } catch { return true; }
}
// Règle de démarrage commune à ci/run-shard-suites.sh et à la simulation.
function canStart(running, candidate, parallel, cap = EXCLUSIVE_CAP) {
  if (running.length >= parallel) return false;
  const exclusive = candidate.exclusive || running.some(r => r.exclusive);
  return !exclusive || running.length + 1 <= cap;
}
// Simulation de l'ordonnanceur de ci/run-shard-suites.sh : au plus « parallel » suites,
// règle des exclusives, somme des réservations ≤ budget (une suite trop grosse tourne
// seule) ; la première suite de la liste (poids décroissant) qui peut démarrer démarre.
// Contention : « cores » cœurs physiques partagés, chaque suite avance à min(1, cores/n)
// (mesure SMT du run 43326802384). Renvoie la durée murale, le pic de mémoire réservée
// et la vitesse minimale subie par une suite exclusive.
function simulateShard(files, duration, parallel, { memory = memoryOf, budget = MEMORY.budgetMb, weights = WEIGHTS_SECONDS,
  exclusive = f => isExclusive(f, weights), cores = PHYSICAL_CORES, cap = EXCLUSIVE_CAP } = {}) {
  const weight = f => Object.prototype.hasOwnProperty.call(weights, f) ? weights[f] : DEFAULT_WEIGHT;
  const pending = files.slice().sort((a, b) => weight(b) - weight(a) || lexical(a, b))
    .map(f => ({ file: f, left: duration(f), mb: memory(f), exclusive: exclusive(f) }));
  let now = 0, used = 0, peak = 0, slowestExclusive = 1;
  const running = [];
  while (pending.length || running.length) {
    for (;;) {
      const k = pending.findIndex(c => canStart(running, c, parallel, cap) &&
        (used + c.mb <= budget || running.length === 0));
      if (k < 0) break;
      const [c] = pending.splice(k, 1);
      running.push(c);
      used += c.mb;
      peak = Math.max(peak, used);
    }
    const rate = Math.min(1, cores / running.length);
    if (running.some(r => r.exclusive)) slowestExclusive = Math.min(slowestExclusive, rate);
    const step = Math.min(...running.map(r => r.left / rate));
    now += step;
    for (const r of running) r.left -= step * rate;
    for (let i = running.length - 1; i >= 0; i--) {
      if (running[i].left <= 1e-9) { used -= running[i].mb; running.splice(i, 1); }
    }
  }
  return { wall: now, peakMb: peak, slowestExclusive };
}

const USAGE = 'Usage : node ci/shard-tests.cjs <shard> [full|web|native-art|godot-ui|godot|godot-garde] [nombre-de-shards]\n' +
  '  shard : 1..N ; N par défaut ' + SHARD_COUNT + ' (godot : ' + GODOT_SHARD_COUNT + ', godot-garde : ' + GODOT_GARDE_COUNT + '), au plus ' + MAX_SHARDS + '.';
if (require.main === module) {
  const [, , shard, coverage = 'full', count] = process.argv;
  if (process.argv.length > 5 || !shard || !/^[1-9][0-9]*$/.test(shard) ||
      (count !== undefined && !/^[1-9][0-9]*$/.test(count))) {
    console.error(USAGE);
    process.exitCode = 2;
  } else {
    try {
      // Ordre d'exécution : poids décroissant (les plus longues démarrent en premier
      // quand ci/run-shard-suites.sh lance plusieurs suites en parallèle).
      const godotLike = coverage === 'godot' || coverage === 'godot-garde';
      const weights = godotLike ? GODOT_WEIGHTS_SECONDS : WEIGHTS_SECONDS;
      const fallback = godotLike ? GODOT_DEFAULT_WEIGHT : PLANIF_DEFAUT_S;
      const weight = f => Object.prototype.hasOwnProperty.call(weights, f) ? weights[f] : fallback;
      for (const file of suitesForShard(shard, coverage, count).sort((a, b) => weight(b) - weight(a) || lexical(a, b)))
        console.log(file);
    } catch (error) {
      console.error(error.message);
      process.exitCode = 1;
    }
  }
}
module.exports = {
  allTestFiles, testFilesOnDisk, legacyTestFiles, godotTestFiles, gardeSuites, parseGarde, planShards, rapideSuites, rapideOptions, planLoads, suitesForShard, shardCount, simulateShard, memoryOf, MEMORY, isExclusive, canStart,
  WEIGHTS_SECONDS, GODOT_WEIGHTS_SECONDS, DEFAULT_WEIGHT, PLANIF_DEFAUT_S, GODOT_DEFAULT_WEIGHT, MAX_SHARDS, planJs, chargeGodot, PREPARATIONS_GODOT_S, groupeGodot
};
