'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { fixture, installer, options } = require('./helpers/profil-journal-prolongations.cjs');
// Observations du moteur 23bf99028 aux deux coupures du même journal.
const reference = require('./fixtures/coupures-courrier-mars.json');

// Comparer le courrier, la décision et le grand livre complets sans dupliquer les noms dans la fixture.
function empreinte(valeur) {
  const cles = new Set();
  JSON.stringify(valeur, (cle, v) => { cles.add(cle); return v; });
  return createHash('sha256').update(JSON.stringify(valeur, [...cles].sort())).digest('hex');
}

for (const coupe of ['avant', 'apres']) {
  test('Monde : arrêt ' + coupe + ' la réponse au directeur sportif', () => {
    const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-mars-'));
    const origine = fixture.force;
    const journal = coupe === 'avant' ? origine.journal.slice(0, -1) : origine.journal;
    const finAvant = origine.journalBrut.lastIndexOf('\n', origine.journalBrut.length - 2) + 1;
    let jeu;
    try {
      installer(dataDir, origine, coupe === 'avant' ? origine.journalBrut.slice(0, finAvant) : origine.journalBrut);
      jeu = M.ouvrir({ ...options, dataDir });
      const modele = jeu.call('snapshot');
      const notice = modele.meta.autosave.notice;
      assert.equal(notice.alert, false, notice.text);
      assert.equal(notice.replayed, journal.length - 1);
      assert.equal(jeu.bridge.vm.seed(), journal.at(-1).e);
      const observation = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
        const p = club().players.find(x => x.id === ${JSON.stringify(origine.id)});
        return { cash: club().cash, ledger: S.ledger, salary: p.salary, end: p.contractEnd,
          decision: S.manager.contractDesk.decisions.find(x => x.id === p.id),
          mail: S.clubMail.mails.find(x => x.id === ${JSON.stringify(origine.mail.id)}) };
      })())`));
      assert.deepEqual({ ...observation, ledger: empreinte(observation.ledger),
        decision: empreinte(observation.decision), mail: empreinte(observation.mail),
        reception: empreinte(modele.clubLife.clubMail.mails.find(m => m.id === origine.mail.id)) }, reference[coupe]);
    } finally {
      jeu?.fermer();
      fs.rmSync(dataDir, { recursive: true, force: true });
    }
  });
}
