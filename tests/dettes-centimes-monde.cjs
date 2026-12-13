'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const lireDans = jeu => source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{${source}})())`));

// Un soutien de 542 900 € transformé en prêt : le club doit 542 900 €, pas l'arrondi au millier supérieur.
test('Monde : le prêt du propriétaire ne dépasse jamais l’argent versé', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 102);
    const bilan = lireDans(jeu)(`
      const id = 2;
      delete S.pretsActionnaires?.[id]; worldClub(id).debt = 0;
      const prete = pretAccorder(id, { type: 'entreprise', enveloppe: 1000000 }, 542900, S.season);
      return { prete, restant: pretRestant(id), dette: worldClub(id).debt };`);
    assert.deepEqual(bilan, { prete: 542900, restant: 542900, dette: 542900 });
  } finally { jeu.fermer(); }
});

// Dette de crise avec intérêts (10 001,04 €) à côté d'un prêt : les prélèvements du prêt n'effacent pas ses centimes.
test('Monde : la dette de crise garde ses centimes quand le prêt est remboursé ou rétabli', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 102);
    const bilan = lireDans(jeu)(`
      const id = 2;
      pretsEtat()[id] = { restant: 60000, annuite: 20000, saison: 1, dernier: 60000 };
      worldClub(id).debt = 70001.04;
      pretRembourser(id, 2200);
      const apresPrelevement = { crise: detteDeCrise(id), pret: pretRestant(id) };
      pretRestituer(id, 2200, null);
      return { apresPrelevement, apresRestitution: { crise: detteDeCrise(id), pret: pretRestant(id) } };`);
    assert.deepEqual(bilan, { apresPrelevement: { crise: 10001.04, pret: 57800 }, apresRestitution: { crise: 10001.04, pret: 60000 } });
  } finally { jeu.fermer(); }
});

// Manager resté dans son club : l'échéance annuelle de la dette de crise ne le concerne pas (règle d'avant le correctif,
// seul le club repris par le manager continue de rembourser la dette qu'il portait).
test('Monde : le club que le manager n’a pas quitté ne prélève pas d’échéance de crise au passage de saison', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 102);
    const bilan = lireDans(jeu)(`
      const c = club();
      c.cash = 900000;
      worldClub(c.id).debt = 100000;
      delete S.pretsActionnaires?.[c.id];
      S.season++;
      worldNewSeason();
      return { crise: detteDeCrise(c.id), cash: c.cash,
        ecriture: S.ledger.some(e => e.title === 'Remboursement de la dette du club') };`);
    assert.deepEqual(bilan, { crise: 100000, cash: 900000, ecriture: false });
  } finally { jeu.fermer(); }
});

// Prêt de 50 600,40 € (soutien non rond), prélèvement de 1 100 €, puis extinction : aucun reliquat de crise ne reste dû ;
// une annulation rétablit l'encours au centime.
test('Monde : un prêt non rond est tenu au centime de l’octroi à son extinction', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 102);
    const bilan = lireDans(jeu)(`
      const id = 2, etat = () => ({ pret: pretRestant(id), dette: worldClub(id).debt, crise: detteDeCrise(id) });
      delete S.pretsActionnaires?.[id]; worldClub(id).debt = 0;
      const prete = pretAccorder(id, { type: 'entreprise', enveloppe: 1000000 }, 50600.40, S.season);
      const octroi = etat();
      pretRembourser(id, 1100);
      const debit = etat();
      const avant = { ...S.pretsActionnaires[id] };
      pretRembourser(id, debit.pret);
      const eteint = { ...etat(), ligne: Object.hasOwn(S.pretsActionnaires, id) };
      pretRestituer(id, debit.pret, avant);
      return { prete, octroi, debit, eteint, annule: etat() };`);
    assert.deepEqual(bilan, { prete: 50600.4,
      octroi: { pret: 50600.4, dette: 50600.4, crise: 0 },
      debit: { pret: 49500.4, dette: 49500.4, crise: 0 },
      eteint: { pret: 0, dette: 0, crise: 0, ligne: false },
      annule: { pret: 49500.4, dette: 49500.4, crise: 0 } });
  } finally { jeu.fermer(); }
});
