'use strict';
// Décision de Léo du 30/12/2026 : un club géré qui doit de l'argent vise l'équilibre, échéance comprise, jusqu'à avoir remboursé
// (S.dettesEquilibre, dettes-clubs.json). Carrière Monde ; décor : une dette posée sur un club géré.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { duAnnuel, objectifEndette } = require('../native/engine/club-budget.cjs');
const { criseMax } = require('../native/engine/dettes-clubs.json').equilibre;

test('objectif d’un club endetté : au moins l’équilibre et l’échéance, jamais moins ambitieux qu’avant', () => {
  assert.equal(duAnnuel({}), 0);
  assert.equal(duAnnuel({ remboursement: 66000 }), 66000);
  assert.equal(duAnnuel({ remboursement: 66000, crise: 40000 }), 106000);
  assert.equal(duAnnuel({ crise: 9e6 }), criseMax, 'une grosse dette s’étale');
  assert.equal(objectifEndette(-233000, 66000), 66000);
  assert.equal(objectifEndette(300000, 66000), 300000, 'une association plus prudente garde son excédent');
  assert.equal(objectifEndette(-233000, 0), -233000, 'sans dette, il vise la perte que son propriétaire comble');
  assert.equal(objectifEndette(null, 0), null);
});

test('carrière Monde : le club endetté économise, le club du manager et les clubs sans dette ne changent pas', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true, dettesEquilibre: true });
  try {
    creer(jeu, 102);
    const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify((()=>{' + src + '})())'));
    assert.equal(lire('return S.dettesEquilibre'), 1);
    // Les deux clubs gérés dont le budget prévoit la plus grosse perte : l'un reçoit un prêt en cours, l'autre rien ; le club du manager doit aussi.
    const [endette, sain] = lire(`const f=budgetForces();return S.clubs.filter(c=>c.id!==S.club&&nativeClubBudget.objectifGestion(f,c.id,S.clubBudget.clubs[c.id].type)<0).map(c=>[c.id,nativeClubBudget.deficitPrevu(f,c.id,budgetMasse(c)*52)]).sort((a,b)=>b[1]-a[1]||a[0]-b[0]).map(x=>x[0]).slice(0,2);`);
    assert.ok(Number.isInteger(sain), 'deux clubs qui visent une perte');
    const annuite = 66000, decor = `for(const id of [${endette},S.club]){(S.pretsActionnaires??={})[id]={restant:198000,annuite:${annuite},saison:S.season-1,dernier:198000};worldClub(id).debt=198000;S.clubBudget.clubs[id].remboursement=${annuite};}return 0;`;
    lire(decor);
    const mesure = regle => lire(`${regle ? 'S.dettesEquilibre=1' : 'delete S.dettesEquilibre'};
      const f=budgetForces(),r=budgetRepere(),L=budgetLimites(false),annee=id=>{const o={};for(const e of budgetSemaine(f,r,S.clubs[id],null,'Semaine'))o[e.title.split(' · ').at(-1)]=e.amount*wageForecastWeeks();return o;};
      return {o:[${endette},${sain}].map(id=>budgetObjectif(f,id)),endette:annee(${endette}),sain:annee(${sain}),moi:annee(S.club),limites:[...L],transferts:[${endette},${sain}].map(id=>S.clubs[id].cash)};`);
    const avant = mesure(false), apres = mesure(true);
    assert.ok(avant.o[0] < 0, 'avant : il vise une perte ' + avant.o[0]);
    assert.equal(apres.o[0], annuite, 'après : l’équilibre, échéance comprise');
    const total = x => Object.values(x).reduce((a, b) => a + b, 0), gagne = total(apres.endette) - total(avant.endette);
    assert.ok(gagne > 0.9 * annuite, 'il garde de quoi payer son échéance : ' + gagne);
    for (const poste of ['Salaires des joueurs', 'Salaires du staff', 'Centre de formation', 'Partenaires']) assert.equal(apres.endette[poste], avant.endette[poste], poste);
    assert.deepEqual(apres.limites, avant.limites, 'même limite de salaires : il recrute toujours');
    assert.deepEqual(apres.sain, avant.sain, 'un club sans dette ne change rien');
    assert.deepEqual(apres.moi, avant.moi, 'le club du manager n’est pas concerné');
    // Prêt soldé : il revient à sa gestion propre dès la saison suivante.
    assert.equal(lire(`S.dettesEquilibre=1;delete S.pretsActionnaires[${endette}];worldClub(${endette}).debt=0;S.clubBudget.clubs[${endette}].remboursement=0;return budgetObjectif(budgetForces(),${endette});`), avant.o[0]);
  } finally { jeu.fermer(); }
});

test('la règle suit la carrière : gardée à la reprise, jamais donnée à une carrière d’avant ; même monde à la création', () => {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-dettes-')), options = { testVm: true, journal: true };
  const lire = jeu => { const S = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S)')), regle = S.dettesEquilibre; delete S.dettesEquilibre; return { regle, S }; };
  let jeu;
  const cycle = (nom, creation) => {
    const dataDir = path.join(base, nom);
    jeu = ouvrir({ ...options, dataDir, seed: 7, now: 1794315600000, dettesEquilibre: creation }); creer(jeu, 102);
    const cree = lire(jeu); jeu.fermer();
    jeu = ouvrir({ ...options, dataDir, dettesEquilibre: true }); jeu.call('snapshot'); // le jeu à jour rouvre la carrière
    const repris = lire(jeu); jeu.fermer(); jeu = null;
    return { cree, repris };
  };
  try {
    const neuve = cycle('neuve', true), ancienne = cycle('ancienne', false);
    assert.equal(neuve.cree.regle, 1);
    assert.equal(neuve.repris.regle, 1, 'gardée à la reprise');
    assert.equal(ancienne.cree.regle, undefined);
    assert.equal(ancienne.repris.regle, undefined, 'carrière d’avant : sans la règle, même dans le jeu à jour');
    assert.deepEqual(neuve.cree.S, ancienne.cree.S, 'rien d’autre ne change à la création');
  } finally { jeu?.fermer(); fs.rmSync(base, { recursive: true, force: true }); }
});
