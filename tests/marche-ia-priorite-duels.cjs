'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

let jeu;
test.before(() => {
  jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  creer(jeu);
  jeu.bridge.vm.run(`var etatTourInitial = JSON.stringify(S), noteInitiale = roleNote,
    demandeInitiale = nativeClubTransfers.demand;`);
});
test.after(() => jeu?.fermer());

function jouerTour(offres, durees = [1]) {
  const result = jeu.bridge.vm.run(`(() => {
    S = JSON.parse(etatTourInitial);
    roleNote = noteInitiale;
    nativeClubTransfers.demand = demandeInitiale;
    const offres = ${JSON.stringify(offres)};
    const durees = ${JSON.stringify(durees)};
    S.season = 4;
    S.round = S.worldMode.week = 13;
    S.clubDirections.marks.review = S.season;
    calIAEtat().clubsGeres = { cle: S.season + ':' + S.round, motif: 'mutations' };

    const elite = S.worldMode.leagues.elite.members.filter(id => id !== S.club);
    const vendeur = S.clubs[elite[0]];
    const cibles = durees.map((_, i) => vendeur.players.find(p => p.pos === POS[1 + i]));
    const acheteurs = offres.map((offre, i) => S.clubs[offre.accession
      ? S.worldMode.leagues.accession.members.find(id => id !== S.club && worldClub(id).debt < 2000000)
      : elite[1 + i]]);
    const refusAttendu = offres.findIndex(o => o.accession);
    if (refusAttendu >= 0) {
      const joueur = cibles[offres[refusAttendu].cible], acheteur = acheteurs[refusAttendu];
      // Choisit une graine qui déclenche le vrai tirage de refus pour cet acheteur.
      S.clubDirections.seed = Array.from({ length: 256 }, (_, graine) => graine).find(graine =>
        seedHash([graine, 'refuse', joueur.id, acheteur.id, S.season].join('|')) % 10000 < 1000);
      if (S.clubDirections.seed === undefined) throw Error('Aucune graine de refus trouvée');
    }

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
    // Une trésorerie courte pousse le vendeur à afficher ses deux joueurs au prix « vente ».
    vendeur.cash = 150000;
    cibles.forEach((p, i) => Object.assign(p, {
      age: 30, salary: 5000, joinedSeason: S.season - 1, contractEnd: S.season + durees[i],
    }));

    // Fixe les entrées de l'évaluation. Le classement, le plafond, les refus et les accords sont réels.
    const notes = new Map(cibles.map(p => [p.id, 80]));
    roleNote = (p, ...args) => notes.get(p.id) ?? noteInitiale(p, ...args);
    nativeClubTransfers.demand = (p, s, b) => {
      const offre = offres[acheteurs.indexOf(b)];
      if (!offre || !cibles.includes(p)) return demandeInitiale(p, s, b);
      return cibles[offre.cible] === p ? offre.demande : 100000;
    };
    acheteurs.forEach((club, i) => {
      const offre = offres[i], cible = cibles[offre.cible], slot = POS.indexOf(cible.pos);
      club.cash = offre.cash ?? 1200000;
      const direction = S.clubDirections.clubs[club.id];
      direction.director.network = ['elite'];
      direction.president.traits.ambition = offre.ambition ?? 0;
      const titulaire = club.players.find(p => slotEligible(p, slot));
      club.players = [titulaire, ...club.players.filter(p => !slotEligible(p, slot)).slice(0, 19)];
      notes.set(titulaire.id, nativeClubDirections.estimate(club, cible, 'elite') - offre.progression);
    });

    const clubs = [vendeur, ...acheteurs];
    const avant = clubs.map(c => c.cash);
    const mouvements = nativeClubDirections.openWindow(1, true);
    const comptes = type => Object.entries(S.clubDirections.tally)
      .filter(([cle]) => cle.startsWith(S.season + '|') && cle.endsWith('|' + type))
      .reduce((n, [, valeur]) => n + valeur, 0);
    return JSON.stringify({
      mouvements: mouvements.map(m => [m.playerId, m.buyer, m.fee]),
      cibles: cibles.map(p => p.id),
      acheteurs: acheteurs.map(c => c.id),
      accords: cibles.map(p => calIAAccord(p.id) ?? null),
      soldes: clubs.map((c, i) => c.cash - avant[i]),
      concurrence: comptes('concurrence'),
      refus: comptes('refus-joueur'),
      echecs: comptes('echec-negociation'),
    });
  })()`);
  return JSON.parse(result);
}

const offreForte = { cible: 0, ambition: 90, progression: 8, demande: 5000 };

test('la priorité entre deux ventes du même club suit les maxima avant plafond', () => {
  // Premier dossier : 360 000 € plafonnés à 260 000 €. Second : 310 000 € inchangés.
  const r = jouerTour([offreForte, { cible: 1, progression: 5, demande: 5000 }], [1, 2]);
  assert.deepEqual(r.mouvements, [[r.cibles[0], r.acheteurs[0], 200000]]);
  assert.equal(r.accords[0].acheteurId, r.acheteurs[0]);
  assert.equal(r.accords[1], null);
  assert.deepEqual(r.soldes, [200000, -200000, 0]);
});

test('les mises brutes départagent deux offres plafonnées sur un même joueur', () => {
  // 360 000 € + 5 400 €/sem. l’emportent sur 290 000 € + 7 100 €/sem.
  // L’indemnité versée reste de 260 000 €.
  const r = jouerTour([offreForte, { cible: 0, progression: 8, demande: 7000 }]);
  assert.equal(r.concurrence, 1);
  assert.deepEqual(r.mouvements, [[r.cibles[0], r.acheteurs[0], 260000]]);
  assert.equal(r.accords[0].salaire, 5400);
  assert.deepEqual(r.soldes, [260000, -260000, 0]);
});

test('le refus du joueur laisse signer le second acheteur', () => {
  const r = jouerTour([{ ...offreForte, accession: true }, { cible: 0, progression: 2, demande: 5000 }]);
  assert.equal(r.concurrence, 1);
  assert.equal(r.refus, 1);
  assert.equal(r.echecs, 0);
  assert.deepEqual(r.mouvements, [[r.cibles[0], r.acheteurs[1], 200000]]);
  assert.deepEqual(r.soldes, [200000, 0, -200000]);
});

test('le second acheteur signe quand la surenchère échoue au contrôle final de trésorerie', () => {
  // 550 000 € couvrent le prix demandé (200 000 €), la réserve (300 000 €) et huit semaines à 5 400 €.
  // Le concurrent peut aller jusqu'à 230 000 €, portant l'indemnité du premier à 240 000 €.
  const r = jouerTour([{ ...offreForte, cash: 550000 }, { cible: 0, progression: 2, demande: 5000 }]);
  assert.equal(r.concurrence, 1, 'les deux offres passent le premier contrôle de trésorerie');
  assert.equal(r.refus, 0);
  assert.equal(r.echecs, 0);
  assert.deepEqual(r.mouvements, [[r.cibles[0], r.acheteurs[1], 200000]]);
  assert.deepEqual(r.soldes, [200000, 0, -200000]);
});
