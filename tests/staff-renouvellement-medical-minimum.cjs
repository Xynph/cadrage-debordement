'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const completion = require('../native/engine/staff-completion.cjs');
const { planifier } = require('../native/engine/staff-renouvellement.cjs');
const Monde = require('./helpers/carriere-monde.cjs');

const MARCQ = 91;
const TROISIEME_KINE = 'staff-career:generated:1:22';
const MINIMUM = { doctor: 1, physio: 2 };
const couvre = membres => completion.coverage(membres, MINIMUM);
const qualifie = (p, fonction) => completion.capabilities(p.roleLabel).includes(fonction);
const prolongeable = p => p.retireAge - p.age >= 2;

test('Monde : le directeur garde le médecin de Marcq et son courrier survit à la reprise', () => {
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true, seed: 4242 });
  const run = jeu.bridge.vm.run;
  const lire = source => JSON.parse(run(`JSON.stringify(${source})`));
  const staff = id => lire(`S.staffCareer.people.flat().filter(p => p.clubId === ${id})`);
  const libres = () => lire('S.staffCareer.people.flat().filter(p => p.clubId === null)');
  const mars = () => lire("(S.clubMail?.mails || []).filter(m => m.type === 'ds_staff').map(m => m.vars.resume)");
  const exporter = () => jeu.call('export').meta.exportText;
  try {
    Monde.creer(jeu, MARCQ);
    assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
    assert.match(run('club().name'), /Marcq/);
    const vue = lire('CDStaffCareer.project()');
    const medecin = staff(MARCQ).filter(p => qualifie(p, 'doctor'));
    assert.equal(medecin.length, 1);
    assert.equal(staff(MARCQ).filter(p => qualifie(p, 'physio')).length, 2);
    assert.ok(prolongeable(medecin[0]));
    const kine = libres().find(p => p.id === TROISIEME_KINE);
    assert.ok(kine && qualifie(kine, 'physio') && prolongeable(kine));
    jeu.call('staff_hire', { candidateId: kine.id, years: 1, confirmed: true, context: vue.context });

    const ia = vue.teams.find(t => t.id !== MARCQ && t.members.filter(p => p.role === 'medical').length === 3
      && t.members.filter(p => qualifie(p, 'doctor') && prolongeable(p)).length === 1
      && t.members.filter(p => qualifie(p, 'physio')).length === 2);
    assert.ok(ia, 'un club IA avec un médecin et deux kinés');
    const medecinIA = ia.members.find(p => qualifie(p, 'doctor'));
    const kineIA = libres().find(p => qualifie(p, 'physio') && prolongeable(p));
    assert.ok(kineIA);
    run(`{
      const people = S.staffCareer.people.flat();
      const membre = id => people.find(p => p.id === id);
      for (const id of ${JSON.stringify([medecin[0].id, medecinIA.id, kineIA.id])}) membre(id).contractEnd = S.season;
      membre(${JSON.stringify(kineIA.id)}).clubId = ${ia.id};
      S.manager.delegation.contracts = true;
      validateCareer(S);
    }`);
    const estime = p => run(`dsStaffEstime(S.staffCareer.people.flat().find(p => p.id === ${JSON.stringify(p.id)}), dsContratsDirecteur().evaluation)`);
    assert.ok(estime(kine) > estime(medecin[0]), 'le troisième kiné est mieux noté que le médecin');
    assert.equal(run('dsStaffObserver("2027-03-10")'), true);
    const decisions = lire('S.manager.staffDesk.decisions');
    const decision = p => decisions.find(d => d.id === p.id);
    run(`{
      const courrier = nativeSystems.domain('clubMail');
      for (let jour = 10; jour <= 15; jour++) courrier.recevoir(S, '2027-03-' + jour);
    }`);
    const lettres = mars();
    assert.ok(lettres.length, 'courrier de mars');

    // Reprendre une carrière valide avant d'isoler la bascule annuelle du seul staff.
    jeu.call('save');
    const sauvegarde = exporter();
    jeu.call('import', { text: sauvegarde });
    assert.deepEqual(lire('S.manager.staffDesk.decisions'), decisions);
    assert.deepEqual(mars(), lettres);
    assert.equal(run('S.season++; CDStaffCareer.advance(S, S.season - 1)'), true);

    const equipe = staff(MARCQ);
    const equipeIA = staff(ia.id);
    assert.deepEqual(couvre(equipeIA), MINIMUM, `${ia.name} garde son service médical`);
    assert.ok(equipeIA.some(p => p.id === medecinIA.id), 'le médecin IA a été renouvelé');
    console.log(`Marcq après bascule : ${equipe.filter(p => qualifie(p, 'doctor')).length} médecin(s), ${equipe.filter(p => qualifie(p, 'physio')).length} kiné(s). IA ${ia.name} : ${JSON.stringify(couvre(equipeIA))}.`);
    assert.deepEqual(couvre(equipe), MINIMUM, 'Marcq garde un médecin et deux kinés après la bascule');
    assert.ok(equipe.some(p => p.id === medecin[0].id), 'le même médecin est resté au club');
    assert.deepEqual([decision(medecin[0]).d, decision(kine).d, decision(kine).raison], ['prolonge', 'libere', 'surnombre']);
    assert.ok(lettres.some(texte => {
      const [prolonges, departs] = texte.split('\n\n');
      return prolonges.startsWith('Prolongés :') && prolonges.includes(medecin[0].name)
        && departs?.includes(kine.name) && !departs.includes(medecin[0].name);
    }), lettres.join('\n'));
  } finally { jeu.fermer(); }
});

test('Plan de mars : deux places de kiné et une de médecin, même avec un profil polyvalent', () => {
  const membre = (id, roleLabel, estime) => ({ id, role: 'medical', roleLabel, estime, age: 50, ansMax: 10 });
  const plan = planifier([
    membre('soigneur', 'Soigneur', 85),
    membre('kine', 'Kinésithérapeute', 70),
    membre('medecin', 'Médecin', 65),
  ], {
    base: 80, besoin: { medical: 3 }, restants: { medical: 1 }, marche: { medical: [85] },
    restantsMedicaux: [membre('polyvalent', 'Médecin et kinésithérapeute', 80)],
  });
  assert.deepEqual(plan.filter(d => d.decision === 'prolonge').map(d => d.id).sort(), ['kine', 'medecin']);
});
