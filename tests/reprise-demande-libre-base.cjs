'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');
const origine = require('./fixtures/journal-recrutement-112000.json');

test('Monde : la coupure après une offre à un libre conserve sa demande de 112 000 €', () => {
  const options = { testVm: true, leanModel: true, journal: true, deferredCommits: true,
    savePolicy: 'mois', mandatoryPress: false, internationalCareer: false, hebdomadaire: true };
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-recrutement-base-'));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  const id = JSON.stringify(origine.id);
  let jeu;
  try {
    jeu = M.ouvrir({ ...options, dataDir });
    M.creer(jeu, 0);
    jeu.bridge.vm.run(`(() => {
      const p = S.market.find(j => j.id === ${id});
      Object.assign(p, { age: 32, rating: 99 });
      Object.assign(p.dev, { potential: 99, retireAge: 36 });
      S.startingSalaries.calage[budgetLigue(S.club)] = ${origine.calage};
    })()`);
    jeu.call('save');
    jeu.fermer();
    assert.equal(J.sha256(fs.readFileSync(path.join(dossier, 'donnees.json'))), origine.journal[0].base);
    fs.writeFileSync(path.join(dossier, J.FILE), origine.journal.map(l => JSON.stringify(l) + '\n').join(''));

    function verifierDemande() {
      const { run } = jeu.bridge.vm;
      assert.equal(run(`nativeModel().market.find(p => p.id === ${id}).negotiation.salary`), 112000);
      assert.equal(run(`S.economy.talks[talkKey(${id}, 'recruit')].message`), origine.message);
      const e = JSON.parse(run(`JSON.stringify(S.economy.relationLog.find(x => x.playerId === ${id} && x.kind === 'offer'))`));
      const { demandeExterne, ...offre } = e;
      assert.deepEqual({ ...offre, minimum: demandeExterne ?? offre.minimum }, origine.historique);
      assert.ok(run("contractHistoryPanel().includes('minimum ' + money(112000) + '/sem.')"));
      assert.doesNotThrow(() => run('validateCareer(S)'));
    }

    jeu = M.ouvrir({ ...options, dataDir });
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, 1);
    verifierDemande();
    jeu.call('save');
    jeu.fermer();
    jeu = M.ouvrir({ ...options, dataDir });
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
