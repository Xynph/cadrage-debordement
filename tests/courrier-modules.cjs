'use strict';
// Courrier du club découpé (étape 5) : native/engine/courrier-crise.cjs et courrier-moments.cjs sont injectés dans la VM
// par le prelude de club-mail.cjs (`fn.toString()`), donc sans `require` ni accès à la portée de `factory`.
//   1. Chaque fonction ne lit que ses outils (déstructurés de `outils`) et une liste explicite de globaux de la VM.
//   2. Les outils déstructurés sont exactement ceux que `factory` passe à l'appel.
//   3. `factory()` s'instancie dans une VM avec le prelude comme dans Node sans lui, avec les mêmes fonctions.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { test } = require('node:test');
const { factory, prelude, DATA } = require('../native/engine/club-mail.cjs');
const { crise } = require('../native/engine/courrier-crise.cjs');
const { moments } = require('../native/engine/courrier-moments.cjs');
const { libres } = require('./helpers/identifiants-libres.cjs');

const STANDARD = ['Array', 'Boolean', 'Date', 'Infinity', 'Map', 'Math', 'Number', 'Object', 'Set', 'String', 'globalThis'];
const MODULES = [
  { nom: 'crise', appel: 'nativeClubMailCrise', fn: crise,
    globaux: ['CDWorldCareer', 'FAMILIES', 'TACTICS', 'clubMatchEligible', 'feuilleMode', 'fitScore', 'nativeSystems', 'slotEligible',
      'staffSheetJudges', 'staffSlotNote', 'v39Active', 'v39Week'] },
  { nom: 'moments', appel: 'nativeClubMailMoments', fn: moments,
    globaux: ['CDCapsJoueurs', 'nativeClubMailAvantCarriere', 'nativeClubMailCadre', 'nativeClubMailCadresPartants', 'nativeSystems'] },
];
const noms = texte => texte.split(',').map(x => x.trim()).filter(Boolean);
// Outils déstructurés au début de la fonction, et outils passés par factory() à l'appel.
const recus = texte => noms(/const \{([^}]*)\} = outils;/.exec(texte)?.[1] ?? '');
const passes = (texte, appel) => noms(new RegExp(appel + '\\(\\{([^}]*)\\}\\)').exec(texte)?.[1] ?? '');

for (const m of MODULES) {
  test(`${m.nom} : aucun identifiant libre hors des outils et des globaux de la VM`, () => {
    const libre = [...libres(String(m.fn)).libre].filter(x => !STANDARD.includes(x) && !m.globaux.includes(x));
    assert.deepEqual(libre, [], 'identifiants que la VM ne fournit pas à cet endroit');
    // La liste explicite ne cache pas un nom devenu inutile.
    const vus = libres(String(m.fn)).libre;
    for (const g of m.globaux) assert.ok(vus.has(g), `${g} n'est plus lu : l'ôter de la liste`);
  });

  test(`${m.nom} : les outils reçus sont ceux que factory passe`, () => {
    const recu = recus(String(m.fn)), passe = passes(String(factory), m.appel);
    assert.ok(recu.length > 0, 'outils déstructurés introuvables');
    assert.deepEqual([...recu].sort(), [...passe].sort());
    assert.equal(new Set(passe).size, passe.length, 'outil passé deux fois');
  });
}

test('factory() s’instancie dans une VM avec le prelude comme dans Node sans lui', () => {
  const ctx = vm.createContext({});
  vm.runInContext(prelude, ctx);
  const dansVm = vm.runInContext('(' + factory.toString() + ')()', ctx);
  globalThis.nativeClubMailData = DATA;
  let dansNode;
  try { dansNode = factory(); } finally { delete globalThis.nativeClubMailData; }
  const cles = o => Object.keys(o).sort();
  assert.deepEqual(cles(dansVm), cles(dansNode));
  for (const k of ['observe', 'project', 'validate', 'execute']) assert.equal(typeof dansVm[k], 'function', k);
});

test('le prelude est une chaîne qui contient les deux fonctions injectées', () => {
  for (const m of MODULES) assert.ok(prelude.includes('const ' + m.appel + '=(function ' + m.nom + '('), m.nom);
  assert.equal(typeof prelude, 'string');
});
