'use strict';

const assert = require('node:assert/strict');
const { after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const graine = 4242;
let jeu;
after(() => jeu?.fermer());

function resultat(f, saison, gagnant) {
  const domicile = gagnant === f.homeId;
  return {
    fixtureId: f.id, competitionId: f.competitionId, season: saison, phase: f.phase,
    competitionRound: f.round, round: f.week, week: f.week, date: f.date,
    pair: [f.homeId, f.awayId], score: domicile ? [28, 7] : [7, 28],
    tries: domicile ? [4, 1] : [1, 4],
  };
}

function lancer(code) {
  if (!jeu) {
    jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, seed: graine });
    creer(jeu);
    jeu.bridge.vm.run(`
      const directionBase = JSON.stringify(S);
      const resultatDirection = ${resultat.toString()};
      const ligueDirection = 'elite';
      const semaineDirection = semaine => { S.round = S.worldMode.week = semaine; };
    `);
  }
  return JSON.parse(jeu.bridge.vm.run(`(() => {
    S = JSON.parse(directionBase);
    nativeClubTransfers.memoOf().tables?.clear();
    const calendrier = S.worldMode.fixtures.filter(f => f.competitionId === ligueDirection && f.phase === 'league');
    const clubsIA = S.worldMode.leagues[ligueDirection].members.filter(id => id !== S.club);
    ${code}
  })()`));
}

function scenario({ victoires, ecart, report = false, avantRenvoi = '', apresRenvoi = '' }) {
  return lancer(`
    globalThis.limitesExtra = null;
    const id = clubsIA[0];
    const rencontres = calendrier.filter(f => f.homeId === id || f.awayId === id)
      .slice(0, ${victoires.length});
    if (${report}) {
      const dernier = rencontres.at(-1);
      const semaineLibre = dernier.week + 1;
      rencontres[0].week = semaineLibre;
      rencontres[0].date = new Date(Date.parse(dernier.date) + 7 * 86400000).toISOString().slice(0, 10);
    }
    const clubsGagnants = ${JSON.stringify(victoires)};
    const matchs = rencontres.map((f, index) => resultatDirection(f, S.season,
      clubsGagnants[index] ? id : f.homeId === id ? f.awayId : f.homeId));
    const matchsJoues = matchs.slice().sort((a, b) => a.week - b.week);
    semaineDirection(matchsJoues.at(-1).week + 1);
    const autresResultats = calendrier.filter(f => f.week < S.round && f.homeId !== id && f.awayId !== id)
      .map(f => resultatDirection(f, S.season, f.homeId));
    S.history = [...autresResultats, ...matchsJoues].sort((a, b) => a.week - b.week);
    const classement = CDWorldCareer.rows(S, ligueDirection).find(r => r.clubId === id);
    const direction = S.clubDirections.clubs[id];
    direction.objective = classement.rank - ${ecart};
    direction.president.traits.patience = 60;
    direction.confidence = 60;
    const tirage = seed => seedHash(seed+'|sack|'+id+'|'+S.season+'|'+S.round) % 10000;
    const seed = Array.from({ length: 100 }, (_, i) => i).find(i => tirage(i) < 2500);
    S.clubDirections.seed = seed;
    const etat = () => ({ confiance: direction.confidence, entraineur: direction.coach.id });
    const avant = etat();
    const defaites = resultats => resultats.slice(-8).filter(r => {
      const cote = r.pair.indexOf(id);
      return r.score[cote] < r.score[1 - cote];
    }).length;
    ${avantRenvoi}
    const tirageRenvoi = tirage(S.clubDirections.seed);
    nativeClubDirections.weekly();
    const apres = etat();
    ${apresRenvoi}
    return JSON.stringify({
      avant, apres, suite: etat(), extra: globalThis.limitesExtra, renvois: S.clubDirections.tally[S.season+'|'+ligueDirection+'|entraineur-renvoye'] || 0,
      arrivees: S.clubDirections.tally[S.season+'|'+ligueDirection+'|entraineur-arrivee'] || 0, objectif: direction.objective, rang: classement.rank,
      joues: classement.played, tirage: tirageRenvoi, seed,
      defaites: defaites(matchsJoues), defaitesOrdreJournees: defaites(matchs),
      journeeReportee: matchsJoues.at(-1).competitionRound,
    });
  `);
}

function verifierConditions(etat, ecart, defaites, joues = 8) {
  assert.equal(etat.joues, joues);
  assert.equal(etat.defaites, defaites);
  assert.ok(etat.objectif >= 1);
  assert.equal(etat.rang - etat.objectif, ecart);
  assert.ok(Number.isInteger(etat.seed) && etat.tirage < 2500, 'le tirage serait favorable au renvoi');
  assert.ok(etat.avant.entraineur);
}

test('Monde : cinq défaites sur huit et quatre places d’écart préservent le poste', () => {
  const etat = scenario({ victoires: [true, true, true, false, false, false, false, false], ecart: 4 });
  verifierConditions(etat, 4, 5);
  assert.deepEqual(etat.apres, etat.avant);
});

test('Monde : six défaites sur huit et trois places d’écart préservent le poste', () => {
  const etat = scenario({ victoires: [true, true, false, false, false, false, false, false], ecart: 3 });
  verifierConditions(etat, 3, 6);
  assert.deepEqual(etat.apres, etat.avant);
});

test('Monde : une défaite reportée compte à la semaine où elle s’est jouée', () => {
  const etat = scenario({ victoires: [false, true, false, false, true, false, false, true, false], ecart: 4, report: true });
  verifierConditions(etat, 4, 6, 9);
  assert.equal(etat.journeeReportee, 0, 'la première journée se joue en dernier');
  assert.equal(etat.defaitesOrdreJournees, 5, 'l’ordre des journées conduirait à garder le coach');
  assert.notEqual(etat.apres.entraineur, etat.avant.entraineur);
});

test('Monde : la mesure des limogeages en Élite détecte au moins un renvoi', () => {
  const { matchs, clubs, renvois } = lancer(`
    S.clubDirections.seed = ${graine};
    const semaines = new Map();
    for (const f of calendrier) {
      if (!semaines.has(f.week)) semaines.set(f.week, []);
      semaines.get(f.week).push(f);
    }
    for (let semaine = 0; semaine < S.schedule.length; semaine++) {
      for (const f of semaines.get(semaine) || []) {
        const tirage = seedHash('direction-saison|${graine}|'+f.id) % 100;
        S.history.push(resultatDirection(f, S.season, tirage < 55 ? f.homeId : f.awayId));
      }
      semaineDirection(semaine + 1);
      nativeClubDirections.weekly();
    }
    return JSON.stringify({ matchs: S.history.length, clubs: clubsIA.length,
      renvois: S.clubDirections.tally[S.season+'|'+ligueDirection+'|entraineur-renvoye'] || 0 });
  `);
  assert.equal(matchs, 182);
  assert.equal(clubs, 14);
  console.log(`Élite, graine ${graine} : ${renvois} limogeages, ${clubs} clubs IA, ${matchs} résultats injectés`);
  assert.ok(renvois > 0);
});

// Le renvoi de l'intersaison ne compte pas dans la limite d'un renvoi en cours de saison par club.
test('Monde : le successeur nommé à l’intersaison peut être renvoyé après sa propre série', () => {
  const etat = scenario({ victoires: [false, false, false, false, false, true, false, true], ecart: 4, avantRenvoi: `
    direction.marks = { ...(direction.marks || {}), fired: S.season };
    direction.coach.since = S.season + ':0';
    direction.coach.appointed = true;` });
  verifierConditions(etat, 4, 6);
  assert.notEqual(etat.apres.entraineur, etat.avant.entraineur, 'renvoi de l’été : le club n’est plus verrouillé');
});

test('Monde : un entraîneur arrivé en cours de saison n’est jugé que sur ses propres matchs', () => {
  const etat = scenario({ victoires: [false, false, false, false, false, true, false, true], ecart: 4,
    avantRenvoi: `direction.coach.since = S.season + ':' + (S.round - 2);` });
  verifierConditions(etat, 4, 6);
  assert.deepEqual(etat.apres, etat.avant, 'deux matchs seulement sous ses ordres');
});

test('Monde : le successeur désigné garde l’équipe pendant la trêve', () => {
  const etat = scenario({ victoires: [false, false, false, false, false, true, false, true], ecart: 4, avantRenvoi: `
    const libres = S.staffCareer.people.flat().filter(p => p.clubId === null && p.role === 'coach' && p.age < p.retireAge - 1);
    const [avants, defense] = libres;
    // L'entraîneur en poste est reconnu comme entraîneur principal (et non comme adjoint ajouté par le staff).
    const enPoste = S.staffCareer.people.flat().find(p => p.id === direction.coach.id);
    enPoste.roleLabel = 'Entraîneur principal';
    for (const p of libres) p.level = Math.min(p.level, 40);
    avants.level = 70; avants.roleLabel = 'Entraîneur des avants';
    // Entraîneur de la défense déjà au club, mieux noté que le successeur libre.
    defense.clubId = id; defense.contractEnd = S.season + 1; defense.level = 90; defense.roleLabel = 'Entraîneur de la défense';
    globalThis.limitesExtra = { designe: avants.id, defense: defense.id };`,
  apresRenvoi: `semaineDirection(S.round + 1); nativeClubDirections.weekly();` });
  verifierConditions(etat, 4, 6);
  assert.notEqual(etat.avant.entraineur, etat.extra.defense);
  assert.equal(etat.apres.entraineur, etat.extra.designe, 'le spécialiste libre prend l’équipe');
  assert.equal(etat.suite.entraineur, etat.extra.designe, 'semaine suivante sans match : même entraîneur');
  assert.equal(etat.renvois, 1);
  assert.equal(etat.arrivees, 0, 'aucune réaffectation silencieuse');
});

// Filtre de la branche : aucun renvoi une semaine qui ne suit pas un résultat de championnat (trêve).
test('Monde : une semaine de trêve ne déclenche aucun renvoi', () => {
  const etat = scenario({ victoires: [false, false, false, false, false, true, false, true], ecart: 4, avantRenvoi: `
    semaineDirection(S.round + 1);
    const favorable = Array.from({ length: 200 }, (_, i) => i)
      .find(i => seedHash(i + '|sack|' + id + '|' + S.season + '|' + S.round) % 10000 < 2500);
    S.clubDirections.seed = favorable;
    globalThis.limitesExtra = { favorable,
      resultatsSemainePassee: S.history.filter(r => (r.week ?? r.round) === S.round - 1).length };` });
  assert.equal(etat.joues, 8);
  assert.equal(etat.defaites, 6);
  assert.equal(etat.rang - etat.objectif, 4);
  assert.ok(Number.isInteger(etat.extra.favorable), 'le tirage de la semaine de trêve serait favorable au renvoi');
  assert.equal(etat.extra.resultatsSemainePassee, 0);
  assert.deepEqual(etat.apres, etat.avant);
  assert.equal(etat.renvois, 0);
});

// Règle (a) : un seul renvoi en cours de saison par club, même si le successeur enchaîne à son tour une série.
test('Monde : un club ne renvoie qu’un entraîneur en cours de saison', () => {
  const etat = scenario({ victoires: [false, false, false, false, false, true, false, true], ecart: 4, apresRenvoi: `
    const successeur = direction.coach.id;
    const prochain = calendrier.filter(f => (f.homeId === id || f.awayId === id) && f.week >= S.round)
      .sort((a, b) => a.week - b.week)[0];
    S.history.push(resultatDirection(prochain, S.season, prochain.homeId === id ? prochain.awayId : prochain.homeId));
    semaineDirection(prochain.week + 1);
    // Toute la série (sept défaites sur huit) est attribuée au successeur : elle suffirait à le renvoyer.
    direction.coach.since = S.season + ':0';
    direction.confidence = 60;
    S.clubDirections.seed = Array.from({ length: 500 }, (_, i) => i)
      .find(i => seedHash(i + '|sack|' + id + '|' + S.season + '|' + S.round) % 10000 < 2500);
    const avantSecond = etat();
    nativeClubDirections.weekly();
    const bloque = etat();
    const renvoisBloques = S.clubDirections.tally[S.season + '|' + ligueDirection + '|entraineur-renvoye'] || 0;
    // Contre-épreuve : sans la marque du premier renvoi, la même semaine renverrait le successeur.
    delete direction.marks.firedInSeason;
    delete S.clubDirections.marks.weekly;
    nativeClubDirections.weekly();
    globalThis.limitesExtra = { successeur, avantSecond, bloque, renvoisBloques,
      seed: S.clubDirections.seed, sansMarque: etat().entraineur };` });
  verifierConditions(etat, 4, 6);
  assert.notEqual(etat.apres.entraineur, etat.avant.entraineur, 'premier renvoi');
  assert.equal(etat.extra.successeur, etat.apres.entraineur);
  assert.ok(Number.isInteger(etat.extra.seed), 'le tirage serait favorable à un second renvoi');
  assert.deepEqual(etat.extra.bloque, etat.extra.avantSecond, 'ni second renvoi ni baisse de confiance');
  assert.equal(etat.extra.renvoisBloques, 1);
  assert.notEqual(etat.extra.sansMarque, etat.extra.successeur, 'sans la règle, le successeur serait renvoyé');
});
