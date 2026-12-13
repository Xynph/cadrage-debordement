'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { FILE: JOURNAL } = require('../native/engine/action-journal.cjs');

const TOULOUSE = 0, LA_ROCHELLE = 2, GRAINE = 4242, HEBDO = 107078; // 26 contrats au salaire normal (barème du staff)
const lire = (run, expression) => JSON.parse(run('JSON.stringify(' + expression + ')'));
const cumul = ecritures => ecritures.reduce((total, e) => total + e.amount, 0);
const nominatif = e => e.title.startsWith('Salaires du staff · semaine ');

function adopterToulouse(run, nombre = 26) {
  assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
  run(`{
    const manager = S.club;
    S.club = ${TOULOUSE};
    try {
      const { context, own } = nativeSystems.domain('staffEmployment').project();
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      for (const p of own.slice(0, ${nombre})) nativeSystems.execute('staff_employment_adopt',
        { context, confirmed: true, staffId: p.id, salary: p.salary });
    } finally { S.club = manager; }
  }`);
  assert.equal(run('S.staffEmployment.contracts.length'), nombre);
  const paie = run('S.staffEmployment.contracts.reduce((sum, c) => sum + c.salary, 0)');
  if (nombre === 26) assert.equal(paie, HEBDO);
  return paie;
}

function suivreCloture(run) {
  run(`
    let tracePaie;
    const avantFinance = financeWeek, avantEconomie = worldWeeklyEconomy, avantBudget = budgetSemaine;
    financeWeek = function (...args) {
      const c = S.clubs[${TOULOUSE}], k = S.clubBudget.clubs[c.id];
      tracePaie = { week: S.worldMode.week, cash: c.cash, charges: k.charges };
      return avantFinance.apply(this, args);
    };
    budgetSemaine = function (...args) {
      const ecritures = avantBudget.apply(this, args);
      if (args[2].id === ${TOULOUSE}) tracePaie.ecritures = ecritures;
      return ecritures;
    };
    worldWeeklyEconomy = function (...args) {
      const r = avantEconomie.apply(this, args);
      const c = S.clubs[${TOULOUSE}], k = S.clubBudget.clubs[c.id];
      tracePaie.delta = c.cash - tracePaie.cash;
      tracePaie.charges = k.charges - tracePaie.charges;
      tracePaie.entretien = worldUpkeep(worldClub(c.id).facilities);
      return r;
    };
  `);
}

function verifierSemaine(run, week, nombre) {
  const { trace, journal, recus } = lire(run, `({
    trace: tracePaie, journal: S.ledger,
    recus: S.staffEmployment.payments.filter(p => p.clubId === ${TOULOUSE})
  })`);
  assert.equal(trace.week, week);
  assert.equal(recus.length, nombre, 'un nouveau reçu par clôture');
  assert.deepEqual(recus.at(-1), { season: 1, week, clubId: TOULOUSE, amount: HEBDO });
  const ordinaires = trace.ecritures.filter(e => !nominatif(e));
  assert.ok(!ordinaires.some(e => e.title.endsWith(' · Salaires du staff')), 'les 26 contrats sortent de la paie ordinaire');
  assert.equal(trace.delta, cumul(ordinaires) - trace.entretien - HEBDO, 'débit réel au centime');
  assert.equal(trace.charges, HEBDO - cumul(ordinaires.filter(e => e.amount < 0)), 'charge comptée une fois au budget');
  if (run('S.club') === TOULOUSE) {
    assert.deepEqual(journal.filter(e => e.title === 'Salaires du staff · semaine ' + (week + 1)).map(e => e.amount), [-HEBDO]);
  }
}

function chargesStaff(ecritures) {
  const charge = fin => -cumul(ecritures.filter(e => e.title.endsWith(' · ' + fin)));
  return {
    staff: charge('Salaires du staff'), cotisations: charge('Cotisations'),
    fonctionnement: charge('Fonctionnement du club') + charge('Staff et fonctionnement'),
    train: charge('Train de vie du club')
  };
}

test('Monde, Toulouse : signer l’adjoint au barème normal, puis migrer un contrat à 350 €', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
    assert.equal(run('budgetActif()'), true);
    suivreCloture(run);
    const depart = h.checkpoint();
    h.week();
    const avant = lire(run, 'tracePaie');
    h.restore(depart);

    const emploi = 'nativeSystems.domain("staffEmployment")';
    const { context: contexte, own, weeksPerSeason } = lire(run, `${emploi}.project()`);
    const adjoint = own.find(p => p.role === 'assistant');
    const budget = require('../native/engine/club-budget.cjs');
    const division = run('budgetLigue(S.club)');
    const salaire = Math.round(budget.salaireStaff(adjoint, division) * (1 + budget.COTISATIONS) / weeksPerSeason);
    assert.equal(adjoint.salary, salaire);
    const confirmation = { context: contexte, confirmed: true };
    h.command('staff_employment_enable', confirmation);
    h.command('staff_employment_adopt', { ...confirmation, staffId: adjoint.id, salary: adjoint.salary });
    h.week();

    const apres = lire(run, 'tracePaie');
    const recu = { season: 1, week: avant.week, clubId: TOULOUSE, amount: salaire };
    assert.equal(apres.week, avant.week);
    assert.deepEqual(lire(run, 'S.staffEmployment.payments'), [recu]);
    assert.deepEqual(apres.ecritures.filter(nominatif).map(e => e.amount), [-salaire]);
    const chargesAvant = chargesStaff(avant.ecritures), chargesApres = chargesStaff(apres.ecritures);
    const retrait = chargesAvant.staff - chargesApres.staff + chargesAvant.cotisations - chargesApres.cotisations;
    assert.ok(chargesApres.staff < chargesAvant.staff);
    assert.equal(chargesApres.fonctionnement, chargesAvant.fonctionnement);
    assert.equal(chargesApres.train, chargesAvant.train);
    const ecart = apres.charges - avant.charges;
    // Paie ordinaire et cotisations arrondies à la centaine. Le contrat chargé est arrondi à l'euro.
    assert.equal(ecart, salaire - retrait);
    assert.ok(Math.abs(ecart) < 100, `écart des charges de clôture : ${ecart} €`);

    run('S.staffEmployment.contracts[0].salary = 350; delete S.staffEmployment.contracts[0].wageBasis');
    assert.equal(run(`${emploi}.payrollForecast(S, S.club).hebdo`), salaire);
    assert.equal(run('S.staffEmployment.contracts[0].salary'), 350);
    h.week();
    const migration = lire(run, 'tracePaie');
    assert.equal(migration.week, avant.week + 1);
    assert.deepEqual(lire(run, 'S.staffEmployment.payments'), [recu, { ...recu, week: migration.week }]);
    assert.deepEqual(migration.ecritures.filter(nominatif).map(e => e.amount), [-salaire]);
    assert.equal(run('S.staffEmployment.contracts[0].salary'), salaire);
    assert.ok(run('!!S.staffEmployment.contracts[0].wageBasis'));
    console.log(`# Toulouse, adjoint : ${salaire} € nominatif, ${retrait} € retirés de l’ordinaire chargé, charges ${avant.charges} → ${apres.charges} € (écart ${ecart} €), migration 350 → ${salaire} € à la clôture suivante`);
  } finally { h.close(); }
});

test('Monde, Toulouse joué : un reçu et un débit à chacune des 46 clôtures', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    adopterToulouse(h.run);
    suivreCloture(h.run);
    h.run('save = () => {}');
    let week = 0;
    while (h.run("S.phase !== 'ended'")) {
      assert.ok(week < 46, 'la saison toulousaine tient en 46 clôtures');
      h.run('finishRound()');
      verifierSemaine(h.run, week, week + 1);
      if (week === 0) console.log('# Toulouse semaine 1 : ' + JSON.stringify(chargesStaff(lire(h.run, 'tracePaie.ecritures'))));
      week++;
    }
    assert.equal(week, 46);
    assert.equal(h.run('S.staffEmployment.payments.reduce((sum, p) => sum + p.amount, 0)'), week * HEBDO);
    console.log('# Toulouse joué : ' + week + ' semaines, ' + (week * HEBDO) + ' € ; trésorerie finale ' + h.run('club().cash') + ' €');
  } finally { h.close(); }
});

for (const nombre of [1, 26]) {
  test(`Monde, Toulouse : la référence du fonctionnement survit à ${nombre} adoption(s)`, () => {
    const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
    try {
      const { run } = h;
      suivreCloture(run);
      run('save = () => {}; budgetPrevoir(budgetForces(), budgetRepere())');
      const depart = h.checkpoint();
      const mesurer = () => {
        const finance = lire(run, 'budgetFinance(0, 0, 0)');
        const masse = run('budgetStaff(club())?.annuel ?? 0');
        run('finishRound()');
        return { finance, masse, ...chargesStaff(lire(run, 'tracePaie.ecritures')) };
      };
      const avant = mesurer();
      h.restore(depart);
      const nominative = adopterToulouse(run, nombre);
      const apres = mesurer();
      const retrait = avant.staff - apres.staff + avant.cotisations - apres.cotisations;
      const avantTotal = avant.staff + avant.fonctionnement;
      const apresTotal = apres.staff + apres.fonctionnement + nominative;
      console.log(`# Toulouse ${nombre} adoption(s) : staff + fonctionnement ${avantTotal} → ${apresTotal} € hors cotisations, retrait ordinaire chargé ${retrait} €, nominatif ${nominative} €`);
      assert.equal(apresTotal + apres.cotisations, avantTotal + avant.cotisations - retrait + nominative);
      assert.equal(apres.train, avant.train);
      assert.equal(apres.finance.weeklyCosts - avant.finance.weeklyCosts, nominative - retrait);
      const ecartPrevu = (apres.masse - avant.masse) * (1 + require('../native/engine/club-budget.cjs').COTISATIONS) + nominative * 46;
      const ecartAffiche = apres.finance.budget.chargesPrevues - avant.finance.budget.chargesPrevues;
      assert.ok(Math.abs(ecartAffiche - ecartPrevu) < 100, `écart de charges prévues ${ecartAffiche} €, attendu ${ecartPrevu} € à l’arrondi près`);
    } finally { h.close(); }
  });
}

test('Monde : le forfait de séance couvre la semaine de l’adoption, puis la rupture arrête la paie', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    const { id, salary, forfait } = lire(run, `(() => {
      const services = nativeSystems.domain('staffServices');
      const service = services.project().services.find(s => s.surnombre.length);
      nativeSystems.execute('staff_services_target', { service: service.id, cible: 1 });
      const { context, own } = nativeSystems.domain('staffEmployment').project();
      const p = own.find(p => p.id === service.surnombre[0]);
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      trainWeek();
      nativeSystems.execute('staff_employment_adopt', { context, confirmed: true, staffId: p.id, salary: p.salary });
      return { id: p.id, salary: p.salary, forfait: service.salaire.parPoste };
    })()`);
    assert.deepEqual(lire(run, 'S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)'), [-forfait]);
    const coutPrevu = run(`(() => {
      const avecSalaire = budgetFinance(0, 0, 0).budget.chargesPrevues;
      const contrat = S.staffEmployment.contracts[0];
      const salaire = contrat.salary;
      contrat.salary = 0;
      try { return avecSalaire - budgetFinance(0, 0, 0).budget.chargesPrevues; }
      finally { contrat.salary = salaire; }
    })()`);
    run('finishRound()');
    const premiers = lire(run, 'S.staffEmployment.payments');
    console.log(`# Adoption après séance : forfait ${forfait} €, paie nominative semaine 1 : ${premiers[0]?.amount ?? 0} €`);
    assert.deepEqual(premiers, []);
    assert.equal(coutPrevu, salary * 45, 'seule la première échéance est déjà couverte par le forfait');
    run('finishRound()');
    const recus = [{ season: 1, week: 1, clubId: TOULOUSE, amount: salary }];
    assert.deepEqual(lire(run, 'S.staffEmployment.payments'), recus);
    run(`{
      const { context, own } = nativeSystems.domain('staffEmployment').project();
      const p = own.find(p => p.id === ${JSON.stringify(id)});
      nativeSystems.execute('staff_employment_release', { context, confirmed: true, staffId: p.id, severance: p.severance });
      finishRound();
    }`);
    assert.deepEqual(lire(run, 'S.staffEmployment.payments'), recus);
    assert.equal(run('nativeSystems.domain("staffEmployment").project().weeklyWages'), 0);
  } finally { h.close(); }
});

test('Monde : une carrière sans budget de saison prévoit la paie que débite le crochet historique', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    run('delete S.startingSalaries; delete S.clubBudget');
    assert.equal(run('budgetFinance(0, 0, 0)'), null);
    const finance = () => lire(run, 'nativeSystems.domain("clubStrategy").project().finance');
    const avant = finance();
    const paie = adopterToulouse(run);
    const apres = finance();
    run('finishRound()');
    assert.deepEqual(lire(run, 'S.ledger.filter(e => e.title === "Salaires du staff · semaine 1").map(e => e.amount)'), [-paie]);
    console.log(`# Sans budget de saison : Finances ajoutent ${apres.weeklyCosts - avant.weeklyCosts} €/semaine ; débit ${paie} €`);
    assert.equal(apres.weeklyCosts - avant.weeklyCosts, paie);
    assert.equal(avant.baseForecast - apres.baseForecast, paie * apres.remainingWeeks);
  } finally { h.close(); }
});

test('Monde, Toulouse employeur après changement de club : paie et compte du bon club', () => {
  const h = context(GRAINE, { club: LA_ROCHELLE, console: false, bridge: { leanModel: true } });
  try {
    adopterToulouse(h.run);
    suivreCloture(h.run);
    assert.equal(h.run('S.club'), LA_ROCHELLE);
    const salaireRochelais = h.run(`(() => {
      const { context, own } = nativeSystems.domain('staffEmployment').project();
      const coach = own.find(p => p.role === 'coach');
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      nativeSystems.execute('staff_employment_adopt', { context, confirmed: true, staffId: coach.id, salary: coach.salary });
      return coach.salary;
    })()`);
    for (let week = 0; week < 2; week++) {
      h.run('finishRound()');
      verifierSemaine(h.run, week, week + 1);
      const recusRochelais = lire(h.run, `S.staffEmployment.payments.filter(p => p.clubId === ${LA_ROCHELLE})`);
      assert.equal(recusRochelais.length, week + 1);
      assert.deepEqual(recusRochelais.at(-1), { season: 1, week, clubId: LA_ROCHELLE, amount: salaireRochelais });
    }
  } finally { h.close(); }
});

test('Monde : le prévisionnel inclut dès l’adoption les salaires contractuels', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    adopterToulouse(h.run);
    const f = lire(h.run, 'budgetFinance(0, 0, 0)');
    // Isoler le coût nominatif, avec les mêmes salariés retirés du calcul ordinaire.
    const temoin = lire(h.run, `(() => {
      const contrats = S.staffEmployment.contracts;
      S.staffEmployment.contracts = contrats.map(c => ({ ...c, salary: 0 }));
      try { return budgetFinance(0, 0, 0); }
      finally { S.staffEmployment.contracts = contrats; }
    })()`);
    assert.equal(f.budget.staffHebdo, HEBDO);
    assert.equal(f.weeklyCosts - temoin.weeklyCosts, HEBDO);
    assert.equal(f.budget.chargesPrevues - temoin.budget.chargesPrevues, HEBDO * 46);
    // La trésorerie prévue est arrondie à la centaine (club-budget.cjs, prevision).
    assert.ok(Math.abs(temoin.baseForecast - f.baseForecast - HEBDO * 46) <= 100, 'trésorerie prévue : paie nominative de la saison, à l’arrondi près');
  } finally { h.close(); }
});

function etatPaie(run) {
  return lire(run, '({ week: S.worldMode.week, cash: club().cash, dette: worldClub(S.club).debt, emploi: S.staffEmployment })');
}

function ouvrirPaie(dataDir) {
  return ouvrir({ dataDir, seed: GRAINE, hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' });
}

function copierProfil(source, destination) {
  const profil = path.join(source, 'PrototypeGodot');
  const copie = path.join(destination, 'PrototypeGodot');
  fs.mkdirSync(copie, { recursive: true });
  for (const nom of ['donnees.json', JOURNAL]) fs.copyFileSync(path.join(profil, nom), path.join(copie, nom));
  return path.join(copie, JOURNAL);
}

test('Monde : journal mélangé sans rappel, puis sauvegarde et export/import', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-paie-monde-'));
  const dataDir = path.join(racine, 'sauvegarde');
  const coupure = path.join(racine, 'coupure');
  const melange = path.join(racine, 'melange');
  let jeu = ouvrirPaie(dataDir);
  try {
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    jeu.bridge.vm.run('delete S.clubMeetings');
    adopterToulouse(jeu.bridge.vm.run);
    jeu.bridge.vm.run('club().cash = -10000000');
    jeu.call('save');
    // Reproduire une semaine jouée avant la correction et restée au journal.
    jeu.bridge.vm.ctx.nativeAnciennePaieStaffMonde = true;
    jeu.call('finish_round');
    const ancienne = etatPaie(jeu.bridge.vm.run);
    assert.equal(ancienne.week, 1);
    assert.deepEqual(ancienne.emploi.payments, []);
    assert.equal(ancienne.emploi.lastPayroll, null);
    const journal = copierProfil(dataDir, coupure);
    const actions = fs.readFileSync(journal, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
    assert.ok(actions.some(a => a.c === 'finish_round'), 'la dernière clôture est dans le journal');
    fs.writeFileSync(journal, actions.map(a => {
      const { paieStaffMonde, ...ancienneAction } = a;
      return JSON.stringify(ancienneAction);
    }).join('\n') + '\n');
    jeu.bridge.close();
    jeu = ouvrirPaie(coupure);
    const reprise = jeu.call('snapshot');
    assert.equal(reprise.meta.autosave.notice.replayed, 1);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), ancienne, 'la reprise conserve la semaine et la caisse historiques');
    jeu.regler(reprise);
    jeu.call('finish_round');
    const payee = etatPaie(jeu.bridge.vm.run);
    assert.equal(payee.week, 2);
    assert.ok(payee.cash < 0, 'le paiement reste possible à découvert');
    assert.equal(payee.dette, ancienne.dette, 'aucune dette de paie à la clôture hebdomadaire');
    assert.equal(jeu.bridge.vm.run('S.club'), TOULOUSE, 'le manager reste au club');
    assert.deepEqual(payee.emploi.payments, [{ season: 1, week: 1, clubId: TOULOUSE, amount: HEBDO }]);
    const fichierMelange = copierProfil(coupure, melange);
    const decisions = fs.readFileSync(fichierMelange, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l)).filter(a => a.c);
    const marqueurs = decisions.filter(a => a.c === 'finish_round').map(a => a.paieStaffMonde);
    assert.deepEqual(marqueurs, [undefined, true]);
    jeu.bridge.close();
    jeu = ouvrirPaie(melange);
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.replayed, decisions.length, notice.text);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), payee, 'le journal mêlé conserve la caisse et le seul débit récent');
    jeu.call('save');
    jeu.bridge.close();
    jeu = ouvrirPaie(melange);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), payee, 'sauvegarder et relire ne déclenche aucun nouveau débit');
    const text = jeu.call('export').meta.exportText;
    jeu.call('import', { text });
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), payee, 'export et import préservent le reçu et la caisse');
  } finally {
    jeu.bridge.close();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});

test('Monde : une séance d’avant les forfaits rejouée paie comme la même séance relue d’une ancienne sauvegarde', () => {
  // Le moteur d’avant ne notait pas qui la séance avait payé (reçu sans « ids ») : rejouer sa séance au journal doit
  // donner le même reçu que la relire d’une sauvegarde, sinon un renfort signé ensuite n’est pas payé pareil.
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-forfait-ancien-'));
  const sauvee = path.join(racine, 'sauvee'), reprise = path.join(racine, 'reprise');
  let jeu = ouvrirPaie(sauvee);
  const suite = j => {
    const { run } = j.bridge.vm;
    const service = lire(run, 'nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching")');
    j.call('staff_services_target', { service: service.id, cible: 2 });
    const { context, own } = lire(run, 'nativeSystems.domain("staffEmployment").project()');
    j.call('staff_employment_enable', { context, confirmed: true });
    const second = lire(run, 'nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching").enPlus[1]');
    const { salary } = own.find(p => p.id === second);
    j.call('staff_employment_adopt', { context, confirmed: true, staffId: second, salary });
    j.call('finish_round');
    return etatPaie(run);
  };
  try {
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    const { run } = jeu.bridge.vm;
    run('delete S.clubMeetings');
    const coaching = lire(run, 'nativeSystems.domain("staffServices").project().services.find(s => s.id === "coaching")');
    assert.ok(coaching.surnombre.length >= 2, 'deux entraîneurs en surnombre à Toulouse');
    jeu.call('staff_services_target', { service: 'coaching', cible: 1 });
    jeu.call('save');
    jeu.call('train', { mode: 'normal' });
    // Journal d’avant : séance sans aucun repère de paie.
    const fichier = copierProfil(sauvee, reprise);
    const lignes = fs.readFileSync(fichier, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
    assert.deepEqual(lignes.filter(a => a.c).map(a => a.c), ['train']);
    for (const a of lignes) { delete a.paieStaffMonde; delete a.staffWage; delete a.staffForfait; }
    fs.writeFileSync(fichier, lignes.map(a => JSON.stringify(a)).join('\n') + '\n');
    // Sauvegarde d’avant : même séance, reçu sans identifiants.
    run('delete S.staffServices.paie.ids');
    jeu.call('save');
    jeu.bridge.close();
    jeu = ouvrirPaie(sauvee);
    const recuSauve = lire(jeu.bridge.vm.run, 'S.staffServices.paie');
    const attendu = suite(jeu);
    jeu.bridge.close();
    jeu = ouvrirPaie(reprise);
    assert.equal(jeu.call('snapshot').meta.autosave.notice.replayed, 1);
    assert.deepEqual(lire(jeu.bridge.vm.run, 'S.staffServices.paie'), recuSauve, 'même reçu de séance');
    assert.deepEqual(suite(jeu), attendu, 'même paie du renfort signé ensuite');
  } finally {
    jeu.bridge.close();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});

test('Monde : une ancienne séance au journal couvre une adoption et une clôture marquées', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-forfait-journal-'));
  const reprise = path.join(racine, 'reprise');
  let jeu = ouvrirPaie(racine);
  try {
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    const { run } = jeu.bridge.vm;
    run('delete S.clubMeetings');
    const service = lire(run, 'nativeSystems.domain("staffServices").project().services.find(s => s.surnombre.length)');
    jeu.call('staff_services_target', { service: service.id, cible: 1 });
    jeu.call('save');
    jeu.call('train', { mode: 'normal' });
    const { context, own } = lire(run, 'nativeSystems.domain("staffEmployment").project()');
    const { id, salary } = own.find(p => p.id === service.surnombre[0]);
    jeu.call('staff_employment_enable', { context, confirmed: true });
    jeu.call('staff_employment_adopt', { context, confirmed: true, staffId: id, salary });
    jeu.call('finish_round');
    const attendu = etatPaie(run);
    const fichier = copierProfil(racine, reprise);
    const lignes = fs.readFileSync(fichier, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
    const actions = lignes.filter(a => a.c);
    assert.deepEqual(actions.map(a => a.c), ['train', 'staff_employment_enable', 'staff_employment_adopt', 'finish_round']);
    assert.ok(actions.every(a => a.paieStaffMonde === true));
    delete actions[0].paieStaffMonde;
    jeu.bridge.close();
    fs.writeFileSync(fichier, lignes.map(a => JSON.stringify(a)).join('\n') + '\n');
    jeu = ouvrirPaie(reprise);
    assert.equal(jeu.call('snapshot').meta.autosave.notice.replayed, 4);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), attendu);
    assert.deepEqual(attendu.emploi.payments, []);
  } finally {
    jeu.bridge.close();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
