'use strict';
// Décision de Léo du 30/12/2026 : un peu plus de jeunes de 20 à 24 ans éclosent chaque été, à petite dose (S.eclosions, marque
// `eclosionsJeunes`, pyramide.json « eclosion », potential-evolution.cjs). Carrière Monde.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test, after } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const R = require('../native/engine/pyramide.json').eclosion;

const base = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-eclosions-'));
const options = nom => ({ dataDir: path.join(base, nom), testVm: true, journal: true, seed: 7, now: 1794315600000 });
const etatSansRegle = jeu => { const S = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S)')), regle = S.eclosions; delete S.eclosions; return { regle, S }; };
const JOUEURS = 'Object.fromEntries(S.clubs.flatMap(c=>c.players).map(p=>[p.id,[p.age,p.rating,p.dev?.potential??null]]))';
let jeu = null;
const fermer = () => { jeu?.fermer(); jeu = null; };
after(() => { fermer(); fs.rmSync(base, { recursive: true, force: true }); });

test('une petite dose : les mieux notés des âges pauvres, jamais 90, niveau du jour inchangé', () => {
  jeu = ouvrir({ ...options('neuve'), eclosionsJeunes: true }); creer(jeu, 102);
  const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + src + ')'));
  assert.equal(lire('S.eclosions'), 1);
  const depart = jeu.bridge.vm.etat();
  const jouer = code => { jeu.bridge.vm.reprendre(depart); const avant = lire(JOUEURS), n = lire(code), graine = jeu.bridge.vm.seed(); return { avant, n, graine, apres: lire(JOUEURS) }; };
  const sans = jouer('(delete S.eclosions,nativePotentialEvolution.eclosion(S))');
  assert.equal(sans.n, 0, 'carrière sans la règle : personne');
  assert.deepEqual(sans.apres, sans.avant);
  const avec = jouer('nativePotentialEvolution.eclosion(S)'), encore = jouer('nativePotentialEvolution.eclosion(S)');
  assert.deepEqual(encore.apres, avec.apres, 'même carrière, mêmes éclosions');
  assert.equal(avec.graine, sans.graine, 'aucun tirage');
  const eclos = Object.keys(avec.apres).filter(id => JSON.stringify(avec.apres[id]) !== JSON.stringify(avec.avant[id]));
  assert.equal(eclos.length, avec.n);
  assert.ok(eclos.length > 0, 'des jeunes éclosent');
  for (const [age, plancher] of Object.entries(R.plancher)) {
    const classe = Object.entries(avec.avant).filter(([, x]) => x[0] === Number(age)), forts = classe.filter(([, x]) => x[2] >= R.seuil).length;
    const ici = eclos.filter(id => avec.avant[id][0] === Number(age));
    assert.ok(ici.length <= Math.max(0, Math.min(R.parAn, R.parGeneration - forts)), age + ' ans : ' + ici.length + ' éclosions, ' + forts + ' déjà promis');
    for (const id of ici) {
      const [a, b] = [avec.avant[id], avec.apres[id]];
      assert.equal(b[1], a[1], 'niveau du jour inchangé');
      assert.ok(a[1] >= plancher && a[2] < R.seuil, 'jeune déjà bon, sans grand avenir jusque-là');
      assert.ok(b[2] >= R.potentiel[0] && b[2] <= R.potentiel[1] && b[2] < 90, 'potentiel dans la fourchette');
    }
    const pire = Math.min(...ici.map(id => avec.avant[id][1]));
    assert.ok(classe.every(([id, x]) => x[2] >= R.seuil || ici.includes(id) || x[1] <= pire || !ici.length), 'les mieux notés d’abord');
  }
  assert.ok(eclos.every(id => R.plancher[avec.avant[id][0]] !== undefined), 'seulement de 20 à 24 ans');
});

test('chaque été : l’ouverture de saison du jeu fait éclore, une seule fois', () => {
  const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + src + ')')), depart = jeu.bridge.vm.etat();
  const ete = regle => { jeu.bridge.vm.reprendre(depart); jeu.bridge.vm.run((regle ? 'S.eclosions=1' : 'delete S.eclosions') + ';beginDevelopmentSeason();0'); return lire(JOUEURS); };
  const sans = ete(false), avec = ete(true), plus = Object.keys(avec).filter(id => avec[id][2] !== sans[id]?.[2]);
  assert.ok(plus.length > 0 && plus.length <= R.parAn * Object.keys(R.plancher).length, plus.length + ' éclosions');
  jeu.bridge.vm.reprendre(depart);
  fermer();
});

test('la règle suit la carrière : gardée à la reprise, jamais donnée à une carrière d’avant ; même monde à la création', () => {
  const cycle = (nom, creation) => {
    jeu = ouvrir({ ...options(nom), eclosionsJeunes: creation }); creer(jeu, 102);
    const cree = etatSansRegle(jeu); fermer();
    jeu = ouvrir({ ...options(nom), eclosionsJeunes: true }); jeu.call('snapshot'); // le jeu à jour rouvre la carrière
    const repris = etatSansRegle(jeu); fermer();
    return { cree, repris };
  };
  const neuve = cycle('n2', true), ancienne = cycle('ancienne', false);
  assert.deepEqual([neuve.cree.regle, neuve.repris.regle], [1, 1]);
  assert.deepEqual([ancienne.cree.regle, ancienne.repris.regle], [undefined, undefined], 'carrière d’avant : sans la règle, même dans le jeu à jour');
  assert.deepEqual(neuve.cree.S, ancienne.cree.S, 'rien d’autre ne change à la création');
});
