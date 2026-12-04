'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');

for (const parcours of ['fiche', 'bureau', 'staff', 'salaire immédiat']) {
  test('Monde : la prolongation respecte la masse engagée — ' + parcours, () => {
    const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' });
    try {
      creer(jeu, 0);
      const { run } = jeu.bridge.vm;
      const id = run(`(() => {
        const c = club(), p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
        const autres = c.players.filter(q => q !== p);
        const { limite, plafond } = dsContratsLimites();
        const immediat = ${parcours === 'salaire immédiat'};
        const disponible = Math.floor(Math.min(limite, plafond));
        const masseAutres = disponible - (immediat ? 99500 : 110000);
        let restant = masseAutres;
        autres.forEach((q, i) => {
          q.salary = Math.floor(restant / (autres.length - i));
          restant -= q.salary;
          q.contractEnd = S.season + 1;
          q.age = 26;
          q.dev.retireAge = 37;
        });
        Object.assign(c, { cash: 10000000, played: 10, won: 5 });
        Object.assign(p, { age: 31, contractEnd: S.season, salary: 99000 });
        Object.assign(p.dev, { retireAge: 37, minutes: 700, appearances: 10, seasonStart: p.rating - 3 });
        S.salaryDemandVersion = 1;
        if (reservationWage(p, 'renew', 3) <= 100000 || askingWage(p, 'renew') <= 100000)
          throw Error('Le cas doit produire une contre-offre plafonnée');
        if (immediat) {
          // La masse de juillet redescendra, mais la fiche applique le salaire dès la signature.
          for (const q of autres) q.contractEnd = S.season;
        } else {
          // Chacun des engagements passe isolément. Ensemble ils ne laissent que 98 000 €.
          const q = autres[0], bureau = dsContratsBureau();
          bureau.decisions.push({ id: q.id, name: q.name, age: q.age, pos: q.pos, d: 'prolonge', raison: 'cadre',
            etat: 'actif', oldSalary: q.salary, oldEnd: S.season, end: q.contractEnd, salary: q.salary + 6000,
            fee: 0, date: dsContratsAujourdhui(), final: false });
          const source = S.clubs.find(c => c.id !== S.club), entrant = source.players[0], date = calJour();
          calEtat(true).preContrats.push({ id: 'pre-1', sens: 'arrivee', etat: 'signe', clubId: S.club,
            playerId: entrant.id, nom: entrant.name, pos: entrant.pos, autreId: source.id, autre: source.name,
            salaire: 6000, annees: 2, prime: 0, date, echeance: date, arrivee: calArrivee(), saison: S.season });
        }
        return p.id;
      })()`);
      const joueur = JSON.stringify(id);
      const situation = () => run(`JSON.stringify([player(${joueur}).salary, player(${joueur}).contractEnd, club().cash])`);
      const avant = situation();
      if (parcours === 'staff') {
        run('dsContratsTrancher(false)');
        const decision = run(`dsContratsBureau().decisions.find(x => x.id === ${joueur}).d`);
        assert.equal(decision, 'libere', 'le directeur déduisait seulement les salaires de l’effectif');
      } else {
        const offre = { playerId: id, years: 3, salary: 100000, confirmed: true };
        const contre = jeu.call('extend_contract', offre).meta.negotiation;
        assert.equal(contre.status, 'counter');
        assert.equal(contre.salary, 100000);
        // Une contre-offre déjà au plafond dans une sauvegarde antérieure ne porte aucun indicateur.
        if (parcours === 'bureau') run(`delete S.economy.talks[talkKey(${joueur}, 'renew')].plafonne`);
        const dossier = () => run(`JSON.stringify([S.economy.talks[talkKey(${joueur}, 'renew')], S.economy.relationLog])`);
        const ouvert = dossier();
        const signature = parcours === 'bureau'
          ? jeu.brut('agent_confirm', { context: JSON.parse(run('JSON.stringify({season:S.season,week:S.round,club:S.club})')),
              key: run(`talkKey(${joueur}, 'renew')`), wage: contre.salary, years: contre.years, fee: contre.fee, confirmed: true })
          : jeu.brut('extend_contract', offre);
        assert.equal(signature.ok, false, 'la signature dépassait la masse autorisée');
        assert.ok(['Le plafond salarial de la ligue ne le permet pas.', 'Le garder nous ferait dépasser la masse salariale que le club s’autorise.'].includes(signature.error), signature.error);
        assert.equal(dossier(), ouvert, 'le refus conserve la proposition et les tentatives');
        assert.equal(jeu.brut('snapshot').ok, true, 'la carrière reste ouverte');
      }
      assert.equal(situation(), avant, 'aucune hausse, prolongation ni prime en cas de refus');
    } finally { jeu.fermer(); }
  });
}
