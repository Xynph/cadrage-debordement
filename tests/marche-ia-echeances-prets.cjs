'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
let resultat;
try {
  creer(jeu);
  resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
    S.season = 7;
    for (const c of S.clubs) for (const p of c.players) p.contractEnd = S.season + 1;
    const clubs = ligue => S.worldMode.leagues[ligue].members
      .filter(id => id !== S.club).sort((a, b) => a - b).map(id => S.clubs[id]);
    const [hoteRefus, preteurPlace, preteurDoublon] = clubs('elite').reverse();
    const [preteurRefus, hotePlace, hoteDoublon] = clubs('accession');
    const meilleur = joueurs => joueurs.slice().sort((a, b) => roleNote(b) - roleNote(a) || a.id.localeCompare(b.id))[0];
    const preter = (preteur, hote, p) => {
      Object.assign(p, { age: 24, salary: 10000, contractEnd: S.season });
      preteur.players = preteur.players.filter(q => q !== p);
      hote.players.push(p);
      const pret = { playerId: p.id, from: preteur.id, to: hote.id, until: S.season };
      S.clubDirections.loans.push(pret);
      return pret;
    };
    const distribuerMasse = (joueurs, total) => {
      const salaire = Math.floor(total / joueurs.length);
      const reste = total % joueurs.length;
      joueurs.forEach((p, i) => { p.salary = salaire + (i < reste ? 1 : 0); });
    };
    const libre = p => S.economy.freeAgents.some(q => q.id === p.id);
    const evenements = p => S.aiRoster.events.filter(e => e.playerId === p.id).map(e => e.kind);

    // Un prêt reconduit survit à la promotion de l'hôte et à la relégation du
    // prêteur. L'hôte est rangé en premier et son contrat local dépend du départ.
    const pretRefuse = meilleur(preteurRefus.players);
    preter(preteurRefus, hoteRefus, pretRefuse);
    const local = meilleur(hoteRefus.players.filter(p => p !== pretRefuse && ![0, 1, 2].some(slot => naturalSlot(p, slot))));
    Object.assign(local, { age: 24, salary: 4000, contractEnd: S.season });
    preteurRefus.cash = 0;
    hoteRefus.cash = 3000000;
    const limiteHote = Math.min(aiRosterWageLimit(hoteRefus), aiRosterLeagueCap(hoteRefus));
    distribuerMasse(hoteRefus.players.filter(p => p !== local && p !== pretRefuse), limiteHote - 9500);
    const contexteHote = {
      traiteEnPremier: hoteRefus.id < preteurRefus.id,
      localMeritant: aiRosterPriority(hoteRefus, local) >= hoteRefus.base - 4,
      groupeSuffisant: hoteRefus.players.length - 1 > aiRosterTarget(hoteRefus) - 9,
      ecart: aiRosterPayroll(hoteRefus) - limiteHote
    };

    // Un pilier indispensable revient à échéance. Un seul départ à 10 000 €
    // suffit à le garder à 9 000 € sous le plafond réel de sa ligue.
    const indispensable = meilleur(preteurPlace.players.filter(p => naturalSlot(p, 0)));
    preter(preteurPlace, hotePlace, indispensable);
    preteurPlace.players = preteurPlace.players.filter(p => !naturalSlot(p, 0));
    const partant = preteurPlace.players.filter(p => aiRosterReleasable(preteurPlace, p, new Set()))
      .sort((a, b) => roleNote(a) - roleNote(b) || a.id.localeCompare(b.id))[0];
    Object.assign(partant, { age: 33, salary: 10000 });
    preteurPlace.cash = 3000000;
    const plafond = aiRosterLeagueCap(preteurPlace);
    distribuerMasse(preteurPlace.players.filter(p => p !== partant), plafond - 9000);
    const ecartPreteur = aiRosterPayroll(preteurPlace) + indispensable.salary - plafond;

    // Le validateur des directions admet ce doublon d'une ancienne sauvegarde.
    const double = meilleur(preteurDoublon.players);
    for (const p of preteurDoublon.players) p.salary = aiRosterFloorWage(preteurDoublon);
    const pretDouble = preter(preteurDoublon, hoteDoublon, double);
    S.clubDirections.loans.push({ ...pretDouble });
    preteurDoublon.cash = 3000000;
    const doublonAdmis = nativeClubDirections.validate(S);

    aiRosterContracts();
    return {
      contexteHote,
      hote: {
        pretLibere: libre(pretRefuse),
        pretRetire: !S.clubDirections.loans.some(l => l.playerId === pretRefuse.id),
        preteSorti: !hoteRefus.players.includes(pretRefuse),
        garde: hoteRefus.players.includes(local), salaire: local.salary, echeance: local.contractEnd
      },
      preteur: {
        ecartPreteur, plafondAtteint: aiRosterPayroll(preteurPlace) + indispensable.salary === plafond,
        partant: libre(partant), libre: libre(indispensable), salaire: indispensable.salary,
        echeance: indispensable.contractEnd, cout: 3000000 - preteurPlace.cash, decisions: evenements(indispensable),
        departs: S.aiRoster.reports.find(r => r.clubId === preteurPlace.id && r.season === S.season).released
      },
      doublon: { doublonAdmis, cout: 3000000 - preteurDoublon.cash, salaire: double.salary, decisions: evenements(double) }
    };
  })())`));
} finally {
  jeu.fermer();
}

test('1. Le prêt refusé libère de la masse avant la décision de son hôte', () => {
  assert.deepEqual(resultat.contexteHote, {
    traiteEnPremier: true, localMeritant: true, groupeSuffisant: true, ecart: 4500
  });
  assert.deepEqual(resultat.hote, {
    pretLibere: true, pretRetire: true, preteSorti: true, garde: true, salaire: 4200, echeance: 9
  });
});

test('2. Un seul départ permet au prêteur de garder le joueur indispensable', () => {
  assert.deepEqual(resultat.preteur, {
    ecartPreteur: 11000, plafondAtteint: true, partant: true, libre: false, salaire: 9000,
    echeance: 9, cout: 20000, decisions: ['renew'], departs: 1
  });
});

test('4. Un prêt en double ne déclenche qu’une prolongation', () => {
  assert.deepEqual(resultat.doublon, { doublonAdmis: true, cout: 20000, salaire: 10400, decisions: ['renew'] });
});
