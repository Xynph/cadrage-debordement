'use strict';
// Prodiges de 15 ans (décision de Léo, 08/12/2026) : au centre de formation sans contrat (ni salaire, ni échéance, ni
// promotion, ni contrat Espoir) ; à 16 ans, le même jeune suit la règle des autres. Carrière Monde réelle, commandes
// publiques ; rejeu d'une ligne de journal sans la marque `prodigesSansContrat` : comme avant.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const H = require('./helpers/carriere-monde.cjs');

const jeu = H.ouvrir({ testVm: true, journal: true, savePolicy: 'mois' });
try {
  const vm = code => jeu.bridge.vm.run(code);
  const lire = expr => JSON.parse(vm('JSON.stringify(' + expr + ')'));
  let model = H.creer(jeu, 102);
  const prodige = lire('S.development.academy.find(p=>!p.injury).id'), id = JSON.stringify(prodige);
  const joueur = `S.development.academy.find(p=>p.id===${id})`;
  vm(`${joueur}.age=15;${joueur}.prodigy=true`);

  const ap = () => model.clubLife.academyPathways;
  const envoyer = (command, payload) => { const r = jeu.brut(command, payload); if (r.ok) model = r.model; return r; };
  const formation = (command, payload) => envoyer(command, { ...ap().context, playerId: prodige, confirmed: true, ...payload });
  jeu.call('save');
  const activation = envoyer('academy_activate', { ...ap().context, confirmed: true });
  assert.equal(activation.ok, true, activation.error);

  const ligne = () => model.decisions.development.academy.find(p => p.id === prodige);
  const parcours = () => ap().players.find(p => p.id === prodige);
  const etat = () => lire(`[S.clubs[S.club].cash,S.clubs[S.club].players.length,S.v78to81.contracts.length,${joueur}?.age??null]`);

  // À 15 ans : dans le centre, sans salaire ni échéance ni montant proposé.
  assert.ok(ligne(), 'le prodige est au centre');
  assert.equal(ligne().sansContrat, true, 'sans contrat');
  assert.equal('salary' in ligne(), false, 'aucun salaire');
  assert.equal('contractEnd' in ligne(), false, 'aucune échéance');
  assert.equal(parcours().sansContrat, true);
  assert.equal(parcours().promotionSalary, undefined, 'aucune offre professionnelle');
  assert.equal(parcours().contractFees, undefined, 'aucun contrat Espoir chiffré');
  assert.ok(!(model.clubLife.managerPlanning?.academy || []).some(p => p.id === prodige), 'hors des hypothèses de promotion');

  // Le moteur refuse toute signature, sans rien changer.
  const avant = etat();
  assert.equal(envoyer('promote_academy', { playerId: prodige, confirmed: true }).ok, false, 'promotion refusée');
  assert.equal(formation('academy_promote', { years: 2 }).ok, false, 'premier contrat pro refusé');
  assert.equal(formation('academy_contract', { years: 2 }).ok, false, 'contrat Espoir refusé');
  assert.deepEqual(etat(), avant, 'rien n’a bougé');

  // Journal : la marque est écrite ; sans elle, le rejeu suit l'ancienne règle.
  const journal = fs.readFileSync(path.join(model.meta.dataDir, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(JSON.parse);
  const activee = journal.find(l => l.c === 'academy_activate');
  assert.equal(activee?.prodigesSansContrat, true, 'marque de journal');
  vm('globalThis.nativeAncienProdiges=true');
  assert.equal(vm(`CDNativeAcademyGroups.sansContrat(${joueur})`), false, 'ancienne ligne : règle d’avant');
  const copie = lire('S');
  assert.equal(formation('academy_contract', { years: 1 }).ok, true, 'ancienne ligne : contrat signé comme avant');
  vm('delete globalThis.nativeAncienProdiges');
  assert.equal(vm(`CDNativeAcademyGroups.sansContrat(${joueur})`), true);
  assert.equal(copie.v78to81.contracts.length, 0);

  // 16 ans, au passage de saison (même vieillissement que les autres jeunes) : toujours au centre, contrats ouverts.
  vm(`ageDevelopmentPlayer(${joueur})`);
  assert.equal(lire(`${joueur}.age`), 16, 'toujours au centre à 16 ans');
  const espoir = formation('academy_contract', { years: 2 });
  assert.equal(espoir.ok, true, 'contrat Espoir à 16 ans : ' + espoir.error);
  assert.equal(ligne().sansContrat, undefined);
  assert.ok(Number.isFinite(ligne().salary), 'conditions du premier contrat affichées');
  assert.equal(parcours().contractFees.length, 3);
  assert.equal(parcours().promotionSalary.length, 3);
  vm('globalThis.professionalPlaces=()=>99');
  const pro = formation('academy_promote', { years: 2 });
  assert.equal(pro.ok, true, 'premier contrat pro à 16 ans : ' + pro.error);
  console.log('OK prodiges de 15 ans : sans contrat à 15 ans, règle commune à 16 ans, ancien rejeu inchangé');
} finally {
  jeu.fermer();
}
