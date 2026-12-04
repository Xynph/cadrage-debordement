'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La clôture Monde réutilise ses classements pour les directions et le mercato', t => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, seed: 4242 });
  try {
    creer(jeu);
    const { vm } = jeu.bridge;
    // Graine du hasard lue depuis la carrière : la lecture des classements ne doit pas la consommer.
    vm.ctx.graineHote = () => vm.seed();
    const observation = JSON.parse(vm.run(`JSON.stringify((() => {
      // Saison d'ouverture, veille du tour de marché de la semaine 13.
      // Place des résultats sur les affiches existantes avant de clôturer une vraie semaine.
      const semaine = 12;
      for (const f of S.worldMode.fixtures.filter(f => f.week < semaine)) {
        S.round = f.week;
        const essai = n => ({ goals: 0, goalAttempts: 0, conversions: n, conversionAttempts: n, drops: 0 });
        S.history.push(CDWorldCareer.multiplex(S).entry(f, {
          pair: [f.homeId, f.awayId], score: [28, 7], tries: [4, 1],
          stats: [essai(4), essai(1)], duration: 80, weather: 'Sec'
        }));
      }
      S.round = S.worldMode.week = semaine;
      const avant = S.history.length;
      let reclassements = 0, revues = 0, tours = 0, comparaisons = 0;
      const ecarts = [];
      const recrutement = aiRosterRecruitmentWeek;
      const revue = nativeClubDirections.weekly;
      const marche = nativeClubDirections.openWindow;
      aiRosterRecruitmentWeek = function () {
        // Classements gardés de la clôture = classements recalculés sur le même état (copie sans le cache),
        // et la graine du hasard identique avant et après la lecture.
        const graine = graineHote();
        for (const id of Object.keys(S.worldMode.leagues)) {
          comparaisons++;
          if (JSON.stringify(CDWorldCareer.rows(S, id)) !== JSON.stringify(CDWorldCareer.rows({ ...S }, id))) ecarts.push(id);
        }
        if (graineHote() !== graine) ecarts.push('graine');
        // Chaque conversion de l'historique pour la table officielle était un nouveau calcul.
        // Limiter la mesure à la phase qui devrait réutiliser les rangs de la clôture.
        const historique = S.history;
        Object.defineProperty(historique, 'map', { configurable: true, value(callback, thisArg) {
          if (callback.name === 'asResult') reclassements++;
          return Array.prototype.map.call(this, callback, thisArg);
        } });
        try { return recrutement.apply(this, arguments); }
        finally { delete historique.map; }
      };
      nativeClubDirections.weekly = function () {
        revues++;
        return revue.apply(this, arguments);
      };
      nativeClubDirections.openWindow = function (nombre) {
        tours += nombre;
        return marche.apply(this, arguments);
      };
      try { finishRound(); }
      finally {
        aiRosterRecruitmentWeek = recrutement;
        nativeClubDirections.weekly = revue;
        nativeClubDirections.openWindow = marche;
      }
      const classements = Object.keys(S.worldMode.leagues).map(id => CDWorldCareer.rows(S, id));
      const classementsCoherents = classements.flat().every(r => {
        const club = S.clubs[r.clubId];
        return [r.points, r.played, r.form.join('')].join('|') ===
          [club.points, club.played, club.form.join('')].join('|');
      });
      return { semaine: S.round, avant, apres: S.history.length, reclassements, revues, tours, classementsCoherents, comparaisons, ecarts };
    })())`));
    const empreinte = createHash('sha256').update(String(vm.seed())).update(vm.run('JSON.stringify(S)')).digest('hex');
    t.diagnostic(`Graine initiale 4242, carrière et graine finale ${empreinte} ; ${observation.reclassements} reclassements`);
    assert.equal(observation.semaine, 13);
    assert.ok(observation.avant > 0 && observation.apres > observation.avant);
    assert.equal(observation.revues, 1);
    assert.ok(observation.tours > 0, 'le mercato doit réellement traiter un tour');
    assert.equal(observation.classementsCoherents, true);
    assert.ok(observation.comparaisons > 0, 'classements du mercato comparés');
    assert.deepEqual(observation.ecarts, [], 'classements gardés = classements recalculés, graine inchangée');
    assert.equal(observation.reclassements, 0,
      'la revue des directions et le mercato doivent réutiliser le classement de la clôture');
  } finally { jeu.fermer(); }
});
