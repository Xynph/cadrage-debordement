'use strict';
// Nouvelle carrière lancée depuis la page d'un fichier de personnalisation (10/12/2026) : la création commence par le
// manager (« Qui es-tu ? »), comme depuis l'accueil ; une création déjà commencée reprend où elle en était.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

// Archive ZIP à un seul fichier (pack.json, non compressé), identités inventées.
function archive(manifeste) {
  const { crc32 } = require('../native/engine/media-packs.cjs');
  const contenu = Buffer.from(JSON.stringify(manifeste)), nom = Buffer.from('pack.json'), crc = crc32(contenu);
  const local = Buffer.alloc(30), central = Buffer.alloc(46), fin = Buffer.alloc(22);
  local.writeUInt32LE(0x04034b50); local.writeUInt16LE(20, 4); local.writeUInt32LE(crc, 14); local.writeUInt32LE(contenu.length, 18); local.writeUInt32LE(contenu.length, 22); local.writeUInt16LE(nom.length, 26);
  central.writeUInt32LE(0x02014b50); central.writeUInt16LE(20, 4); central.writeUInt16LE(20, 6); central.writeUInt32LE(crc, 16); central.writeUInt32LE(contenu.length, 20); central.writeUInt32LE(contenu.length, 24); central.writeUInt16LE(nom.length, 28);
  fin.writeUInt32LE(0x06054b50); fin.writeUInt16LE(1, 8); fin.writeUInt16LE(1, 10); fin.writeUInt32LE(central.length + nom.length, 12); fin.writeUInt32LE(local.length + nom.length + contenu.length, 16);
  return Buffer.concat([local, nom, contenu, central, nom, fin]);
}

test('Création : « Nouvelle carrière » depuis un fichier de personnalisation passe par le manager', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-creation-fichier-'));
  try {
    const pack = path.join(profil, 'valide.zip');
    const databaseId = 'rugby-world-2026-11-09-champ-v5';
    fs.writeFileSync(pack, archive({ schema: 'cd-identity-pack-v1', id: 'creation-manager', name: 'Univers de test', version: '1', databaseId, rightsStatus: 'test-local', clubs: [{ id: 0, name: 'Club de réception', abbr: 'REC' }], players: [], assets: [] }));
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-creation-depuis-fichier.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 600000, windowsHide: true,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(profil, 'PrototypeGodot'), CD_CREATION_FICHIER_PACK: pack },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('CREATION_FICHIER '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    assert.deepEqual(JSON.parse(ligne.slice('CREATION_FICHIER '.length)).failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
