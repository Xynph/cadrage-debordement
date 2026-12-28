'use strict';
// Salaires crédibles et jeunes du centre sous les pros (S.salairesCredibles, audit du 28/12, gestion point 4).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('../native/engine/starting-salaries.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const forces = [{ id: 0, division: 'elite', base: 80 }, { id: 1, division: 'elite', base: 70 }];
const effectif = club => Array.from({ length: 40 }, (_, i) => ({ id: 'j' + club + '-' + i, rating: 78 - Math.floor(i / 2), fam: i % 9, age: 20 + i % 14, salary: 1 }));
const etat = credible => ({ season: 1, round: 0, live: null, ...(credible ? { salairesCredibles: 1 } : {}), clubs: [{ id: 0, players: effectif(0) }, { id: 1, players: effectif(1) }] });

test('À niveau égal, l’écart de salaire dû à l’histoire du joueur est resserré', () => {
  const ecart = credible => {
    const a = Array.from({ length: 400 }, (_, i) => M.detail({ id: 'j' + i, rating: 75, fam: 3, age: 27 }, 1, credible).annuel).sort((x, y) => x - y);
    return a[380] / a[20];
  };
  assert.ok(ecart(false) > 2.2);
  assert.ok(ecart(true) < 1.7);
});

test('Plancher de championnat : posé sur les nouvelles carrières seulement', () => {
  const avant = etat(false), apres = etat(true);
  M.apply(avant, forces); M.apply(apres, forces);
  assert.equal(avant.startingSalaries.plancher, undefined);
  const plancher = apres.startingSalaries.plancher.elite;
  assert.ok(plancher >= 8000 && plancher <= 18000);
  for (const joueur of apres.clubs.flatMap(c => c.players)) assert.ok(joueur.salary * 52 >= plancher - 520);
  assert.ok(M.plancherHebdo(apres, 'elite') * 52 >= plancher - 520);
});

test('Jeune promu : contrat espoir du club, sous la médiane des titulaires ; carrière d’avant : rien', () => {
  const avant = etat(false), apres = etat(true);
  M.apply(avant, forces); M.apply(apres, forces);
  const jeune = { id: 'youth-0', rating: 62, fam: 3, age: 18 };
  assert.equal(M.jeune(avant, forces, 0, jeune), null);
  const salaire = M.jeune(apres, forces, 0, jeune), pros = apres.clubs[0].players.map(p => p.salary).sort((a, b) => a - b);
  assert.ok(salaire < pros[20], salaire + ' contre ' + pros[20]);
  assert.ok(M.jeune(apres, forces, 0, jeune, null, 3) > salaire);
});

test('Jeunes du centre : sous les pros selon l’âge, sans toucher aux plus âgés', () => {
  const pros = Array.from({ length: 31 }, () => ({ rating: 68 }));
  const jeunes = [16, 17, 18, 19, 20].map(age => ({ age, rating: 66 }));
  jeunes.push({ age: 16, rating: 70 });
  M.jeunesSousLesPros([{ pros, jeunes }]);
  assert.deepEqual(jeunes.map(p => p.rating), [58, 58, 62, 65, 66, 58]);
});

test('Vrai moteur : nouvelle carrière, promotion et reprise identiques', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaires-'));
  const options = { salairesCredibles: true, journal: true, testVm: true, dataDir };
  const lire = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify({marque:S.salairesCredibles,pros:S.clubs[S.club].players.map(p=>({id:p.id,note:p.rating,salaire:p.salary})),jeunes:S.development.academy.map(p=>({id:p.id,age:p.age,note:p.rating}))})'));
  let jeu = ouvrir(options);
  try {
    const modele = creer(jeu, 29);
    const depart = lire(jeu), notes = depart.pros.map(p => p.note).sort((a, b) => a - b), salaires = depart.pros.map(p => p.salaire).sort((a, b) => a - b);
    assert.equal(depart.marque, 1);
    const mediane = notes[notes.length >> 1];
    for (const j of depart.jeunes) if (j.age <= 17) assert.ok(j.note <= mediane - 10, j.id + ' : ' + j.note + ' contre ' + mediane);
    const vue = modele.decisions.development.academy[0];
    assert.ok(vue.salary < salaires[salaires.length >> 1], 'salaire affiché du jeune sous la médiane des pros');
    jeu.call('promote_academy', { playerId: vue.id, confirmed: true });
    const apres = lire(jeu);
    assert.equal(apres.pros.find(p => p.id === vue.id).salaire, vue.salary);
    jeu.fermer();
    jeu = ouvrir(options);
    jeu.call('snapshot');
    assert.deepEqual(lire(jeu), apres);
  } finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});
