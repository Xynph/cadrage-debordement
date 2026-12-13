'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { gunzipSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Un espoir garde la hausse de potentiel prévue après import de la fin de saison de main', () => {
  // Monde, club 103, saison 1 clôturée sous e1a6d6e49. Un seul jeune est préparé pour une hausse.
  // La commande export a produit ce fichier. Toujours sous la base, Saison suivante a donné 77 et un courrier.
  const fichier = path.join(__dirname, 'fixtures', 'monde-fin-saison-e1a6d6e49.json.gz');
  const text = gunzipSync(fs.readFileSync(fichier)).toString('utf8');
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    const importe = jeu.call('import', { text });
    assert.equal(importe.club.id, 103);
    assert.equal(importe.meta.phase, 'ended');
    assert.equal(importe.meta.season, 1);
    assert.ok(importe.seasonRecap, 'le Bilan de la carrière importée est disponible');
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
    assert.equal(vm.run('S.potentialEvolution.records.flat().length'), 1);
    const id = vm.run('S.potentialEvolution.records[0][0][0]');
    const joueur = `S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(id)})`;
    const potentiel = () => vm.run(`${joueur}.dev.potential`);
    const courriers = () => JSON.parse(vm.run(
      "JSON.stringify(S.manager.inbox.filter(m => m.title === 'Évolution du potentiel').map(m => m.body))"));
    assert.equal(potentiel(), 75);
    assert.deepEqual(courriers(), []);

    const reprise = jeu.call('next_season', { confirmed: true });
    assert.equal(reprise.meta.season, 2);
    assert.equal(potentiel(), 77, 'même potentiel que la reprise sans import sur la base');
    const messages = courriers();
    assert.equal(messages.length, 1);
    assert.ok(messages[0].startsWith(vm.run(`${joueur}.name`) + ' :'));
  } finally {
    jeu.fermer();
  }
});
