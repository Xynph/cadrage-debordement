'use strict';
// Recalcule les poids de PLANIFICATION des lots (ci/suite-weights-planification.json) à partir des journaux de
// batteries complètes : médiane des wall_s CD_CPU_PROFILE des suites passées (ligne PASS dans le même journal), +15 %,
// au moins 2 s. Planification seule : ni les limites des suites (2 × poids de ci/suite-weights.json, lues par
// ci/run-shard-suites.sh et ci/run-godot-suites.sh) ni le mode rapide (même fichier) ne changent.
// Le poids retenu par ci/shard-tests.cjs reste le plus grand des poids connus d'une suite.
//
// Usage : node ci/poids-planification.cjs <dossier-de-journaux> [--mode completer|relever] [--date AAAA-MM-JJ]
//   completer (défaut) : poids pour les seules suites qui n'en ont aucun (ici ni dans ci/suite-weights.json) ;
//   relever : toutes les suites mesurées reprennent la médiane de ces journaux (recalcul hebdomadaire).
// Le dossier contient les journaux bruts des jobs, nommés js-<run>-<job>.log (lots « Suites i/N ») et
// godot-<run>-<job>.log (lots « Godot i/N », 10 ou 16) ; ci/poids-journaux.sh les télécharge.
// Suites que ces journaux ne mesurent pas (rouges partout, nouvelles) : poids précédent gardé.
// Suites de la garde Godot (ci/godot-garde.txt) : poids Godot inchangés (budget de 600 s des jobs de garde).
const fs = require('node:fs');
const path = require('node:path');
const { median, MARGIN } = require('./suite-weights.cjs');

const FILE = path.join(__dirname, 'suite-weights-planification.json');
const MIN_S = 2;
const PROFILE_LINE = /CD_CPU_PROFILE suite=(tests\/[A-Za-z0-9._-]+\.cjs) .*\bwall_s=([0-9]+(?:\.[0-9]+)?)/;
// Mesure prise à plusieurs suites par machine (ci/run-godot-suites.sh à deux places : « places=N », N > 1) : durée gonflée
// par la voisine, écartée comme dans ci/suite-weights.cjs.
const MULTI_PLACES = /\bplaces=(?:[2-9]|[1-9][0-9]+)\b/;
const PASS_LINE = /\bPASS (tests\/[A-Za-z0-9._-]+\.cjs) \(/;

// { js: { suite: { run: wall } }, godot: {...} }, runs: { js: [...], godot: [...] }
function parseDir(dir) {
  const samples = { js: {}, godot: {} }, runs = { js: new Set(), godot: new Set() };
  for (const name of fs.readdirSync(dir).sort()) {
    const m = /^(js|godot)-([0-9]+)-[0-9]+\.log$/.exec(name);
    if (!m) continue;
    const [, kind, run] = m;
    const walls = {}, passed = new Set();
    for (const line of fs.readFileSync(path.join(dir, name), 'utf8').split('\n')) {
      if (line.includes('/usr/bin/time')) continue; // ligne de commande, pas une mesure
      if (MULTI_PLACES.test(line)) continue;
      const p = PROFILE_LINE.exec(line);
      if (p) walls[p[1]] = Number(p[2]);
      const ok = PASS_LINE.exec(line);
      if (ok) passed.add(ok[1]);
    }
    for (const [suite, wall] of Object.entries(walls)) {
      if (!passed.has(suite)) continue; // échec ou délai dépassé : durée coupée, pas une mesure
      (samples[kind][suite] ??= {})[run] = wall;
      runs[kind].add(run);
    }
  }
  return { samples, runs: { js: [...runs.js].sort(), godot: [...runs.godot].sort() } };
}
const weightOf = values => Math.max(MIN_S, Math.round(median(values) * (1 + MARGIN)));

// mode « completer » : seules les suites sans poids de planification en reçoivent un (les autres gardent le leur) ;
// mode « relever » : toutes les suites mesurées reprennent la médiane de ces journaux.
// connus(kind) : suites qui ont déjà un poids ailleurs (ci/suite-weights.json, poids écrits dans ci/shard-tests.cjs).
function regenerate(data, { samples, runs }, { exists, garde, date, mode = 'completer', connus = () => new Set() }) {
  if (mode !== 'completer' && mode !== 'relever') throw Error('Mode inconnu : ' + mode);
  const out = JSON.parse(JSON.stringify(data));
  for (const kind of ['js', 'godot']) {
    const section = kind === 'js' ? out : out.godot;
    const previous = section.weights || {};
    const ailleurs = connus(kind);
    const weights = {};
    for (const [suite, byRun] of Object.entries(samples[kind])) {
      if (!exists(suite) || (kind === 'godot' && garde.has(suite))) continue;
      if (mode === 'completer' && (suite in previous || ailleurs.has(suite))) continue;
      weights[suite] = weightOf(Object.values(byRun));
    }
    const ajoutees = Object.keys(weights).length;
    let kept = 0;
    for (const [suite, seconds] of Object.entries(previous))
      if (!(suite in weights) && exists(suite)) { weights[suite] = seconds; kept++; }
    section.weights = Object.fromEntries(Object.keys(weights).sort().map(f => [f, weights[f]]));
    // Mode « completer » : les poids gardés viennent des runs précédents, qui restent listés.
    const anciens = mode === 'completer' ? (section.runs || []).map(String) : [];
    section.runs = [...new Set([...anciens, ...runs[kind]])].map(Number);
    section.releve = { date, mode, mesurees: Object.keys(samples[kind]).filter(exists).length, ecrites: ajoutees, gardees: kept };
  }
  return out;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const dir = args[0];
  const opt = name => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : undefined; };
  const date = opt('--date') || new Date().toISOString().slice(0, 10);
  const mode = opt('--mode') || 'completer';
  if (!dir || !fs.statSync(dir, { throwIfNoEntry: false })?.isDirectory() || !['completer', 'relever'].includes(mode)) {
    console.error('Usage : node ci/poids-planification.cjs <dossier-de-journaux> [--mode completer|relever] [--date AAAA-MM-JJ]');
    process.exit(2);
  }
  const parsed = parseDir(dir);
  if (!parsed.runs.js.length) { console.error('Aucune mesure PASS des lots JS dans ' + dir); process.exit(1); }
  const shard = require('./shard-tests.cjs');
  const ci = new Set(shard.allTestFiles());
  const garde = new Set(shard.gardeSuites('elargie'));
  const profil = JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights.json'), 'utf8'));
  const connus = kind => new Set(Object.keys(profil[kind]?.weights || {}));
  const data = JSON.parse(fs.readFileSync(FILE, 'utf8'));
  const out = regenerate(data, parsed, { exists: f => ci.has(f), garde, date, mode, connus });
  fs.writeFileSync(FILE, JSON.stringify(out, null, 2) + '\n');
  for (const [nom, s] of [['js', out], ['godot', out.godot]])
    console.log(nom + ' (' + mode + ') : ' + s.releve.mesurees + ' suites mesurées sur ' + parsed.runs[nom].length + ' batteries, ' +
      s.releve.ecrites + ' poids écrits, ' + s.releve.gardees + ' gardés');
}

module.exports = { parseDir, regenerate, weightOf, MIN_S };
