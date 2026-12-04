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
    assert.equal(lire(run, 'budgetPaieStaff(club()).ecartOrdinaire ?? null'), null, 'prévision : rien à corriger, cible inchangée');
    const seance = h.checkpoint();
    const temoin = cloturer(run); // cible inchangée : le renfort est hors de la paie ordinaire
    h.restore(seance);
    h.command('staff_services_target', { service: 'coaching', cible: 0 });
    assert.ok(service(run, 'coaching').surnombre.includes(renfort), 'le renfort n’est plus en plus après la baisse');
    // Prévision avant la clôture : la semaine en cours ne comptera pas la paie ordinaire du renfort déjà payé.
    const ecart = lire(run, 'budgetPaieStaff(club()).ecartOrdinaire ?? null');
    assert.ok(ecart > 0, 'prévision corrigée de la semaine en cours');
    const baisse = cloturer(run);
    console.log(`# cible 1 → 0 après la séance : forfait ${coaching.salaire.parPoste} €, staff ordinaire ${baisse.staff} € (témoin ${temoin.staff} €), cotisations ${baisse.cotisations} € (${temoin.cotisations} €), fonctionnement ${baisse.fonctionnement} € (${temoin.fonctionnement} €), prévision corrigée de ${ecart} €`);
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
    const ecart = lire(run, 'budgetPaieStaff(club()).ecartOrdinaire ?? null');
    assert.ok(ecart < 0, 'prévision : la semaine en cours paie encore le renfort en ordinaire');
    const montee = cloturer(run);
    assert.equal(lire(run, 'budgetPaieStaff(club()).ecartOrdinaire ?? null'), null, 'semaine close : plus de correction');
    console.log(`# cible 0 → 1 après la séance : staff ordinaire ${montee.staff} € (témoin ${temoin.staff} €), fonctionnement ${montee.fonctionnement} € (${temoin.fonctionnement} €), prévision corrigée de ${ecart} €`);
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

function ouvrirJournal(dataDir) {
  return ouvrir({ dataDir, seed: GRAINE, hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' });
}
const etat = run => lire(run, '({ week: S.worldMode.week, cash: club().cash, staff: S.ledger.filter(e => /Salaires du staff|Cotisations|Fonctionnement du club/.test(e.title)) })');

test('Journal d’avant staffRecu : la cible baissée après la séance se rejoue avec l’ancienne paie', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-double-paie-'));
  const parties = ['ancienne', 'nouvelle', 'reprise'].map(n => path.join(racine, n));
  const semaine = (dossier, ancien) => {
    const jeu = ouvrirJournal(dossier);
    const { run } = jeu.bridge.vm;
    jeu.call('new_career', { mode: 'world-champ', club: TOULOUSE });
    run('delete S.clubMeetings');
    jeu.call('staff_services_target', { service: 'coaching', cible: 1 });
    jeu.call('save');
    if (ancien) jeu.bridge.vm.ctx.nativeAncienRecuStaff = true; // moteur d'avant ce correctif
    jeu.call('train', { mode: 'normal' });
    jeu.call('staff_services_target', { service: 'coaching', cible: 0 });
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
    assert.ok(nouvelle.resultat.cash > ancienne.resultat.cash, 'le correctif retire la double paie');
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
});
