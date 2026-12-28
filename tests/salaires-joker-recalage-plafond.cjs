'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true };

test('Monde : le salaire du joker entre dans la masse et le contrat au plafond individuel', () => {
  const jeu = ouvrir(options);
  try {
    assert.ok(creer(jeu, 0).meta.autosave, 'journal actif');
    const { run } = jeu.bridge.vm;
    const fixture = JSON.parse(run(`JSON.stringify((() => {
      const equipe = club();
      const division = budgetLigue(equipe.id);
      for (const p of equipe.players) p.salary = budgetPlancherHebdo();
      // Calage 8 (10 avant la piste B, 21/12/2026) : le joker libre noté 99 serait notre meilleur joueur et demande +25 %
      // (surcoutTitulaire) ; la demande reste au-dessus du plafond individuel et sous la marge de la masse, comme avant.
      (S.startingSalaries.calage ??= {})[division] = 8;

      // Un libre ne demande pas plus que ses pairs sous contrat (libresCredibles, 28/12/2026) : ici ils touchent le maximum.
      for (const c of S.clubs) if (c.id !== S.club) for (const p of c.players) p.salary = CONTRACT_MAX_WEEKLY_WAGE;

      const candidats = [...new Map([...S.economy.freeAgents, ...S.market].map(p => [p.id, p])).values()]
        .filter(p => p.pos === POS[0]);
      for (const p of candidats) {
        Object.assign(p, { rating: 99, age: 31, injury: 0 });
        p.dev.potential = 99;
        p.dev.retireAge = 38;
      }
      const joker = candidats.sort((a, b) => salaryDemandBreakdown(b, 'recruit').asked - salaryDemandBreakdown(a, 'recruit').asked)[0];
      if (!joker) throw Error('Pilier libre attendu');
      S.economy.freeAgents = [joker];
      S.market = [joker];

      for (const p of equipe.players) if (slotEligible(p, 0) || benchEligible(p, 1)) p.injury = 1;
      repairSheet();
      const marge = Math.floor(budgetLimites(false).get(equipe.id).limite / 52) - budgetMasse(equipe);
      return { id: joker.id, nom: joker.name, demande: salaryDemandBreakdown(joker, 'recruit').asked, marge,
        places: professionalPlaces(), vides: vacantMatchSlots(S.lineup, S.reserves) };
    })())`));
    assert.ok(fixture.demande > 100000, `demande au-dessus du plafond : ${fixture.demande}`);
    assert.ok(fixture.marge >= fixture.demande, `masse suffisante pour reproduire une signature hors plafond : ${fixture.marge}`);
    assert.ok(fixture.vides.includes(1) && fixture.vides.length <= fixture.places, 'la feuille appelle un joker au poste libre');
    assert.doesNotThrow(() => run('validateCareer(S)'));

    const res = jeu.brut('promote_cover', { confirmed: true, expectedSlots: fixture.vides });
    assert.equal(res.ok, true, `le remplacement doit rester sauvegardable : ${res.error}`);
    assert.ok(res.model.meta.autosave);
    const salaire = run(`club().players.find(p => p.id === ${JSON.stringify(fixture.id)})?.salary`);
    assert.equal(salaire, 100000, 'le joker signe au plafond');
    assert.ok(run(`S.economy.transfers.some(t => t.text.startsWith(${JSON.stringify(fixture.nom)} + ' rejoint le club comme joker') && t.text.includes(money(100000)))`));
    jeu.call('save');
  } finally {
    jeu.fermer();
  }
});

test('Monde : un club géré conserve des contrats valides si le recalage garde un facteur de 10', () => {
  const jeu = ouvrir(options);
  try {
    assert.ok(creer(jeu, 0).meta.autosave, 'journal actif');
    const { run } = jeu.bridge.vm;
    const r = JSON.parse(run(`JSON.stringify((() => {
      const force = budgetForces().find(f => f.id !== S.club && f.division === 'elite');
      const equipe = S.clubs[force.id];
      const politique = nativeStartingSalaries.politiques([force], S.seniorCalibrationVersion === 2).get(force.id);
      const auMaximum = p => nativeStartingSalaries.detail({ ...p, age: 31, rating: 99 }, politique).annuel;
      const cible = equipe.players.slice().sort((a, b) =>
        auMaximum(b) - auMaximum(a))[0];
      Object.assign(cible, { age: 31, rating: 99 });
      cible.dev.potential = 99;
      cible.dev.retireAge = 38;
      const brut = auMaximum(cible) * 10 / 52;
      (S.startingSalaries.calage ??= {})[force.division] = 10;
      // Un seul club laisse le facteur ancien en place. Le budget permet de signer au plafond sans rogner l'effectif.
      const salaires = nativeStartingSalaries.club(equipe.players, 'elite', politique);
      const limite = [...salaires.values()].reduce((total, contrat) =>
        total + Math.min(CONTRACT_MAX_WEEKLY_WAGE * 52, contrat.annuel * 10), 0);
      nativeStartingSalaries.recaler(S, [force], nativeLeagueEconomy, {
        saufClub: S.club, plafondHebdo: CONTRACT_MAX_WEEKLY_WAGE, limites: new Map([[force.id, { limite }]]),
      });
      return { facteur: S.startingSalaries.calage[force.division], brut, signe: cible.salary };
    })())`));
    assert.equal(r.facteur, 10, 'calage ancien conservé');
    assert.ok(r.brut > 100000, `barème hors plafond : ${r.brut}`);
    assert.equal(r.signe, 100000, 'le club géré inscrit le montant plafonné dans le contrat');
    assert.doesNotThrow(() => run('validateCareer(S)'));
    jeu.call('save');
  } finally {
    jeu.fermer();
  }
});
