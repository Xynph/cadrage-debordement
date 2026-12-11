'use strict';
// Deux membres du staff d'un même club n'ont jamais le même visage (11/12/2026) : la banque d'origine n'a que quatre
// visages par tranche d'âge, donc un staff de 18 en avait toujours deux identiques. L'affichage les distingue sans
// toucher à l'identité (identifiant, nom, âge) ni à la sauvegarde.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const staff = require('../native/engine/staff.cjs');

const PRENOMS = ['Ada', 'Bo', 'Cy', 'Di', 'Ed', 'Fy', 'Gu', 'Hu', 'Io', 'Jo', 'Ky', 'Lu', 'Mo', 'Ni', 'Ox', 'Pi', 'Qu', 'Ro', 'Su', 'Ty', 'Ur', 'Vi', 'Wo', 'Xu', 'Yo', 'Zu'];
const club = (n, age) => PRENOMS.slice(0, n).map((p, i) => ({ id: 'staff:7:' + p + i, name: p, role: 'coach', roleLabel: 'Entraîneur', appearanceId: 'staff:7:' + p + i, appearanceAge: age(i), age: age(i), clubId: 7 }));

test('Un staff de 18 : aucun visage en double après la correction, identité intacte', () => {
  const membres = club(18, i => 40 + (i * 7) % 35);
  const avant = new Set(membres.map(staff.cleVisage)).size;
  assert.ok(avant < membres.length, 'le jeu d\'essai doit contenir des doublons : ' + avant);
  const copie = membres.map(p => ({ ...p }));
  staff.dedoublerVisages(copie);
  assert.equal(new Set(copie.map(staff.cleVisage)).size, copie.length);
  copie.forEach((p, i) => { assert.equal(p.id, membres[i].id); assert.equal(p.name, membres[i].name); assert.equal(p.age, membres[i].age); });
});

test('Un staff de 26 dans la même tranche d\'âge : visages tous différents', () => {
  const copie = club(26, () => 55);
  staff.dedoublerVisages(copie);
  assert.equal(new Set(copie.map(staff.cleVisage)).size, copie.length);
});

test('Le premier garde son visage et le résultat est stable d\'un appel à l\'autre', () => {
  const a = club(18, i => 45 + (i * 3) % 25), b = club(18, i => 45 + (i * 3) % 25);
  const premier = staff.cleVisage(a[0]);
  staff.dedoublerVisages(a); staff.dedoublerVisages(b);
  assert.equal(staff.cleVisage(a[0]), premier);
  assert.deepEqual(a.map(p => [p.appearanceId, p.appearanceBankVersion, p.appearanceAge]), b.map(p => [p.appearanceId, p.appearanceBankVersion, p.appearanceAge]));
});
