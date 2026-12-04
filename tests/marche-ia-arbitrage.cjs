'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Vraie carrière Monde, une seule cible de marché. Seules les entrées de
// l'évaluation sont fixées pour rejouer les montants du duel à l'euro près.
function duel(t, { saison, horsListe = false, salaire, anneesRestantes, offres }) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  t.after(() => jeu.fermer());
  creer(jeu);
  return jeu.bridge.vm.run(`(() => {
    const offres = ${JSON.stringify(offres)};
    const horsListe = ${horsListe};
    S.season = ${saison};
    S.round = S.worldMode.week = 13;
    S.clubDirections.marks.review = S.season;
    calIAEtat().clubsGeres = { cle: S.season + ':' + S.round, motif: 'mutations' };
    const slot = 1;
    const clubs = S.worldMode.leagues.elite.members.filter(id => id !== S.club);
    if (horsListe) clubs.sort((a, b) => worldClub(a).reputation - worldClub(b).reputation || a - b);
    const [sellerId, ...buyerIds] = clubs;
    if (horsListe) buyerIds.reverse();
    const seller = S.clubs[sellerId];
    const buyers = buyerIds.slice(0, offres.length).map(id => S.clubs[id]);
    const target = seller.players.find(p => p.pos === POS[slot]);
    const clubLeague = CDWorldCareer.leagueId(S, seller.id);
    for (const club of S.clubs) {
      const direction = S.clubDirections.clubs[club.id];
      if (direction) direction.director.network = ['srp'];
      for (const p of club.players) p.joinedSeason = S.season;
    }
    for (const club of [seller, ...buyers]) {
      const direction = S.clubDirections.clubs[club.id];
      Object.assign(direction.president.traits, { ambition: 0, prudence: 25 });
      direction.director.traits.formation = direction.coach.traits.panic = 0;
      direction.strategy = 'equilibre';
      for (const p of club.players) {
        p.age = club === seller && !horsListe ? 32 : 26;
        p.dev.retireAge = 37;
        p.salary = 1000;
        p.contractEnd = S.season + 2;
      }
    }
    seller.cash = horsListe ? 1200000 : 10000000;
    Object.assign(target, { age: 30, salary: ${salaire}, joinedSeason: S.season - 1,
      contractEnd: S.season + ${anneesRestantes} });

    const noteOriginale = roleNote;
    const notes = new Map([[target.id, 80]]);
    roleNote = (p, ...args) => notes.get(p.id) ?? noteOriginale(p, ...args);
    // Pour la cible hors liste, trois titulaires mieux notés laissent le club ouvert à une offre.
    if (horsListe) for (const p of seller.players.filter(p => p !== target).slice(0, 3)) notes.set(p.id, 90);
    const demand = nativeClubTransfers.demand;
    nativeClubTransfers.demand = (p, s, b) => p === target ? offres[buyers.indexOf(b)].salaireDemande : demand(p, s, b);

    buyers.forEach((buyer, i) => {
      buyer.cash = offres[i].cash;
      const direction = S.clubDirections.clubs[buyer.id];
      direction.director.network = [clubLeague];
      if (horsListe) {
        direction.moved = 1;
        direction.movedSeason = S.season;
        direction.president.traits.ambition = 25;
      }
      const titulaire = buyer.players.find(p => slotEligible(p, slot));
      buyer.players = [titulaire, ...buyer.players.filter(p => !slotEligible(p, slot)).slice(0, 19)];
      // L'écart estimé avec le titulaire détermine directement l'indemnité offerte.
      notes.set(titulaire.id, nativeClubDirections.estimate(buyer, target, clubLeague) - offres[i].progression);
    });

    const before = [seller, ...buyers].map(c => c.cash);
    const valeur = nativeClubTransfers.value(target);
    const moves = nativeClubDirections.openWindow(1, true).filter(m => m.playerId === target.id);
    const accord = calIAAccord(target.id);
    return JSON.stringify({ moves, accord, valeur, buyerIds: buyers.map(c => c.id),
      deltas: [seller, ...buyers].map((c, i) => c.cash - before[i]),
      refus: S.clubDirections.tally[S.season + '|elite|echec-negociation'] || 0 });
  })()`);
}

test('hors liste, le vendeur garde sa demande brute même au-delà du plafond', t => {
  // Valeur 260 000 €, demande hors liste 390 000 €, offre 310 000 € : refus comme dans la base (décision du directeur, 03/12).
  const r = JSON.parse(duel(t, { saison: 4, horsListe: true, salaire: 5000, anneesRestantes: 1,
    offres: [{ cash: 620000, salaireDemande: 5000, progression: 8 }] }));
  assert.equal(r.valeur, 260000);
  assert.equal(r.moves.length, 0, 'une offre sous la demande brute reste refusée');
  assert.deepEqual(r.deltas, [0, 0]);
});

test('le second acheteur signe si la meilleure offre est refusée', t => {
  // Le salaire classe en tête 200 000 € + 10 000 €/sem., devant 270 000 € + 6 000 €/sem.
  const r = JSON.parse(duel(t, { saison: 6, salaire: 4000, anneesRestantes: 2,
    offres: [{ cash: 1200000, salaireDemande: 9800, progression: 0 },
      { cash: 1200000, salaireDemande: 5900, progression: 7 }] }));
  assert.equal(r.valeur, 250000);
  assert.equal(r.refus, 1, 'l’offre classée première est refusée sur son indemnité');
  assert.equal(r.moves.length, 1, 'le refus doit laisser sa chance au deuxième acheteur');
  assert.equal(r.accord.acheteurId, r.buyerIds[1]);
  assert.equal(r.accord.salaire, 6000);
  assert.deepEqual(r.deltas, [250000, 0, -250000]);
});
