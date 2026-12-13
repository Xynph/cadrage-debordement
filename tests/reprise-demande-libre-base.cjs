'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { fixture: { libre: origine }, installer, options } = require('./helpers/profil-journal-prolongations.cjs');

test('Monde : la coupure après une offre à un libre conserve sa demande de 112 000 €', () => {
  const ouvrir = dataDir => M.ouvrir({ ...options, dataDir, hebdomadaire: true });
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-recrutement-base-'));
  const id = JSON.stringify(origine.id);
  let jeu;
  try {
    installer(dataDir, origine);

    function verifierDemande() {
      const { run } = jeu.bridge.vm;
      assert.equal(run(`nativeModel().market.find(p => p.id === ${id}).negotiation.salary`), 112000);
      assert.equal(run(`S.economy.talks[talkKey(${id}, 'recruit')].message`), origine.message.replace('saison(s)', 'saisons')); // accord corrigé (revue des dialogues, 10/12)
      const e = JSON.parse(run(`JSON.stringify(S.economy.relationLog.find(x => x.playerId === ${id} && x.kind === 'offer'))`));
      const { demandeExterne, ...offre } = e;
      assert.deepEqual({ ...offre, minimum: demandeExterne ?? offre.minimum }, origine.historique);
      assert.ok(run("contractHistoryPanel().includes('minimum ' + money(112000) + '/sem.')"));
      assert.doesNotThrow(() => run('validateCareer(S)'));
    }

    jeu = ouvrir(dataDir);
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, 1);
    verifierDemande();
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(dataDir);
    jeu.call('snapshot');
    verifierDemande();
    const suite = jeu.call('recruit', { ...origine.journal[1].p, salary: 100000 }).meta.negotiation;
    assert.notEqual(suite.status, 'signed');
    assert.equal(jeu.bridge.vm.run(`club().players.some(p => p.id === ${id})`), false);
  } finally {
    if (jeu) jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
