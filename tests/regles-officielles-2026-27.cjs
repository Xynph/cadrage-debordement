'use strict';
// Règlement officiel 2026-27 (carrière Monde, world-champ) : plafond salarial du Top 14 par saison, moyenne JIFF des promus
// et barème des retraits de points. Nouvelles carrières seulement (S.reglesOfficielles, posée à la création) ; sans la marque,
// les anciennes règles restent. Déterministe (graine fixe), sans Godot.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const ECONOMIE = require('../native/engine/league-economy.cjs');
const budget = require('../native/engine/club-budget.cjs');
const { factory } = require('../native/engine/jiff.cjs');

// Plafond par saison, avec et sans la marque.
assert.deepEqual([1, 2, 3, 4, 7].map(s => ECONOMIE.plafondSalarial('elite', s, true)), [11e6, 11.1e6, 11.2e6, 11.3e6, 11.3e6]);
assert.deepEqual([1, 4].map(s => ECONOMIE.plafondSalarial('elite', s, false)), [10.7e6, 10.7e6]);
assert.equal(ECONOMIE.plafondSalarial('accession', 1, true), null, 'pas de plafond en deuxième division');
const ligue = { division: 'elite', masseAnnuelle: 10.9e6, recettes: 33e6 };
assert.equal(budget.regles({ ...ligue, saison: 1, reglesOfficielles: true }).depassementPlafond, 0);
assert.equal(budget.regles(ligue).depassementPlafond, 200000);
assert.equal(budget.regles({ ...ligue, saison: 3, reglesOfficielles: true, creditAcademie: 100000 }).plafond, 11.3e6);

// La partie du joueur pose la marque ; une carrière de test ordinaire non (rejeux figés inchangés).
for (const [options, attendue] of [[{ partieJoueur: true }, true], [{}, false]]) {
  const essai = ouvrir({ hebdomadaire: true, testVm: true, ...options });
  try {
    essai.call('new_career', { mode: 'world-champ', club: 0 });
    assert.equal(essai.bridge.vm.run('S.reglesOfficielles!==undefined'), attendue);
  } finally { essai.fermer(); }
}

const jeu = ouvrir({ hebdomadaire: true, testVm: true, reglesOfficielles: true });
try {
  creer(jeu, 0);
  const run = src => jeu.bridge.vm.run(src);
  const lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
  assert.deepEqual(lire('S.reglesOfficielles'), { version: 1 }, 'marque posée à la création');

  // Salaires de départ : aucun club du Top 14 (ordinateur compris) au-dessus du plafond ni de sa limite.
  const clubs = lire(`S.worldMode.leagues.elite.members.map(id=>{const c=S.clubs[id];return {id,masse:budgetMasse(c)*52,
   plafond:budgetPlafondAnnuel(c),credit:nativeClubBudget.creditAcademie('elite',c.players,id),limite:budgetLimites(true).get(id).limite};})`);
  for (const c of clubs) {
    assert.equal(c.plafond, 11e6 + c.credit);
    assert.ok(c.limite <= c.plafond, 'limite ' + c.limite + ' > plafond ' + c.plafond);
    assert.ok(c.masse <= c.plafond, 'club ' + c.id + ' : ' + c.masse + ' > ' + c.plafond);
  }
  console.log('Top 14, masses de départ (M€) : ' + clubs.map(c => (c.masse / 1e6).toFixed(2)).join(' '));

  // Même fonction pour l'écran des finances, les clubs gérés et les contrats de juillet (saison suivante).
  const ecran = () => lire('budgetCalculPrevision(budgetForces(),budgetRepere()).prevision.plafondSalarial');
  const credit = clubs.find(c => c.id === 0).credit;
  assert.equal(ecran(), 11e6 + credit);
  assert.equal(lire('budgetBornesJuillet(club(),null)(club().players).plafond*52').toFixed(0), String(11.1e6 + credit));
  assert.equal(lire('dsContratsPlafond(club().players)*52').toFixed(0), String(11e6 + credit));

  // Sans la marque (carrière commencée avant) : plafond d'alors partout.
  run('delete S.reglesOfficielles');
  assert.equal(ecran(), 10.7e6 + credit);
  assert.equal(lire('budgetBornesJuillet(club(),null)(club().players).plafond*52').toFixed(0), String(10.7e6 + credit));
  assert.equal(lire('budgetPlafondAnnuel(club())'), 10.7e6 + credit);
  run('S.reglesOfficielles={version:1}');

  // La marque survit à la sauvegarde.
  jeu.call('import', { text: jeu.call('export').meta.exportText });
  assert.deepEqual(lire('S.reglesOfficielles'), { version: 1 });

  // JIFF : montées lues d'une saison à l'autre, dans une VM isolée sur l'état Monde réel.
  jeu.call('finish_round');
  const etat = lire('S');
  assert.equal(etat.jiff.version, 1);
  const local = factory();
  const saison = marque => {
    const s = JSON.parse(JSON.stringify(etat));
    if (!marque) delete s.reglesOfficielles;
    const ctx = vm.createContext({ S: s, news: () => {}, CDWorldCareer: { active: () => true, fixtures: () => [], rows: () => [], clubReleaseOn: () => null } });
    vm.runInContext(`var CDJiff=(${factory.toString()})();`, ctx);
    return { s, jiff: src => JSON.parse(vm.runInContext('JSON.stringify(' + src + ')', ctx)) };
  };
  for (const marque of [true, false]) {
    const { s, jiff } = saison(marque), L = s.worldMode.leagues;
    const monte = L.accession.members[0], descend = L.elite.members.find(id => id !== s.club), nat = L.nationale.members[0], enBas = L.accession.members[1];
    const echange = (a, x, b, y) => { a.members[a.members.indexOf(x)] = y; b.members[b.members.indexOf(y)] = x; };
    const passer = before => { s.season++; jiff(`CDJiff.openSeason(S,{},${JSON.stringify(before)})`); };
    const membres = () => ({ elite: L.elite.members.slice(), accession: L.accession.members.slice() });
    const cibles = () => [monte, descend, nat].map(id => jiff(`CDJiff.quota(S,${id}).target`));
    let before = membres();
    echange(L.elite, descend, L.accession, monte);
    echange(L.accession, enBas, L.nationale, nat);
    passer(before);
    assert.deepEqual([monte, descend, nat].map(id => jiff(`CDJiff.quota(S,${id}).target`)), marque ? [13, 16, 13] : [16, 16, 16], 'saison de la montée');
    assert.equal(jiff('CDJiff.validate(S)'), true);
    // Bilan de la première saison : 11,5 de moyenne pour le promu en Top 14, 14 pour le relégué.
    s.jiff.counts = { [monte]: [26, 299], [descend]: [30, 420] };
    const retraits = jiff('CDJiff.closeSeason(S,S.season)');
    assert.deepEqual([retraits[monte], retraits[descend]], marque ? [8, 8] : [9, 4]);
    assert.equal(s.jiff.results.find(r => r.clubId === monte).target, marque ? 13 : undefined);
    passer(membres());
    assert.deepEqual(cibles(), marque ? [14.5, 16, 14.5] : [16, 16, 16], 'deuxième saison, maintien');
    assert.equal(jiff('CDJiff.validate(S)'), true);
    passer(membres());
    assert.deepEqual(cibles(), [16, 16, 16], 'troisième saison');
    assert.equal(s.jiff.promus, undefined);
  }
  // Barème officiel : manque jusqu'à 1 JIFF 6 points, jusqu'à 2 8, jusqu'à 3 10, au-delà 12.
  assert.deepEqual([16, 15.99, 15, 14.99, 14, 13.99, 13, 12.99, 5].map(a => local.officialDeduction(a, 16)), [0, 6, 6, 8, 8, 10, 10, 12, 12]);
  assert.deepEqual([14.5, 13.5, 13.49, 11.5, 11.49].map(a => local.officialDeduction(a, 14.5)), [0, 6, 8, 10, 12]);
  assert.deepEqual([13, 12, 11, 10, 9.99].map(a => local.officialDeduction(a, 13)), [0, 6, 8, 10, 12]);
  // Joueurs libres : un statut sans l'écrire, le même sur le marché, après la signature et à la clôture de saison.
  const libres = () => lire(`[...new Map([...S.market,...S.economy.freeAgents].map(p=>[p.id,p])).values()].map(p=>({id:p.id,
   fra:nativeFacts.origin(p.id)==='FRA',connu:!!CDJiff.getStatus(S,p.id),jiff:CDJiff.isJiff(S,p),badge:CDJiff.marketBadge(S,p).ok}))`);
  const marche = libres(), neufs = marche.filter(p => !p.connu);
  assert.ok(neufs.some(p => p.jiff), 'des libres français sont JIFF');
  assert.ok(neufs.every(p => p.fra || !p.jiff), 'aucun libre étranger sans passé ne devient JIFF');
  assert.ok(marche.every(p => p.badge === p.jiff), 'pastille et statut concordent');
  const part = marche.filter(p => p.jiff).length, francais = marche.filter(p => p.fra);
  console.log('Libres JIFF : ' + part + '/' + marche.length + ' (français : ' + francais.filter(p => p.jiff).length + '/' + francais.length + ')');
  const recrue = neufs.find(p => p.jiff).id;
  const signe = lire(`(()=>{const p=[...S.market,...S.economy.freeAgents].find(x=>x.id==='${recrue}'),c=club(),avant=CDJiff.qualifies(S,c.id,p);
   c.players.push(p);S.market=S.market.filter(x=>x.id!==p.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==p.id);
   const feuille=[CDJiff.qualifies(S,c.id,p),CDJiff.project().squad.find(x=>x.id===p.id).jiff];
   CDJiff.closeSeason(S,S.season);return [avant,...feuille,CDJiff.getStatus(S,p.id)[0]===1];})()`);
  assert.deepEqual(signe, [true, true, true, true], 'même statut avant et après la signature');
  run('delete S.reglesOfficielles');
  assert.ok(libres().filter(p => !p.connu).every(p => !p.jiff), 'sans la marque : inchangé');
  console.log('Règlement officiel 2026-27 : OK');
} finally {
  jeu.fermer();
}
