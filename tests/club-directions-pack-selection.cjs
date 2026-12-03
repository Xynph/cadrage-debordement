'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { forDatabase } = require('../native/engine/staff.cjs');

test('Titres composés du titulaire, d’un spécialiste et d’une équipe de jeunes', () => {
  const { staffCoachNames } = require('../native/engine/pack-coaches.cjs');
  const club = { id: 21, members: [
    { id: 'principal', name: 'Alvir Ronceterre', level: 50 },
    { id: 'adjoint', name: 'Sorrel Sableciel', role: 'Coach', level: 75 },
  ] };
  const adjoint = 'Elvar Belcrin', pack = { adjoint: { name: adjoint } };
  const roles = [
    'Director of Rugby / Head Coach', "Men's Head Coach", 'Head Coach of Brumeval RFC',
    'Manager Général Sportif', 'Entraîneur principal et en charge des arrières',
    'Assistant Head Coach', 'Academy Head Coach', 'Head Coach of the Academy',
    'Head Coach of the Forwards', 'Head of Rugby Operations', 'Entraîneur principal des espoirs',
  ];
  const noms = roles.map(role => {
    club.members[0].role = role;
    return staffCoachNames(pack, { clubs: [club] }).get(club.id)?.name;
  });
  assert.deepEqual(noms, roles.map((_, i) => i < 5 ? club.members[0].name : adjoint));
});

test('Choix affiché de l’entraîneur avec les identités du staff en Monde', async t => {
  const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
  try {
    const databaseId = jeu.bridge.vm.run("CDWorldEditions.forMode('world-champ').id");
    const clubs = forDatabase(databaseId).referenceRegistry.clubs;
    const cases = [
      { club: 0, titre: 'Manager - Entraîneur', nom: 'Elvor Brumelune', historique: true },
      { club: 30, titre: 'Head of Rugby', nom: 'Sovel Brumecime' },
      { club: 2, titre: "Manager de l'équipe première", role: 'MANAGER DE L’ÉQUIPE PREMIERE', nom: 'Tamire Valnuage' },
      { club: 50, titre: 'Capo Allenatore', role: 'CAPO ALLENATORE', nom: 'Velsan Virelune' },
      { club: 25, titre: 'ENTRAÎNEUR GÉNÉRAL', role: 'ENTRAINEUR GENERAL', nom: 'Elmin Ronceterre' },
      { club: 40, titre: 'Head Coach', nom: 'Joril Ormebrume' },
      { club: 15, titre: 'Entraîneur en chef', role: 'Entraîneur principal', nom: 'Odrel Nacreval' },
      { club: 21, titre: 'Entraîneur', role: 'Manager', nom: 'Selvir Brisegivre' },
    ];
    const staff = cases.map(({ club, titre, historique, role, nom }) => {
      const source = clubs[club].members.find(p => p.role === titre);
      assert.ok(source, 'fiche de référence attendue pour ' + titre);
      if (historique) assert.equal(source.historical, true);
      return { id: source.id, name: nom, ...(role ? { role } : {}) };
    });
    // Au club 21, un « Coach » plus fort concurrence le Manager désigné par son titre.
    const concurrent = clubs[21].members.filter(p => p.role === 'Entraîneur')[2];
    staff.push({ id: concurrent.id, role: 'Coach', name: 'Yorvan Nacregel' });
    const manifest = { schema: 'cd-identity-pack-v2', id: 'selection-banc', name: 'Sélection du banc',
      version: '1', databaseId, rightsStatus: 'test-local', clubs: [], players: [], assets: [], staff };
    const zip = archivePack(path.join(jeu.dataDir, 'selection.zip'), manifest);
    const mode = 'world-champ';
    const preview = jeu.call('pack_inspect', { path: zip, mode }).packs.preview;
    jeu.call('pack_install', { path: zip, digest: preview.digest, mode });
    jeu.call('pack_select', { scope: 'creation', id: preview.id, mode });
    const model = jeu.call('new_career', { mode, club: 102 });
    for (const { club, titre, role, nom, historique } of cases) {
      await t.test((historique ? 'Ancien du registre' : (role || titre)) + ' au club ' + club, () => {
        const sheet = jeu.call('club_sheet', { club }).clubSheet;
        assert.equal(sheet.coach, nom);
        const member = model.staff.teams[club].members.find(p => p.name === nom);
        assert.equal(sheet.coachId, member?.id ?? null);
      });
    }
    await t.test('Seul le nom ou le titre pertinent réouvre le choix du titulaire', () => {
      const { staffCoachNames } = require('../native/engine/pack-coaches.cjs');
      const registry = { clubs: [{ id: 21, members: [
        { id: 'principal', name: 'Orvan Briselune', role: 'Head Coach', level: 50 },
        { id: 'assistant', name: 'Sorrel Sableciel', role: 'Assistant Head Coach', level: 75 },
        { id: 'ancien', name: 'Elvor Brumelune', role: 'Manager', level: 75, historical: true },
      ] }] };
      assert.equal(staffCoachNames({ assistant: { name: 'Elvar Belcrin' } }, registry).size, 0);
      assert.equal(staffCoachNames({ ancien: { portrait: 'photo.png' } }, registry).size, 0);
      const principal = { name: 'Saëlan Brumesel', coachId: null };
      assert.deepEqual(staffCoachNames({ principal: { name: principal.name } }, registry).get(21), principal);
    });
  } finally { jeu.fermer(); }
});
