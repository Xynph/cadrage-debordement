'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const budget = require('../native/engine/club-budget.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const TOULOUSE = 0;
const COLOMIERS = 17;
const EMPLOI = 'nativeSystems.domain("staffEmployment")';
const ROND = montant => Math.round(montant / 100) * 100;

function harnais() {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bareme-staff-'));
  const options = { dataDir, hebdomadaire: true, testVm: true, leanModel: true };
  let jeu = ouvrir(options);
  const run = code => jeu.bridge.vm.run(code);
  const lire = code => JSON.parse(run(`JSON.stringify(${code})`));
  const projet = () => lire(`${EMPLOI}.project()`);
  const commande = (type, champs = {}) => run(`${EMPLOI}.execute("staff_employment_${type}", ${JSON.stringify({
    confirmed: true, context: projet().context, ...champs,
  })})`);
  creer(jeu, TOULOUSE);
  assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
  return {
    run, lire, projet, commande,
    call: (...args) => jeu.call(...args),
    recharger() { jeu.fermer(); jeu = ouvrir(options); return jeu.call('snapshot'); },
    fermer() { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); },
  };
}

const salaireNormal = (personne, division, semaines) =>
  Math.round(budget.salaireStaff(personne, division) * (1 + budget.COTISATIONS) / semaines);

function renfortCoaching(h) {
  const service = h.lire('nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching")');
  assert.ok(service.surnombre.length, 'Toulouse dispose d’un entraîneur en surnombre');
  h.call('staff_services_target', { service: service.id, cible: 1 });
  h.commande('enable');
  return { id: service.surnombre[0], forfait: service.salaire.parPoste };
}

const fraisStaff = h => h.lire('budgetFinance(0, 0, 0).budget');
const engager = (h, id) => h.commande('adopt', { staffId: id, salary: h.projet().own.find(p => p.id === id).salary });

test('C19b 1 — reçu de séance sans identifiants : le renfort signé ensuite est payé à la clôture, comme sur main', () => {
  const h = harnais();
  try {
    const { id, forfait } = renfortCoaching(h);
    h.call('train', { mode: 'normal' });
    assert.deepEqual(h.lire('S.staffServices.paie.ids'), [id]);
    h.run('delete S.staffServices.paie.ids'); // reçu de la version qui payait sans enregistrer les personnes
    h.call('save');
    h.recharger();
    assert.deepEqual(h.lire('S.staffServices.paie'), { season: 1, week: 0 });
    engager(h, id);
    h.call('import', { text: h.call('export').meta.exportText });
    h.call('finish_round');
    const forfaits = h.lire('S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)');
    const paiements = h.lire('S.staffEmployment.payments');
    console.log(JSON.stringify({ forfaits, paiements }));
    // On ne sait pas qui la séance a payé : aucune déduction (fenêtre : sauvegarde d’avant entre séance et clôture).
    assert.deepEqual(forfaits, [-forfait]);
    assert.deepEqual(paiements, [{ season: 1, week: 0, clubId: TOULOUSE, amount: forfait }]);
    h.run('finishRound()');
    assert.deepEqual(h.lire('S.staffEmployment.payments').at(-1), { season: 1, week: 1, clubId: TOULOUSE, amount: forfait });
  } finally { h.fermer(); }
});

// Sauvegarde d’avant les forfaits faite entre la séance et la clôture : le reçu de séance n’a pas d’identifiants et
// le contrat signé cette semaine est à l’ancien tarif (sans barème). Le montant de la séance dit si le renfort l’a touché.
const ANCIENS_TARIFS = { coach: 500, assistant: 350, formation: 300, scout: 250, analyst: 250, medical: 400, fitness: 300, support: 200 };
function ancienneSignature(apresSeance) {
  const h = harnais();
  try {
    const { id, forfait } = renfortCoaching(h);
    if (!apresSeance) engager(h, id);
    h.call('train', { mode: 'normal' });
    if (apresSeance) engager(h, id);
    h.run(`delete S.staffServices.paie.ids;
      for (const c of S.staffEmployment.contracts) { delete c.wageBasis; c.salary = ${JSON.stringify(ANCIENS_TARIFS)}[c.role]; }
      S.staffEmployment.policy = 'voluntary-role-wages-v1';`);
    h.call('save');
    h.recharger();
    const seance = h.lire('S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)');
    h.call('finish_round');
    return { forfait, seance, paiements: h.lire('S.staffEmployment.payments') };
  } finally { h.fermer(); }
}

test('C19b 5 — ancienne sauvegarde : renfort signé après la séance, payé par son contrat comme sur main', () => {
  const { forfait, seance, paiements } = ancienneSignature(true);
  console.log(JSON.stringify({ seance, paiements }));
  assert.deepEqual(seance, [-forfait], 'la séance a payé son forfait');
  // Reçu sans identifiants : aucune déduction devinée (au plus cette double paie, la semaine de la reprise).
  assert.equal(paiements.length, 1);
  assert.ok(paiements[0].amount > 0);
});

test('C19b 6 — ancienne sauvegarde : renfort signé avant la séance, payé par son contrat', () => {
  const { seance, paiements } = ancienneSignature(false);
  console.log(JSON.stringify({ seance, paiements }));
  assert.deepEqual(seance, [], 'la séance ne l’a pas payé');
  assert.equal(paiements.length, 1, 'payé une fois par son contrat');
  assert.ok(paiements[0].amount > 0);
});

test('C19b 7 — séance du nouveau code : chaque renfort payé une seule fois, quels que soient la cible et l’ordre des signatures', () => {
  const h = harnais();
  try {
    const { id: premier, forfait } = renfortCoaching(h);
    h.call('train', { mode: 'normal' });
    assert.deepEqual(h.lire('S.staffServices.paie.ids'), [premier], 'la séance note qui elle a payé');
    engager(h, premier);
    h.call('staff_services_target', { service: 'coaching', cible: 2 });
    const second = h.lire('nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching").enPlus').find(x => x !== premier);
    assert.ok(second, 'un second renfort');
    engager(h, second);
    const ordinaire = () => h.lire('budgetFinance(0, 0, 0).budget.staffHebdo');
    h.call('finish_round');
    const paiements = h.lire('S.staffEmployment.payments');
    const forfaits = h.lire('S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)');
    const contrats = h.lire('S.staffEmployment.contracts.map(c => [c.staffId, c.salary])');
    console.log(JSON.stringify({ forfaits, paiements, contrats }));
    assert.deepEqual(forfaits, [-forfait], 'premier renfort payé une fois par la séance');
    const salaireSecond = new Map(contrats).get(second);
    assert.deepEqual(paiements, [{ season: 1, week: 0, clubId: TOULOUSE, amount: salaireSecond }], 'second payé une fois par son contrat, premier non repayé');
  } finally { h.fermer(); }
});

test('C19b 2 — même forfait de renfort dans Staff, Finances et le contrat', () => {
  const h = harnais();
  try {
    const { id, forfait } = renfortCoaching(h);
    const salaire = h.projet().own.find(p => p.id === id).salary;
    const avant = fraisStaff(h);
    const hebdoOrdinaire = h.run(`(() => {
      const { annuel } = budgetStaff(club());
      return Math.round(Math.round(annuel / wageForecastWeeks() / 100) * (1 + nativeClubBudget.COTISATIONS)) * 100;
    })()`);
    const cash = h.projet().cash;
    engager(h, id);
    const signe = h.projet().own.find(p => p.id === id);
    const apres = fraisStaff(h);
    console.log(JSON.stringify({ forfait, salaire, signe: signe.paidSalary, hebdoOrdinaire, staff: [avant.staffHebdo, apres.staffHebdo], prevu: [avant.chargesPrevues, apres.chargesPrevues] }));
    assert.deepEqual([salaire, signe.paidSalary], [forfait, forfait]);
    assert.equal(h.projet().cash, cash);
    assert.equal(avant.staffHebdo, hebdoOrdinaire + forfait);
    assert.equal(apres.staffHebdo, avant.staffHebdo);
    assert.equal(apres.chargesPrevues, avant.chargesPrevues);
    h.call('finish_round');
    assert.deepEqual(h.lire('S.staffEmployment.payments'), [{ season: 1, week: 0, clubId: TOULOUSE, amount: forfait }]);
  } finally { h.fermer(); }
});

test('C19b 4 — Engagements retire une échéance déjà payée par la séance', () => {
  const h = harnais();
  try {
    const { id } = renfortCoaching(h);
    h.call('train', { mode: 'normal' });
    engager(h, id);
    const data = h.projet(), signe = data.own.find(p => p.id === id);
    const echeances = data.weeksPerSeason * (1 + Math.min(signe.contractEnd - data.context.season, signe.retireAge - signe.age - 1)) - data.context.week - 1;
    const attendu = signe.paidSalary * echeances;
    console.log(JSON.stringify({ echeances, projetees: signe.remainingPayments, engagement: data.knownCommitment, attendu }));
    assert.equal(data.knownCommitment, attendu);
    assert.equal(signe.remainingPayments, echeances);
    assert.equal(data.forecastAfterKnownStaff, data.cash - attendu);
  } finally { h.fermer(); }
});

test('Règle C — un renfort au forfait garde sa place de renfort jusqu’à l’échéance, puis renouvelle au tarif de sa place', () => {
  const h = harnais();
  try {
    const { id, forfait } = renfortCoaching(h);
    engager(h, id);
    const coaching = () => h.lire('nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching")');
    const bonus = () => h.lire('nativeSystems.domain("staffServices").bonus("progression")');
    const membre = () => h.projet().own.find(p => p.id === id);
    const bonusSigne = bonus();
    // Abus : baisser la cible sortait le renfort de sa place, au forfait jusqu’à la fin (et au renouvellement).
    h.call('staff_services_target', { service: 'coaching', cible: 0 });
    let x = coaching();
    console.log(JSON.stringify({ cible: x.cible, enPlus: x.enPlus, surnombre: x.surnombre.slice(0, 3), bonus: bonus(), devis: membre().salary }));
    assert.deepEqual(x.enPlus, [id], 'le renfort sous contrat au forfait garde sa place');
    assert.deepEqual([x.cible, x.plancher, x.vises - x.minimum], [1, 1, 1], 'cible affichée au plancher des renforts sous contrat');
    assert.ok(!x.surnombre.includes(id));
    assert.equal(bonus(), bonusSigne, 'il compte toujours comme poste en plus');
    assert.equal(membre().paidSalary, forfait, 'le salaire signé reste jusqu’à l’échéance');
    // Renouvellement : la place qu’il occupe sans son propre contrat. Cible 0 : barème ordinaire, affiché avant de signer.
    const ordinaire = membre().salary;
    assert.ok(ordinaire > forfait, `devis de renouvellement au barème (${ordinaire} €), pas au forfait (${forfait} €)`);
    // Cible relevée à 1 : sa place de renfort est déjà prise par lui, aucun second renfort ; devis au forfait.
    h.call('staff_services_target', { service: 'coaching', cible: 1 });
    x = coaching();
    assert.deepEqual(x.enPlus, [id], 'pas de place de renfort libérée');
    assert.equal(x.salaire.semaine, 0, 'aucun forfait payé en double');
    assert.equal(membre().salary, forfait, 'renfort à sa place : renouvellement au forfait');
    const cash = h.projet().cash;
    const years = membre().contractEnd - h.projet().context.season + 2;
    assert.ok(years <= 3, 'prolongation possible');
    h.commande('renew', { staffId: id, years, salary: forfait });
    assert.equal(h.projet().cash, cash);
    assert.equal(h.lire(`S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(id)}).wageBasis.forfait`), 'coaching');
    // Aller-retour du profil et de l’export : le contrat au forfait reste valide et garde sa place.
    const contrat = () => h.lire(`S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(id)})`);
    const signe = contrat();
    h.call('save');
    h.recharger();
    h.call('import', { text: h.call('export').meta.exportText });
    assert.deepEqual(contrat(), signe, 'contrat au forfait relu à l’identique');
    assert.deepEqual(coaching().enPlus, [id]);
    assert.equal(membre().paidSalary, forfait);
  } finally { h.fermer(); }
});

// La clôture budgétaire arrondit les deux écritures à la centaine. La paie nominative est
// appelée séparément, son raccordement à la clôture Monde relève de la PR #1519.
function semaine(h) {
  return h.lire(`(() => {
    const profil = JSON.stringify(S);
    try {
      const ecritures = budgetSemaine(budgetForces(), budgetRepere(), club(), null, 'Test');
      ${EMPLOI}.payroll(S);
      const montant = fin => -(ecritures.find(e => e.title.endsWith(fin))?.amount ?? 0);
      const salaires = montant('Salaires des joueurs');
      const paie = montant(' · Salaires du staff') + montant(' · Cotisations') - Math.round(salaires * nativeClubBudget.COTISATIONS / 100) * 100;
      const nominatifs = S.staffEmployment?.payments.at(-1)?.amount ?? 0;
      return { ordinaire: paie, nominatif: nominatifs, charges: -ecritures.filter(e => e.amount < 0).reduce((n, e) => n + e.amount, 0) + nominatifs };
    } finally { S = JSON.parse(profil); }
  })()`);
}

test('Monde : signer le coach, le médical puis tout le staff garde leur coût salarial de référence', () => {
  const h = harnais();
  try {
    h.commande('enable');
    const avant = semaine(h), { own, weeksPerSeason } = h.projet();
    const division = h.run('budgetLigue(S.club)');
    assert.equal(division, 'elite');
    const salaire = p => salaireNormal(p, division, weeksPerSeason);
    const coach = own.find(p => p.role === 'coach');
    const medical = own.find(p => p.role === 'medical');
    const adopter = p => h.commande('adopt', { staffId: p.id, salary: p.salary });
    adopter(coach);
    const un = semaine(h);
    adopter(medical);
    const deux = semaine(h);
    const autres = own.filter(p => p.id !== coach.id && p.id !== medical.id);
    for (const p of autres) adopter(p);
    const tout = semaine(h), attendu = own.reduce((n, p) => n + salaire(p), 0);
    console.log(JSON.stringify({ semaines: weeksPerSeason, membres: own.length,
      coach: [salaire(coach), un.nominatif], medical: [salaire(medical), deux.nominatif - un.nominatif],
      tout: [attendu, tout.nominatif], cloture: { avant, un, deux, tout } }));
    assert.equal(un.nominatif, salaire(coach), 'coût hebdomadaire chargé du coach');
    assert.equal(deux.nominatif - un.nominatif, salaire(medical), 'coût hebdomadaire chargé du médical');
    assert.equal(tout.nominatif, attendu, 'coût salarial chargé de tout le staff');
    assert.equal(tout.ordinaire, 0);
    const projection = h.projet();
    assert.equal(projection.weeklyWages, attendu);
    assert.equal(projection.knownCommitment, projection.own.reduce((n, p) => n + p.paidSalary * p.remainingPayments, 0));
    assert.equal(coach.adoptionCommitment, salaire(coach) * projection.own.find(p => p.id === coach.id).remainingPayments);
  } finally { h.fermer(); }
});

test('Monde : le même candidat suit le niveau et la division du club qui signe, puis prolonge', () => {
  const h = harnais();
  try {
    h.commande('enable');
    const { candidates, weeksPerSeason } = h.projet();
    const candidat = candidates.find(p => p.retireAge - p.age >= 3);
    const autreNiveau = candidates.find(p => p.roleLabel === candidat.roleLabel && p.level !== candidat.level);
    assert.ok(autreNiveau);
    const devisToulouse = salaireNormal(candidat, 'elite', weeksPerSeason);
    h.run(`S.club = ${COLOMIERS}`);
    const devisColomiers = h.projet().candidates.find(p => p.id === candidat.id).salary;
    h.run(`S.club = ${TOULOUSE}`);
    console.log(`Candidat niveau ${candidat.level} : Toulouse ${candidat.salary}/${devisToulouse} €, Colomiers ${devisColomiers}/${salaireNormal(candidat, 'accession', weeksPerSeason)} €`);
    assert.equal(devisColomiers, salaireNormal(candidat, 'accession', weeksPerSeason));
    assert.notEqual(devisColomiers, devisToulouse);
    assert.equal(autreNiveau.salary, salaireNormal(autreNiveau, 'elite', weeksPerSeason));
    assert.notEqual(autreNiveau.salary, devisToulouse);
    const offre = { candidateId: candidat.id, years: 1, salary: candidat.salary };
    const cash = h.run('club().cash'), reserve = h.projet().reserve + 8 * devisToulouse;
    h.run(`club().cash = ${reserve - 1}`);
    assert.throws(() => h.commande('hire', offre), /réserve/);
    h.run(`club().cash = ${reserve}`);
    h.commande('hire', offre);
    h.run(`club().cash = ${cash}`);
    assert.equal(h.projet().weeklyWages, devisToulouse);
    h.commande('renew', { staffId: candidat.id, years: 3, salary: devisToulouse });
    const signe = h.projet().own.find(p => p.id === candidat.id);
    assert.equal(signe.paidSalary, devisToulouse);
    assert.equal(signe.severance, 2 * devisToulouse);
  } finally { h.fermer(); }
});

test('Monde : un ancien contrat à 350 € reprend à la prochaine paie, avec aller-retour du profil et de l’export', () => {
  const h = harnais();
  try {
    const { own, weeksPerSeason, context } = h.projet();
    const adjoint = own.find(p => p.role === 'assistant');
    const { club: clubId, season, week } = context;
    const recu = { clubId, season, week, amount: 350 };
    const contrat = { staffId: adjoint.id, clubId, role: adjoint.role, salary: 350, startSeason: season, startWeek: week, endSeason: adjoint.contractEnd };
    h.run(`S.staffEmployment = ${JSON.stringify({ version: 1, policy: 'voluntary-role-wages-v1',
      clubs: [{ clubId, season, week }], contracts: [contrat], payments: [recu], lastPayroll: { season, week },
    })}`);
    const attendu = salaireNormal(adjoint, 'elite', weeksPerSeason);
    const paies = () => h.lire('S.staffEmployment.payments');
    const caisse = () => h.run('club().cash');
    const cashAvant = caisse();
    h.call('save');
    h.recharger();
    h.call('import', { text: h.call('export').meta.exportText });
    assert.equal(caisse(), cashAvant);
    assert.deepEqual(paies(), [recu]);
    assert.equal(h.run(`${EMPLOI}.payroll(S)`), false, 'la semaine déjà payée ne doit pas être débitée');
    h.call('finish_round');
    assert.equal(h.projet().context.week, week + 1);
    const cashAvantPaie = caisse();
    h.run(`${EMPLOI}.payroll(S)`);
    console.log(`Contrat ancien : ${paies().map(p => p.amount).join(' → ')} €, débit ${cashAvantPaie - caisse()} €`);
    const paiements = [recu, { ...recu, week: week + 1, amount: attendu }];
    assert.deepEqual(paies(), paiements);
    assert.equal(caisse(), cashAvantPaie - attendu);
    assert.equal(h.run(`${EMPLOI}.payroll(S)`), false);
    h.call('save');
    h.recharger();
    h.call('import', { text: h.call('export').meta.exportText });
    assert.deepEqual(paies(), paiements);
    assert.equal(h.projet().weeklyWages, attendu);
  } finally { h.fermer(); }
});
