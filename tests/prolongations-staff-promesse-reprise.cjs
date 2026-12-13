'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : le montant promis reste au courrier et la paie de rentrée laisse la place au second cadre', () => {
  const options = { hebdomadaire: true, testVm: true, leanModel: true };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const ids = JSON.parse(run(`JSON.stringify((() => {
      const c = club();
      const [premier, second] = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a));
      for (const p of c.players) {
        p.age = 27; p.dev.retireAge = 38; p.contractEnd = S.season + 1; p.salary = 1000;
      }
      delete S.salaryDemandVersion;
      c.cash = 10000000;
      premier.salary = 99000;
      second.salary = 50000;
      second.contractEnd = S.season;
      // Bureau d'une sauvegarde de l'ancien moteur, avant application du salaire.
      S.manager.contractDesk = { season: S.season, decisions: [{
        id: premier.id, name: premier.name, pos: premier.pos, age: premier.age,
        d: 'prolonge', raison: 'cadre', oldSalary: 99000, oldEnd: S.season,
        salary: 100200, end: premier.contractEnd, fee: 198000, date: dsContratsAujourdhui(),
        etat: 'actif', final: false,
      }] };
      return [premier.id, second.id];
    })())`));
    const premier = `club().players.find(p => p.id === ${JSON.stringify(ids[0])})`;
    const second = `club().players.find(p => p.id === ${JSON.stringify(ids[1])})`;
    const decision = 'S.manager.contractDesk.decisions[0]';
    const courrier = `S.clubMail.mails.find(m => m.type === 'ds_prolongation' && m.player === ${JSON.stringify(ids[0])})`;
    run(`{
      const boite = nativeSystems.domain('clubMail');
      const date = ${decision}.date;
      boite.recevoir(S, new Date(Date.parse(date) - 86400000).toISOString().slice(0, 10));
      boite.recevoir(S, date);
    }`);
    assert.equal(run(`${courrier}.vars.salaire`), '5 210 400');
    jeu.call('save');
    jeu.bridge.close();

    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    reprise.call('snapshot');
    const relire = reprise.bridge.vm.run;
    const avant = JSON.parse(relire(`JSON.stringify({
      salaire: ${premier}.salary, promesse: ${decision}.salary, versement: dsContratsSalaireSuivant(${premier}),
      prime: ${decision}.fee, fin: ${premier}.contractEnd, courrier: ${courrier}.vars.salaire
    })`));
    assert.equal(relire(`askingWage(${second}, 'renew')`), 50000);
    // Marge exacte pour les deux cadres, en plus des autres salaires engagés.
    relire(`{
      const autres = club().players.filter(p => p !== ${premier} && p !== ${second});
      const limite = 150000 + autres.reduce((total, p) => total + p.salary, 0);
      dsContratsLimites = () => ({ limite, plafond: Infinity });
    }`);
    cloreSaison(relire);
    reprise.call('next_season', { confirmed: true });
    const sort = relire(`S.manager.contractDesk.decisions.find(e => e.id === ${JSON.stringify(ids[1])}).d`);
    assert.equal(sort, 'prolonge', 'le second cadre tient dans le budget dès que la promesse active est ramenée à la borne');
    assert.deepEqual(avant, { salaire: 99000, promesse: 100200, versement: 100000, prime: 198000, fin: 2, courrier: '5 210 400' });
    assert.equal(relire(`${premier}.salary`), 100000);
    assert.equal(relire(`${second}.salary`), 50000);
    assert.doesNotThrow(() => relire('validateCareer(S)'));
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});
