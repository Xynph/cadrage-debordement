'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { createHash } = require('node:crypto');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { forDatabase } = require('../native/engine/staff.cjs');

test('Sans désignation, les titres et les portraits du pack laissent le titulaire en place', () => {
  const roles = [
    'Director of Rugby / Head Coach', "Men's Head Coach", 'Head Coach of Brumeval RFC',
    'Manager Général Sportif', 'Entraîneur principal et en charge des arrières',
    'Assistant Head Coach', 'Academy Head Coach', 'Head Coach of the Academy',
    'Head Coach of the Forwards', 'Head of Rugby Operations', 'Entraîneur principal des espoirs',
  ];
  const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
  try {
    const mode = 'world-champ';
    const base = jeu.call('new_career', { mode, club: 102 });
    const databaseId = base.meta.database.id;
    const coaches = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubs.map(c => S.clubDirections.clubs[c.id].coach))'));
    const staff = [], attendus = new Map();
    const ajouter = (club, entree, nom = coaches[club].name) => {
      staff.push(entree);
      attendus.set(club, { nom, id: coaches[club].id });
    };
    const ancien = forDatabase(databaseId).referenceRegistry.clubs[0].members.find(p => p.historical);
    ajouter(0, { id: ancien.id, portrait: 'photo', synthetic: true });
    const choisir = predicat => {
      for (const club of base.staff.teams) {
        if (attendus.has(club.id)) continue;
        const personne = club.members.find(p => p.sourceStaffId && predicat(p, coaches[club.id]));
        if (personne) return { club: club.id, id: personne.sourceStaffId };
      }
      assert.fail('membre de référence attendu dans un autre club');
    };
    const adjoint = choisir(p => p.role === 'assistant');
    ajouter(adjoint.club, { id: adjoint.id, name: 'Elvar Belcrin' });
    const titulaire = choisir((p, coach) => p.id === coach.id);
    ajouter(titulaire.club, { id: titulaire.id, name: 'Saëlan Brumesel' }, 'Saëlan Brumesel');
    for (const role of roles) {
      const autre = choisir((p, coach) => p.id !== coach.id);
      ajouter(autre.club, { id: autre.id, role });
    }
    const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=', 'base64');
    const manifest = { schema: 'cd-identity-pack-v2', id: 'titres-banc', name: 'Titres du banc',
      databaseId, version: '1', rightsStatus: 'test-local', clubs: [], players: [], staff,
      assets: [{ id: 'photo', path: 'photo.png', bytes: png.length, sha256: createHash('sha256').update(png).digest('hex') }] };
    const zip = archivePack(path.join(jeu.dataDir, 'titres.zip'), manifest, [['photo.png', png]]);
    const preview = jeu.call('pack_inspect', { path: zip, mode }).packs.preview;
    jeu.call('pack_install', { path: zip, digest: preview.digest, mode });
    jeu.call('pack_select', { scope: 'career', id: preview.id, mode });
    for (const [club, attendu] of attendus) {
      const sheet = jeu.call('club_sheet', { club }).clubSheet;
      assert.equal(sheet.coachId, attendu.id, 'titulaire du club ' + club);
      assert.equal(sheet.coach, attendu.nom, 'nom du titulaire du club ' + club);
    }
  } finally { jeu.fermer(); }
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
    const boards = cases.map(({ club }, index) => ({ id: 'coach-' + club, staffId: staff[index].id }));
    // Au club 21, un « Coach » plus fort concurrence le Manager désigné par son identifiant.
    const concurrent = clubs[21].members.filter(p => p.role === 'Entraîneur')[2];
    staff.push({ id: concurrent.id, role: 'Coach', name: 'Yorvan Nacregel' });
    const manifest = { schema: 'cd-identity-pack-v2', id: 'selection-banc', name: 'Sélection du banc',
      version: '1', databaseId, rightsStatus: 'test-local', clubs: [], players: [], assets: [], staff, boards };
    const zip = archivePack(path.join(jeu.dataDir, 'selection.zip'), manifest);
    const mode = 'world-champ';
    const preview = jeu.call('pack_inspect', { path: zip, mode }).packs.preview;
    jeu.call('pack_install', { path: zip, digest: preview.digest, mode });
    jeu.call('pack_select', { scope: 'creation', id: preview.id, mode });
    const model = jeu.call('new_career', { mode, club: 102 });
    for (const [index, { club, titre, role, nom, historique }] of cases.entries()) {
      await t.test((historique ? 'Ancien du registre' : (role || titre)) + ' au club ' + club, () => {
        const sheet = jeu.call('club_sheet', { club }).clubSheet;
        assert.equal(sheet.coach, nom);
        const source = staff[index].id;
        const membre = model.staff.teams[club].members.find(p => p.sourceStaffId === source);
        const profil = membre ?? model.packs.coachProfiles?.[source];
        assert.ok(profil, 'fiche consultable pour le titulaire du club ' + club);
        assert.equal(profil.name, nom);
        assert.equal(sheet.coachId, membre?.id ?? source);
      });
    }
  } finally { jeu.fermer(); }
});
