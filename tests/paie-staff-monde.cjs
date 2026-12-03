'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { FILE: JOURNAL } = require('../native/engine/action-journal.cjs');

const TOULOUSE = 0, LA_ROCHELLE = 2, GRAINE = 4242, HEBDO = 8700;
const lire = (run, expression) => JSON.parse(run('JSON.stringify(' + expression + ')'));
const cumul = ecritures => ecritures.reduce((total, e) => total + e.amount, 0);
const nominatif = e => e.title.startsWith('Salaires du staff · semaine ');

function adopterToulouse(run) {
  assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
  run(`{
    const manager = S.club;
    S.club = ${TOULOUSE};
    try {
      const { context, own } = nativeSystems.domain('staffEmployment').project();
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      for (const p of own) nativeSystems.execute('staff_employment_adopt',
        { context, confirmed: true, staffId: p.id, salary: p.salary });
    } finally { S.club = manager; }
  }`);
  assert.equal(run('S.staffEmployment.contracts.length'), 26);
  assert.equal(run('S.staffEmployment.contracts.reduce((sum, c) => sum + c.salary, 0)'), HEBDO);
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
      week++;
    }
    assert.equal(week, 46);
    assert.equal(h.run('S.staffEmployment.payments.reduce((sum, p) => sum + p.amount, 0)'), week * HEBDO);
    console.log('# Toulouse joué : ' + week + ' semaines, 400 200 €');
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
    assert.equal(temoin.baseForecast - f.baseForecast, HEBDO * 46);
  } finally { h.close(); }
});

function etatPaie(run) {
  return lire(run, '({ week: S.worldMode.week, cash: club().cash, dette: worldClub(S.club).debt, emploi: S.staffEmployment })');
}

test('Monde : ancien journal repris sans rappel, puis paie, sauvegarde et export/import', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-paie-monde-'));
  const dataDir = path.join(racine, 'sauvegarde');
  const coupure = path.join(racine, 'coupure');
  const ouvrirPaie = dir => ouvrir({ dataDir: dir, seed: GRAINE, hebdomadaire: true, testVm: true,
    leanModel: true, journal: true, savePolicy: 'mois' });
  let jeu = ouvrirPaie(dataDir);
  try {
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    jeu.bridge.vm.run('delete S.clubMeetings');
    adopterToulouse(jeu.bridge.vm.run);
    jeu.call('save');
    // Reproduire une semaine jouée avant la correction et restée au journal.
    jeu.bridge.vm.ctx.nativeAnciennePaieStaffMonde = true;
    jeu.call('finish_round');
    const ancienne = etatPaie(jeu.bridge.vm.run);
    assert.equal(ancienne.week, 1);
    assert.deepEqual(ancienne.emploi.payments, []);
    assert.equal(ancienne.emploi.lastPayroll, null);
    const profil = path.join(dataDir, 'PrototypeGodot');
    const copie = path.join(coupure, 'PrototypeGodot');
    fs.mkdirSync(copie, { recursive: true });
    fs.copyFileSync(path.join(profil, 'donnees.json'), path.join(copie, 'donnees.json'));
    const actions = fs.readFileSync(path.join(profil, JOURNAL), 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
    assert.ok(actions.some(a => a.c === 'finish_round'), 'la dernière clôture est dans le journal');
    fs.writeFileSync(path.join(copie, JOURNAL), actions.map(a => {
      const { paieStaffMonde, ...ancienneAction } = a;
      return JSON.stringify(ancienneAction);
    }).join('\n') + '\n');
    jeu.bridge.close();
    jeu = ouvrirPaie(coupure);
    const reprise = jeu.call('snapshot');
    assert.equal(reprise.meta.autosave.notice.replayed, 1);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), ancienne, 'la reprise conserve la semaine et la caisse historiques');
    jeu.bridge.vm.run('delete S.clubMeetings; club().cash = -10000000');
    jeu.call('finish_round');
    const payee = etatPaie(jeu.bridge.vm.run);
    assert.equal(payee.week, 2);
    assert.ok(payee.cash < 0, 'le paiement reste possible à découvert');
    assert.equal(payee.dette, ancienne.dette, 'aucune dette de paie à la clôture hebdomadaire');
    assert.equal(jeu.bridge.vm.run('S.club'), TOULOUSE, 'le manager reste au club');
    assert.deepEqual(payee.emploi.payments, [{ season: 1, week: 1, clubId: TOULOUSE, amount: HEBDO }]);
    jeu.call('save');
    jeu.bridge.close();
    jeu = ouvrirPaie(coupure);
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), payee, 'sauvegarder et relire ne déclenche aucun nouveau débit');
    const text = jeu.call('export').meta.exportText;
    jeu.call('import', { text });
    assert.deepEqual(etatPaie(jeu.bridge.vm.run), payee, 'export et import préservent le reçu et la caisse');
  } finally {
    jeu.bridge.close();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
