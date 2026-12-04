'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
try {
  creer(jeu, 30);
  preparerFin(jeu);
  const fixture = lire(`(()=>{
    const c = club(), ds = dsContratsDirecteur(), acheteur = S.clubs[39];
    S.manager.delegation.contracts = true;
    S.clubBudget.clubs[c.id].type = 'mecene';
    S.clubStatuts = { ...S.clubStatuts, [c.id]: 98 };
    c.cash = 3000000;
    const cadre = c.players.find(p => p.age >= 24 && p.age <= 30 && p.dev.retireAge > p.age + 2 &&
      dsContratsVue(p, ds.evaluation).estime >= c.base - 6);
    if (!cadre) throw Error('Cadre éligible attendu dans le club de Premiership.');
    const forme = S.development.academy.find(p => p.age >= 18);
    if (!forme) throw Error('Joueur du centre de formation attendu.');
    S.development.academy = S.development.academy.filter(p => p !== forme);
    Object.assign(forme, { academy: false, age: 22, salary: 1200, contractEnd: S.season + 1 });
    c.players.push(forme);
    const engages = c.players.filter(p => p !== cadre && p !== forme);
    for (const p of engages) {
      p.contractEnd = S.season + 1;
      p.dev.retireAge = Math.max(p.dev.retireAge, p.age + 3);
    }
    cadre.contractEnd = S.season;
    cadre.salary = 2000;
    const demande = askingWage(cadre, 'renew');
    const masse = 145000 - demande;
    const salaire = Math.floor(masse / engages.length);
    for (const p of engages) p.salary = salaire;
    engages[0].salary += masse - salaire * engages.length;
    venteNouvelAccord({ playerId: forme.id, joueur: forme.name, buyer: acheteur.id, acheteur: acheteur.name,
      fee: 10000, date: calArrivee(), bascule: true, spontaneous: false });
    return { cadre: cadre.id, forme: forme.id, acheteur: acheteur.id, masse, demande };
  })()`);
  assert.equal(reprendre(jeu).meta.phase, 'ended');
  const avant = lire(`(()=>{
    const cadre = player(${JSON.stringify(fixture.cadre)});
    const bureau = dsContratsBureau();
    bureau.decisions.push({ id: cadre.id, d: 'libere', etat: 'actif' });
    const refus = dsContratsRefus('forcer', cadre.id);
    bureau.decisions.pop();
    dsContratsTrancher(false);
    const decision = bureau.decisions.find(x => x.id === cadre.id);
    return { ligue: budgetLigue(S.club), plafond: budgetPlafondAnnuel(club()),
      limite: budgetLimites(false).get(S.club).limite, refus, decision: decision?.d, raison: decision?.raison };
  })()`);
  assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
  const apres = lire(`({
    garde: !!player(${JSON.stringify(fixture.cadre)}),
    vendu: S.clubs[${fixture.acheteur}].players.some(p => p.id === ${JSON.stringify(fixture.forme)}),
    masse: budgetMasse(club()) * 52,
    plafond: budgetPlafondAnnuel(club()),
  })`);
  assert.equal(avant.ligue, 'prem');
  assert.equal(avant.plafond, 7615000, 'un seul crédit est ouvert cette saison');
  assert.ok(avant.limite >= 7540000, `le budget courant autoriserait la prolongation (limite ${avant.limite} €)`);
  assert.equal((fixture.masse + fixture.demande) * 52, 7540000);
  assert.deepEqual([avant.decision, avant.raison], ['libere', 'plafond'],
    'le directeur sportif applique le plafond de juillet au départ du seul formé éligible');
  assert.match(avant.refus, /plafond salarial de la ligue/u, '« Prolonger quand même » respecte aussi le plafond de juillet');
  assert.equal(apres.vendu, true);
  assert.equal(apres.garde, false);
  assert.equal(apres.plafond, 7500000);
  assert.ok(apres.masse <= apres.plafond);
  console.log('Premiership Monde : le crédit du joueur vendu ne finance ni la prolongation du directeur ni celle demandée par courrier.');
} finally {
  jeu.fermer();
}
