'use strict';
// « Nouvelle carrière » relance le moteur (career-slots.cjs). Avant le 07/12/2026, chaque relance relisait et rehachait
// toutes les images de chaque fichier de données importé (≈ 4 s de blocage pour ~8 000 images). La vérification complète
// est maintenant prouvée sur disque (packs/.verifications) : un moteur relancé ne relit aucune image tant que rien n'a
// changé, et tout média modifié, corrompu ou remplacé est vérifié de nouveau, jamais servi périmé.
// Compte les lectures d'images du fichier (aucun seuil de temps).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), zlib = require('node:zlib'), crypto = require('node:crypto');
const media = require('../native/engine/media-packs.cjs');
const { createBridge } = require('../native/engine/worker.cjs');

const MODE = 'world-champ';
// Petite image PNG valide d'une couleur (chaque couleur donne un fichier, donc une empreinte, différent).
function png(r, g, b) {
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type, 'ascii'), data]), out = Buffer.alloc(8 + data.length + 4);
    out.writeUInt32BE(data.length, 0); body.copy(out, 4); out.writeUInt32BE(media.crc32(body), 8 + data.length);
    return out;
  };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(1, 0); ihdr.writeUInt32BE(1, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(Buffer.from([0, r, g, b]))), chunk('IEND', Buffer.alloc(0))]);
}
function archive(file, entries) {
  const blocks = [], central = []; let offset = 0;
  for (const [name, data] of entries) {
    const n = Buffer.from(name), l = Buffer.alloc(30), c = Buffer.alloc(46), crc = media.crc32(data);
    l.writeUInt32LE(0x04034b50); l.writeUInt16LE(20, 4); l.writeUInt16LE(0x800, 6); l.writeUInt32LE(crc, 14); l.writeUInt32LE(data.length, 18); l.writeUInt32LE(data.length, 22); l.writeUInt16LE(n.length, 26);
    c.writeUInt32LE(0x02014b50); c.writeUInt16LE(20, 4); c.writeUInt16LE(20, 6); c.writeUInt16LE(0x800, 8); c.writeUInt32LE(crc, 16); c.writeUInt32LE(data.length, 20); c.writeUInt32LE(data.length, 24); c.writeUInt16LE(n.length, 28); c.writeUInt32LE(offset, 42);
    blocks.push(l, n, data); central.push(c, n); offset += 30 + n.length + data.length;
  }
  const cd = Buffer.concat(central), end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50); end.writeUInt16LE(entries.length, 8); end.writeUInt16LE(entries.length, 10); end.writeUInt32LE(cd.length, 12); end.writeUInt32LE(offset, 16);
  fs.writeFileSync(file, Buffer.concat([...blocks, cd, end]));
  return file;
}

test('Moteur relancé : les images du fichier importé ne sont relues que si elles ont changé', () => {
  const racine = fs.realpathSync.native(fs.mkdtempSync(path.join(process.env.CD_WORLD_TEST_ROOT || os.tmpdir(), 'rl27-verification-relance-')));
  const profil = path.join(racine, 'PrototypeGodot');
  let seq = 0, bridge = null;
  const ouvrir = () => { bridge = createBridge({ dataDir: profil, seed: 2027, now: 1788134400000 }); };
  const fermer = () => { if (bridge) bridge.close(); bridge = null; };
  const good = (command, payload = {}) => { const r = bridge.handle({ id: ++seq, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  // Lectures des images du fichier installé pendant `action` (nom = empreinte SHA-256 + extension).
  let dossier = '';
  const lectures = action => {
    const original = fs.readFileSync; let n = 0;
    fs.readFileSync = function compte(file, ...args) {
      if (typeof file === 'string' && dossier && path.dirname(path.resolve(file)) === dossier && /^[0-9a-f]{64}\.png$/.test(path.basename(file))) n++;
      return original.call(this, file, ...args);
    };
    try { action(); } finally { fs.readFileSync = original; }
    return n;
  };
  try {
    ouvrir();
    const depart = good('snapshot');
    const clubs = depart.meta.champCatalogue.filter(c => c.playable !== false).slice(0, 3);
    assert.equal(clubs.length, 3, 'Catalogue de création disponible sans carrière');
    const images = [png(200, 30, 30), png(30, 200, 30), png(30, 30, 200)];
    const manifest = {
      schema: 'cd-identity-pack-v2', id: 'temoin-relance', name: 'Témoin relance', version: '1', databaseId: depart.meta.champDatabase.id, rightsStatus: 'test-local',
      clubs: clubs.map((c, i) => ({ id: c.id, name: 'Club témoin ' + (i + 1), logo: 'logo' + i })), players: [], staff: [],
      assets: images.map((data, i) => ({ id: 'logo' + i, path: 'logo' + i + '.png', sha256: crypto.createHash('sha256').update(data).digest('hex'), bytes: data.length })),
    };
    const zip = archive(path.join(racine, 'temoin.zip'), [['pack.json', Buffer.from(JSON.stringify(manifest))], ...images.map((data, i) => ['logo' + i + '.png', data])]);
    const preview = good('pack_inspect', { path: zip, mode: MODE }).packs.preview;
    good('pack_install', { path: zip, digest: preview.digest, mode: MODE });
    dossier = path.join(fs.realpathSync.native(profil), 'packs', preview.id);
    const nomDe = m => m.meta.champCatalogue.find(c => c.id === clubs[0].id).name;
    assert.equal(nomDe(good('pack_select', { scope: 'creation', id: preview.id, mode: MODE })), 'Club témoin 1');
    fermer();

    // Relance sans changement : aucune image relue, le fichier reste appliqué.
    ouvrir();
    let m;
    assert.equal(lectures(() => { m = good('snapshot'); }), 0, 'Moteur relancé : aucune image relue ni rehachée');
    assert.equal(nomDe(m), 'Club témoin 1');
    assert.equal(lectures(() => { m = good('snapshot'); }), 0, 'Même moteur : cache mémoire');
    fermer();

    // Image réécrite (même contenu, dates changées) : vérification complète, puis plus rien à la relance suivante.
    const premiere = path.join(dossier, manifest.assets[0].sha256 + '.png');
    fs.writeFileSync(premiere, images[0]);
    ouvrir();
    assert.equal(lectures(() => { m = good('snapshot'); }), images.length, 'Média changé : toutes les images revérifiées');
    assert.equal(nomDe(m), 'Club témoin 1');
    fermer();
    ouvrir();
    assert.equal(lectures(() => { m = good('snapshot'); }), 0, 'Preuve renouvelée après la revérification');
    fermer();

    // Image corrompue à taille égale : jamais servie, repli sur le jeu de base ; réparée : de nouveau vérifiée et appliquée.
    const corrompue = Buffer.from(images[0]); corrompue[corrompue.length - 5] ^= 1;
    fs.writeFileSync(premiere, corrompue);
    ouvrir();
    assert.ok(lectures(() => { m = good('snapshot'); }) >= 1, 'Média corrompu : relu');
    assert.equal(nomDe(m), clubs[0].name, 'Média corrompu : le fichier importé n’est pas appliqué');
    fermer();
    fs.writeFileSync(premiere, images[0]);
    ouvrir();
    assert.equal(lectures(() => { m = good('snapshot'); }), images.length, 'Média réparé : vérification complète');
    assert.equal(nomDe(m), 'Club témoin 1');
    fermer();

    // Preuve effacée ou altérée : vérification complète, jamais de confiance aveugle.
    const preuve = path.join(fs.realpathSync.native(profil), 'packs', '.verifications', preview.id + '.json');
    assert.ok(fs.existsSync(preuve), 'Preuve écrite hors du dossier du fichier importé');
    const texte = fs.readFileSync(preuve, 'utf8');
    assert.doesNotMatch(texte, /Club témoin/, 'La preuve ne contient aucune donnée du fichier importé');
    fs.writeFileSync(preuve, texte.replace(/"media":"[0-9a-f]/, s => s.slice(0, -1) + (s.endsWith('0') ? '1' : '0')));
    ouvrir();
    assert.equal(lectures(() => { m = good('snapshot'); }), images.length, 'Preuve altérée : vérification complète');
    fermer();
    fs.rmSync(path.dirname(preuve), { recursive: true, force: true });
    ouvrir();
    assert.equal(lectures(() => { m = good('snapshot'); }), images.length, 'Preuve absente : vérification complète');
    assert.equal(nomDe(m), 'Club témoin 1');
  } finally {
    fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
