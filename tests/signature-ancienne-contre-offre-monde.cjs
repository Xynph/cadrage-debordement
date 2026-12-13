'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { fixture, installer, options } = require('./helpers/profil-journal-prolongations.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

for (const clause of ['sans', 'haute']) {
  test('Monde : confirmer au Bureau le rôle et la clause ' + clause + ' de la contre-offre historique', () => {
    const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || require('node:os').tmpdir(), 'rl27-ancienne-contre-'));
    let jeu;
    try {
      const historique = clause === 'sans' ? fixture.contre : fixture.haute;
      const offre = historique.journal.find(ligne => ligne.c === 'extend_contract').p;
      assert.equal(offre.clause ?? 'sans', clause);
      installer(dataDir, historique);
      jeu = ouvrir({ ...options, dataDir, hebdomadaire: true, leanModel: false });
      const { run } = jeu.bridge.vm;
      const id = JSON.stringify(offre.playerId);
      const support = jeu.call('snapshot').clubLife.clubSupport;
      const talk = support.agents.talks.find(t => t.id === offre.playerId);
      assert.equal(talk.status, 'counter');
      const prime = run(`contractFee(player(${id}), 'renew')`);
      const montant = run(`clausesOffre(player(${id}), 'renew').clauses.find(c => c.niveau === ${JSON.stringify(clause)}).montant`);
      run(`for (const p of club().players) if (p.id !== ${id}) p.salary = budgetPlancherHebdo()`);
      const caisse = run('club().cash');
      assert.equal(run(`dsContratsRefusMasse(player(${id}),100000)`), '');
      jeu.call('agent_confirm', { context: support.context, key: talk.key, confirmed: true,
        wage: talk.acceptedSalary, years: talk.years, fee: talk.fee });
      const joueur = JSON.parse(run(`JSON.stringify(player(${id}))`));
      assert.equal(joueur.roleContrat?.role, offre.role, 'le rôle Titulaire promis au manager');
      assert.ok(!joueur.roleContrat.deduit, 'rôle explicite à la signature');
      assert.equal(joueur.contractEnd, run('contractBase()') + offre.years - 1);
      assert.equal(joueur.salary, 100000);
      assert.equal(caisse - run('club().cash'), prime);
      assert.equal(joueur.clauseLiberatoire?.niveau || 'sans', clause);
      assert.equal(joueur.clauseLiberatoire?.montant || 0, montant);
      if (clause === 'sans') {
        assert.match(talk.message, /112\D000/u, 'la proposition initiale reste lisible au Bureau');
      }
    } finally {
      if (jeu) jeu.fermer();
      fs.rmSync(dataDir, { recursive: true, force: true });
    }
  });
}
