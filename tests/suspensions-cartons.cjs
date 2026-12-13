'use strict';
// Suspensions après carton (native/engine/suspensions.cjs), carrière Monde : journée jouée avec et sans la marque, adversaires.
// Suite en trois fichiers (délai CI) : suspensions-match.cjs (délégué, barème, sélections), suspensions-feuille.cjs (feuille, purge).

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const ouvrir = options => M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, ...options });
const monde = jeu => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }));
const lire = (run, expression) => JSON.parse(run(`JSON.stringify(${expression})`));
const empreinte = run => lire(run, `S.history.map(r=>[r.fixtureId,r.score,r.tries])`);

test('Carrière sans la marque : aucun état ; avec la marque : mêmes résultats la première semaine', () => {
  const sans = ouvrir(), avec = ouvrir({ suspensionsCartons: true });
  try {
    const parties = [sans, avec].map(jeu => {
      let m = monde(jeu);
      m = M.jouer(jeu, m, 1);
      return jeu.bridge.vm.run;
    });
    assert.equal(parties[0]('S.suspensionsCartons'), undefined);
    assert.equal(parties[0]('S.clubs.reduce((n,c)=>n+c.players.filter(p=>p.suspension>0).length,0)'), 0);
    assert.equal(parties[1]('S.suspensionsCartons.version'), 1);
    assert.deepEqual(empreinte(parties[1]), empreinte(parties[0]), 'les tirages disciplinaires ne décalent rien');
    const suspendus = parties[1]('S.clubs.filter(c=>c.id!==S.club).reduce((n,c)=>n+c.players.filter(p=>p.suspension>0).length,0)');
    assert.ok(suspendus > 0, 'des adversaires sont suspendus après la journée');
    // Championnat du manager joué au moteur complet : ses cartons entrent aussi dans le cumul des adversaires.
    const avertis = parties[1](`S.worldMode.leagues.elite.members.filter(i=>i!==S.club&&S.clubs[i].players.some(p=>S.suspensionsCartons.jaunes[p.id])).length`);
    assert.ok(avertis > 0, 'adversaires avertis au moteur complet');
  } finally { sans.fermer(); avec.fermer(); }
});
