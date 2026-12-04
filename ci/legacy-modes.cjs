'use strict';
// Mode Monde uniquement (décision de Léo, 13/11/2026) : aucune suite de la CI ne tourne dans un ancien
// mode de carrière (France, fiction, compétition personnalisée, éditions partielles du Monde).
// Une suite qui en a encore besoin active CD_MODES_HERITES (drapeau qui ouvre les anciens
// modes au moteur) : elle est exclue de toute exécution (shards JS, suites Godot, sélection de
// développement, listes de workflows) jusqu'à sa migration vers world-champ ou sa suppression.
// Une suite est aussi exclue quand elle charge, directement ou non, un module qui active
// le drapeau (ex. tests/france-harness.cjs le pose dans process.env dès son chargement).
const fs = require('node:fs');
const path = require('node:path');

const FLAG = 'CD_MODES_HERITES';
const TOKEN = /\s+|\/\*[^]*?\*\/|\/\/[^\r\n]*|'(?:\\[^]|[^'\\])*'|"(?:\\[^]|[^"\\])*"|[$_\p{ID_Start}][$\u200c\u200d\p{ID_Continue}]*|\d+|\|\|=|&&=|\?\?=|===|!==|==|!=|=>|\?\.|&&|\|\||[^]/uy;
const REGEXP = /\/(?:\\[^\r\n]|\[(?:\\[^\r\n]|[^\]\\\r\n])*\]|[^/\\[\r\n])+\/[a-z]*/y;
const REGEXP_AFTER = new Set(['=', '=>', ':', ',', ';', '!', '?', 'return', 'throw', 'case', '&&', '||']);
const GROUPS = { '(': ')', '[': ']', '{': '}' };

// Lecture limitée aux formes utilisées par la CI. Aucun module testé n'est exécuté ici.
function tokenGroups(source) {
  const token = new RegExp(TOKEN);
  const regexp = new RegExp(REGEXP);
  const groups = [];
  let cursor = 0;
  function template() {
    const start = cursor;
    let interpolated = false;
    while (cursor < source.length) {
      const current = source[cursor++];
      if (current === '\\') cursor++;
      else if (current === '`') return interpolated ? {} : { literal: source.slice(start, cursor - 1) };
      else if (current === '$' && source[cursor] === '{') {
        interpolated = true;
        cursor++;
        sequence('}');
      }
    }
    return {};
  }
  function sequence(end) {
    const tokens = [];
    groups.push(tokens);
    while (cursor < source.length) {
      token.lastIndex = cursor;
      const [part] = token.exec(source);
      cursor = token.lastIndex;
      if (part === end) break;
      if (/^\s|^\/[/*]/.test(part)) continue;
      if (part === '`') tokens.push(template());
      else if (part[0] === "'" || part[0] === '"') tokens.push({ literal: part.slice(1, -1) });
      else if (Object.hasOwn(GROUPS, part)) tokens.push({ open: part, tokens: sequence(GROUPS[part]) });
      else if (part === '/' && (!tokens.length || REGEXP_AFTER.has(tokens.at(-1)))) {
        regexp.lastIndex = cursor - 1;
        if (regexp.test(source)) { cursor = regexp.lastIndex; tokens.push({}); }
        else tokens.push(part);
      } else tokens.push(part);
    }
    return tokens;
  }
  sequence();
  return groups;
}

const ASSIGNMENTS = new Set(['=', '||=', '&&=', '??=']);
const CHILD_CALLS = new Set(['spawn', 'spawnSync', 'exec', 'execSync', 'execFile', 'execFileSync', 'fork', 'Worker']);
const DISABLED = new Set(['0', 'false', 'null', 'undefined']);
const DISABLED_STRINGS = new Set(['', '0', 'false']);
const VALUE_CONTINUATION = new Set(['.', '?.', '?', '+', '-', '*', '/', '%', '&', '|', '^', '<', '>', '==',
  '===', '!=', '!==', '&&', '||', 'in', 'instanceof']);

function commaParts(tokens) {
  const parts = [[]];
  for (const token of tokens) {
    if (token === ',') parts.push([]);
    else parts.at(-1).push(token);
  }
  return parts;
}
function isBare(tokens, i) {
  return tokens[i - 1] !== '.' && tokens[i - 1] !== '?.';
}
function envLength(tokens, i) {
  if (!isBare(tokens, i)) return 0;
  if (tokens[i] === 'env') return 1;
  if (tokens[i] !== 'process') return 0;
  if (tokens[i + 1] === '.' && tokens[i + 2] === 'env') return 3;
  const bracket = tokens[i + 1];
  return bracket?.open === '[' && bracket.tokens.length === 1 && bracket.tokens[0]?.literal === 'env' ? 2 : 0;
}
function isEnv(tokens) {
  return tokens?.length > 0 && envLength(tokens, 0) === tokens.length;
}
function canEnable(tokens, i) {
  const value = tokens[i], after = tokens[i + 1];
  if (value === undefined) return false;
  if (VALUE_CONTINUATION.has(after) || after?.open === '[' || after?.open === '(') return true;
  return !DISABLED.has(value) && !DISABLED_STRINGS.has(value?.literal);
}
function propertyIs(token, name, aliases) {
  if (token === name || token?.literal === name) return true;
  return token?.open === '[' && token.tokens.length === 1 &&
    (token.tokens[0]?.literal === name || aliases?.has(token.tokens[0]));
}
function writesObject(object, name, aliases) {
  return object?.open === '{' && commaParts(object.tokens).some(part =>
    part[1] === ':' && propertyIs(part[0], name, aliases) && canEnable(part, 2));
}
function activatesTokens(groups) {
  const aliases = new Set();
  for (const tokens of groups) {
    for (let i = 0; i < tokens.length; i++) {
      if (tokens[i] === 'const' && tokens[i + 2] === '=' && tokens[i + 3]?.literal === FLAG)
        aliases.add(tokens[i + 1]);
    }
  }
  for (const tokens of groups) {
    for (let i = 0; i < tokens.length; i++) {
      const name = tokens[i];
      const length = envLength(tokens, i);
      if (length) {
        const j = i + length, key = tokens[j];
        const assignment = key === '.' && tokens[j + 1] === FLAG ? j + 2 :
          key?.open === '[' && propertyIs(key, FLAG, aliases) ? j + 1 : -1;
        if (assignment !== -1 && ASSIGNMENTS.has(tokens[assignment]) && canEnable(tokens, assignment + 1)) return true;
        if (ASSIGNMENTS.has(key) && writesObject(tokens[j + 1], FLAG, aliases)) return true;
      }
      const method = tokens[i + 2], call = tokens[i + 3];
      if (isBare(tokens, i) && tokens[i + 1] === '.' && call?.open === '(' &&
          ((name === 'Object' && (method === 'assign' || method === 'defineProperty')) ||
           (name === 'Reflect' && method === 'set'))) {
        const [target, key, value, ...other] = commaParts(call.tokens);
        if (!isEnv(target)) continue;
        if (method === 'assign') {
          if ([key, value, ...other].some(arg => arg?.length === 1 && writesObject(arg[0], FLAG, aliases))) return true;
        } else if (key?.length === 1 && (key[0]?.literal === FLAG || aliases.has(key[0]))) {
          if (method === 'set' && value && canEnable(value, 0)) return true;
          if (method === 'defineProperty' && value?.length === 1 && writesObject(value[0], 'value')) return true;
        }
      }
      if (CHILD_CALLS.has(name) && tokens[i + 1]?.open === '(') {
        for (const arg of commaParts(tokens[i + 1].tokens)) {
          if (arg.length !== 1 || arg[0]?.open !== '{') continue;
          if (commaParts(arg[0].tokens).some(part => part.length === 3 && part[1] === ':' &&
              propertyIs(part[0], 'env') && writesObject(part[2], FLAG, aliases))) return true;
        }
      }
    }
  }
  return false;
}
function activatesLegacyFlag(source) {
  return source.includes(FLAG) && activatesTokens(tokenGroups(source));
}
const root = path.resolve(__dirname, '..');
const testsDir = () => path.join(root, 'tests');

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === 'node_modules') continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, out);
    else if (entry.isFile() && /\.c?js$/.test(entry.name)) out.push(full);
  }
  return out;
}
function resolveModule(from, spec) {
  const base = path.resolve(path.dirname(from), spec);
  for (const candidate of [base, base + '.cjs', base + '.js', path.join(base, 'index.cjs'), path.join(base, 'index.js')]) {
    if (candidate.startsWith(root + path.sep) && !candidate.includes(path.sep + 'node_modules' + path.sep) &&
        fs.statSync(candidate, { throwIfNoEntry: false })?.isFile()) return candidate;
  }
  return null;
}
// CommonJS local, ou path.join/resolve avec des segments entièrement littéraux.
function requiredModules(file, groups) {
  const found = new Set();
  for (const tokens of groups) {
    for (let i = 0; i < tokens.length; i++) {
      const call = tokens[i + 1];
      if (tokens[i] !== 'require' || !isBare(tokens, i) || call?.open !== '(') continue;
      const args = call.tokens.at(-1) === ',' ? call.tokens.slice(0, -1) : call.tokens;
      let spec = args[0]?.literal;
      if (!(args.length === 1 && /^\.{1,2}\//.test(spec ?? ''))) {
        if (args.length !== 4 || args[0] !== 'path' || args[1] !== '.' ||
            (args[2] !== 'join' && args[2] !== 'resolve') || args[3]?.open !== '(') continue;
        const parts = commaParts(args[3].tokens);
        if (!parts.at(-1).length) parts.pop();
        let base = root;
        if (parts[0]?.length === 1 && typeof parts[0][0] === 'string') {
          if (parts.shift()[0] === '__dirname') base = path.dirname(file);
        }
        if (!parts.length || parts.some(part => part.length !== 1 || part[0]?.literal === undefined)) continue;
        const segments = parts.map(part => part[0].literal);
        spec = path[args[2]](base, ...segments);
      }
      const target = resolveModule(file, spec);
      if (target && /\.c?js$/.test(target)) found.add(target);
    }
  }
  return found;
}

function relative(file) {
  return path.relative(root, file).split(path.sep).join('/');
}

// Renvoie Map « tests/x.cjs » → raison ('drapeau' ou 'via <module>') pour tous les fichiers de tests/.
// Les dépendances locales hors de tests/ comptent aussi.
function legacyFiles(dir = testsDir()) {
  const files = walk(dir);
  const pending = new Set(files);
  const callers = new Map(), reason = new Map();
  for (const file of pending) {
    const source = fs.readFileSync(file, 'utf8');
    const hasFlag = source.includes(FLAG);
    if (!hasFlag && !source.includes('require')) continue;
    const groups = tokenGroups(source);
    if (hasFlag && activatesTokens(groups)) {
      reason.set(file, 'drapeau');
      continue;
    }
    for (const target of requiredModules(file, groups)) {
      if (!callers.has(target)) callers.set(target, []);
      callers.get(target).push(file);
      pending.add(target);
    }
  }
  // Propagation depuis les activations. Un appelant est marqué une fois, même dans un cycle.
  for (const target of reason.keys()) {
    for (const caller of callers.get(target) ?? []) {
      if (!reason.has(caller)) reason.set(caller, 'via ' + relative(target));
    }
  }
  const out = files.filter(file => reason.has(file)).map(file => [relative(file), reason.get(file)]);
  return new Map(out.sort((a, b) => a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
}
function legacySuites() { return new Set(legacyFiles().keys()); }
// Motifs qui créent une carrière hors Monde : interdits dans une suite exécutée (qui doit alors porter le drapeau).
const LEGACY_CREATION = [
  [/\blegacyModes\s*:\s*true\b/, 'legacyModes:true'],
  [/\bstart\(\s*\d+\s*,\s*['"](?:france|common|fiction|custom)['"]/, "start(n,'<ancien mode>')"],
  [/\bmode\s*:\s*['"](?:france|common|fiction|custom)['"]\s*,\s*(?:club|seed|initialSeed)\b/, "mode:'<ancien mode>'"],
  [/\bnew_career['"]?\s*,\s*\{[^}]*\bmode\s*:\s*['"](?!world-champ['"])[^'"]+['"]/, "new_career avec un mode autre que world-champ"],
  [/\b(?:club|initialSeed)\s*:\s*\d+\s*,\s*mode\s*:\s*['"](?:france|common|fiction|custom)['"]/, "mode:'<ancien mode>'"]
];
// Suite qui teste justement le refus des anciens modes : seule autorisée à en parler sans drapeau.
const REFUSAL_SUITES = new Set(['tests/mode-monde-unique.cjs']);
function legacyCreations(file, read = f => fs.readFileSync(path.join(root, f), 'utf8')) {
  if (REFUSAL_SUITES.has(file)) return [];
  const text = read(file);
  return LEGACY_CREATION.filter(([re]) => re.test(text)).map(([, label]) => label);
}
function filterLegacy(files, legacy = legacySuites()) {
  const kept = [], excluded = [];
  for (const file of files) (legacy.has(file) ? excluded : kept).push(file);
  return { kept, excluded };
}

module.exports = { activatesLegacyFlag, legacyFiles, legacySuites, legacyCreations, filterLegacy, REFUSAL_SUITES };

if (require.main === module) {
  const [, , command, list] = process.argv;
  if (command === 'filter' && list) {
    // Liste de suites (une par ligne) → suites non exclues sur la sortie standard, exclusions en avertissement.
    const lines = fs.readFileSync(list, 'utf8').split('\n').map(l => l.trim()).filter(Boolean);
    const { kept, excluded } = filterLegacy(lines);
    for (const file of excluded) console.error('::notice::Suite exclue (ancien mode de carrière, CD_MODES_HERITES) : ' + file);
    for (const file of kept) console.log(file);
  } else if (command === 'is' && list) {
    // Code de sortie 0 si la suite est exclue (ancien mode de carrière), 1 sinon.
    process.exitCode = legacySuites().has(list) ? 0 : 1;
  } else if (command === 'list') {
    for (const [file, why] of legacyFiles()) console.log(file + '\t' + why);
  } else {
    console.error('Usage : node ci/legacy-modes.cjs filter <liste> | is <suite> | list');
    process.exitCode = 2;
  }
}
