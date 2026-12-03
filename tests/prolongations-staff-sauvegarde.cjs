'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

function preparerCadre(jeu) {
  creer(jeu, 0);
  const { run } = jeu.bridge.vm;
  return run(`(() => {
    const c = club();
    const p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
    for (const q of c.players) if (q !== p) { q.contractEnd = S.season + 1; q.salary = 1000; }
    c.cash = 10000000;
    c.played = 10;
    c.won = 5;
    Object.assign(p, { age: 27, salary: 99000, contractEnd: S.season });
    Object.assign(p.dev, { retireAge: 38, minutes: 700, appearances: 10, seasonStart: p.rating - 3 });
    S.salaryDemandVersion = 1;
    if (askingWage(p, 'renew') <= 100000) throw Error('La demande doit dépasser la borne');
    const { limite, plafond } = dsContratsLimites();
    if ((c.players.length - 1) * 1000 + askingWage(p, 'renew') > Math.min(limite, plafond)) {
      throw Error('Budget de la fixture insuffisant : ' + JSON.stringify({ limite, plafond, effectif: c.players.length }));
    }
    return p.id;
  })()`);
}

function cloreSaison(run) {
  // Saisir des scores déterministes sans simuler les rencontres. Le moteur
  // établit les classements, les phases finales et les mouvements de clubs.
  run(`(() => {
    CDPreseason.open(S);
    const monde = (${worldCareer})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const { entry } = monde.multiplex(S);
    while (S.round < S.schedule.length) {
      for (const f of CDWorldCareer.fixtures(S)) {
        const resultat = {
          pair: [f.homeId, f.awayId], score: [3, 0], tries: [0, 0],
          stats: [{ ...makeStats(), goals: 1, goalAttempts: 1 }, makeStats()], weather: 'Sec', duration: 80,
        };
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          resultat.winner = f.homeId;
          resultat.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(entry(f, resultat));
      }
      S.worldMode.week++;
      monde.planStages(S);
      monde.sync(S);
    }
    S.ending = 'Saison terminée';
  })()`);
}

for (const ancienne of [false, true]) {
  test(ancienne ? 'Monde : reprise d’une ancienne prolongation au-delà de la borne' : 'Monde : une prolongation déléguée à 99 000 € ne bloque pas la rentrée', () => {
    const options = { hebdomadaire: true, testVm: true, leanModel: true };
    const jeu = ouvrir(options);
    let reprise;
    try {
      const { run } = jeu.bridge.vm;
      const id = preparerCadre(jeu);
      const joueur = `club().players.find(p => p.id === ${JSON.stringify(id)})`;
      const decision = `S.manager.contractDesk.decisions.find(e => e.id === ${JSON.stringify(id)})`;
      const demande = run(`askingWage(${joueur}, 'renew')`);
      assert.equal(run('dsContratsTrancher(false)'), 1);
      run('club().played = 0; club().won = 0');
      assert.equal(run(`${decision}.d`), 'prolonge');
      const echeance = run(`${joueur}.contractEnd`);
      const prime = run(`${decision}.fee`);
      assert.ok(prime > 0);
      if (ancienne) {
        // Format réellement produit par l’ancien moteur avant le changement de saison.
        run(`${decision}.salary = ${demande}`);
        jeu.call('save');
        jeu.bridge.close();
        reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
        reprise.call('snapshot');
      }
      const partie = reprise || jeu;
      const relire = partie.bridge.vm.run;
      assert.equal(relire(`${joueur}.salary`), 99000, 'le salaire courant reste celui du contrat sortant');
      assert.equal(relire(`${decision}.fee`), prime);
      cloreSaison(relire);
      partie.call('next_season', { confirmed: true });
      assert.equal(relire('S.season'), 2);
      assert.doesNotThrow(() => relire('validateCareer(S)'));
      assert.equal(relire(`${joueur}.salary`), 100000);
      assert.equal(relire(`${joueur}.contractEnd`), echeance);
      assert.equal(relire(`${decision}.fee`), prime);
    } finally {
      if (reprise) reprise.fermer();
      jeu.fermer();
    }
  });
}
