'use strict';
// Pack d'identités inventé couvrant toutes les rubriques : chaque identifiant connu reçoit un nom unique (aucun nom réel) et,
// quand la rubrique l'admet, une image. Sert aux tests qui cherchent les endroits du modèle qui ignorent le pack.
const fs = require('node:fs'), path = require('node:path'), { createHash } = require('node:crypto');
const media = require('../../native/engine/media-packs.cjs'), staffRegistry = require('../../native/engine/staff.cjs');
const leagues = require('../../native/engine/competition-identities.cjs'), press = require('../../native/engine/press-identities.cjs');
const venues = require('../../native/engine/venue-identities.cjs'), records = require('../../native/engine/records-identities.cjs');
const legacy = require('../../native/engine/world-legacy-aliases.json');
const { archivePack } = require('./archive-pack.cjs');

const engine = f => JSON.parse(fs.readFileSync(path.join(__dirname, '../../native/engine', f), 'utf8'));
function champDatabase() {
  const ext = require('../../native/engine/world-pacific-registry.cjs');
  return ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(ext.extendWorldRegistry(engine('world-registry.json'),
    engine('world-pacific-extension.json')), engine('world-japan-extension.json')), engine('world-nationale-extension.json')), engine('world-champ-extension.json'));
}
// Code en lettres (sans chiffre) : 0 -> Aa, 1 -> Ab...
const code = n => { let s = ''; do { s = String.fromCharCode(97 + n % 26) + s; n = Math.floor(n / 26); } while (n > 0); s = s.padStart(3, 'a'); return s[0].toUpperCase() + s.slice(1); };

function packComplet(dossier) {
  const database = champDatabase(), png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=', 'base64');
  const sha256 = createHash('sha256').update(png).digest('hex');
  const players = [...database.clubs.flatMap(c => c.players), ...(database.id === legacy.databaseId && database.version === 5 ? Object.values(legacy.aliases).map(r => r.player) : [])];
  const staff = staffRegistry.forDatabase(database.id).referenceRegistry.clubs.flatMap(c => c.members);
  const uniques = list => [...new Map(list.map(p => [p.id, p])).values()];
  const ajoutes = [{ id: 'pack:balayage-1', clubId: 102, position: 'Ailier', birthYear: 2008, statut: 'rotation', u20: 1, potential: [10, 99] },
    { id: 'pack:balayage-2', clubId: 102, position: 'Demi d’ouverture', birthYear: 2000, statut: 'rotation', u20: 0 }];
  const catalogue = press.defaultCatalogue(), lieux = venues.defaultCatalogue(), historiques = [...records.baseNames()];
  const manifest = {
    schema: 'cd-identity-pack-v5', id: 'balayage-complet', name: 'Balayage complet', version: '1', databaseId: database.id, rightsStatus: 'test-local',
    clubs: database.clubs.map((c, i) => ({ id: c.id, name: 'Vixclub ' + code(i), abbr: 'VX' + code(i).toUpperCase(), city: 'Vixville ' + code(i), stadium: 'Vixarena ' + code(i), logo: 'image' })),
    players: [...uniques(players), ...ajoutes].map((p, i) => ({ id: p.id, name: 'Zorul Vixen' + code(i).toLowerCase(), portrait: 'image', synthetic: false })),
    staff: uniques(staff).map((p, i) => ({ id: p.id, name: 'Wiral Staffix' + code(i).toLowerCase(), portrait: 'image', synthetic: false })),
    competitions: [...leagues.allowedPack(database, true)].map((id, i) => ({ id, name: 'Vixcoupe ' + code(i), shortName: 'Vc ' + code(i), logo: 'image' })),
    press: { journalists: [...catalogue.journalists.keys()].map((id, i) => ({ id, name: 'Xavel Plumix' + code(i).toLowerCase() })),
      outlets: [...catalogue.outlets.keys()].map((id, i) => ({ id, name: 'Vixgazette ' + code(i) })) },
    boards: database.clubs.flatMap((c, i) => [{ id: 'pres-' + c.id, name: 'Yvor Presidix' + code(i).toLowerCase() }, { id: 'ds-' + c.id, name: 'Yvor Directix' + code(i).toLowerCase() }]),
    records: { noms: historiques.map((de, i) => ({ de, vers: 'Ulric Legendix' + code(i).toLowerCase() })) },
    venues: [...lieux.venues.keys()].map((id, i) => ({ id, name: 'Vixenceinte ' + code(i) })),
    talents: { added: ajoutes },
    assets: [{ id: 'image', path: 'photos/image.png', bytes: png.length, sha256 }],
  };
  const file = archivePack(path.join(dossier, 'balayage.zip'), manifest, [['photos/image.png', png]]);
  // Noms du jeu de base que le pack remplace (journalistes, records, dirigeants compris).
  const remplaces = new Set([...players, ...staff, ...database.clubs].map(p => p.name));
  for (const j of catalogue.journalists.values()) remplaces.add(j.name);
  for (const o of catalogue.outlets.values()) remplaces.add(o);
  for (const n of historiques) remplaces.add(n);
  for (const n of lieux.venues.values()) remplaces.add(n);
  for (const c of database.clubs) if (c.stadium) remplaces.add(c.stadium);
  return { file, manifest, database, remplaces };
}

module.exports = { packComplet };
