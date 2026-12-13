'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

for (const bascule of [false, true]) {
  const cloture = bascule ? 'bascule' : 'clôture hebdomadaire';
  test('Monde : une échéance après l’arrivée annoncée ne vaut pas signature à la ' + cloture, () => {
    const jeu = ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
    try {
      creer(jeu);
      const { run } = jeu.bridge.vm;
      run(`{
        const jours = (Date.parse('2027-07-15') - Date.parse(calJour())) / 86400000 + (S.worldMode.day ?? 0);
        S.round += Math.floor(jours / 7);
        S.worldMode.day = jours % 7;
        const etat = calEtat(true), acheteur = S.clubs.find(c => c.id !== S.club);
        S.manager.delegation.contracts = false;
        const joueurs = club().players.filter(p => !p.espoirLoan && careerContractYears(p) >= 2).slice(0, 2);
        for (const [i, p] of joueurs.entries()) {
          p.contractEnd = S.season;
          etat.preContrats.push({ id: 'pre-' + ++etat.seq, sens: 'depart', etat: 'approche', clubId: S.club,
            playerId: p.id, nom: p.name, pos: p.pos, autreId: acheteur.id, autre: acheteur.name,
            salaire: p.salary, annees: 1, prime: 0, date: i ? '2027-06-17' : '2027-06-28',
            echeance: i ? '2027-07-01' : '2027-07-12', arrivee: '2027-07-01', saison: S.season });
        }
      }`);
      assert.equal(run('calJour()'), '2027-07-15');
      run(bascule ? 'settleContracts()' : 'calSemaine()');
      const resultats = JSON.parse(run(`JSON.stringify(calEtat().preContrats.map(x => ({
        etat: x.etat, chezAcheteur: S.clubs[x.autreId].players.some(p => p.id === x.playerId)
      })))`));
      assert.deepEqual(resultats, [
        { etat: 'tombe', chezAcheteur: false },
        { etat: bascule ? 'execute' : 'signe', chezAcheteur: bascule },
      ]);
    } finally { jeu.fermer(); }
  });
}
