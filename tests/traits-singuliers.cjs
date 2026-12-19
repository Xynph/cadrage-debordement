'use strict';
// Traits singuliers (native/engine/traits-singuliers.cjs) : récit seulement, lecture pure dérivée de l'identifiant du
// joueur. Catalogue, stabilité, apparition progressive, aucune note changée, aucun tirage, rechargement identique.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const T = require('../native/engine/traits-singuliers.cjs').factory();
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const effectif = Array.from({ length: 60 }, (_, i) => ({ id: 'joueur-' + i, name: 'Joueur Fictif ' + i }));

test('Catalogue : 60 à 100 traits courts, uniques, uniques', () => {
  const textes = Object.values(T.CATALOGUE).flat().map(t => t[0]);
  assert.ok(textes.length >= 60 && textes.length <= 100, 'taille : ' + textes.length);
  assert.equal(new Set(textes).size, textes.length, 'doublon');
  for (const t of textes) {
    assert.ok(t.length <= 60, 'trop long : ' + t);
  }
  assert.deepEqual(Object.keys(T.CATALOGUE).sort(), ['gout', 'maniere', 'manie', 'rituel'].sort());
});

test('Traits d’un joueur : 2 ou 3, genres différents, stables, indépendants de l’effectif', () => {
  const vus = new Set();
  for (const p of effectif) {
    const a = T.propres(p.id), b = T.propres(p.id);
    assert.deepEqual(a, b, 'stable');
    assert.ok(a.length === 2 || a.length === 3);
    assert.equal(new Set(a.map(t => t.genre)).size, a.length, 'genres différents');
    a.forEach(t => vus.add(t.texte));
    assert.deepEqual(T.propres(p.id), a, 'l’effectif n’y change rien');
  }
  assert.ok(vus.size >= 40, 'variété : ' + vus.size);
});

test('Lien : symétrique, absent si l’autre est parti, jamais plus de 3 emplacements', () => {
  let liens = 0;
  for (const p of effectif) {
    const e = T.emplacements(p.id, effectif);
    assert.ok(e.length >= 2 && e.length <= 3);
    const l = e.find(t => t.genre === 'lien');
    if (!l) continue;
    liens++;
    const autre = effectif.find(x => x.id === l.lien);
    assert.ok(T.emplacements(autre.id, effectif).some(t => t.lien === p.id), 'symétrique');
    assert.ok(l.texte.endsWith(autre.name));
    assert.ok(!T.emplacements(p.id, effectif.filter(x => x.id !== autre.id)).some(t => t.lien === autre.id), 'parti = plus de lien');
  }
  assert.ok(liens > 0 && liens < effectif.length * 0.6, 'liens : ' + liens);
});

test('Apparition progressive : un trait de plus avec le temps, « nouveau » un moment, rien de perdu', () => {
  const p = effectif[3], tous = T.emplacements(p.id, effectif).length;
  const a = T.visibles(p.id, effectif, 0), b = T.visibles(p.id, effectif, 12), c = T.visibles(p.id, effectif, 200);
  assert.equal(a.traits.length, 1);
  assert.equal(a.restants, tous - 1);
  assert.equal(b.traits.length, 2);
  assert.equal(c.traits.length, tous);
  assert.equal(c.restants, 0);
  assert.ok(b.traits[1].nouveau && !c.traits[1].nouveau && !a.traits[0].nouveau);
  assert.deepEqual(c.traits.slice(0, 1).map(t => t.texte), a.traits.map(t => t.texte), 'même ordre');
});

let jeu = null;
test.after(() => jeu?.fermer());

test('Carrière : lecture pure (ni écriture ni tirage), notes inchangées, rechargement identique, progression', { timeout: 600000 }, () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-traits-'));
  const options = { hebdomadaire: true, testVm: true, leanModel: true, dataDir };
  jeu = ouvrir(options);
  try {
    creer(jeu, 102);
    const vm = jeu.bridge.vm, run = s => vm.run(s), json = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    const D = "nativeSystems.domain('traitsSinguliers')";
    const avant = run('JSON.stringify(S)'), graine = vm.seed();
    run('globalThis.__t=0;globalThis.__a=Math.random;Math.random=()=>{__t++;return __a();}');
    const vue = json(D + '.project()');
    run('Math.random=__a');
    assert.equal(run('__t'), 0, 'aucun tirage');
    assert.equal(run('JSON.stringify(S)'), avant, 'carrière inchangée (aucune note, aucune valeur)');
    assert.equal(vm.seed(), graine, 'flux du journal intact');
    const ids = json('S.clubs[S.club].players.map(p=>p.id)');
    assert.deepEqual(Object.keys(vue.joueurs).sort(), [...ids].sort());
    for (const id of ids) assert.equal(vue.joueurs[id].traits.length, 1, 'un seul trait au début : ' + id);
    assert.doesNotMatch(JSON.stringify(Object.values(vue.joueurs).flatMap(j => j.traits.flatMap(Object.keys))), /note|niveau|rating|score|valeur/i, 'aucune note dans les traits');
    // Même vue dans le modèle de l'interface.
    assert.deepEqual(json('nativeSystems.project().traitsSinguliers'), vue);
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    assert.deepEqual(JSON.parse(jeu.bridge.vm.run("JSON.stringify(nativeSystems.domain('traitsSinguliers').project())")), vue, 'stable après rechargement');
    // Le temps passe : les traits se révèlent, les premiers restent les mêmes.
    jeu.bridge.vm.run('S.worldMode.week=(S.worldMode.week||0)+40');
    const plus = JSON.parse(jeu.bridge.vm.run("JSON.stringify(nativeSystems.domain('traitsSinguliers').project())"));
    for (const id of ids) {
      assert.ok(plus.joueurs[id].traits.length >= 2, 'révélation : ' + id);
      assert.equal(plus.joueurs[id].traits[0].texte, vue.joueurs[id].traits[0].texte);
    }
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Vraie carrière jouée : un trait de plus après ~10 semaines, « nouveau » un moment, lien cliquable, arrivée récente', { timeout: 1800000 }, () => {
  const { jouer } = require('./helpers/carriere-monde.cjs');
  const j = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    let model = creer(j, 102);
    const lire = m => m.clubLife.traitsSinguliers.joueurs;
    const total = v => Object.values(v).reduce((n, x) => n + x.traits.length, 0);
    const premier = lire(model);
    for (const x of Object.values(premier)) assert.equal(x.traits.length, 1, 'un seul trait au début');
    let precedent = total(premier), vu2 = false, nouveau = false;
    for (let k = 0; k < 12; k++) {
      model = jouer(j, model, 1);
      const v = lire(model), t = total(v);
      assert.ok(t >= precedent, 'un trait révélé ne disparaît pas');
      precedent = t;
      for (const x of Object.values(v)) if (x.traits.length >= 2) vu2 = true;
      for (const x of Object.values(v)) if (x.traits.some(y => y.nouveau)) nouveau = true;
      // Les trois premiers traits ne changent jamais en cours de route.
      for (const id of Object.keys(premier)) if (v[id]) assert.equal(v[id].traits[0].texte, premier[id].traits[0].texte);
    }
    assert.ok(vu2, 'après une dizaine de semaines, un 2e trait se révèle');
    assert.ok(nouveau, 'pastille « nouveau » vue à la révélation');
    // Jamais de lien vers un joueur qui n'est pas au club ; un joueur d'un autre club n'a aucune entrée.
    const ids = new Set(Object.keys(lire(model)));
    for (const x of Object.values(lire(model))) for (const y of x.traits) if (y.lien) assert.ok(ids.has(y.lien), 'lien vers un coéquipier');
    // Arrivée récente (signature notée à l'instant) : retour au seul premier trait.
    const id = [...ids][0];
    j.bridge.vm.run(`S.memoireJoueurs.mouvements.push([S.season,S.club,1,${JSON.stringify(id)},S.worldMode?.week||S.round||0,null,null,null,null])`);
    const frais = JSON.parse(j.bridge.vm.run("JSON.stringify(nativeSystems.domain('traitsSinguliers').project())"));
    assert.equal(frais.joueurs[id].traits.length, 1);
    assert.ok(frais.joueurs[id].restants >= 1);
  } finally { j.fermer(); }
});
