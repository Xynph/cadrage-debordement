'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Clôture d'un journal écrit avant le lot (régime de rejeu historique) : les approches suivent l'ancienne règle.
test('Monde : rejeu d’une ancienne clôture du 28 juin, l’approche reçue le 21 juin reste ouverte', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    creer(jeu);
    const { run } = jeu.bridge.vm;
    run(`{
      const jours = (Date.parse('2027-06-28') - Date.parse(calJour())) / 86400000 + (S.worldMode.day ?? 0);
      S.round += Math.floor(jours / 7);
      S.worldMode.day = ((jours % 7) + 7) % 7;
      S.manager.delegation.contracts = false;
      const etat = calEtat(true), acheteur = S.clubs.find(c => c.id !== S.club);
      const joueur = club().players.find(p => !p.espoirLoan && careerContractYears(p) >= 2);
      joueur.contractEnd = S.season;
      etat.preContrats.push({ id: 'pre-' + ++etat.seq, sens: 'depart', etat: 'approche', clubId: S.club,
        playerId: joueur.id, nom: joueur.name, pos: joueur.pos, autreId: acheteur.id, autre: acheteur.name,
        salaire: joueur.salary, annees: 1, prime: 0, date: '2027-06-21', echeance: '2027-07-05', arrivee: '2027-07-01', saison: S.season });
    }`);
    assert.equal(run('calJour()'), '2027-06-28');
    run('globalThis.nativeRejeuAncienneCloture = true');
    try { run('calSemaine()'); } finally { run('globalThis.nativeRejeuAncienneCloture = false'); }
    const approche = JSON.parse(run('JSON.stringify(calEtat().preContrats[0])'));
    assert.deepEqual([approche.etat, approche.fin ?? null], ['approche', null]);
  } finally { jeu.fermer(); }
});
