'use strict';
// Mode rapide : suites LONGUES qui protègent un module du moteur, ajoutées quand la PR touche un fichier du module.
// Table explicite et relue : ci/modules-tests.json. Le mode rapide passe déjà les suites courtes (≤ RAPIDE_MAX_S) et les
// suites modifiées ; cette table ne peut qu'AJOUTER des suites, jamais en retirer. Fichier hors table : rien ne change.
const fs = require('node:fs');
const path = require('node:path');
const { RAPIDE_MAX_S } = require('./ci-jobs.cjs');

const TABLE_FILE = path.join(__dirname, 'modules-tests.json');
const loadTable = (file = TABLE_FILE) => JSON.parse(fs.readFileSync(file, 'utf8'));
const loadWeights = () => JSON.parse(fs.readFileSync(path.join(__dirname, 'suite-weights.json'), 'utf8')).js.weights;

// files : fichiers changés (statut D déjà retiré). all : suites exécutables par les lots JS (pas de suite à ancien mode de
// carrière), godot : suites qui pilotent le SDK (jamais ajoutées ici). dejaLa : suites déjà prévues (modifiées par la PR).
// Les modules touchés se partagent le plafond à tour de rôle (première suite de chacun, puis la deuxième...) ; une suite
// qui dépasserait le plafond est coupée, les suivantes plus légères peuvent encore entrer. Une suite plus lourde que
// plafond.parSuite est toujours coupée : à elle seule elle ferait le lot le plus long de la PR.
// Retour : { modules, ajoutees, coupees, poids, plafond }.
function suitesDesModules(files, { table = loadTable(), weights = loadWeights(), all, godot = [], dejaLa = [] } = {}) {
  const plafond = table.plafond.secondes, parSuite = table.plafond.parSuite;
  const touched = new Set(files);
  const modules = Object.entries(table.modules).filter(([, m]) => m.fichiers.some(f => touched.has(f))).map(([nom]) => nom);
  const dispo = new Set(all), exclues = new Set([...godot, ...dejaLa]);
  const poids = suite => Object.prototype.hasOwnProperty.call(weights, suite) ? weights[suite] : 1;
  const file = [];
  const rangMax = Math.max(0, ...modules.map(nom => table.modules[nom].suites.length));
  for (let rang = 0; rang < rangMax; rang++) {
    for (const nom of modules) {
      const suite = table.modules[nom].suites[rang];
      // Une suite courte, absente, Godot ou déjà prévue n'ajoute rien (le mode rapide la passe déjà ou ne peut pas la passer).
      if (suite && dispo.has(suite) && !exclues.has(suite) && poids(suite) > RAPIDE_MAX_S && !file.includes(suite)) file.push(suite);
    }
  }
  const ajoutees = [], coupees = [];
  let total = 0;
  for (const suite of file) {
    if (poids(suite) <= parSuite && total + poids(suite) <= plafond) { ajoutees.push(suite); total += poids(suite); } else coupees.push(suite);
  }
  return { modules, ajoutees: ajoutees.sort(), coupees: coupees.sort(), poids: total, plafond, parSuite };
}

// Lignes du journal de la CI : jamais de coupe en silence.
function rapportModules(r, weights = loadWeights()) {
  if (!r.modules.length) return [];
  const w = suite => weights[suite] ?? 1;
  const lignes = ['Modules touchés : ' + r.modules.join(', ') + ' · suites longues ajoutées au mode rapide : ' +
    r.ajoutees.length + ' (' + r.poids + ' s sur ' + r.plafond + ' s)'];
  for (const suite of r.ajoutees) lignes.push('  + ' + suite + ' (' + w(suite) + ' s)');
  if (r.coupees.length) {
    lignes.push('Coupées par le plafond (' + r.plafond + ' s en tout, ' + r.parSuite + ' s par suite ; ' + r.coupees.length + ' suites, ' +
      r.coupees.reduce((s, x) => s + w(x), 0) + ' s) : tourneront dans la batterie de nuit de main');
    for (const suite of r.coupees) lignes.push('  - ' + suite + ' (' + w(suite) + ' s)');
  }
  return lignes;
}

// Suites de tests_modifies : les modifiées de la PR, plus celles des modules. Union : rien ne peut en sortir.
const avecModules = (modifiees, r) => [...new Set([...modifiees, ...r.ajoutees])].sort();

module.exports = { loadTable, suitesDesModules, rapportModules, avecModules, TABLE_FILE };
