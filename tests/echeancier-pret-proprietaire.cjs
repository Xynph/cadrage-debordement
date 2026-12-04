'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const options = { testVm: true, hebdomadaire: true, leanModel: true, seed: 4242 };
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
const encours = jeu => lire(jeu, '({pret: S.pretsActionnaires[S.club], dette: worldClub(S.club).debt, compte: S.clubBudget.clubs[S.club].remboursement})');

function nouvelleSaison(jeu, saison) {
  jeu.bridge.vm.run(`S.season = ${saison}; S.worldMode.week = 0; budgetOuvrir(false)`);
}

function ouvrirPret(jeu) {
  M.creer(jeu, 19);
  jeu.bridge.vm.run(`
    pretsEtat()[S.club] = { restant: 300000, annuite: 100000, saison: 1, dernier: 300000 };
    worldClub(S.club).debt = 300000;
  `);
}

// Rejoue la facturation du club du manager, sans jouer des matchs ni lever de nouveau prêt.
function facturer(jeu, nombre) {
  return lire(jeu, `(() => {
    const c = club(), k = S.clubBudget.clubs[c.id], forces = budgetForces(), repere = budgetRepere();
    const caisseAvant = c.cash, lignes = [], ecarts = [];
    let autresFlux = 0;
    for (let i = 0; i < ${nombre}; i++) {
      const detteAvant = worldClub(c.id).debt;
      const ecritures = budgetSemaine(forces, repere, c, null, 'Semaine');
      for (const e of ecritures) {
        c.cash += e.amount;
        if (e.title.endsWith(nativeClubBudget.LIBELLE_REMBOURSEMENT)) lignes.push(-e.amount);
        else autresFlux += e.amount;
      }
      const ligne = ecritures.find(e => e.title.endsWith(nativeClubBudget.LIBELLE_REMBOURSEMENT));
      const ecart = -(ligne?.amount ?? 0) - (detteAvant - worldClub(c.id).debt);
      if (ecart) ecarts.push(ecart);
      S.clubBudget.semaines++;
      S.worldMode.week++;
    }
    return { lignes, ecarts, cumule: k.rembourse || 0, dette: worldClub(c.id).debt, debits: caisseAvant + autresFlux - c.cash };
  })()`);
}

test('Monde : la vente qui solde le prêt ne laisse ni échéance ni encours à S2', () => {
  const jeu = M.ouvrir(options);
  try {
    ouvrirPret(jeu);
    nouvelleSaison(jeu, 2);
    const vente = lire(jeu, `(() => {
      const c = club(), acheteur = S.clubs.find(a => a.id !== c.id);
      const joueur = c.players[0];
      const accord = venteNouvelAccord({
        playerId: joueur.id, joueur: joueur.name, buyer: acheteur.id, acheteur: acheteur.name,
        fee: 300000, date: calArrivee(), imposee: true, pret: true
      });
      return { paye: accord.paye, dette: worldClub(c.id).debt, rembourse: S.clubBudget.clubs[c.id].rembourse };
    })()`);
    assert.deepEqual(vente, { paye: true, dette: 0, rembourse: 300000 });
    const semaines = lire(jeu, 'wageForecastWeeks()');
    assert.equal(semaines, 46);
    const bilan = facturer(jeu, semaines);
    const preleve = bilan.lignes.reduce((somme, montant) => somme + montant, 0);
    assert.equal(preleve, 0, 'total des débits hebdomadaires après la vente');
    assert.deepEqual(bilan, { lignes: [], ecarts: [], cumule: 300000, dette: 0, debits: 0 });
  } finally {
    jeu.fermer();
  }
});

test('Monde : le prêt en cours sauvegardé est soldé en trois annuités et cesse de débiter', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-echeancier-pret-'));
  let jeu = M.ouvrir({ ...options, dataDir });
  try {
    ouvrirPret(jeu);
    const avant = encours(jeu);
    const graine = jeu.bridge.vm.seed();
    jeu.call('save');
    jeu.fermer();
    jeu = M.ouvrir({ ...options, dataDir });
    jeu.call('snapshot');
    assert.deepEqual(encours(jeu), avant, 'encours de l’ancienne structure repris à l’identique');
    assert.equal(jeu.bridge.vm.seed(), graine);

    const semaines = lire(jeu, 'wageForecastWeeks()');
    const bilans = [];
    for (const saison of [2, 3, 4, 5, 10]) {
      nouvelleSaison(jeu, saison);
      bilans.push(facturer(jeu, semaines));
    }
    const total = bilans.reduce((somme, bilan) => somme + bilan.cumule, 0);
    assert.equal(total, 300000, 'remboursement cumulé au dernier bilan : ' + total + ', dette : ' + bilans.at(-1).dette);
    assert.deepEqual(bilans.map(b => b.cumule), [100000, 100000, 100000, 0, 0]);
    assert.deepEqual(bilans.map(b => b.debits), [100000, 100000, 100000, 0, 0]);
    assert.equal(bilans[2].dette, 0, 'dernier débit en S4');
    assert.equal(bilans.at(-1).dette, 0);
    assert.ok(bilans.every(b => b.ecarts.length === 0 && b.lignes.every(montant => montant > 0)));
    assert.equal(jeu.bridge.vm.seed(), graine, 'la facturation ne tire pas de nombres aléatoires');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
