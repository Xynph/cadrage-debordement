'use strict';
// Étape 6 du découpage : suites longues ajoutées au mode rapide quand une PR touche un module du moteur (ci/modules-tests.json).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { loadTable, suitesDesModules, rapportModules, avecModules } = require('../ci/modules-tests.cjs');
const { allTestFiles, godotTestFiles, legacyTestFiles } = require('../ci/shard-tests.cjs');
const { RAPIDE_MAX_S } = require('../ci/ci-jobs.cjs');

const ROOT = path.resolve(__dirname, '..');
const table = loadTable();
const weights = JSON.parse(fs.readFileSync(path.join(ROOT, 'ci/suite-weights.json'), 'utf8')).js.weights;
const all = allTestFiles(), godot = godotTestFiles(all);
const lancer = (files, extra = {}) => suitesDesModules(files, { table, weights, all, godot, ...extra });
const poids = suite => weights[suite] ?? 1;

test('chaque fichier et chaque suite de la table existent, sans doublon', () => {
  assert.ok(Object.keys(table.modules).length > 0);
  for (const [nom, module] of Object.entries(table.modules)) {
    assert.deepEqual(Object.keys(module).sort(), ['fichiers', 'suites'], nom);
    assert.ok(module.fichiers.length > 0 && module.suites.length > 0, nom);
    assert.equal(new Set(module.suites).size, module.suites.length, nom + ' : doublon');
    for (const file of [...module.fichiers, ...module.suites]) assert.ok(fs.existsSync(path.join(ROOT, file)), nom + ' : ' + file + ' absent');
    for (const fichier of module.fichiers) assert.match(fichier, /^native\/engine\//, nom);
  }
});

test('la table ne cite que des suites des lots JS : ni Godot, ni ancien mode de carrière', () => {
  const legacy = new Set(legacyTestFiles()), pilotes = new Set(godot);
  for (const [nom, module] of Object.entries(table.modules)) {
    for (const suite of module.suites) {
      assert.ok(all.includes(suite), nom + ' : ' + suite + ' hors des lots');
      assert.ok(!legacy.has(suite) && !pilotes.has(suite), nom + ' : ' + suite);
    }
  }
});

test('un fichier de module touché ajoute ses suites longues, pas les courtes', () => {
  const sansPlafond = { ...table, plafond: { secondes: 1e6, parSuite: 1e6 } };
  const r = lancer(['native/engine/action-journal.cjs'], { table: sansPlafond });
  assert.deepEqual(r.modules, ['journal']);
  assert.ok(r.ajoutees.includes('tests/reprise-journal-suspendus-dimanche.cjs'));
  assert.deepEqual(r.coupees, []);
  for (const suite of r.ajoutees) {
    assert.ok(table.modules.journal.suites.includes(suite));
    assert.ok(poids(suite) > RAPIDE_MAX_S, suite);
  }
  const courte = lancer(['native/engine/worker.cjs'], { table: sansPlafond, weights: { ...weights, 'tests/reprise-journal-dettes-a2r.cjs': 5 } });
  assert.ok(!courte.ajoutees.includes('tests/reprise-journal-dettes-a2r.cjs'));
});

test('un fichier du moteur hors table ou une suite déjà prévue n’ajoutent rien', () => {
  assert.deepEqual(lancer(['native/engine/horloge.cjs', 'tests/ci-sharding.cjs', 'README.md']), { modules: [], ajoutees: [], coupees: [], poids: 0, plafond: table.plafond.secondes, parSuite: table.plafond.parSuite });
  const deja = lancer(['native/engine/legendes-club.cjs'], { dejaLa: ['tests/legendes-club.cjs'] });
  assert.ok(!deja.ajoutees.includes('tests/legendes-club.cjs') && deja.ajoutees.includes('tests/histoire-club.cjs'));
  assert.deepEqual(rapportModules(lancer(['native/engine/horloge.cjs']), weights), []);
});

test('le plafond est tenu et ce qui est coupé est annoncé', () => {
  assert.ok(Number.isInteger(table.plafond.secondes) && table.plafond.secondes > 0);
  assert.ok(table.plafond.raison.length > 40);
  const tous = Object.values(table.modules).flatMap(m => m.fichiers);
  const r = lancer(tous);
  assert.ok(r.poids <= table.plafond.secondes && r.poids === r.ajoutees.reduce((s, x) => s + poids(x), 0));
  assert.ok(r.coupees.length > 0, 'tous les modules ensemble dépassent le plafond');
  assert.ok(r.ajoutees.every(x => !r.coupees.includes(x)));
  const lignes = rapportModules(r, weights).join('\n');
  for (const suite of r.coupees) assert.ok(lignes.includes('- ' + suite), suite + ' coupée sans être annoncée');
  assert.match(lignes, /Coupées par le plafond/);
  // Plafond minuscule : tout est coupé, et c'est écrit.
  const rien = lancer(['native/engine/worker.cjs'], { table: { ...table, plafond: { ...table.plafond, secondes: 1 } } });
  assert.deepEqual(rien.ajoutees, []);
  assert.ok(rien.coupees.length > 0 && rapportModules(rien, weights).join('\n').includes(rien.coupees[0]));
  // Suite trop longue à elle seule : coupée et annoncée, même quand le plafond total a de la place.
  assert.ok(Number.isInteger(table.plafond.parSuite) && table.plafond.parSuite < 600);
  const longue = lancer(['native/engine/club-cree.cjs']);
  assert.deepEqual([longue.ajoutees, longue.coupees], [['tests/club-cree.cjs'], ['tests/club-cree-saison.cjs']]);
  assert.match(rapportModules(longue, weights).join('\n'), /- tests\/club-cree-saison\.cjs/);
});

test('les modules touchés se partagent le plafond à tour de rôle', () => {
  const r = lancer(['native/engine/worker.cjs', 'native/engine/season-recap.cjs']);
  assert.ok(r.ajoutees.includes('tests/season-recap.cjs'), 'le récit de saison n’est pas affamé par le journal');
});

test('le JSON ne peut qu’ajouter : l’union garde toutes les suites modifiées', () => {
  const modifiees = ['tests/a.cjs', 'tests/reprise-journal-suspendus-dimanche.cjs', 'tests/zz.cjs'];
  const r = lancer(['native/engine/worker.cjs'], { dejaLa: modifiees });
  const fusion = avecModules(modifiees, r);
  for (const suite of modifiees) assert.ok(fusion.includes(suite));
  assert.equal(new Set(fusion).size, fusion.length);
  assert.deepEqual(avecModules(modifiees, lancer(['native/engine/horloge.cjs'])), [...modifiees].sort());
});
