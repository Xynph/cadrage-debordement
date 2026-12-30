'use strict';
// Courrier de routine varié (club-mail-routine.json, marque varieteRoutine, demande de Léo du 30/12/2026) :
//   a. données : assez de tournures, toutes différentes, courtes, variables connues ;
//   b. sur les rencontres d'une saison (recevoir la veille de chacune), une tournure ne revient qu'une fois les autres servies ;
//   c. même partie, mêmes textes ; validation de la carrière acceptée ;
//   d. ligne de journal d'avant la marque : anciennes tournures, aucune mémoire écrite.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/club-mail-routine.json');
const M = require('./helpers/carriere-monde.cjs');

test('Données : tournures en nombre, différentes et lisibles sur une page', () => {
  const pools = { ...Object.fromEntries(Object.entries(R.meteo).map(([k, v]) => ['meteo:' + k, v])), pelouse: R.pelouse,
    ...Object.fromEntries(Object.entries(R.affluence).map(([k, v]) => ['affluence:' + k, v])), rivaux: R.rivaux, echos_mercato: R.echos_mercato, rapport_centre: R.rapport_centre };
  const connues = new Set(['adversaire', 'quand', 'vent', 'pelouse', 'public', 'capacite', 'taux', 'liste', 'rang', 'arrivee', 'n', 'n_s']);
  for (const [nom, pool] of Object.entries(pools)) {
    // Rare (déluge, grand vent, forte chaleur) ou mensuel (centre) : six ; le reste, qui revient toutes les semaines : huit au moins.
    assert.ok(pool.length >= (/deluge|grandvent|chaleur|centre/.test(nom) ? 6 : 8), nom + ' : ' + pool.length);
    assert.equal(new Set(pool.map(f => f.sujet)).size, pool.length, nom + ' : objets différents');
    for (const f of pool) {
      const texte = [f.sujet, f.corps, f.avant, f.apres].filter(Boolean).join(' ');
      for (const [, v] of texte.matchAll(/\{([^}]+)\}/g)) assert.ok(connues.has(v), nom + ' : ' + v);
      assert.doesNotMatch(texte, /fictif|généré|\bIA\b|undefined|\bde \{adversaire\}|\bà \{adversaire\}|'/, texte);
      assert.ok(texte.length <= 260, nom + ' trop long : ' + texte);
      if (/\{public\}|\{taux\}/.test(texte)) assert.equal(f.public, true, 'chiffre du public sans condition : ' + texte);
    }
  }
  for (const [cas, pool] of Object.entries(R.affluence)) assert.ok(pool.filter(f => !f.public).length >= 8, cas + ' : tournures sans chiffre');
});

test('Page du matin : liste fermée, seulement des lettres que le moteur classe en routine', () => {
  const source = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/godot/ui/immersive08/reception_matin.gd'), 'utf8');
  const page = JSON.parse(source.match(/^const ROUTINE := (\[.*\])$/m)[1]), types = require('../native/engine/club-mail.json').types;
  assert.deepEqual(page, ['meteo', 'pelouse', 'affluence', 'rivaux', 'echos_mercato', 'rapport_centre']);
  for (const type of page) {
    assert.equal(types[type].nature, 'routine', type);
    assert.doesNotMatch(types[type].expediteur, /président|conseil/i, type);
  }
});

const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const saison = avant => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    if (avant) jeu.bridge.vm.run('globalThis.nativeAncienVarieteRoutine=true');
    const depart = lire(jeu, 'CDWorldCareer.calendarToday(S)'), recevoir = j => jeu.bridge.vm.run(`nativeSystems.domain('clubMail').recevoir(S,'${j}')`);
    recevoir(depart);
    const dates = lire(jeu, `S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.date>'${plus(depart, 1)}').map(f=>f.date).sort()`);
    const recus = new Map();
    for (const date of dates) {
      recevoir(plus(date, -1));
      for (const m of lire(jeu, `S.clubMail.mails.filter(m=>['meteo','pelouse'].includes(m.type))`)) recus.set(m.id, m);
    }
    const valide = jeu.bridge.vm.run(`nativeSystems.domain('clubMail').validate(S)`);
    const projetes = lire(jeu, `nativeSystems.domain('clubMail').project(S).mails.filter(m=>['meteo','pelouse'].includes(m.type)).map(m=>({type:m.type,sujet:m.sujet,corps:m.corps}))`);
    return { recus: [...recus.values()], projetes, valide, tours: lire(jeu, 'S.clubMail.memo.tours??null') };
  } finally { jeu.fermer(); }
};

test('Une saison de veilles de match : la tournure la moins récente d’abord, la même suite à chaque fois', { timeout: 280000 }, () => {
  const a = saison(false);
  assert.ok(a.recus.length >= 20, 'assez de lettres : ' + a.recus.length);
  assert.equal(a.valide, true);
  const pools = {};
  for (const m of a.recus) {
    const nom = m.type === 'meteo' ? 'meteo:' + m.vars.cas : 'pelouse', taille = m.type === 'meteo' ? R.meteo[m.vars.cas].length : R.pelouse.length;
    const suite = (pools[nom] ??= []);
    assert.ok(Number.isInteger(m.t) && m.t < taille);
    assert.ok(!suite.slice(-(taille - 1)).includes(m.t), nom + ' : tournure ' + m.t + ' revenue trop tôt (' + suite + ')');
    suite.push(m.t);
  }
  for (const m of a.projetes) assert.doesNotMatch(m.sujet + m.corps, /\{|\}|undefined| {2}/, m.corps);
  const textes = a.recus.map(m => [m.type, m.t, m.vars.pelouse, m.vars.vent].join('|'));
  assert.deepEqual(saison(false).recus.map(m => [m.type, m.t, m.vars.pelouse, m.vars.vent].join('|')), textes);
  const b = saison(true);
  assert.equal(b.tours, null);
  assert.ok(b.recus.length === a.recus.length && b.recus.every(m => m.t === undefined && m.vars.cas === undefined));
  assert.deepEqual(b.recus.map(m => [m.id, m.type, m.date, m.f]), a.recus.map(m => [m.id, m.type, m.date, m.f]), 'mêmes lettres, mêmes jours');
});
