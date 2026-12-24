'use strict';
// Prêts entrants dans une vraie carrière Monde (`world-champ`, club d'Élite 7), vraies commandes :
//  - demande acceptée : l'emprunté rejoint l'effectif, seule notre part du salaire est dans la masse ; ni prolongation, ni
//    vente ; le prêteur paie le reste chaque semaine ; retour à l'échéance ; journal rejoué à l'identique ;
//  - 1er juillet : l'emprunté rentre avant les fins de contrat, il n'est jamais traité comme un joueur à nous ;
//  - avant-saison : les dates sont celles du jour affiché ; argent : la part du prêteur est payée au barème.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { test } = require('node:test');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const J = require('./helpers/mouvements-juillet.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');
const E = require('../native/engine/effectif-juillet.cjs');
const { PROBE, READ } = require('../ci/world-finance-flow-audit.cjs');
const { reconcile } = require('../native/engine/world-finance-flow-audit.cjs');

const CLUB = 7;

// Demande en demande jusqu'au premier oui : des jeunes (le joueur ne refuse pas), les moins cotés d'abord (3es et plus).
function emprunter(jeu, part, duree) {
  const L = J.lire(jeu);
  const vivier = L(`S.clubs.filter(c=>c.id!==S.club&&['elite','accession'].includes(CDWorldCareer.leagueId(S,c.id)))
    .flatMap(c=>c.players.filter(p=>!(p.injury>0)&&p.age>=18&&p.age<=23&&p.contractEnd>=S.season).map(p=>({id:p.id,club:c.id,rating:p.rating,salary:p.salary,contractEnd:p.contractEnd})))
    .sort((a,b)=>a.rating-b.rating||(a.id<b.id?-1:1))`);
  const refus = [];
  for (const x of vivier.slice(0, 60)) {
    const r = jeu.brut('pret_entrant_demander', { playerId: x.id, part, duree });
    if (!r.ok) { refus.push(r.error); continue; }
    const reponse = r.model.meta.pretEntrant;
    if (reponse.accepte) return { ...x, model: r.model };
    refus.push(reponse.raison);
  }
  assert.fail('aucun prêt accepté : ' + [...new Set(refus)].join(' | '));
}

const profil = dir => path.join(dir, 'PrototypeGodot');
const run = (jeu, s) => J.run(jeu)(s);

test('Emprunt accepté : masse à notre part, ni prolongé ni vendu, retour à l’échéance, journal rejoué', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-entrants-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  const options = { hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' };
  let jeu = ouvrir({ ...options, dataDir: partie });
  let L = J.lire(jeu);
  const lireEtat = () => L('{p:S.pretsEntrants,clubs:S.clubs.map(c=>c.players.map(p=>p.id+":"+p.salary).join())}');
  let graine, etat, notees;
  try {
    creer(jeu, CLUB);
    J.semaine(jeu); // saison ouverte : quatre semaines de prêt sont quatre semaines payées (l’avant-saison a son essai)
    jeu.call('save');
    const masseAvant = L('budgetMasse(S.clubs[S.club])');
    const x = emprunter(jeu, 75, 4), id = JSON.stringify(x.id), part = Math.round(x.salary * 0.75);
    const chez = club => L(`S.clubs[${club}].players.some(p=>p.id===${id})`);
    assert.deepEqual([chez(CLUB), chez(x.club)], [true, false]);
    assert.equal(L(`S.clubs[S.club].players.find(p=>p.id===${id}).salary`), part, 'sa fiche porte notre part');
    assert.equal(L('budgetMasse(S.clubs[S.club])'), masseAvant + part);
    const ligne = x.model.squad.find(p => p.id === x.id);
    assert.equal(ligne.salary, part);
    assert.equal(ligne.renewal.available, false);
    assert.equal(ligne.pretEntrant.club, x.club);
    // Il n'est pas à nous.
    for (const [commande, payload] of [
      ['extend_contract', { playerId: x.id, salary: Math.max(5000, x.salary * 2), years: 2, confirmed: true }],
      ['nego_ouvrir', { playerId: x.id, kind: 'renew' }],
      ['sale_list', { playerId: x.id, listed: true }],
      ['agent_negotiate', { context: x.model.clubLife.clubSupport.context, id: x.id, years: 2, policy: L('Object.keys(CDAgentsV71.POLICY)[0]') }]
    ]) {
      const r = jeu.brut(commande, payload);
      assert.equal(r.ok, false, commande); assert.match(r.error, /prêt/i, commande + ' : ' + r.error);
    }
    assert.equal(L(`pretsProsSortants(S).some(l=>l.id===${id})`), true, 'protégé sur le marché');
    assert.equal(L(`repriseJoueurs(S.clubs[S.club]).find(p=>p.id===${id}).bloque`), true, 'le propriétaire ne peut pas le vendre');
    J.semaine(jeu);
    assert.equal(L('S.pretsEntrants.prets[0].paye'), Math.round((x.salary - part) * 52 / L('wageForecastWeeks()') * 1.4), 'le prêteur paie sa part, au barème et avec les cotisations');
    assert.equal(chez(CLUB), true);
    // Journal pris avant l'enregistrement mensuel (qui le vide) : demandes et semaine jouée à rejouer.
    graine = jeu.bridge.vm.seed();
    etat = lireEtat();
    notees = fs.readFileSync(path.join(profil(partie), FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => typeof l.c === 'string');
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), f), path.join(profil(reprise), f));
    for (let w = 0; w < 6 && chez(CLUB); w++) J.semaine(jeu);
    assert.deepEqual([chez(CLUB), chez(x.club)], [false, true], 'rentré à l’échéance');
    assert.equal(L(`S.clubs[${x.club}].players.find(p=>p.id===${id}).salary`), x.salary);
    assert.equal(L('S.pretsEntrants.prets[0].statut'), 'termine');
  } finally { jeu.bridge.close(); }

  jeu = ouvrir({ ...options, dataDir: reprise });
  L = J.lire(jeu);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.ok(notees.some(a => a.c === 'pret_entrant_demander'), 'demandes au journal');
    assert.equal(jeu.bridge.vm.seed(), graine);
    assert.deepEqual(lireEtat(), etat);
  } finally { jeu.bridge.close(); }
});

test('1er juillet : l’emprunté rentre avant les fins de contrat, jamais traité comme un des nôtres', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const L = J.lire(jeu), run = J.run(jeu);
  try {
    creer(jeu, CLUB);
    const x = emprunter(jeu, 100, 'saison'), id = JSON.stringify(x.id);
    const juillet = L(E.appelVMHorsFenetre('S', 'CDWorldCareer.calendarToday(S)'));
    assert.equal(juillet.joueurs.find(p => p.id === x.id)?.motif, 'pret', 'annoncé parti au 1er juillet');
    preparerFin(jeu, { derniereSemaine: true });
    // Son contrat chez le prêteur s'achève cette saison : ce n'est pas à nous d'en décider.
    run(`S.clubs[S.club].players.find(p=>p.id===${id}).contractEnd=S.season`);
    assert.equal(L(`dsContratsCandidats({decisions:[]}).some(p=>p.id===${id})`), false, 'hors des fins de contrat à trancher');
    assert.ok(L(`dsContratsProjection().every(p=>p.id!==${id})`), 'hors de la masse de la saison suivante');
    J.semaine(jeu);
    assert.equal(L('S.calendrierMutations?.juillet?.saison??null'), L('S.season'), '1er juillet franchi');
    assert.equal(L(`S.clubs[S.club].players.some(p=>p.id===${id})`), false, 'rentré');
    assert.equal(L(`(S.calendrierMutations.juillet?.libres||[]).includes(${id})`), false, 'jamais libéré par notre club');
    assert.equal(L('S.pretsEntrants.prets[0].statut'), 'termine');
  } finally { jeu.fermer(); }
});

test('Feuille des candidats : rien d’écrit ni de journalisé, rien de caché, masse de la jauge avant et après', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-feuille-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois', dataDir: path.join(racine, 'partie') });
  const L = J.lire(jeu);
  const disque = () => ['donnees.json', FILE].map(f => { const x = path.join(profil(path.join(racine, 'partie')), f); return fs.existsSync(x) ? fs.readFileSync(x, 'utf8') : ''; });
  const jauge = model => model.clubLife.jauges.seasons[0].wageBill;
  try {
    creer(jeu, CLUB);
    run(jeu, 'S.clubs[S.club].players.filter(p=>p.pos===POS[9]).sort((a,b)=>niveauMatch(b)-niveauMatch(a))[0].injury=8');
    jeu.call('save');
    const avant = { etat: L('S'), disque: disque(), graine: jeu.bridge.vm.seed() };
    const model = jeu.call('prets_entrants_sheet'), f = model.pretsEntrantsSheet;
    const autre = jeu.call('prets_entrants_sheet', { poste: f.postes[0].pos }).pretsEntrantsSheet;
    assert.deepEqual({ etat: L('S'), disque: disque(), graine: jeu.bridge.vm.seed() }, avant, 'consulter n’écrit rien');
    assert.equal(jeu.brut('prets_entrants_sheet', { joueur: 'x' }).ok, false, 'paramètres inconnus refusés');
    assert.equal(f.ouvert, true); assert.equal(f.fermee, null);
    assert.equal(f.poste, L('POS[9]'), 'le poste de notre blessé'); assert.equal(f.blesses.length, 1);
    assert.equal(autre.poste, f.postes[0].pos); assert.equal(autre.candidats.length, f.postes[0].n);
    assert.ok(f.candidats.length > 10);
    assert.equal(f.masse, jauge(model), 'masse de la jauge');
    const inconnus = f.candidats.filter(c => c.knowledge?.stage === 'unobserved');
    assert.ok(inconnus.length > 0, 'des joueurs jamais observés');
    for (const c of inconnus) {
      assert.deepEqual([c.rating ?? null, c.potential ?? null, c.niveauCalcule ?? null], [null, null, null], c.name);
      assert.deepEqual(c.positionRatings ?? {}, {}, c.name);
    }
    for (const c of f.candidats) assert.ok(c.rang >= 1 && c.playerFacts, c.name);
    // Note estimée par notre recruteur : une par joueur jamais observé, la même à la visite suivante, jamais le vrai Niveau
    // à coup sûr ; celui de l'arrivée reste à découvrir.
    // Décision de Léo (17/12/2026) : aucune note pour un jamais observé ; l'estimation reste le jugement interne du recruteur.
    assert.ok(f.candidats.every(c => c.noteEstimee === undefined), 'aucune note estimée envoyée à l’écran');
    const estimer = () => L(`Object.fromEntries(S.clubs.flatMap(c=>c.players).filter(p=>${JSON.stringify(inconnus.map(c => c.id))}.includes(p.id)).map(p=>[p.id,nativeSystems.domain('pretsEntrants').estimer(S,p)]))`);
    const estime = estimer();
    for (const c of inconnus) c.noteEstimee = estime[c.id];
    assert.ok(inconnus.every(c => Number.isSafeInteger(c.noteEstimee)), 'une estimation interne par joueur jamais observé');
    assert.deepEqual(estimer(), estime, 'stable');
    const vrais = L(`Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,CDNiveauCalcule.niveauJoueur({...nativePlayerAttributes(JSON.parse(JSON.stringify(p))),pos:p.pos})?.niveau??p.rating])))`);
    const ecarts = inconnus.map(c => Math.abs(c.noteEstimee - vrais[c.id]));
    assert.ok(ecarts.every(e => e <= 9) && ecarts.some(e => e > 0), 'le recruteur se trompe, dans les bornes : ' + ecarts.join());
    console.log('INFO recruteurs', L(`(S.staffCareer?.people.flat()||[]).filter(p=>p.role==='scout'&&p.clubId===S.club).map(p=>p.level)`).join(), 'écart moyen', (ecarts.reduce((a, b) => a + b, 0) / ecarts.length).toFixed(1));
    const x = f.candidats.filter(c => c.rang >= 3 && c.age <= 23);
    let oui = null;
    for (const c of x) {
      const r = jeu.brut('pret_entrant_demander', { playerId: c.id, part: 75, duree: 8 });
      assert.equal(r.ok, true, r.error);
      if (r.model.meta.pretEntrant.accepte) { oui = { c, model: r.model }; break; }
    }
    assert.ok(oui, 'un accord parmi les candidats');
    const apres = jeu.call('prets_entrants_sheet', { poste: f.poste }).pretsEntrantsSheet;
    const prevu = oui.c.parts.find(p => p.part === 75).masseApres;
    assert.equal(jauge(oui.model), prevu, 'la jauge annonce la masse promise');
    assert.equal(apres.masse, prevu);
    assert.equal(apres.quota.pris, 1);
    assert.equal(apres.candidats.some(c => c.id === oui.c.id), false, 'il n’est plus à emprunter');
    assert.equal(oui.model.squad.find(p => p.id === oui.c.id).pretEntrant.club, oui.c.clubId);
  } finally { jeu.bridge.close(); }
});

// Le jour des prêts est celui de la barre : pendant l'avant-saison, le 13 juillet et les jours suivants, pas la reprise.
const jourDe = model => model.meta.calendarToday;
const semaineAvantSaison = jeu => jeu.call('preseason_advance', { fromDate: jourDe(jeu.call('snapshot')), until: 'semaine' });

test('Avant-saison : dates au jour affiché, retour avant la reprise, paie jusqu’à l’échéance, journal rejoué', { timeout: 450000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-ete-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  const options = { hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' };
  let jeu = ouvrir({ ...options, dataDir: partie });
  let L = J.lire(jeu);
  const lireEtat = () => L('{p:S.pretsEntrants,clubs:S.clubs.map(c=>c.players.map(p=>p.id+":"+p.salary).join())}');
  let graine, etat, notees;
  try {
    creer(jeu, CLUB);
    jeu.call('save');
    const debut = jeu.call('prets_entrants_sheet'), f = debut.pretsEntrantsSheet;
    assert.equal(jourDe(debut), '2026-07-13');
    assert.equal(f.jour, '2026-07-13', 'le jour affiché');
    assert.deepEqual(f.durees.slice(0, 2), [{ duree: 4, fin: '2026-08-10' }, { duree: 8, fin: '2026-09-07' }]);
    assert.equal((Date.parse(f.limite) - Date.parse(f.jour)) / 86400000, 267, 'compte à rebours');
    const court = emprunter(jeu, 100, 4), long = emprunter(jeu, 75, 8);
    const prets = () => L('S.pretsEntrants.prets');
    assert.deepEqual(prets().map(l => [l.jour, l.fin]), [['2026-07-13', '2026-08-10'], ['2026-07-13', '2026-09-07']]);
    const chez = (club, x) => L(`S.clubs[${club}].players.some(p=>p.id===${JSON.stringify(x.id)})`);
    for (let w = 0; w < 3; w++) semaineAvantSaison(jeu);
    assert.deepEqual([chez(CLUB, court), prets()[0].statut], [true, 'en-cours'], 'pas avant l’échéance');
    const rentre = semaineAvantSaison(jeu);
    assert.deepEqual([jourDe(rentre), rentre.meta.preseason?.today], ['2026-08-10', '2026-08-10'], 'toujours l’avant-saison');
    assert.deepEqual([chez(CLUB, court), chez(court.club, court), prets()[0].statut], [false, true, 'termine'], 'rentré à l’échéance, avant la reprise');
    assert.equal(prets()[0].paye, 0, 'aucune paie pendant l’avant-saison');
    graine = jeu.bridge.vm.seed();
    etat = lireEtat();
    notees = fs.readFileSync(path.join(profil(partie), FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => typeof l.c === 'string');
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const x of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), x), path.join(profil(reprise), x));
    // Puis les semaines payées : autant que de clôtures passées avant le 7 septembre.
    semaineAvantSaison(jeu);
    let payees = 0;
    for (let w = 0; w < 8 && chez(CLUB, long); w++) { J.semaine(jeu); payees++; }
    assert.deepEqual([payees, L('CDWorldCareer.calendarToday(S)'), prets()[1].statut], [3, '2026-09-07', 'termine']);
    const reste = long.salary - Math.round(long.salary * 0.75);
    assert.equal(prets()[1].paye, 3 * Math.round(reste * 52 / L('wageForecastWeeks()') * 1.4), 'le prêteur paie ses trois semaines');
  } finally { jeu.bridge.close(); }

  jeu = ouvrir({ ...options, dataDir: reprise });
  L = J.lire(jeu);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.equal(jeu.bridge.vm.seed(), graine);
    assert.deepEqual(lireEtat(), etat);
  } finally { jeu.bridge.close(); }
});

test('Argent : le prêteur paie sa part au même barème et aux mêmes charges que nous, l’audit des flux la connaît', { timeout: 450000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const L = J.lire(jeu), vm = jeu.bridge.vm;
  try {
    creer(jeu, CLUB);
    J.semaine(jeu);
    const x = emprunter(jeu, 50, 8), reste = x.salary - Math.round(x.salary * 0.5);
    let model = jeu.regler(jeu.call('snapshot'));
    if (model.next) {
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      jeu.call('begin_match'); jeu.call('delegate');
    }
    vm.run(PROBE);
    const avant = JSON.parse(vm.run(READ));
    vm.run('__auditFinance.on(false)');
    let trace;
    try { jeu.call('finish_round'); } finally { trace = JSON.parse(vm.run('__auditFinance.off()')); }
    const r = reconcile(avant, JSON.parse(vm.run(READ)), trace);
    assert.equal(r.ai.reconciled, r.ai.clubs, JSON.stringify(r.rows.filter(y => y.status === 'unknown').slice(0, 2).map(y => ({ ...y, billing: undefined }))));
    const preteur = r.rows.find(y => y.clubId === x.club), cap = trace.billing[x.club];
    assert.deepEqual([preteur.pretes, r.ai.loanedWages], [reste, reste], 'le flux est nommé dans l’audit');
    // Même barème que le joueur chez lui : salaires et cotisations sur la masse de l'effectif plus la part gardée.
    const N = cap.args.semaines, rond = v => Math.round(v / 100) * 100, effectif = L(`budgetMasse(S.clubs[${x.club}])`);
    assert.equal(cap.args.masseHebdo, effectif + reste);
    const salaires = -cap.ecritures.find(e => e.title.endsWith(' · Salaires des joueurs')).amount;
    assert.equal(salaires, rond((effectif + reste) * 52 / N));
    // Nous : notre part, dans notre masse. Les deux ensemble : le joueur entier, à l'arrondi du barème (100 € par club).
    const nousDeux = (salaires - rond(effectif * 52 / N)) + x.salary * 0.5 * 52 / N;
    assert.ok(Math.abs(nousDeux - x.salary * 52 / N) <= 100, nousDeux + ' contre ' + x.salary * 52 / N);
    assert.equal(L('S.pretsEntrants.prets[0].paye'), Math.round(reste * 52 / N * 1.4));
  } finally { jeu.fermer(); }
});

// Cadence journalière (celle du jeu, les sélections avancent) : en juillet, des empruntables sont déjà sur les listes d'été.
test('Emprunté en sélection puis sur la feuille : appelé, rentré, il joue ; un retour de prêt pendant la sélection ne casse rien', { timeout: 450000 }, () => {
  const jeu = ouvrir({ testVm: true });
  const L = J.lire(jeu);
  try {
    creer(jeu, CLUB);
    const appeles = L(`(S.national.career.callups||[]).filter(c=>c.from<='2026-07-26'&&c.through>='2026-08-10').flatMap(c=>c.playerIds.map(id=>({id,jusque:c.through})))
      .filter(a=>S.clubs.some(c=>c.id!==S.club&&['elite','accession'].includes(CDWorldCareer.leagueId(S,c.id))&&c.players.some(p=>p.id===a.id&&!(p.injury>0))))`);
    assert.ok(appeles.length > 3, 'des empruntables sur les listes d’été : ' + appeles.length);
    const pris = [];
    for (const a of appeles) {
      if (pris.length === 2) break;
      const r = jeu.brut('pret_entrant_demander', { playerId: a.id, part: 100, duree: pris.length ? 4 : 'saison' });
      if (r.ok && r.model.meta.pretEntrant.accepte) pris.push({ ...a, club: r.model.meta.pretEntrant.club });
    }
    assert.equal(pris.length, 2, 'deux internationaux empruntés');
    const [reste, repart] = pris;
    const libere = (x, date) => L(`!!CDWorldCareer.clubReleaseOn(S,${JSON.stringify(x.id)},'${date}')`);
    const chez = (club, x) => L(`S.clubs[${club}].players.some(p=>p.id===${JSON.stringify(x.id)})`);
    assert.deepEqual([libere(reste, '2026-08-10'), libere(repart, '2026-08-10')], [true, true], 'appelés');
    let model = jeu.call('snapshot');
    for (let w = 0; w < 4; w++) model = jeu.regler(jeu.call('preseason_advance', { fromDate: model.meta.calendarToday, until: 'semaine' }));
    // Le prêt court s'achève le 10 août, en pleine sélection : il rentre chez son club et reste convoqué.
    assert.deepEqual([chez(CLUB, repart), chez(repart.club, repart), libere(repart, '2026-08-10')], [false, true, true]);
    assert.equal(L('S.pretsEntrants.prets[1].statut'), 'termine');
    assert.equal(chez(CLUB, reste), true);
    jeu.call('save');
    // Première rencontre : de retour de sélection, il se place sur la feuille et joue.
    model = jusquAuMatch(jeu, model);
    const id = JSON.stringify(reste.id), jour = L('CDWorldCareer.calendarToday(S)');
    assert.ok(jour > reste.jusque, 'la sélection est finie : ' + jour);
    assert.equal(libere(reste, jour), false, 'revenu');
    L(`(S.clubs[S.club].players.find(p=>p.id===${id}).injury=0)`);
    const poste = L(`[...Array(15).keys()].find(i=>naturalSlot(S.clubs[S.club].players.find(p=>p.id===${id}),i))`);
    model = jeu.call('set_lineup', { slot: poste, playerId: reste.id });
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    assert.ok(L(`S.lineup.includes(${id})`), 'sur la feuille');
    model = jouerLeMatch(jeu, model);
    // La feuille de la rencontre : titulaire, il a des minutes comme les autres.
    const trace = L(`(()=>{const l=S.live||S.lastMatch,sh=l.sheets[l.userSide];return {minutes:sh.minutes[${id}]??0,utilise:sh.used.includes(${id})}})()`);
    assert.ok(trace.utilise && trace.minutes > 0, 'il a joué : ' + JSON.stringify(trace));
    // Journée close : le match entre dans le relevé du club et dans son temps de jeu.
    jusquALaSemaineSuivante(jeu, model);
    assert.equal(L(`nativeSystems.domain('clubSheet').compteurs(S,S.clubs[S.club]).parJoueur.get(${id})?.total??0`), 1, 'compté dans la feuille du club');
    assert.ok(L(`S.clubs[S.club].players.find(p=>p.id===${id}).dev?.minutes??0`) > 0, 'temps de jeu enregistré');
    assert.equal(chez(CLUB, reste), true);
    jeu.call('save');
  } finally { jeu.fermer(); }
});
