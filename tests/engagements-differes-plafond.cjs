'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : la reprise et la rentrée bornent les salaires des engagements payés', () => {
  const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const division = run('CDWorldCareer.leagueId(S)');
    const ids = JSON.parse(run(`JSON.stringify((() => {
      const source = S.clubs.find(c => c.id !== S.club && c.players.filter(p => p.age >= 22 && p.age <= 27).length >= 2);
      const [libre, sousContrat] = source.players.filter(p => p.age >= 22 && p.age <= 27);
      const depart = '2027-01-01', arrivee = calArrivee(), prime = 200000, fee = 300000;
      club().cash = 20000000;
      libre.contractEnd = S.season;
      sousContrat.contractEnd = S.season + 2;
      calProlongerCarriere(libre, S.season + 2);
      calProlongerCarriere(sousContrat, S.season + 2);
      calEtat(true).preContrats.push({
        id: 'pre-ancien', sens: 'arrivee', etat: 'signe', clubId: S.club, playerId: libre.id,
        nom: libre.name, pos: libre.pos, autreId: source.id, autre: source.name, salaire: 100001,
        annees: 2, prime, date: depart, echeance: depart, arrivee, saison: S.season,
      });
      venteNouvelAccord({
        sens: 'achat', playerId: sousContrat.id, joueur: sousContrat.name, seller: source.id,
        vendeur: source.name, fee, salary: 100001, date: arrivee, saison: S.season,
        paye: true, fin: S.season + 2,
      });
      source.cash += fee;
      ledgerEntry('Indemnité de transfert : ' + sousContrat.name, -fee);
      ledgerEntry('Prime de pré-contrat : ' + libre.name, -prime);
      budgetTransfertsDepenser(fee);
      budgetTransfertsDepenser(prime);
      return [libre.id, sousContrat.id];
    })())`));
    jeu.call('save');
    jeu.bridge.close();

    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    const model = reprise.call('snapshot');
    const relire = reprise.bridge.vm.run;
    const precontrat = 'S.calendrierMutations.preContrats[0]';
    const achat = 'S.venteJoueurs.accords[0]';
    const chargement = JSON.parse(relire(`JSON.stringify([${precontrat}.salaire, ${achat}.salary, ${precontrat}.prime, ${achat}.fee])`));
    // Publier la copie de reprise avant de vérifier l'inscription d'une décision au journal.
    reprise.call('save');
    const attack = model.tactics.attacks.find(option => option.id !== model.tactics.attack).id;
    reprise.call('set_tactics', { attack, defense: model.tactics.defense });
    assert.equal(reprise.call('snapshot').meta.autosave.pending, 1, 'le journal enregistre la consigne');

    // Reproduire un montant déjà en mémoire pour que la bascule soit aussi vérifiée indépendamment du chargement.
    relire(`${precontrat}.salaire = ${achat}.salary = 100002`);
    cloreSaison(relire, { victoireClub: true });
    const bascule = reprise.brut('next_season', { confirmed: true });
    assert.deepEqual({ chargement, rentree: bascule.ok }, {
      chargement: [100000, 100000, 200000, 300000], rentree: true,
    }, `Engagements à la reprise et « Saison suivante » : ${bascule.error || 'OK'}`);
    assert.equal(relire('CDWorldCareer.leagueId(S)'), division, 'le club reste dans sa division');
    assert.equal(relire('S.season'), 2);
    const salaires = JSON.parse(relire(`JSON.stringify(${JSON.stringify(ids)}.map(id => club().players.find(p => p.id === id)?.salary))`));
    assert.deepEqual(salaires, [100000, 100000], 'les deux joueurs rejoignent le club au salaire borné');
    assert.doesNotThrow(() => relire('validateCareer(S)'));
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});
