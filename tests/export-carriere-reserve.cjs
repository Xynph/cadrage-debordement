'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { replaceStaged } = require('../native/engine/atomic-replace.cjs');

const temp = fs.realpathSync(process.env.TEMP || os.tmpdir());
const root = fs.mkdtempSync(path.join(temp, 'rl27-export-'));
assert.equal(path.dirname(fs.realpathSync(root)), temp);
try {
  const profile = path.join(root, 'PrototypeGodot');
  const slot = path.join(profile, 'Carrieres', 'emplacement');
  fs.mkdirSync(slot, { recursive: true });
  const alias = path.join(root, 'alias-carrieres');
  fs.symlinkSync(path.join(profile, 'Carrieres'), alias, process.platform === 'win32' ? 'junction' : 'dir');
  const exportText = '{"mode":"world-champ","export":"A"}';
  const originalText = '{"mode":"world-champ","carriere":"B"}';
  const reserved = [
    path.join(slot, 'carriere.json'), path.join(slot, 'resume.json'),
    path.join(alias, 'emplacement', 'nouveau.json'),
    ...['donnees.json', 'donnees-precedentes.json', 'donnees-endommagees-quarantaine.json',
      'journal-actions.jsonl', 'Copies-securite/emplacement/profil.json',
      '.changement-carriere/etat.json', '.carriere-nettoyage-test/carriere.json'].map(name => path.join(profile, name)),
    ...(process.platform === 'win32' ? [path.join(profile, 'DONNEES.JSON')] : []),
  ];
  for (const destination of reserved) {
    fs.mkdirSync(path.dirname(destination), { recursive: true });
    fs.writeFileSync(destination, originalText);
    const staged = destination + '.tmp-export';
    fs.writeFileSync(staged, exportText);
    assert.equal(replaceStaged(staged, destination, profile).code, 'RESERVED_DESTINATION', destination);
    assert.equal(fs.readFileSync(destination, 'utf8'), originalText);
    assert.equal(fs.readFileSync(staged, 'utf8'), exportText);
  }
  const sibling = path.join(root, 'PrototypeGodot-backup');
  fs.mkdirSync(sibling);
  // Le profil déplacé ou copié d’à côté garde ses fichiers internes : même refus qu’au profil actif.
  const copie = path.join(sibling, 'donnees.json');
  fs.writeFileSync(copie, originalText);
  fs.writeFileSync(copie + '.tmp-export', exportText);
  assert.equal(replaceStaged(copie + '.tmp-export', copie, profile).code, 'RESERVED_DESTINATION', copie);
  assert.equal(fs.readFileSync(copie, 'utf8'), originalText);
  for (const destination of [path.join(sibling, 'Mon-export.json'), path.join(profile, 'Mon-export.json')]) {
    const staged = destination + '.tmp-export';
    fs.writeFileSync(destination, originalText);
    fs.writeFileSync(staged, exportText);
    assert.deepEqual(replaceStaged(staged, destination, profile), { ok: true });
    assert.equal(fs.readFileSync(destination, 'utf8'), exportText);
    assert.equal(fs.existsSync(staged), false);
  }
  console.log('export-carriere-reserve : ok');
} finally {
  fs.rmSync(root, { recursive: true, force: true });
}
