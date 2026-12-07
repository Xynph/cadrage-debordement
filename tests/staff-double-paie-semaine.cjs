'use strict';
// Renforts « postes en plus » (staff-services.cjs) : la séance de la semaine paie leur forfait et note qui elle a payé
// (S.staffServices.paie.ids). La clôture de la même semaine retire de la paie ordinaire exactement ces renforts-là,
// même si la cible du service ou les titulaires ont changé entre-temps. Un club retrouvé sans cible réglée soigne avec
// ses renforts encore au forfait, sans effacer les cibles de l'autre club. Un journal d'avant le repère staffRecu se
// rejoue avec l'ancien calcul.

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { FILE: JOURNAL } = require('../native/engine/action-journal.cjs');

const TOULOUSE = 0, LA_ROCHELLE = 2, GRAINE = 4242;
const lire = (run, expression) => JSON.parse(run('JSON.stringify(' + expression + ')'));
const SERVICES = 'nativeSystems.domain("staffServices").project().services';
const service = (run, id) => lire(run, `${SERVICES}.find(s => s.id === ${JSON.stringify(id)})`);
const forfaitsPayes = run => lire(run, 'S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)');

function carriere() {
  return context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
}

// Écritures de la clôture du club du manager (budgetSemaine appelé par financeWeek).
function suivreCloture(run) {
  run(`{ const avant = budgetSemaine;
    budgetSemaine = function (...args) { const e = avant.apply(this, args); if (args[2].id === S.club) globalThis.traceCloture = e; return e; }; }`);
}
// Prévision de caisse : calcul de main, qui ne lit pas le reçu nominatif (même prévision que sous le moteur d'avant staffRecu).
// La correction de la semaine ouverte (repère previsionSemaineOuverte, tests/staff-prevision-semaine-ouverte.cjs) est
// écartée des deux calculs : ce contrôle porte sur le seul reçu de la séance.
function previsionCommeMain(run) {
  const avant = run('globalThis.nativeAncienPrevisionSemaineOuverte');
  run('globalThis.nativeAncienPrevisionSemaineOuverte = true');
  try {
    const prevision = () => run('JSON.stringify(budgetCalculPrevision(budgetForces(), budgetRepere()).prevision)');
    const avec = prevision();
    run('globalThis.nativeAncienRecuStaff = true');
    try { assert.equal(prevision(), avec, 'prévision identique à celle de main, reçu de la séance ignoré'); }
    finally { run('delete globalThis.nativeAncienRecuStaff'); }
  } finally {
    run(avant === undefined ? 'delete globalThis.nativeAncienPrevisionSemaineOuverte' : `globalThis.nativeAncienPrevisionSemaineOuverte = ${JSON.stringify(avant)}`);
  }
}
function cloturer(run) {
  run('globalThis.traceCloture = null; finishRound()');
  const ecritures = lire(run, 'globalThis.traceCloture');
  assert.ok(Array.isArray(ecritures), 'clôture du club observée');
  const ligne = fin => -ecritures.filter(e => e.title.endsWith(' · ' + fin)).reduce((n, e) => n + e.amount, 0);
  return { staff: ligne('Salaires du staff'), cotisations: ligne('Cotisations'), fonctionnement: ligne('Fonctionnement du club') };
}

test('Cible baissée après la séance : le renfort payé au forfait n’est pas repayé en ordinaire à la clôture', () => {
  const h = carriere();
  try {
    const { run } = h;
    suivreCloture(run);
    const coaching = service(run, 'coaching');
    assert.ok(coaching.surnombre.length >= 1, 'un entraîneur en surnombre à Toulouse');
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const renfort = service(run, 'coaching').enPlus[0];
    h.command('train', { mode: 'normal' });
    assert.deepEqual(lire(run, 'S.staffServices.paie.ids'), [renfort], 'la séance a payé ce renfort');
    assert.deepEqual(forfaitsPayes(run), [-coaching.salaire.parPoste]);
    const seance = h.checkpoint();
    const temoin = cloturer(run); // cible inchangée : le renfort est hors de la paie ordinaire
    h.restore(seance);
    h.command('staff_services_target', { service: 'coaching', cible: 0 });
    assert.ok(service(run, 'coaching').surnombre.includes(renfort), 'le renfort n’est plus en plus après la baisse');
    previsionCommeMain(run);
    const baisse = cloturer(run);
    console.log(`# cible 1 → 0 après la séance : forfait ${coaching.salaire.parPoste} €, staff ordinaire ${baisse.staff} € (témoin ${temoin.staff} €), cotisations ${baisse.cotisations} € (${temoin.cotisations} €), fonctionnement ${baisse.fonctionnement} € (${temoin.fonctionnement} €)`);
    assert.deepEqual(baisse, temoin, 'paie ordinaire de la semaine identique à la cible inchangée');
  } finally { h.close(); }
});

test('Cible montée après la séance : le nouveau renfort reste payé en ordinaire cette semaine-là', () => {
  const h = carriere();
  try {
    const { run } = h;
    suivreCloture(run);
    h.command('staff_services_target', { service: 'coaching', cible: 0 });
    h.command('train', { mode: 'normal' });
    assert.deepEqual(lire(run, 'S.staffServices.paie'), { season: 1, week: 0, ids: [] }, 'la séance n’a payé personne');
    assert.deepEqual(forfaitsPayes(run), []);
    const seance = h.checkpoint();
    const temoin = cloturer(run);
    h.restore(seance);
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    assert.equal(service(run, 'coaching').enPlus.length, 1, 'un renfort en plus après la montée');
    previsionCommeMain(run);
    const montee = cloturer(run);
    console.log(`# cible 0 → 1 après la séance : staff ordinaire ${montee.staff} € (témoin ${temoin.staff} €), fonctionnement ${montee.fonctionnement} € (${temoin.fonctionnement} €)`);
    assert.deepEqual(forfaitsPayes(run), [], 'aucun forfait cette semaine');
    assert.deepEqual(montee, temoin, 'le renfort est payé par la paie ordinaire, comme à cible 0');
  } finally { h.close(); }
});

test('Titulaire libéré après la séance : le renfort qui prend sa place n’est pas repayé en ordinaire', () => {
  const h = carriere();
  try {
    const { run } = h;
    suivreCloture(run);
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const renfort = service(run, 'coaching').enPlus[0];
    // Titulaire des entraîneurs dont le départ fait passer le renfort sur un poste minimum.
    const titulaire = lire(run, `(() => {
      const gens = S.staffCareer.people.flat().filter(p => p && p.clubId === S.club);
      const coaching = ${SERVICES}.find(s => s.id === 'coaching');
      for (const id of coaching.fonctions.flatMap(f => f.ids)) {
        const p = gens.find(x => x.id === id), club = p.clubId;
        p.clubId = null;
        try { if (${SERVICES}.find(s => s.id === 'coaching').fonctions.some(f => f.ids.includes(${JSON.stringify(renfort)}))) return id; }
        finally { p.clubId = club; }
      }
      return null;
    })()`);
    assert.ok(titulaire, 'un titulaire que le renfort peut remplacer');
    h.command('train', { mode: 'normal' });
    assert.deepEqual(lire(run, 'S.staffServices.paie.ids'), [renfort]);
    const liberer = staffId => run(`{ const context = nativeSystems.domain('staffEmployment').project().context;
      nativeSystems.execute('staff_release', { context, confirmed: true, staffId: ${JSON.stringify(staffId)} }); }`);
    const seance = h.checkpoint();
    liberer(titulaire);
    assert.ok(service(run, 'coaching').fonctions.some(f => f.ids.includes(renfort)), 'le renfort tient le poste minimum');
    const liberation = cloturer(run);
    // Témoin : le renfort n’est plus au club à la clôture (aucune paie ordinaire pour lui).
    h.restore(seance);
    liberer(titulaire);
    liberer(renfort);
    const temoin = cloturer(run);
    console.log(`# titulaire libéré après la séance : staff ordinaire ${liberation.staff} € (témoin sans le renfort ${temoin.staff} €), cotisations ${liberation.cotisations} € (${temoin.cotisations} €), fonctionnement ${liberation.fonctionnement} € (${temoin.fonctionnement} €)`);
    assert.equal(liberation.staff, temoin.staff, 'le renfort payé par la séance est hors de la paie ordinaire');
    assert.equal(liberation.cotisations, temoin.cotisations);
    assert.equal(liberation.fonctionnement, temoin.fonctionnement);
  } finally { h.close(); }
});

test('Retour dans un club : le renfort médical au forfait soigne, et les cibles de l’autre club restent', () => {
  const h = carriere();
  try {
    const { run } = h;
    h.command('staff_services_target', { service: 'medical', cible: 1 });
    const medecin = service(run, 'medical').enPlus[0];
    assert.ok(medecin, 'un renfort médical à Toulouse');
    run(`{ const { context, own } = nativeSystems.domain('staffEmployment').project();
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      const p = own.find(p => p.id === ${JSON.stringify(medecin)});
      nativeSystems.execute('staff_employment_adopt', { context, confirmed: true, staffId: p.id, salary: p.salary }); }`);
    assert.equal(lire(run, `S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(medecin)}).wageBasis.forfait`), 'medical');
    const blesse = lire(run, 'club().players.find(p => !p.injury).id');
    run(`club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury = 20`);
    const depart = h.checkpoint();
    // Retour : les cibles réglées sont celles de La Rochelle, club quitté entre-temps.
    const ailleurs = { version: 1, club: LA_ROCHELLE, cibles: { coaching: 2, fitness: 0, medical: 1, club: 0 }, soins: {}, paie: null };
    const semaines = etat => {
      h.restore(depart);
      run(`S.staffServices = ${JSON.stringify(etat)}`);
      const affiche = lire(run, `${SERVICES}.find(s => s.id === 'medical').bonus.total`);
      h.week(10);
      return { affiche, blessure: lire(run, `club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury`), etat: lire(run, 'S.staffServices') };
    };
    const retour = semaines(ailleurs);
    // Témoin : cibles réglées à Toulouse (toutes à 0), le renfort au forfait tient sa place comme au retour.
    const temoin = semaines({ ...ailleurs, club: TOULOUSE, cibles: { coaching: 0, fitness: 0, medical: 0, club: 0 } });
    console.log(`# retour au club : bonus affiché ${retour.affiche} (témoin ${temoin.affiche}), blessure 20 → ${retour.blessure} semaines après 10 séances (témoin ${temoin.blessure})`);
    assert.equal(retour.affiche, 0.1);
    assert.equal(temoin.affiche, 0.1);
    assert.equal(retour.blessure, temoin.blessure, 'le bonus affiché est appliqué');
    assert.equal(retour.etat.club, LA_ROCHELLE, 'l’état reste celui de La Rochelle');
    assert.deepEqual(retour.etat.cibles, ailleurs.cibles, 'cibles de La Rochelle intactes');
  } finally { h.close(); }
});

test('Soins : la progression gardée reste valide (arrondi sous une semaine entière, effectif de 100 joueurs)', () => {
  const h = carriere();
  try {
    const { run } = h;
    h.command('staff_services_target', { service: 'medical', cible: 1 });
    assert.equal(service(run, 'medical').bonus.total, 0.1);
    const blesse = lire(run, 'club().players.find(p => !p.injury).id');
    run(`club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury = 5; S.staffServices.soins = { ${JSON.stringify(blesse)}: 0.8999 }`);
    h.command('train', { mode: 'normal' });
    const soins = lire(run, 'S.staffServices.soins');
    console.log(`# soins 0,8999 + 0,1 : ${JSON.stringify(soins)}, blessure ${lire(run, `club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury`)}`);
    assert.ok(Object.values(soins).every(v => v >= 0 && v < 1), 'aucune fraction arrondie à une semaine entière');
    assert.doesNotThrow(() => run('nativeSystems.domain("staffServices").validate(S)'));
    // Un effectif compte jusqu'à 100 joueurs (saves.js) : autant de blessés suivis doivent rester valides.
    run('S.staffServices.soins = Object.fromEntries(Array.from({ length: 100 }, (_, i) => ["j" + i, 0.5]))');
    assert.doesNotThrow(() => run('nativeSystems.domain("staffServices").validate(S)'));
    run('S.staffServices.soinsClub = { club: 2, soins: S.staffServices.soins }');
    assert.doesNotThrow(() => run('nativeSystems.domain("staffServices").validate(S)'));
    // États qu'accepte main (5 clés, reçu sans ou avec identifiants, 80 blessés suivis) : toujours acceptés.
    for (const paie of ['null', '{ season: 1, week: 0 }', '{ season: 1, week: 0, ids: [] }']) {
      run(`S.staffServices = { version: 1, club: S.club, cibles: { coaching: 0, fitness: 0, medical: 1, club: 0 },
        soins: Object.fromEntries(Array.from({ length: 80 }, (_, i) => ["j" + i, 0.999])), paie: ${paie} }`);
      assert.doesNotThrow(() => run('nativeSystems.domain("staffServices").validate(S)'), 'état de main, reçu ' + paie);
    }
  } finally { h.close(); }
});

test('Renfort sous contrat au forfait : la clôture des semaines suivantes le laisse hors de la paie ordinaire, comme main', () => {
  const h = carriere();
  try {
    const { run } = h;
    suivreCloture(run);
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const renfort = service(run, 'coaching').enPlus[0];
    run(`{ const { context, own } = nativeSystems.domain('staffEmployment').project();
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      const p = own.find(p => p.id === ${JSON.stringify(renfort)});
      nativeSystems.execute('staff_employment_adopt', { context, confirmed: true, staffId: p.id, salary: p.salary }); }`);
    assert.equal(lire(run, `S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(renfort)}).wageBasis.forfait`), 'coaching');
    h.week(1);
    h.command('train', { mode: 'normal' });
    assert.deepEqual(lire(run, 'S.staffServices.paie.ids'), [], 'la séance ne paie pas le renfort : son contrat le paie');
    const seance = h.checkpoint();
    const branche = cloturer(run);
    h.restore(seance);
    // Calcul de main exact à la clôture : retrait des postes en plus du moment (journal sans staffRecu).
    run('globalThis.nativeAncienRecuStaff = true');
    let main;
    try { main = cloturer(run); } finally { run('delete globalThis.nativeAncienRecuStaff'); }
    console.log(`# renfort sous contrat au forfait, semaine suivante : fonctionnement ${branche.fonctionnement} € (main ${main.fonctionnement} €), staff ${branche.staff} € (main ${main.staff} €)`);
    assert.deepEqual(branche, main, 'clôture identique à main');
  } finally { h.close(); }
});

test('Contrat au forfait signé, rompu, échu ou partie rechargée entre la séance et la clôture : comparé à main', () => {
  const h = carriere();
  try {
    const { run } = h;
    suivreCloture(run);
    const adopter = id => run(`{ const { context, own } = nativeSystems.domain('staffEmployment').project();
      nativeSystems.execute('staff_employment_enable', { context, confirmed: true });
      const p = own.find(p => p.id === ${JSON.stringify(id)});
      nativeSystems.execute('staff_employment_adopt', { context, confirmed: true, staffId: p.id, salary: p.salary }); }`);
    const rompre = id => run(`{ const { context } = nativeSystems.domain('staffEmployment').project(), c = S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(id)});
      let fait = false; for (let indemnite = 0; indemnite <= 2000000 && !fait; indemnite += 100) {
        try { nativeSystems.execute('staff_employment_release', { context, confirmed: true, staffId: ${JSON.stringify(id)}, severance: indemnite }); fait = true; }
        catch (e) { if (!/indemnité/.test(e.message)) throw e; } }
      if (!fait) throw Error('rupture impossible'); }`);
    // Clôture de la branche, puis calcul de main exact (sans staffRecu), cible inchangée et cible du service à 0.
    const comparer = changement => {
      const cp = h.checkpoint();
      const cloture = mode => {
        h.restore(cp); changement();
        if (mode === 'main0') run('S.staffServices.cibles.coaching = 0');
        const prevision = mode === 'branche' ? lire(run, 'JSON.stringify(budgetStaff(club())) === JSON.stringify(budgetStaff(club(), true))') : null;
        if (mode !== 'branche') run('globalThis.nativeAncienRecuStaff = true');
        try { return { ...cloturer(run), cash: lire(run, 'club().cash'), ...(prevision === null ? {} : { prevision }) }; }
        finally { run('delete globalThis.nativeAncienRecuStaff'); }
      };
      const r = { branche: cloture('branche'), main: cloture('main'), main0: cloture('main0') };
      h.restore(cp);
      return r;
    };
    const sans = ({ prevision, ...x }) => x;
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const renfort = service(run, 'coaching').enPlus[0];
    const debut = h.checkpoint();
    // Adoption après la séance : la séance a payé le forfait, le contrat prend la suite ; écritures de main, prévision = clôture.
    h.command('train', { mode: 'normal' });
    const a = comparer(() => adopter(renfort));
    assert.deepEqual(sans(a.branche), a.main, 'adoption après la séance : comme main');
    assert.equal(a.branche.prevision, true, 'adoption après la séance : prévision = clôture');
    // Semaine suivant l'adoption : contrat tenu, puis partie sauvegardée et rechargée entre la séance et la clôture.
    h.restore(debut); adopter(renfort); h.week(1); h.command('train', { mode: 'normal' });
    const tenu = comparer(() => {});
    assert.deepEqual(sans(tenu.branche), tenu.main, 'contrat tenu : comme main');
    assert.equal(tenu.branche.prevision, true, 'contrat tenu : prévision = clôture');
    const recharge = comparer(() => run('S = JSON.parse(JSON.stringify(S))'));
    assert.deepEqual(sans(recharge.branche), recharge.main, 'sauvegarde rechargée : comme main');
    assert.equal(recharge.branche.prevision, true, 'sauvegarde rechargée : prévision = clôture');
    // Contrat rompu ou échu après la séance : la séance n'a payé personne au forfait. Sur main, le poste en plus du moment
    // sort de la paie ordinaire sans être payé (défaut corrigé ici) ; la branche paie chacun comme main sans poste en plus.
    for (const [nom, changement] of [['rompu', () => rompre(renfort)], ['échu', () => run(`S.staffEmployment.contracts.find(c => c.staffId === ${JSON.stringify(renfort)}).endSeason = S.season - 1`)]]) {
      const r = comparer(changement);
      console.log(`# contrat ${nom} entre la séance et la clôture : staff ${r.branche.staff} € (main ${r.main.staff} €, main sans poste en plus ${r.main0.staff} €)`);
      assert.deepEqual(sans(r.branche), r.main0, `contrat ${nom} : chacun payé en ordinaire, comme main sans poste en plus`);
    }
  } finally { h.close(); }
});

test('Soins au rejeu d’un journal de main (sans staffRecu) : calcul de main exact, fraction 0,8999 + 0,1 comprise', () => {
  const h = carriere();
  try {
    const { run } = h;
    h.command('staff_services_target', { service: 'medical', cible: 1 });
    assert.equal(service(run, 'medical').bonus.total, 0.1);
    const blesse = lire(run, 'club().players.find(p => !p.injury).id');
    const depart = h.checkpoint();
    const soigner = ancien => {
      h.restore(depart);
      run(`club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury = 5; S.staffServices.soins = { ${JSON.stringify(blesse)}: 0.8999 }`);
      if (ancien) run('globalThis.nativeAncienRecuStaff = true');
      try { run('nativeSystems.domain("staffServices")._tests.soigner(S)'); } finally { run('delete globalThis.nativeAncienRecuStaff'); }
      return { blessure: lire(run, `club().players.find(p => p.id === ${JSON.stringify(blesse)}).injury`), soins: lire(run, 'S.staffServices.soins') };
    };
    // Main : v = 0,8999 + 0,1 = 0,9999 < 1, aucune semaine gagnée, fraction arrondie gardée (1).
    assert.deepEqual(soigner(true), { blessure: 5, soins: { [blesse]: 1 } }, 'ancien journal : résultat de main');
    assert.deepEqual(soigner(false), { blessure: 4, soins: {} }, 'jeu courant : la semaine arrondie est gagnée');
  } finally { h.close(); }
});

function ouvrirJournal(dataDir) {
  return ouvrir({ dataDir, seed: GRAINE, hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' });
}
const etat = run => lire(run, '({ week: S.worldMode.week, cash: club().cash, staff: S.ledger.filter(e => /Salaires du staff|Cotisations|Fonctionnement du club/.test(e.title)) })');

// Semaine jouée avec l'ancien moteur, puis sa ligne de journal sans repère relue par le moteur actuel : mêmes écritures.
// cibleAvant : cible du coaching réglée avant la séance (null : aucune), cibleApres : réglée après la séance.
function rejouerAncienJournal(cibleAvant, cibleApres, sens) {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-double-paie-'));
  const parties = ['ancienne', 'nouvelle', 'reprise'].map(n => path.join(racine, n));
  const semaine = (dossier, ancien) => {
    const jeu = ouvrirJournal(dossier);
    const { run } = jeu.bridge.vm;
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    run('delete S.clubMeetings');
    if (cibleAvant !== null) jeu.call('staff_services_target', { service: 'coaching', cible: cibleAvant });
    jeu.call('save');
    if (ancien) jeu.bridge.vm.ctx.nativeAncienRecuStaff = true; // moteur d'avant ce correctif
    jeu.call('train', { mode: 'normal' });
    jeu.call('staff_services_target', { service: 'coaching', cible: cibleApres });
    jeu.call('finish_round');
    return { jeu, resultat: etat(run) };
  };
  let jeu = null;
  try {
    const ancienne = semaine(parties[0], true);
    jeu = ancienne.jeu;
    const profil = path.join(parties[0], 'PrototypeGodot'), copie = path.join(parties[2], 'PrototypeGodot');
    fs.mkdirSync(copie, { recursive: true });
    for (const nom of ['donnees.json', JOURNAL]) fs.copyFileSync(path.join(profil, nom), path.join(copie, nom));
    jeu.bridge.close();
    const nouvelle = semaine(parties[1], false);
    jeu = nouvelle.jeu;
    jeu.bridge.close();
    console.log(`# semaine rejouée : caisse ancienne ${ancienne.resultat.cash} €, nouvelle ${nouvelle.resultat.cash} €`);
    assert.equal(Math.sign(nouvelle.resultat.cash - ancienne.resultat.cash), sens, 'le correctif change la paie de cette semaine');
    const fichier = path.join(copie, JOURNAL);
    const lignes = fs.readFileSync(fichier, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
    const actions = lignes.filter(a => a.c);
    assert.deepEqual(actions.map(a => a.c), ['train', 'staff_services_target', 'finish_round']);
    assert.ok(actions.every(a => a.staffRecu === true), 'repère posé par cette version');
    for (const a of lignes) delete a.staffRecu;
    fs.writeFileSync(fichier, lignes.map(a => JSON.stringify(a)).join('\n') + '\n');
    jeu = ouvrirJournal(parties[2]);
    assert.equal(jeu.call('snapshot').meta.autosave.notice.replayed, 3);
    assert.deepEqual(etat(jeu.bridge.vm.run), ancienne.resultat, 'ancienne ligne rejouée avec l’ancien calcul');
  } finally {
    if (jeu) jeu.bridge.close();
    fs.rmSync(racine, { recursive: true, force: true });
  }
}

test('Journal d’avant staffRecu : la cible baissée après la séance se rejoue avec l’ancienne paie', () => rejouerAncienJournal(1, 0, 1));
