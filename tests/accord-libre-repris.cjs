'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

test('Monde : la reprise conserve le salaire, la durée et la prime déjà acceptés', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-accord-repris-'));
  const options = { dataDir, testVm: true, hebdomadaire: true, leanModel: true };
  let jeu = ouvrir(options);
  const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
  try {
    creer(jeu);
    preparerFin(jeu);
    assert.equal(jeu.regler(jeu.call('next_season', { confirmed: true })).meta.season, 2);
    const proposition = lire(`(()=>{
      club().cash = 30e6;
      budgetTransfertsEtat(true).enveloppe = 8e6;
      if (!budgetActif() || wageForecastWeeks() !== 46) throw Error('Carrière Monde réaliste de 46 journées attendue.');
      for (const p of S.market) {
        // Une vedette qui refuse notre club (vedetteRefus) ne négocie pas : hors du sujet de ce test (reprise d'un accord).
        if (p.age > 28 || careerContractYears(p) < 3 || vedetteRefus(p)) continue;
        const brut = askingWage(p,'recruit') * (.86 + (seedHash(p.id) % 8) / 100) * .96 * (1 + satisfactionWageRate(p,'recruit'));
        const seuil = (semaines, extra) => Math.min(reservationWage(p,'recruit',3), Math.ceil((brut - Math.min(extra / (semaines * 3), .15 * brut)) / 100) * 100);
        const max = Math.min(138000, Math.ceil(askingWage(p,'recruit') * 46 * 3 * .15 / 1000) * 1000);
        for (let extra = max; extra > 0; extra -= 1000) {
          const ancien = seuil(46, extra), nouveau = seuil(52, extra);
          if (ancien < nouveau && ancien >= budgetPlancherHebdo() && !a2rRefusRecrue(ancien)) {
            return { playerId: p.id, salaire: ancien, saisons: 3, prime: contractFee(p,'recruit') + extra };
          }
        }
      }
      return null;
    })()`);
    assert.ok(proposition, 'un joueur libre dont le seuil a augmenté est disponible');

    // Rejoue l'ancien seuil de l'agent uniquement pour la proposition. L'accord, la sauvegarde et la signature
    // passent par les commandes du jeu. Le seuil actuel est de nouveau actif dès que l'accord est enregistré.
    const vm = jeu.bridge.vm;
    vm.run(`globalThis.seuilCourant = reservationWage;
      reservationWage = (p, kind, years) => p.id === ${JSON.stringify(proposition.playerId)} && kind === 'recruit' && years === 3
        ? ${proposition.salaire} : seuilCourant(p, kind, years);`);
    let accord;
    try {
      accord = jeu.call('affaire_contrat', proposition).meta.affaire;
    } finally {
      vm.run('reservationWage = seuilCourant; delete globalThis.seuilCourant;');
    }
    assert.equal(accord.etape, 4, 'accord de l’agent déjà obtenu');
    assert.equal(accord.accord.indemnite, proposition.prime);
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    assert.equal(jeu.call('snapshot').meta.season, 2);
    assert.equal(lire(`S.affairesTransferts.affaires[${JSON.stringify(accord.id)}].etape`), 4);
    const caisse = lire('club().cash');
    const signature = jeu.call('affaire_signer', { id: accord.id }).meta.affaire;
    assert.equal(signature.statut, 'conclu');
    assert.equal(signature.accord.salaire, proposition.salaire);
    assert.equal(signature.accord.saisons, proposition.saisons);
    assert.equal(signature.accord.indemnite, proposition.prime);
    assert.equal(lire('club().cash'), caisse - proposition.prime);
    const joueur = lire(`club().players.find(p => p.id === ${JSON.stringify(proposition.playerId)})`);
    assert.equal(joueur.salary, proposition.salaire);
    assert.equal(joueur.contractEnd, 4);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
