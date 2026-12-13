'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : rouvrir les comptes d’une audition antérieure lève une sanction due au principal seul', () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-a2r-sanctions-'));
  const options = { dataDir, testVm: true, hebdomadaire: true, leanModel: true };
  let jeu = ouvrir(options);
  try {
    creer(jeu, 88);
    const run = script => jeu.bridge.vm.run(script);
    assert.equal(run('budgetLigue(S.club)'), 'nationale');
    run(`{
      const comptes = S.clubBudget.clubs;
      for (const [id, perte] of [[S.club, 0], [17, 300000], [18, 0], [19, 450000]]) {
        const compte = comptes[id];
        Object.assign(compte, {type: 'association', enveloppe: 0, depart: 1350000,
          reserve: 1600000, recettes: 4600000, charges: 4600000 + perte, rembourse: 0});
        S.clubs[id].cash = compte.depart - 300000 - perte;
        pretsEtat()[id] = {restant: 600000, annuite: 300000, saison: S.season - 1, dernier: 900000};
        worldClub(id).debt = 600000;
      }
      // L'ancien calcul de l'A2R ignorait le principal dans les comptes pourtant disponibles à la reprise.
      a2rAudition('2027-06-14');
      for (const id of [S.club, 17, 18, 19]) {
        comptes[id].rembourse = 300000;
        delete S.a2r.decisions[id].calculPrincipal;
      }
      // Pour ce club, les comptes ne permettent plus de retrouver l'examen initial.
      S.clubs[18].cash -= 100000;
    }`);
    assert.equal(run('a2rDecision(S.club).niveau'), 2);
    assert.equal(run('a2rDecision(S.club).montant'), 300000);
    assert.equal(run('a2rDecision(17).niveau'), 3);
    assert.equal(run('a2rDecision(18).niveau'), 2);
    assert.equal(run('a2rDecision(19).niveau'), 4);

    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    jeu.call('snapshot');

    assert.equal(run('a2rRefusRecrue(500)'), '', 'une recrue ne doit plus être bloquée au retour dans la partie');
    assert.equal(run('a2rDecision(S.club)'), null);
    assert.equal(run('a2rDecision(17).niveau'), 2, 'une perte réelle entraîne encore une mesure');
    assert.equal(run('a2rDecision(17).montant'), 300000);
    assert.equal(run('a2rDecision(18).niveau'), 2, 'des comptes différents ne permettent pas de refaire l’audition');
    assert.equal(run('a2rDecision(19).niveau'), 3);
    assert.equal(run(`(() => {
      const manager = S.club;
      try { S.club = 19; return a2rCourrier(3)?.vars.montant; }
      finally { S.club = manager; }
    })()`), '450 000 €', 'le manager doit pouvoir transmettre la nouvelle demande d’apport');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
