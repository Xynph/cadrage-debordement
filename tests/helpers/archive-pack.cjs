'use strict';
const fs = require('node:fs');
const { crc32 } = require('../../native/engine/media-packs.cjs');

// Archive ZIP sans compression, pour les commandes d'import d'un pack de test.
function archivePack(file, manifest, extra = []) {
  const entries = [['pack.json', Buffer.from(JSON.stringify(manifest))], ...extra];
  const files = [], index = [];
  let offset = 0;
  for (const [filename, contents] of entries) {
    const name = Buffer.from(filename);
    const local = Buffer.alloc(30), central = Buffer.alloc(46);
    local.writeUInt32LE(0x04034b50);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x800, 6);
    local.writeUInt32LE(crc32(contents), 14);
    local.writeUInt32LE(contents.length, 18);
    local.writeUInt32LE(contents.length, 22);
    local.writeUInt16LE(name.length, 26);
    central.writeUInt32LE(0x02014b50);
    central.writeUInt16LE(20, 4);
    local.copy(central, 6, 4, 28);
    central.writeUInt32LE(offset, 42);
    files.push(local, name, contents);
    index.push(central, name);
    offset += local.length + name.length + contents.length;
  }
  const directory = Buffer.concat(index), end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(directory.length, 12);
  end.writeUInt32LE(offset, 16);
  fs.writeFileSync(file, Buffer.concat([...files, directory, end]));
  return file;
}

module.exports = { archivePack };
