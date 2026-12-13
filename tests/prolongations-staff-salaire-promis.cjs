'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

for (const forcer of [false, true]) {
  const action = forcer ? 'Prolonger quand même' : 'décision automatique';
  test(`Monde : le salaire est plafonné dès la signature après « ${action} »`, () => {
    const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
    try {
      creer(jeu, 0);
      const { run } = jeu.bridge.vm;
      const id = run(`(() => {
        const c = club();
        const p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
        for (const q of c.players) if (q !== p) { q.contractEnd = S.season + 1; q.salary = 1000; }
        c.cash = 10000000;
        Object.assign(p, { age: 27, salary: 99000, contractEnd: S.season });
        Object.assign(p.dev, { retireAge: 38, minutes: 700, appearances: 10, seasonStart: p.rating - 3 });
        S.salaryDemandVersion = 1;
        const { limite, plafond } = dsContratsLimites();
        const demande = askingWage(p, 'renew');
        if (demande <= 100000 || (c.players.length - 1) * 1000 + demande > Math.min(limite, plafond)) {
          throw Error('Il faut une demande hors borne que le budget et le plafond collectif peuvent absorber.');
        }
        if (${forcer}) dsContratsLimites = () => ({ limite: 100000, plafond });
        return p.id;
      })()`);
      const joueur = `club().players.find(p => p.id === ${JSON.stringify(id)})`;
      const decision = `S.manager.contractDesk.decisions.find(e => e.id === ${JSON.stringify(id)})`;
      assert.equal(run('dsContratsTrancher(false)'), 1);
      assert.equal(run(`${decision}.d`), forcer ? 'libere' : 'prolonge');
      run(`{
        const boite = nativeSystems.domain('clubMail');
        const date = ${decision}.date;
        boite.recevoir(S, new Date(Date.parse(date) - 86400000).toISOString().slice(0, 10));
        boite.recevoir(S, date);
      }`);
      const type = forcer ? 'ds_depart' : 'ds_prolongation';
      const courrier = `S.clubMail.mails.find(m => m.type === '${type}' && m.player === ${JSON.stringify(id)})`;
      const mail = run(`${courrier}?.id`);
      assert.ok(mail, 'courrier du directeur sportif présent');
      if (forcer) {
        jeu.call('club_mail_reply', { id: mail, choice: 'garder' });
        assert.equal(run(`${decision}.etat`), 'force');
      } else {
        assert.equal(run(`${courrier}.vars.salaire`), '5 200 000', 'le courrier annonce le salaire annuel plafonné');
      }
      assert.equal(run(`${decision}.salary`), 100000, 'la promesse est plafonnée avant la rentrée');
      assert.equal(run(`${joueur}.salary`), 99000, 'le contrat courant court jusqu’à sa propre échéance');
      assert.ok(run(`S.economy.transfers[0].text.includes(money(100000) + ' par semaine')`), 'annonce hebdomadaire plafonnée');
    } finally {
      jeu.fermer();
    }
  });
}
