'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { inflate } = require('../native/engine/save-compression.cjs');
const slots = require('../native/engine/career-slots.cjs');
const { createStore } = require('../native/engine/profile-safety.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP || require('node:os').tmpdir(), 'rl27-profile-import-'));
const open = () => ouvrir({ dataDir: temp, testVm: true, leanModel: true });
const profilePath = path.join(temp, 'PrototypeGodot', 'donnees.json');
const dataDir = path.dirname(profilePath);
const profile = () => fs.readFileSync(profilePath, 'utf8');
const key = 'bdt-before-import';
const backup = () => JSON.parse(profile()).store[key];
let jeu;
const run = source => jeu.bridge.vm.run(source);

try {
  jeu = open();
  const first = creer(jeu);
  const incoming = jeu.call('export').meta.exportText;
  const initial = run('JSON.stringify(S)');
  jeu.call('advance_day', { fromDate: first.meta.calendarToday });
  const previous = run('JSON.stringify(S)');
  assert.ok(previous !== initial, 'la carrière ouverte a avancé');
  const raw = run('JSON.stringify(createSaveDocument())');
  assert.ok(JSON.parse(raw).exportVersion < 4, 'une ancienne copie brute est disponible');
  const { ctx } = jeu.bridge.vm;
  const compress = ctx.nativeSaveCompress;
  ctx.rawBackup = raw;
  delete ctx.nativeSaveCompress;
  try {
    assert.equal(run('compressBeforeImportText(rawBackup)===rawBackup'), true, 'sans codec natif, la copie reste brute');
  } finally {
    ctx.nativeSaveCompress = compress;
    delete ctx.rawBackup;
  }

  jeu.call('import', { text: incoming });
  const packedText = backup();
  const packed = JSON.parse(packedText);
  assert.equal(packed.exportVersion, 4, 'copie avant import enregistrée dans une enveloppe v4');
  assert.ok(Buffer.byteLength(packedText) < Buffer.byteLength(raw), 'la copie occupe moins de place');
  assert.ok(inflate(packed.data, Buffer.byteLength(raw)) === raw, 'le document compressé est identique octet pour octet');
  assert.ok(run('JSON.stringify(backupDocument().state)') === previous, 'la copie relit exactement la carrière remplacée');
  assert.ok(run('JSON.stringify(S)') === initial, 'la carrière importée est exacte');
  const safety = createStore(dataDir);
  const checkpoint = safety.project().entries.find(entry => entry.reason === 'import');
  assert.ok(checkpoint?.available, 'la copie de sécurité distincte est disponible');
  jeu.bridge.vm.ctx.checkpointText = safety.load(checkpoint.id).text;
  assert.ok(run('JSON.stringify(parseSaveDocument(checkpointText).state)') === previous, 'la copie de sécurité relit la carrière remplacée');

  jeu.fermer();
  const slot = slots.stash(dataDir);
  slots.restore(dataDir, slot);
  assert.ok(backup() === packedText, 'le rangement et la reprise conservent la copie compressée à l’identique');
  const oldProfile = JSON.parse(profile());
  oldProfile.store[key] = raw;
  fs.writeFileSync(profilePath, JSON.stringify(oldProfile));
  jeu = open();
  assert.ok(backup() === raw, 'le chargement de l’ancien profil ne réécrit pas la copie');
  assert.ok(run('JSON.stringify(backupDocument().state)') === previous, 'le lecteur accepte aussi l’ancienne copie brute');
  jeu.call('save');
  const migratedText = backup();
  const migrated = JSON.parse(migratedText);
  assert.equal(migrated.exportVersion, 4, 'la prochaine écriture compresse la copie héritée');
  assert.ok(inflate(migrated.data, Buffer.byteLength(raw)) === raw, 'migration bit pour bit');

  const beforeFailure = profile();
  const rotating = fs.readFileSync(path.join(dataDir, 'donnees-precedentes.json'), 'utf8');
  run(`var writeBeforeTest=gameStorage.setItem;
    gameStorage.setItem=(key,value)=>{if(key==='bdt-v1')throw Error('refus de test');writeBeforeTest(key,value);}`);
  try {
    const failure = jeu.brut('import', { text: incoming });
    assert.equal(failure.ok, false, 'un import interrompu est refusé');
    assert.match(failure.error, /Import annulé/);
  } finally {
    run('gameStorage.setItem=writeBeforeTest');
  }
  assert.ok(run('JSON.stringify(S)') === initial, 'l’import raté conserve la carrière ouverte');
  assert.ok(profile() === beforeFailure, 'l’import raté conserve le profil octet pour octet');
  assert.ok(fs.readFileSync(path.join(dataDir, 'donnees-precedentes.json'), 'utf8') === rotating, 'la copie de secours tournante est intacte');
  assert.ok(run('JSON.stringify(backupDocument().state)') === previous, 'l’import raté conserve la copie avant import');

  console.log('Profil Monde : copie v4, ancienne copie, restauration et rangement vérifiés');
  console.log('Copie avant import : %d → %d octets', Buffer.byteLength(raw), Buffer.byteLength(packedText));
} finally {
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
