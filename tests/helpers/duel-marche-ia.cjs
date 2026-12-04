'use strict';

const { ouvrir, creer } = require('./carriere-monde.cjs');

// Rejoue un vrai tour de marché avec une seule cible. Les notes et les
// demandes salariales fixent les entrées, les décisions restent au moteur.
function jouerDuel(t, offres, horsListe = false) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  t.after(() => jeu.fermer());
  creer(jeu);
  return JSON.parse(jeu.bridge.vm.run(`(() => {
    const offres = ${JSON.stringify(offres)};
    const horsListe = ${horsListe};
    S.season = 4;
    S.round = S.worldMode.week = 13;
    S.clubDirections.marks.review = S.season;
    calIAEtat().clubsGeres = { cle: S.season + ':' + S.round, motif: 'mutations' };

    const elite = S.worldMode.leagues.elite.members.filter(id => id !== S.club);
    if (horsListe) elite.sort((a, b) => worldClub(a).reputation - worldClub(b).reputation || a - b);
    const vendeur = S.clubs[elite.shift()];
    if (horsListe) elite.reverse();
    const acheteurs = elite.slice(0, offres.length).map(id => S.clubs[id]);
    const slot = 1;
    const cible = vendeur.players.find(p => p.pos === POS[slot]);
    for (const club of S.clubs) {
      const direction = S.clubDirections.clubs[club.id];
      if (direction) direction.director.network = ['srp'];
      for (const p of club.players) p.joinedSeason = S.season;
    }
    for (const club of [vendeur, ...acheteurs]) {
      const direction = S.clubDirections.clubs[club.id];
      Object.assign(direction.president.traits, { ambition: 0, prudence: 25 });
      direction.director.traits.formation = direction.coach.traits.panic = 0;
      direction.strategy = 'equilibre';
      for (const p of club.players) {
        Object.assign(p, { age: 26, salary: 1000, contractEnd: S.season + 2 });
        p.dev.retireAge = 37;
      }
    }
    vendeur.cash = horsListe ? 1200000 : 150000;
    Object.assign(cible, { age: 30, salary: 5000, joinedSeason: S.season - 1, contractEnd: S.season + 1 });

    const noteOriginale = roleNote, demandeOriginale = nativeClubTransfers.demand;
    const notes = new Map([[cible.id, 80]]);
    if (horsListe) {
      for (const titulaire of vendeur.players.filter(p => p !== cible).slice(0, 3)) notes.set(titulaire.id, 90);
    }
    roleNote = (p, ...args) => notes.get(p.id) ?? noteOriginale(p, ...args);
    nativeClubTransfers.demand = (p, s, b) =>
      (p === cible ? offres[acheteurs.indexOf(b)]?.demande : undefined) ?? demandeOriginale(p, s, b);

    acheteurs.forEach((acheteur, i) => {
      const offre = offres[i], direction = S.clubDirections.clubs[acheteur.id];
      acheteur.cash = offre.cash;
      direction.director.network = ['elite'];
      direction.president.traits.ambition = offre.ambition;
      if (horsListe) {
        direction.moved = 1;
        direction.movedSeason = S.season;
      }
      const titulaire = acheteur.players.find(p => slotEligible(p, slot));
      acheteur.players = [titulaire, ...acheteur.players.filter(p => !slotEligible(p, slot)).slice(0, 19)];
      notes.set(titulaire.id, nativeClubDirections.estimate(acheteur, cible, 'elite') - 8);
      if (offre.formateur) S.clubDirections.formed = [{ playerId: cible.id, from: acheteur.id, season: S.season - 1 }];
    });

    const clubs = [vendeur, ...acheteurs], avant = clubs.map(c => c.cash);
    const valeur = nativeClubTransfers.value(cible);
    const mouvements = nativeClubDirections.openWindow(1, true).filter(m => m.playerId === cible.id);
    const comptes = type => S.clubDirections.tally[S.season + '|elite|' + type] || 0;
    return JSON.stringify({
      valeur, mouvements: mouvements.map(m => [m.buyer, m.fee]),
      acheteurs: acheteurs.map(c => c.id), accord: calIAAccord(cible.id) ?? null,
      soldes: clubs.map((c, i) => c.cash - avant[i]),
      concurrence: comptes('concurrence'), echecs: comptes('echec-negociation'),
    });
  })()`));
}

module.exports = { jouerDuel };
