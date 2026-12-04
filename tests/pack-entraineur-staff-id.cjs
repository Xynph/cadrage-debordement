'use strict';
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { forDatabase } = require('../native/engine/staff.cjs');

test('Un pack Monde désigne le titulaire par sa fiche du registre', async t => {
  const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
  const mode = 'world-champ';
  try {
    const monde = jeu.call('new_career', { mode, club: 0 });
    const databaseId = monde.meta.database.id;
    const registre = forDatabase(databaseId).referenceRegistry.clubs;
    const ancien = registre[0].members.find(p => p.historical);
    const actifs = monde.staff.teams[105].members.filter(p => p.sourceStaffId).sort((a, b) => a.level - b.level);
    const designe = actifs[0], rival = actifs.at(-1);
    assert.ok(ancien && rival.level > designe.level, 'deux titulaires possibles, dont un rival mieux noté');
    const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=', 'base64');
    const sha256 = crypto.createHash('sha256').update(png).digest('hex');
    const manifest = {
      schema: 'cd-identity-pack-v2', id: 'banc-des-oyats', name: 'Banc des Oyats', version: '1',
      databaseId, rightsStatus: 'test-local', clubs: [], players: [],
      staff: [
        { id: ancien.id, name: 'Maël Brisejonc', portrait: 'visage', synthetic: true },
        { id: designe.sourceStaffId, role: 'Directeur Sportif', portrait: 'visage', synthetic: true },
        { id: rival.sourceStaffId, name: 'Elvor Brisejonc', role: 'Head Coach' },
      ],
      assets: [{ id: 'visage', path: 'visage.png', bytes: png.length, sha256 }],
    };
    const archive = boards => archivePack(path.join(jeu.dataDir, 'banc.zip'), { ...manifest, boards }, [['visage.png', png]]);
    const historique = { id: 'coach-0', staffId: ancien.id };
    const actif = { id: 'coach-105', staffId: designe.sourceStaffId };
    const cas = [
      ['membre d’un autre club', [{ ...actif, staffId: ancien.id }], /staff.*club 105/i],
      ['identifiant inconnu', [{ ...actif, staffId: 'world:staff:champ:brisejonc' }], /staff.*club 105/i],
      ['nom et identifiant', [{ ...actif, name: 'Virebrume' }], /nom.*identifiant|name.*staffId/i],
      ['deux désignations', [actif, { id: actif.id, name: 'Virebrume' }], /dupliqu/i],
      ['identifiant staff pour le président', [{ ...actif, id: 'pres-105' }], /Fichier refusé/],
    ];
    for (const [motif, boards, message] of cas) {
      await t.test(motif, () => {
        const res = jeu.brut('pack_inspect', { path: archive(boards), mode });
        assert.equal(res.ok, false);
        assert.match(res.error, message);
      });
    }
    await t.test('La fiche et les octets du portrait suivent les deux désignations', () => {
      const file = archive([historique, actif]);
      const preview = jeu.call('pack_inspect', { path: file, mode }).packs.preview;
      jeu.call('pack_install', { path: file, mode, digest: preview.digest });
      const etat = () => jeu.bridge.vm.run('JSON.stringify([S.staffCareer,S.clubDirections])');
      const avant = etat();
      const avec = jeu.call('pack_select', { scope: 'career', mode, id: preview.id });
      assert.equal(avec.clubLife.staffServices.direction.coach, manifest.staff[0].name);
      for (const [club, nom] of [[0, manifest.staff[0].name], [105, designe.name]]) {
        const sheet = jeu.call('club_sheet', { club }).clubSheet;
        assert.equal(sheet.coach, nom);
        if (club === 105) assert.equal(sheet.coachId, designe.id);
        else assert.equal(sheet.coachId, ancien.id);
        const fiche = avec.staff.teams[club].members.find(p => p.id === sheet.coachId)
          ?? avec.packs.coachProfiles?.[sheet.coachId];
        assert.equal(fiche?.name, nom);
        assert.deepEqual(fs.readFileSync(fiche.portraitPath), png);
      }
      assert.equal(etat(), avant);
      const sans = jeu.call('pack_select', { scope: 'career', mode, id: 'base' });
      assert.ok(!sans.packs.coachProfiles);
      assert.notEqual(jeu.call('club_sheet', { club: 0 }).clubSheet.coachId, ancien.id);
      assert.equal(etat(), avant);
      // Relecture du manifeste installé après modification de la seule appartenance.
      const installe = path.join(avec.meta.dataDir, 'packs', preview.id, 'manifest.json');
      const invalide = JSON.parse(fs.readFileSync(installe, 'utf8'));
      invalide.boards[actif.id].staffId = ancien.id;
      fs.writeFileSync(installe, JSON.stringify(invalide));
      assert.ok(!jeu.call('snapshot').packs.installed.some(p => p.id === preview.id));
    });
  } finally { jeu.fermer(); }
});
