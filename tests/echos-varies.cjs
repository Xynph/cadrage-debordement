'use strict';
// Rivalités › Échos (01/01/2027) : les réactions des clubs sont variées à l'affichage, vraies, stables, et la carrière
// n'est pas touchée. Carrière Monde, plusieurs journées réelles.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
const { PHRASES, choisir } = require('../native/engine/echos-varies.cjs');

const JOURNEES = 6, PAGE = 5;
const toutes = Object.values(PHRASES).flat();
const forme = t => t.replace(/^(Trois|Quatre|Cinq|Six|Sept|Huit|Neuf|Dix|Onze|Douze|\d+) /, '{N} ');

test('banques : au moins dix phrases par situation, aucune en double, deux lignes au plus', () => {
  for (const [cle, liste] of Object.entries(PHRASES)) assert.ok(liste.length >= 10, cle);
  assert.equal(new Set(toutes).size, toutes.length);
  for (const t of toutes) assert.ok(t.length <= 95, t);
});

test('faits : la phrase suit la situation, et un club ne se répète pas', () => {
  const m = (n, extra) => ({ id: '1:' + n, pair: [1, 2], score: [10, 45], winner: 2, phase: 'league', neutral: false, ...extra });
  const dire = (liste, derby = () => false) => [...choisir(liste, () => true, derby).values()];
  const de = (t, ...cles) => cles.some(c => PHRASES[c].includes(forme(t)));
  assert.ok(de(dire([m(0, { phase: 'final' })])[0], 'finale'));
  assert.ok(de(dire([m(0, { phase: 'semi' })])[0], 'eliminatoire'));
  assert.ok(de(dire([m(0, { winner: null, score: [12, 12] })])[0], 'nul'));
  const suite = dire(Array.from({ length: 12 }, (_, n) => m(n, { phase: 'league' })));
  assert.equal(new Set(suite).size, suite.length);
  suite.forEach((t, n) => {
    assert.ok(de(t, 'large', 'domicile', ...(n >= 2 ? ['serie'] : []), ...(n === 1 ? ['deuxFois'] : [])), n + ' ' + t);
    assert.ok(!t.includes('{'), t);
  });
});

test('carrière : échos variés, sans répétition proche, même texte à la relecture, rien d’écrit', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  const vm = jeu.bridge.vm;
  let model = creer(jeu, 102);
  const affichees = new Map(), avant = new Map(), parClub = new Map();
  let plusPetitEcart = Infinity;
  for (let journee = 1; journee <= JOURNEES; journee++) {
    model = jouer(jeu, model, 1);
    const etat = () => vm.run('JSON.stringify([S.interclubWorld,S.history,S.seed??null])');
    const carriere = etat();
    const events = jeu.call('snapshot').clubLife.clubWorld.events;
    assert.equal(etat(), carriere, 'la lecture n’écrit rien');
    assert.deepEqual(jeu.call('snapshot').clubLife.clubWorld.events, events, 'même partie, même texte');
    for (let i = 0; i + PAGE <= events.length; i++) {
      const page = events.slice(i, i + PAGE).map(e => forme(e.reaction));
      assert.equal(new Set(page).size, PAGE, 'journée ' + journee + ' : ' + page.join(' / '));
    }
    const enregistrees = new Map(JSON.parse(vm.run('JSON.stringify(S.interclubWorld.events)')).map(e => [e.id, e.reaction]));
    for (const e of events) {
      assert.ok(toutes.includes(forme(e.reaction)), e.reaction);
      if (affichees.has(e.id)) assert.equal(e.reaction, affichees.get(e.id), 'un écho ne change pas de texte : ' + e.id);
      else {
        affichees.set(e.id, e.reaction);
        avant.set(e.id, enregistrees.get(e.id));
        const club = parClub.get(e.clubId) || [];
        const deja = club.lastIndexOf(forme(e.reaction));
        if (deja >= 0) plusPetitEcart = Math.min(plusPetitEcart, club.length - deja);
        club.push(forme(e.reaction));
        parClub.set(e.clubId, club);
      }
    }
  }
  const mesure = liste => {
    const n = new Map();
    for (const t of liste) n.set(forme(t), (n.get(forme(t)) || 0) + 1);
    return { affiches: liste.length, differents: n.size, plusRepetee: Math.max(...n.values()) };
  };
  console.log('AVANT', JSON.stringify(mesure([...avant.values()])));
  console.log('APRES', JSON.stringify({ ...mesure([...affichees.values()]), ecartMiniMemeClub: plusPetitEcart }));
  console.log('EXEMPLES', [...new Set(affichees.values())].slice(0, 20).join(' | '));
  assert.ok(new Set(affichees.values()).size >= 60);
});
