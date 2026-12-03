'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { fixture, installer, options } = require('./helpers/profil-journal-prolongations.cjs');
const signature = require('./fixtures/confirmation-bureau-base.json');

test('Monde : la signature déjà confirmée au Bureau conserve son reçu et sa prime', () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-recu-bureau-'));
  const origine = fixture.contre;
  const journal = [...origine.journal, signature.ligne];
  let jeu;
  try {
    installer(dataDir, 'contre', { ...origine, journal });
    const ouvrirProfil = () => ouvrir({ ...options, dataDir, hebdomadaire: true });
    jeu = ouvrirProfil();
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, journal.length - 1);
    function verifier() {
      const { run } = jeu.bridge.vm;
      assert.equal(run('club().cash'), signature.cash);
      assert.equal(run('S.ledger[0].amount'), -signature.ligne.p.fee);
      assert.equal(run('S.economy.relationLog[0].kind'), 'signed');
      assert.equal(run(`player(${JSON.stringify(origine.id)}).salary`), 100000);
      assert.equal(sha256(run('S.economy.transfers[0].text')), signature.empreinteAnnonce);
      assert.ok(run(`contractHistoryPanel().includes('Signature confirmée : ' + money(${signature.signed.amount}) + '/sem.')`));
      assert.doesNotThrow(() => run('validateCareer(S)'));
    }
    verifier();
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrirProfil();
    jeu.call('snapshot');
    verifier();
  } finally {
    jeu?.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
