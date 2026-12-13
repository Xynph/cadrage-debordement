'use strict';
// « Continuer » en écriture différée : chaque jour avancé est écrit dans le journal avec la version des règles de
// contrats en vigueur (la ligne gardée en mémoire pour la reprise d'une avance la porte aussi). Une ligne sans
// marque serait rejouée en règles du jeu de base.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { sha256, createJournal } = require('../native/engine/action-journal.cjs');

test('Monde : les jours de « Continuer » sont écrits marqués de la version des contrats', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-continuer-marque-'));
  const jeu = ouvrir({ journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, dataDir });
  try {
    creer(jeu, 0);
    const version = JSON.parse(jeu.bridge.vm.run('JSON.stringify(CONTRACT_RULES_VERSION)'));
    assert.ok(version >= 2, 'règles de contrats versionnées');
    let model = jeu.regler(jeu.call('snapshot'));
    let jours = 0;
    for (let i = 0; i < 3; i++) {
      const avance = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
      jours += avance.meta.advanceUntilEvent.days;
      model = jeu.regler(avance);
    }
    assert.ok(jours > 1, 'plusieurs jours avancés');
    const dir = path.join(dataDir, 'PrototypeGodot');
    const { actions } = createJournal(dir).read(sha256(fs.readFileSync(path.join(dir, 'donnees.json'))));
    const avances = actions.filter(a => a.c === 'advance_day');
    assert.ok(avances.length > 0, 'des jours de Continuer sont dans le journal');
    assert.deepEqual([...new Set(actions.map(a => a.contrats))], [version], 'chaque ligne porte la version en vigueur');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
