'use strict';
// « Ton vestiaire » à la création, avec un pack d'identités (retour de Léo du 30/12/2026 : mauvais visages à l'écran du choix de
// la date de départ) : mêmes joueurs, mêmes noms et mêmes photos que dans la carrière créée ensuite. Pack d'exemple inventé.
const assert = require('node:assert/strict'), { createHash } = require('node:crypto'), fs = require('node:fs'), path = require('node:path');
const { archivePack } = require('./helpers/archive-pack.cjs'), { ouvrir } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true }), mode = 'world-champ', CLUB = 102, ROLES = ['leader', 'best', 'prospect'];
try {
  const databaseId = jeu.call('snapshot').meta.champDatabase.id;
  const base = jeu.call('club_preview', { club: CLUB }).meta.clubPreview.faces;
  for (const role of ROLES) assert.equal(base[role].portraitPath, undefined, 'sans pack : visage du jeu');
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=', 'base64');
  const sha256 = createHash('sha256').update(png).digest('hex');
  // Le pack ajoute un jeune très prometteur : la pépite change ; le cadre et le meilleur ont un nom et une photo.
  const ajoute = 'pack:temoin-1', noms = { [base.leader.id]: 'Aurèle Montbrise', [base.best.id]: 'Isidore Valcombe', [ajoute]: 'Côme Hautefeuille' };
  const file = archivePack(path.join(jeu.dataDir, 'vestiaire.zip'), {
    schema: 'cd-identity-pack-v2', id: 'vestiaire-temoin', name: 'Vestiaire témoin', version: '1', databaseId, rightsStatus: 'test-local', clubs: [], staff: [],
    players: Object.entries(noms).map(([id, name]) => ({ id, name, portrait: 'visage', synthetic: false })),
    assets: [{ id: 'visage', path: 'photos/visage.png', bytes: png.length, sha256 }],
    talents: { added: [{ id: ajoute, clubId: CLUB, position: 'Ailier', birthYear: 2008, statut: 'rotation', u20: 1, potential: [10, 99] }] },
  }, [['photos/visage.png', png]]);
  const pack = jeu.call('pack_inspect', { path: file, mode }).packs.preview;
  jeu.call('pack_install', { path: file, mode, digest: pack.digest });
  jeu.call('pack_select', { scope: 'creation', mode, id: pack.id });
  const faces = jeu.call('club_preview', { club: CLUB }).meta.clubPreview.faces;
  assert.equal(faces.leader.id, base.leader.id);
  assert.equal(faces.prospect.id, ajoute, 'la pépite ajoutée par le pack est dans le vestiaire');
  for (const role of ROLES) if (noms[faces[role].id]) {
    assert.equal(faces[role].name, noms[faces[role].id], role + ' : nom du pack');
    assert.ok(faces[role].portraitPath?.endsWith(path.join(pack.id, sha256 + '.png')), role + ' : photo du pack ' + faces[role].portraitPath);
    assert.deepEqual(fs.readFileSync(faces[role].portraitPath), png);
    assert.equal(faces[role].appearanceId, undefined, role + ' : plus de visage de la banque');
  }
  // La carrière créée a les mêmes joueurs, noms, photos et âges (les notes varient de ±3 à la création, l'écran le dit).
  const squad = new Map(jeu.call('new_career', { mode, club: CLUB, start: 'premiers-clubs' }).squad.map(p => [p.id, p]));
  for (const role of ROLES) {
    const p = squad.get(faces[role].id), f = faces[role];
    assert.ok(p, role + ' dans l’effectif');
    assert.deepEqual([f.name, f.portraitPath, f.pos, f.age], [p.name, p.portraitPath, p.pos, p.age], role + ' : comme dans la carrière');
  }
  // Retour au jeu de base : plus aucune trace du pack.
  jeu.call('pack_select', { scope: 'creation', mode, id: 'base' });
  assert.deepEqual(jeu.call('club_preview', { club: CLUB }).meta.clubPreview.faces, base, 'sans pack : comme avant');
} finally { jeu.fermer(); }
console.log('vestiaire de création : mêmes joueurs, noms et photos que la carrière');
