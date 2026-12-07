'use strict';
// Écran « Reprendre » (07/12/2026) : l'aperçu joint par l'interface à « new » / « open » (blason, division, rang, dernier
// score, confiance) est borné puis recopié dans resume.json ; la liste le rend ; une carrière rangée avant reste listée
// sans aperçu. La carrière elle-même n'est pas touchée.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const slots = require('../native/engine/career-slots.cjs');

// Nettoyage : champs connus seulement, textes bornés, nombres finis, confiance ramenée entre 0 et 100.
assert.equal(slots.apercu(null), null);
assert.equal(slots.apercu([1, 2]), null);
const propre = slots.apercu({ club: { name: 'X'.repeat(400), abbr: 'XV', slug: 7, autre: 'y' }, league: 'Division', rank: 3, teams: 14, last: [27.4, 13], trust: 140, intrus: true });
assert.deepEqual(Object.keys(propre).sort(), ['club', 'last', 'league', 'rank', 'teams', 'trust']);
assert.deepEqual(Object.keys(propre.club).sort(), ['abbr', 'name']);
assert.equal(propre.club.name.length, 160);
assert.deepEqual(propre.last, [27, 13]);
assert.equal(propre.trust, 100);
assert.equal(slots.apercu({ last: [1, 'a'], rank: Infinity }).last, null);
assert.equal(slots.apercu({ rank: Infinity }).rank, null);

const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-apercu-'));
try {
  const profil = career => JSON.stringify({ protocol: 1, seed: 1, clock: 0, store: { 'bdt-v1': JSON.stringify(career) } });
  // Ancienne carrière rangée sans aperçu, puis une carrière rangée avec.
  fs.writeFileSync(path.join(temp, 'donnees.json'), profil({ club: 0, clubs: [{ name: 'Ancienne' }], season: 0, round: 2 }));
  const ancienne = slots.stash(temp);
  fs.writeFileSync(path.join(temp, 'donnees.json'), profil({ club: 0, clubs: [{ name: 'Nouvelle' }], season: 1, round: 5 }));
  const nouvelle = slots.stash(temp, propre);
  const liste = slots.list(temp);
  const de = id => liste.find(entry => entry.id === id);
  assert.equal(de(ancienne).club, 'Ancienne');
  assert.equal(de(ancienne).apercu, undefined, 'carrière rangée avant : listée sans aperçu');
  assert.equal(de(nouvelle).club, 'Nouvelle');
  assert.deepEqual(de(nouvelle).apercu, propre, 'aperçu rendu par la liste');
  // La carrière rangée est intacte : même texte que celui du profil.
  const rangee = JSON.parse(fs.readFileSync(path.join(temp, 'Carrieres', nouvelle, 'carriere.json'), 'utf8'));
  assert.deepEqual(JSON.parse(rangee.store['bdt-v1']), { club: 0, clubs: [{ name: 'Nouvelle' }], season: 1, round: 5 });
  console.log('Aperçu des carrières rangées : borné, recopié, absent des anciennes ; carrière intacte.');
} finally {
  fs.rmSync(temp, { recursive: true, force: true });
}
