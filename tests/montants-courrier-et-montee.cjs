'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, rapide: true, testVm: true };

test('Monde : le montant relu dans la réponse de l’agent suit son ancienne contre-offre', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 0);
    const [ancienne, offre, consolidee] = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const p = S.market[0], key = talkKey(p.id, 'recruit');
      const texte = tonAgentNom(p.id) + ' refuse pour son client et demande ' +
        (112000).toLocaleString('fr-FR') + ' € par semaine sur 2 saison(s). On peut encore en parler.';
      S.economy.talks[key] = { id: p.id, kind: 'recruit', week: S.economy.week, attempts: 1,
        years: 2, salary: 95000, acceptedSalary: 112000, status: 'counter', message: texte,
        end: contractBase() + 1, fee: contractFee(p, 'recruit') };
      corrigerContratsRejoues(S);
      const offre = { ...S.economy.talks[key] };
      // Une reprise antérieure a pu sauvegarder le montant borné en gardant la réponse d’époque.
      delete S.economy.talks[key].demandeExterne;
      S.economy.talks[key].message = texte;
      const historique = { season: S.season, round: S.round, playerId: p.id, kind: 'offer', detail: 'recruit',
        status: 'counter', amount: 95000, minimum: 100000, years: 2, attempt: 1 };
      (S.economy.relationLog ||= []).unshift(historique);
      corrigerContratsRejoues(S);
      return [texte, offre, { ...S.economy.talks[key], affiche: nativeModel().market.find(j => j.id === p.id).negotiation.salary,
        historique: historique.demandeExterne ?? historique.minimum, signature: confirmContract(key) }];
    })())`));
    assert.equal(offre.acceptedSalary, 100000);
    assert.equal(offre.demandeExterne, 112000);
    assert.equal(offre.message, ancienne);
    assert.equal(consolidee.message, ancienne, 'la réponse d’époque reste lisible après une nouvelle reprise');
    assert.equal(consolidee.acceptedSalary, 100000);
    assert.equal(consolidee.affiche, 112000);
    assert.equal(consolidee.historique, 112000);
    assert.equal(consolidee.signature, false);
  } finally { jeu.fermer(); }
});

test('Monde : les clauses de montée sont annoncées sans variation quand la masse reste stable', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 14);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const c = club();
      for (const p of c.players) if (nativeStartingSalaries.clause(p.id, 1) > 1) p.salary = CONTRACT_MAX_WEEKLY_WAGE;
      const r = nativeStartingSalaries.clauses(S, c.id, 1, CONTRACT_MAX_WEEKLY_WAGE);
      return { ...r, texte: nativeClubBudget.annonceClauses(1, r.avant, r.apres, r.touches) };
    })())`));
    assert.ok(bilan.touches > 0);
    assert.equal(bilan.avant, bilan.apres);
    assert.match(bilan.texte, new RegExp('Montée : ' + bilan.touches + ' contrats'));
    assert.doesNotMatch(bilan.texte, /passe de/u);
  } finally { jeu.fermer(); }
});
