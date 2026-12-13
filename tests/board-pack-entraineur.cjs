'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const boards = require('../native/engine/board-identities.cjs');

const jeu = ouvrir({ testVm: true, simulation: true, hebdomadaire: true });
const mode = 'world-champ', club = 0, voisin = 103;
const nom = 'Naëlle Virebrume', autre = 'Izel Briselune';
try {
  const monde = jeu.call('new_career', { mode, club });
  const pack = {
    schema: 'cd-identity-pack-v2', id: 'banc-des-brumes', name: 'Banc des brumes',
    version: '1', databaseId: monde.meta.database.id, rightsStatus: 'test-local',
    clubs: [], players: [], staff: [], assets: [],
    boards: [{ id: 'coach-' + club, name: nom }, { id: 'coach-' + voisin, name: autre }],
  };
  const zip = archivePack(path.join(jeu.dataDir, 'banc.zip'), pack);
  const preview = jeu.call('pack_inspect', { path: zip, mode }).packs.preview;
  assert.equal(preview.counts.boards, 2);
  jeu.call('pack_install', { path: zip, mode, digest: preview.digest });

  // Les deux replis du jeu : un titulaire de base et un poste sans personne identifiée.
  const lire = source => jeu.bridge.vm.run(source);
  const titulaire = lire('S.clubDirections.clubs[0].coach.name');
  assert.match(lire('S.clubDirections.clubs[0].coach.id'), /^staff-career:generated:/);
  lire("Object.assign(S.clubDirections.clubs[103].coach, { id: null, name: 'Entraîneur de ' + S.clubs[103].name })");
  const etat = () => lire('JSON.stringify([S.clubDirections, S.staffCareer])');
  const avant = etat(), graine = jeu.bridge.vm.seed();
  const avec = jeu.call('pack_select', { mode, scope: 'career', id: preview.id });
  assert.equal(avec.clubLife.staffServices.direction.coach, nom, 'direction disponible dès l’ouverture de l’organigramme');
  assert.ok(!avec.staff.teams[club].members.some(p => p.name === nom), 'aucun recrutement par le pack');
  assert.equal(jeu.call('club_sheet', { club }).clubSheet.coach, nom);
  assert.equal(jeu.call('club_sheet', { club: voisin }).clubSheet.coach, autre);
  assert.equal(etat(), avant);
  assert.equal(jeu.bridge.vm.seed(), graine);

  const edition = { clubs: [{ id: club }, { id: voisin }] };
  for (const entry of [{ id: 'coach-99', name: nom }, { id: 'coach-00', name: nom },
    { id: 'coach-0', name: 'x'.repeat(81) }, { id: 'coach-0', name: '[nom]' },
    { id: 'coach-0', name: nom, level: 80 }]) {
    assert.throws(() => boards.ingest([entry], edition), /Fichier refusé/);
  }
  assert.throws(() => boards.ingest([pack.boards[0], pack.boards[0]], edition), /Fichier refusé/);
  assert.throws(() => boards.validateInstalled({ 'coach-0': { name: '<nom>' } }, edition), /Fichier refusé/);
  assert.ok(boards.ingest([{ id: 'coach-0', name: 'x'.repeat(80) }], edition));
  jeu.call('pack_select', { mode, scope: 'career', id: 'base' });
  assert.equal(jeu.call('club_sheet', { club }).clubSheet.coach, titulaire);
  assert.equal(etat(), avant);
  assert.equal(jeu.bridge.vm.seed(), graine);
  console.log('PASS entraîneur désigné, deux replis, organigramme, validation, retrait et staff inchangé.');
} finally {
  jeu.fermer();
}
