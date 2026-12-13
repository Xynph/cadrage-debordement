'use strict';

const assert = require('node:assert/strict');
const { after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const graine = 4242;
const lire = (vm, expression) => JSON.parse(vm.run(`JSON.stringify(${expression})`));
let jeu;
after(() => jeu?.fermer());

function resultat(f, saison, gagnant) {
  return {
    fixtureId: f.id, competitionId: f.competitionId, season: saison, phase: f.phase,
    competitionRound: f.round, round: f.week, week: f.week, date: f.date,
    pair: [f.homeId, f.awayId],
    score: gagnant === f.homeId ? [28, 7] : [7, 28],
    tries: gagnant === f.homeId ? [4, 1] : [1, 4],
  };
}

function enCarriere(verifier) {
  if (!jeu) {
    jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, seed: graine });
    creer(jeu);
    jeu.bridge.vm.run(`const baseDirection = JSON.stringify(S);
      const resultatInjecte = ${resultat.toString()};
      const ligueDirection = 'elite';
      const calendrierDirection = S.worldMode.fixtures.filter(f =>
        f.competitionId === ligueDirection && f.phase === 'league');
      const clubDirection = S.worldMode.leagues[ligueDirection].members.find(id => id !== S.club);
      const matchsDirection = calendrierDirection.filter(f => f.homeId === clubDirection || f.awayId === clubDirection);
      let directionTestee;
      const etatDirection = () => ({ confiance: directionTestee.confidence, entraineur: directionTestee.coach.id });
      const semaineDirection = semaine => { S.round = S.worldMode.week = semaine; };
      const defaiteDirection = f => resultatInjecte(f, S.season, f.homeId === clubDirection ? f.awayId : f.homeId);
      const classementDirection = () => CDWorldCareer.rows(S, ligueDirection).find(r => r.clubId === clubDirection);
      const tirageDirection = (seed, semaine) => seedHash(seed+'|sack|'+clubDirection+'|'+S.season+'|'+semaine) % 10000;
      const preparerDirection = () => {
        directionTestee.objective = classementDirection().rank - 4;
        directionTestee.president.traits.patience = 60;
        directionTestee.confidence = 60;
      };`);
  }
  const vm = jeu.bridge.vm;
  vm.run(`S = JSON.parse(baseDirection);
    directionTestee = S.clubDirections.clubs[clubDirection];
    nativeClubTransfers.memoOf().tables?.clear();`);
  verifier(vm);
}

test('Six défaites sur huit, finies par une victoire, déclenchent le tirage, avec cinq résultats affichés', () => enCarriere(vm => {
  const avant = lire(vm, `(()=>{
    const victoires = [3, 7], victoire = matchsDirection[7];
    S.history = matchsDirection.slice(0, 8).map((f, i) =>
      victoires.includes(i) ? resultatInjecte(f, S.season, clubDirection) : defaiteDirection(f));
    semaineDirection(victoire.week + 1);
    // Les autres rencontres jouées (victoire à domicile) : deux victoires ne hissent pas le club en tête.
    S.history.unshift(...calendrierDirection.filter(f => f.week < S.round && f.homeId !== clubDirection
      && f.awayId !== clubDirection).map(f => resultatInjecte(f, S.season, f.homeId)));
    preparerDirection();
    S.clubDirections.seed = Array.from({length: 100}, (_, i) => i)
      .find(seed => tirageDirection(seed, S.round) < 2500);
    return { ...etatDirection(), objectif: directionTestee.objective,
      tirage: tirageDirection(S.clubDirections.seed, S.round), classement: classementDirection() };
  })()`);
  assert.ok(avant.objectif >= 1 && avant.classement.rank - avant.objectif === 4);
  assert.equal(avant.classement.lost, 6);
  assert.deepEqual(avant.classement.form, ['V', 'D', 'D', 'D', 'V']);
  assert.ok(Number.isInteger(avant.tirage) && avant.tirage < 2500);
  assert.ok(avant.entraineur);

  vm.run('nativeClubDirections.weekly()');
  const apres = lire(vm, 'etatDirection()');
  assert.notEqual(apres.entraineur, avant.entraineur, 'l’entraîneur est remplacé malgré la dernière victoire');
  assert.match(lire(vm, 'S.clubDirections.feed[0]'), /après 6 défaites en 8 matchs/);
  assert.deepEqual(lire(vm, 'classementDirection().form'), avant.classement.form);
}));

test('Une semaine de trêve ne rejoue ni le tirage ni la baisse de confiance', () => enCarriere(vm => {
  const premier = lire(vm, `(()=>{
    const prochain = matchsDirection.findIndex((f, i) => i >= 6 && f.week > matchsDirection[i - 1].week + 1);
    const precedent = matchsDirection[prochain - 1], suivant = matchsDirection[prochain];
    S.history = matchsDirection.slice(0, prochain).map(defaiteDirection);
    semaineDirection(precedent.week + 1);
    preparerDirection();
    S.clubDirections.seed = Array.from({length: 1000}, (_, i) => i).find(seed =>
      tirageDirection(seed, S.round) >= 2500 && tirageDirection(seed, suivant.week + 1) < 2500);
    const avant = etatDirection();
    nativeClubDirections.weekly();
    return { prochain, avant, apres: etatDirection(), semaine: S.round, graine: S.clubDirections.seed };
  })()`);
  assert.ok(Number.isInteger(premier.graine));
  assert.deepEqual(premier.apres, { ...premier.avant, confiance: 56 }, 'le premier tirage préserve le poste');

  vm.run('semaineDirection(S.round + 1); nativeClubDirections.weekly()');
  assert.deepEqual(lire(vm, 'etatDirection()'), premier.apres, 'la trêve ne change ni poste ni confiance');

  const suivant = lire(vm, `(()=>{
    const f = matchsDirection[${premier.prochain}];
    S.history.push(defaiteDirection(f));
    semaineDirection(f.week + 1);
    nativeClubDirections.weekly();
    return etatDirection();
  })()`);
  assert.notEqual(suivant.entraineur, premier.apres.entraineur, 'le nouveau résultat rend le tirage possible');
}));

test('Mesure des limogeages en championnat sur la saison élite injectée, graine 4242', () => enCarriere(vm => {
  const mesure = lire(vm, `(()=>{
    S.clubDirections.seed = ${graine};
    const semaines = new Map();
    for (const f of calendrierDirection) {
      if (!semaines.has(f.week)) semaines.set(f.week, []);
      semaines.get(f.week).push(f);
    }
    for (let semaine = 0; semaine < S.schedule.length; semaine++) {
      for (const f of semaines.get(semaine) || []) {
        const tirage = seedHash('direction-saison|${graine}|'+f.id) % 100;
        S.history.push(resultatInjecte(f, S.season, tirage < 55 ? f.homeId : f.awayId));
      }
      semaineDirection(semaine + 1);
      nativeClubDirections.weekly();
    }
    return { matchs: S.history.length, clubsIA: S.worldMode.leagues[ligueDirection].members.filter(id => id !== S.club).length,
      renvois: S.clubDirections.tally[S.season+'|'+ligueDirection+'|entraineur-renvoye'] || 0 };
  })()`);
  assert.equal(mesure.matchs, 182);
  assert.equal(mesure.clubsIA, 14);
  console.log(`Élite, graine ${graine} : ${mesure.renvois} limogeages, ${mesure.clubsIA} clubs IA, ${mesure.matchs} résultats injectés`);
}));
