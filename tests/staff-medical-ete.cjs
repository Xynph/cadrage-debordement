'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const completion = require('../native/engine/staff-completion.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const MARCQ = 91;
const MINIMUM = { doctor: 1, physio: 2 };
const couvre = membres => completion.coverage(membres, MINIMUM);

for (const cause of ['budget', 'retraite']) {
  test(`Monde : Marcq remplace son médecin l’été après un départ pour ${cause}`, () => {
    const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true, seed: 4242 });
    const run = jeu.bridge.vm.run;
    const lire = expr => JSON.parse(run(`JSON.stringify(${expr})`));
    const staff = () => lire('S.staffCareer.people.flat().filter(p => p.clubId === S.club && p.role === "medical")');
    try {
      creer(jeu, MARCQ);
      assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
      assert.match(run('club().name'), /Marcq/);
      const depart = staff();
      assert.equal(depart.length, 3);
      assert.deepEqual(couvre(depart), MINIMUM);
      const doc = depart.find(p => completion.capabilities(p.roleLabel).includes('doctor'));
      assert.ok(doc.retireAge - doc.age >= 2);

      if (cause === 'budget') {
        const context = lire("nativeSystems.domain('staffEmployment').project().context");
        jeu.call('staff_employment_enable', { confirmed: true, context });
      }
      const medecin = `S.staffCareer.people.flat().find(p => p.id === ${JSON.stringify(doc.id)})`;
      run(`{
        const p = ${medecin};
        p.contractEnd = S.season;
        S.manager.delegation.contracts = true;
        ${cause === 'budget' ? 'club().cash = 50000;' : 'p.age = p.retireAge - 1;'}
      }`);
      assert.equal(run('dsStaffObserver("2027-03-10")'), true);
      const decision = lire(`S.manager.staffDesk.decisions.find(d => d.id === ${JSON.stringify(doc.id)})`);
      assert.deepEqual([decision.d, decision.raison], ['libere', cause]);
      if (cause === 'budget') run('club().cash = 2000000');

      assert.equal(run('S.season++; CDStaffCareer.advance(S, S.season - 1)'), true);
      assert.deepEqual(couvre(staff()), { doctor: 0, physio: 2 }, 'une place médicale vacante après la bascule');
      assert.equal(run('dsStaffObserver("2027-07-14")'), true);
      const ete = staff(), couverture = couvre(ete);
      const recrues = ete.filter(p => !depart.some(q => q.id === p.id && q.id !== doc.id));
      console.log(`${cause} : ${couverture.doctor} médecin, ${couverture.physio} kinés, embauche ${recrues.map(p => p.roleLabel).join(', ')}`);
      assert.deepEqual(couverture, MINIMUM);
      assert.equal(ete.length, 3, 'la place libérée est la seule à être pourvue');
      if (cause === 'retraite') assert.equal(run(`Boolean(${medecin})`), false);
    } finally { jeu.fermer(); }
  });
}
