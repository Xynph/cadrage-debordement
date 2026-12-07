'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function placerDate(vm, date) {
  vm.run(`{
    const jours = (Date.parse('${date}') - Date.parse(calJour())) / 86400000;
    const avance = jours + (S.worldMode.day ?? 0);
    S.round += Math.floor(avance / 7);
    S.worldMode.day = ((avance % 7) + 7) % 7;
  }`);
  assert.equal(vm.run('calJour()'), date);
}

test('Une approche démarrant fin juin doit laisser le délai prévu avant l’arrivée', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    placerDate(vm, '2027-06-28');
    vm.run(`{
      S.worldMode.week = Array.from({ length: 60 }, (_, w) => w).find(w =>
        nativeCalendrierMutations.approcheTiree(venteGraine(), S.season, w, calR()));
      for (const c of S.clubs) if (c.id !== S.club) {
        c.players = [];
        c.cash = 10e6;
      }
      const joueur = club().players.find(p => !p.espoirLoan && careerContractYears(p) >= 2);
      joueur.contractEnd = S.season;
    }`);
    assert.equal(vm.run('nativeCalendrierMutations.approcheTiree(venteGraine(), S.season, S.worldMode.week, calR())'), true);
    const approches = () => vm.run("calEtat().preContrats.filter(x => x.sens === 'depart').length");
    // Même tirage et mêmes joueurs avec le délai complet, puis rejeu à la fin de juin.
    placerDate(vm, '2027-06-17');
    vm.run('calSemaine()');
    assert.equal(approches(), 1);
    assert.equal(vm.run('calEtat().preContrats[0].echeance'), '2027-07-01');
    vm.run('calEtat().preContrats = []');
    placerDate(vm, '2027-06-28');
    vm.run('calSemaine()');
    assert.equal(approches(), 0, 'le club ne reçoit pas une approche dont le délai serait tronqué');
  } finally { jeu.fermer(); }
});

test('Une ancienne approche sauvegardée ne transfère pas le joueur avant son échéance', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-precontrat-echeance-'));
  const options = { hebdomadaire: true, testVm: true, dataDir };
  let jeu = ouvrir(options);
  try {
    creer(jeu);
    const id = jeu.bridge.vm.run(`(() => {
      const joueur = club().players.find(p => !p.espoirLoan && careerContractYears(p) >= 2);
      const acheteur = S.clubs.find(c => c.id !== S.club);
      // Le manager garde la main sur ce contrat et ne propose pas de prolongation.
      S.manager.delegation.contracts = false;
      joueur.contractEnd = S.season;
      const etat = calEtat(true);
      etat.seq++;
      etat.preContrats.push({ id: 'pre-' + etat.seq, sens: 'depart', etat: 'approche', clubId: S.club,
        playerId: joueur.id, nom: joueur.name, pos: joueur.pos, autreId: acheteur.id, autre: acheteur.name,
        salaire: joueur.salary, annees: 1, prime: 0, date: '2027-06-28', echeance: '2027-07-12',
        arrivee: '2027-07-01', saison: S.season });
      return joueur.id;
    })()`);
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    jeu.call('snapshot');
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('calEtat().preContrats[0].echeance'), '2027-07-12');
    placerDate(vm, '2027-07-05');
    vm.run('settleContracts()');
    assert.equal(vm.run(`S.clubs[calEtat().preContrats[0].autreId].players.some(p => p.id === ${JSON.stringify(id)})`), false);
    assert.equal(vm.run("calEtat().preContrats[0].etat"), 'tombe');
    assert.equal(vm.run(`S.economy.transfers.some(t => t.text.startsWith(calEtat().preContrats[0].nom + ' quitte le club libre'))`), true);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
