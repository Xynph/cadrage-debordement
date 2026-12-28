'use strict';
// Gabi est le seul adjoint du manager (audit du 28/12) : un membre du staff titré « adjoint » s'affiche sous un autre titre
// dans la ligne envoyée à l'interface, sans toucher à la sauvegarde ; au club du manager, personne d'autre n'est
// « entraîneur principal ».
const assert = require('node:assert/strict');
const staff = require('../native/engine/staff.cjs');
const completion = require('../native/engine/staff-completion.cjs').factory();
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const exportText = JSON.stringify({ role: 'Entraîneur adjoint' });
const ligne = staff.titresAdjoint(JSON.stringify({ exportText, a: 'Entraîneur adjoint', b: 'Entraîneur adjoint des avants',
  c: 'Ton entraîneur adjoint, X.', d: 'Gabi, ton adjoint' }));
assert.deepEqual(JSON.parse(ligne), { exportText, a: 'Entraîneur coordinateur', b: 'Entraîneur des avants',
  c: 'Ton entraîneur coordinateur, X.', d: 'Gabi, ton adjoint' });
assert.equal(completion.titreChezMoi('Entraîneur Principal'), 'Entraîneur coordinateur');
assert.equal(completion.titreChezMoi('Entraîneur principal et en charge des arrières'), 'Entraîneur des arrières');
assert.equal(completion.titreChezMoi('Entraîneur principal des espoirs'), 'Entraîneur principal des espoirs');

// Modèle complet (présentation comprise) : ni mode rapide ni modèle réduit.
const jeu = ouvrir({ seed: 2812, testVm: true });
const model = jeu.call('new_career', { mode: 'world-champ', club: 29 });
const lu = JSON.parse(jeu.bridge.handle.afficher(JSON.stringify(model)));
const titres = lu.staff.teams.find(t => t.id === lu.club.id).members.map(p => String(p.roleLabel || p.role));
assert.ok(titres.length, 'staff du club');
assert.deepEqual(titres.filter(t => /adjoint|entra[iî]neur principal|head coach/i.test(t)), []);
console.log('staff-gabi-seul-adjoint PASS');
process.exit(0);
