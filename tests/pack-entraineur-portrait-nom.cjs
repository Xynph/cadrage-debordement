'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Portrait d’un entraîneur désigné par son nom en Monde', async t => {
  const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
  const mode = 'world-champ', club = 105, autreClub = 0;
  try {
    const base = jeu.call('new_career', { mode, club });
    const nom = 'Eloën Rivebrise';
    const coach = { id: 'coach-' + club, name: nom, portrait: 'visage' };
    const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=', 'base64');
    const sha256 = createHash('sha256').update(png).digest('hex');
    const image = { id: 'visage', path: 'photos/banc.png', bytes: png.length, sha256 };
    function archive(boards, asset = image, bytes = png) {
      return archivePack(path.join(jeu.dataDir, 'portrait.zip'), {
        schema: 'cd-identity-pack-v2', id: 'banc-des-rives', name: 'Banc des Rives', version: '1',
        databaseId: base.meta.database.id, rightsStatus: 'test-local', clubs: [], players: [],
        staff: [], assets: [asset], boards,
      }, [[asset.path, bytes]]);
    }

    await t.test('La fiche du titulaire retrouve les octets du portrait après installation', () => {
      const file = archive([coach, { id: 'coach-' + autreClub, name: nom }]);
      const preview = jeu.call('pack_inspect', { path: file, mode }).packs.preview;
      jeu.call('pack_install', { path: file, mode, digest: preview.digest });
      const avec = jeu.call('pack_select', { scope: 'career', mode, id: preview.id });
      const sheet = jeu.call('club_sheet', { club }).clubSheet;
      assert.equal(sheet.coach, nom);
      assert.ok(sheet.coachId, 'le nom ouvre la fiche de cet entraîneur');
      const profil = avec.packs.coachProfiles[sheet.coachId];
      assert.equal(profil.id, sheet.coachId);
      assert.equal(profil.name, nom);
      const dossier = path.join(fs.realpathSync.native(avec.meta.dataDir), 'packs', preview.id);
      assert.equal(profil.portraitPath, path.join(dossier, sha256 + '.png'));
      assert.deepEqual(fs.readFileSync(profil.portraitPath), png);
      assert.equal(avec.clubLife.staffServices.direction.coach, nom);
      assert.ok(!avec.staff.teams[club].members.some(p => p.id === profil.id || p.name === nom));
      const homonyme = jeu.call('club_sheet', { club: autreClub }).clubSheet;
      assert.equal(homonyme.coach, nom);
      assert.equal(homonyme.coachId, null, 'le nom seul conserve son comportement');

      const sans = jeu.call('pack_select', { scope: 'career', mode, id: 'base' });
      assert.ok(!sans.packs.coachProfiles);
      assert.notEqual(jeu.call('club_sheet', { club }).clubSheet.coachId, sheet.coachId);
      jeu.call('pack_select', { scope: 'career', mode, id: preview.id });
      const corrompu = Buffer.from(png);
      corrompu[corrompu.length - 1] ^= 1;
      fs.writeFileSync(profil.portraitPath, corrompu);
      const apres = jeu.call('snapshot');
      assert.ok(!apres.packs.coachProfiles, 'le portrait altéré invalide la présentation active');
      assert.ok(!apres.packs.installed.some(p => p.id === preview.id));
    });

    await t.test('L’import refuse les désignations et les médias invalides', () => {
      const staffId = base.staff.teams[club].members.find(p => p.sourceStaffId).sourceStaffId;
      for (const [entry, motif] of [
        [{ ...coach, portrait: 'absent' }, /directions : .*portrait.*inconnu/i],
        [{ id: coach.id, staffId, portrait: 'visage' }, /directions : .*portrait/i],
        [{ ...coach, synthetic: true }, /directions : /],
        [{ ...coach, id: 'pres-' + club }, /directions : /],
        [{ ...coach, id: 'ds-' + club }, /directions : /],
      ]) {
        const refus = jeu.brut('pack_inspect', { mode, path: archive([entry]) });
        assert.equal(refus.ok, false);
        assert.match(refus.error, motif);
      }
      const faux = Buffer.from('image absente');
      const asset = { ...image, bytes: faux.length, sha256: createHash('sha256').update(faux).digest('hex') };
      for (const [file, motif] of [
        [() => archive([coach], asset, faux), /image invalide/i],
        [() => archive([coach], { ...image, path: '../photo.png' }), /chemin ZIP interdit/i],
      ]) {
        const refus = jeu.brut('pack_inspect', { mode, path: file() });
        assert.equal(refus.ok, false);
        assert.match(refus.error, motif);
      }
    });
  } finally { jeu.fermer(); }
});
