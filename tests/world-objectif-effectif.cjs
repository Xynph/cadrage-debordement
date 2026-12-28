'use strict';
// Objectif d'un club resté dans sa division (marque objectifEffectif) : à partir de la deuxième saison, la force de
// l'effectif compte avec la réputation. Un grand club affaibli vise moins haut, sans être traité comme le dernier.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ testVm: true });
try {
  creer(jeu, 3); // un club d'élite : il y reste
  const { vm } = jeu.bridge;
  const lire = src => JSON.parse(vm.run('JSON.stringify(' + src + ')'));
  const cible = () => lire('S.nativeBoardCalendar.objectives.find(o=>o.type==="rank").target');
  const depart = cible(); // première saison : le « Top N » de départ

  // Le club le plus réputé de l'élite (hors club joué) : lui et le nôtre restent, un autre descend, un autre monte.
  const grand = lire('S.worldMode.leagues.elite.members.filter(id=>id!==S.club).sort((a,b)=>worldClub(b).reputation-worldClub(a).reputation)[0]');
  const dernier = lire(`S.worldMode.leagues.elite.members.filter(id=>id!==S.club&&id!==${grand}).at(-1)`);
  const premier = lire('S.worldMode.leagues.accession.members[0]');
  preparerFin(jeu, { dernierClub: dernier, premierClub: premier });
  const fin = vm.etat();
  // Ces deux clubs perdent leur niveau avant la nouvelle saison.
  const bascule = ancien => {
    vm.reprendre(fin);
    vm.run(`globalThis.nativeAncienObjectifEffectif=${ancien};for(const id of [${grand},S.club])for(const p of S.clubs[id].players)p.rating=40;advanceSeason();`);
    const ligue = lire(`CDWorldCareer.leagueId(S,${grand})`);
    assert.deepEqual([ligue, lire('CDWorldCareer.leagueId(S)')], ['elite', 'elite'], 'les deux clubs restent dans leur division');
    return { grand: lire(`S.clubDirections.clubs[${grand}].objective`), joue: cible(), n: lire('S.worldMode.leagues.elite.members.length') };
  };
  const avant = bascule(true), apres = bascule(false);
  console.log('avant ' + JSON.stringify(avant) + ', après ' + JSON.stringify(apres));
  assert.ok(apres.grand > avant.grand, 'le grand club affaibli vise moins haut : ' + avant.grand + ' → ' + apres.grand);
  assert.ok(apres.grand < apres.n, 'sa réputation compte encore : ' + apres.grand + ' sur ' + apres.n);
  assert.equal(avant.joue, depart, 'avant : le « Top N » de départ, quel que soit l’effectif');
  assert.ok(apres.joue > avant.joue && apres.joue < apres.n, 'club joué affaibli : objectif abaissé, ' + apres.joue);
  console.log('PASS objectif selon l’effectif : grand club ' + avant.grand + ' → ' + apres.grand + ', club joué ' + avant.joue + ' → ' + apres.joue + '.');
} finally {
  jeu.fermer();
}
