'use strict';
// Un joueur, un visage, dans toutes les lectures du jeu (01/01/2027) : effectif et dossier, fiche d'un club, feuille de
// match, prêts, marché, cartes et comptes rendus. Le visage comparé est celui que l'interface dessine (regen_portrait.gd) :
// identifiant d'apparence, banque, carrure, ou la photo d'un pack. Avec et sans pack (pack d'exemple inventé).
const assert = require('node:assert/strict'), { createHash } = require('node:crypto'), path = require('node:path');
const { archivePack } = require('./helpers/archive-pack.cjs'), { ouvrir } = require('./helpers/carriere-monde.cjs');
const portraits = require('../native/engine/portraits.cjs'), { createLooks } = require('../native/engine/portrait-looks.cjs');

const dit = v => v === undefined || v === null ? '' : String(v);
const visage = (o, id) => {
  if (o.portraitPath) return 'photo ' + o.portraitPath;
  const a = dit(o.appearanceId) || dit(o.sourcePlayerId) || id, banque = o.appearanceBankVersion === 2 ? 2 : 1;
  return [banque, portraits.hash(a) % (banque === 2 ? 160 : 32), a, typeof o.appearanceBuild === 'number' ? o.appearanceBuild : ''].join('|');
};

// Lignes réduites et visages rangés à part : les formes que la carrière de départ ne produit pas.
{
  const looks = createLooks({ project: () => ({}), origin: () => null });
  const joueur = { id: 'j1', name: 'Témoin Un', pos: 'Pilier droit', age: 27, appearanceId: 'vtemoin' }, connu = id => id === 'j1' ? joueur : undefined;
  const lu = looks.apply({
    effectif: [{ ...joueur }],
    vide: { ...joueur, appearanceId: null, appearanceBankVersion: null, appearanceBuild: null, portraitPath: null },
    reduite: { id: 'j1', name: 'Témoin Un', pos: 'Talonneur' },
    carte: { id: 'j1', name: 'Témoin Un', pos: 'Pilier droit', age: 27, look: { appearanceId: 'vtemoin' } },
    essai: { id: 'j1', name: 'Témoin Un', look: {} },
    photo: { id: 'j1', name: 'Témoin Un', pos: 'Pilier droit', age: 27, portraitPath: '/photo.png', look: {} },
    parti: { id: 'j2', name: 'Témoin Deux', pos: 'Ailier', age: 30, look: { appearanceId: 'vparti' } },
    staff: { id: 'j1', name: 'Témoin Un', role: 'Adjoint' },
  }, true, connu);
  const attendu = visage(lu.effectif[0], 'j1');
  assert.match(attendu, /^2\|/, 'banque des carrières Monde');
  for (const [nom, o] of [['ligne aux champs vides', lu.vide], ['ligne réduite, autre poste', lu.reduite], ['carte', lu.carte],
    ['visage de la carte', lu.carte.look], ['marqueur d’un compte rendu', lu.essai.look]]) assert.equal(visage(o, 'j1'), attendu, nom);
  assert.equal(visage(lu.photo.look, 'j1'), 'photo /photo.png', 'la photo suit le visage rangé à part');
  assert.equal(lu.photo.appearanceId, undefined, 'la photo reste seule');
  assert.equal(visage(lu.parti.look, 'j2'), visage(lu.parti, 'j2'), 'joueur disparu : un seul visage sur sa carte');
  assert.deepEqual(lu.staff, { id: 'j1', name: 'Témoin Un', role: 'Adjoint' }, 'le staff n’est pas touché');
  assert.deepEqual(joueur, { id: 'j1', name: 'Témoin Un', pos: 'Pilier droit', age: 27, appearanceId: 'vtemoin' }, 'la carrière n’est pas touchée');
}

// Ces deux listes ne dessinent pas de visage à partir de leur ligne (initiales, ou joueur de l'effectif).
const SANS_VISAGE = ['coachNotebook.targets', 'managerPlanning'];
const jeu = ouvrir({ testVm: true }), mode = 'world-champ', CLUB = 0;
try {
  const databaseId = jeu.call('snapshot').meta.champDatabase.id;
  let m = jeu.call('new_career', { mode, club: CLUB });
  const avant = m.meta, sauvegarde = jeu.call('export').meta.exportText, etat = JSON.parse(sauvegarde).state;
  const joueurs = new Set(etat.clubs.flatMap(c => c.players.map(p => p.id)));
  assert.ok(avant, 'carrière créée');
  // Toutes les lectures ; id → visage → chemins où il est montré.
  const lire = () => {
    const vus = new Map(), lus = {};
    const parcours = (o, chemin) => {
      if (!o || typeof o !== 'object') return;
      if (Array.isArray(o)) return o.forEach(x => parcours(x, chemin + '[]'));
      if (SANS_VISAGE.some(s => chemin.includes(s))) return;
      if (joueurs.has(o.id) && typeof o.name === 'string' && (o.pos !== undefined || o.appearanceId !== undefined)) {
        const v = visage(o, o.id);
        if (!vus.has(o.id)) vus.set(o.id, new Map());
        if (!vus.get(o.id).has(v)) vus.get(o.id).set(v, new Set());
        vus.get(o.id).get(v).add(chemin);
        lus[chemin] = (lus[chemin] || 0) + 1;
      }
      for (const [k, v] of Object.entries(o)) parcours(v, chemin + '.' + k);
    };
    parcours(jeu.call('snapshot'), 'modele');
    for (const club of [0, 1, 2]) parcours(jeu.call('club_sheet', { club }).clubSheet, 'ficheClub');
    for (const [commande, cle] of [['prets_sheet', 'pretsSheet'], ['prets_entrants_sheet', 'pretsEntrantsSheet'], ['base_joueurs', 'baseJoueurs'], ['effectif_juillet', 'effectifJuillet']])
      parcours(jeu.call(commande)[cle], cle);
    const rencontre = jeu.call('club_sheet', { club: CLUB }).clubSheet.fixtures[0];
    parcours(jeu.call('match_sheet', { fixture: rencontre.id || rencontre.fixtureId }).matchSheet, 'rencontre');
    return { vus, lus };
  };
  const verifier = (titre, { vus, lus }) => {
    for (const debut of ['modele.squad', 'ficheClub.squad', 'rencontre.', 'pretsSheet.']) assert.ok(Object.keys(lus).some(c => c.startsWith(debut)), titre + ' : lecture ' + debut + ' parcourue');
    const differents = [...vus].filter(([, v]) => v.size > 1);
    const detail = differents.slice(0, 5).map(([id, v]) => id + ' → ' + [...v].map(([x, c]) => x + ' (' + [...c].slice(0, 3).join(', ') + ')').join('  ≠  '));
    assert.equal(differents.length, 0, titre + ' : ' + differents.length + ' joueurs à plusieurs visages sur ' + vus.size + '\n' + detail.join('\n'));
    return vus;
  };
  verifier('sans pack', lire());
  assert.equal(jeu.call('export').meta.exportText, sauvegarde, 'lecture seule : la carrière n’a pas bougé');

  // Avec un pack : quelques joueurs de trois clubs ont une photo, les autres gardent leur visage.
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=', 'base64');
  const sha256 = createHash('sha256').update(png).digest('hex');
  const photos = [0, 1, 2].flatMap(c => etat.clubs[c].players.slice(0, 5).map(p => p.id));
  const file = archivePack(path.join(jeu.dataDir, 'visages.zip'), {
    schema: 'cd-identity-pack-v2', id: 'visages-temoin', name: 'Visages témoin', version: '1', databaseId, rightsStatus: 'test-local', clubs: [], staff: [],
    players: photos.map((id, i) => ({ id, name: 'Témoin Photo ' + i, portrait: 'visage', synthetic: false })),
    assets: [{ id: 'visage', path: 'photos/visage.png', bytes: png.length, sha256 }],
  }, [['photos/visage.png', png]]);
  const pack = jeu.call('pack_inspect', { path: file, mode }).packs.preview;
  jeu.call('pack_install', { path: file, mode, digest: pack.digest });
  jeu.call('pack_select', { scope: 'career', mode, id: pack.id });
  const vus = verifier('avec pack', lire());
  for (const id of photos) assert.match([...vus.get(id).keys()][0], /^photo /, id + ' : photo du pack partout');
  console.log('un joueur, un visage : ' + vus.size + ' joueurs comparés, sans et avec pack');
} finally { jeu.fermer(); }
