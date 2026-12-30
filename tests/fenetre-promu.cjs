'use strict';
// Fenêtre d'achat du club du manager promu (S.achatsPromu, marque achatsPromu, native/engine/fenetre-promu.cjs, décision de Léo du
// 30/12/2026) : l'été de sa montée, il achète à d'autres clubs pendant deux semaines, le joueur arrive tout de suite. Vraies
// commandes (« Saison suivante », affaire, contrat, signature, jour après jour jusqu'au premier match) ; seuls les résultats
// de la saison 1 sont posés.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const { test, before, after } = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { ouvrir, jusquAuMatch } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const F = require('../native/engine/fenetre-promu.cjs');
const REGLES = require('../native/engine/affaires-transferts.json').divisionChangee, M = REGLES.mutations, W = REGLES.fenetre;

const CLUB = 14, options = { testVm: true, journal: true, internationalCareer: false, achatsPromu: true, mutationsPromus: true, reglesOfficielles: true, salairesCredibles: true, budgetSalaires: true };
let jeu, veille, fin, ete;
const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify((' + s + ')??null)'));
const exporter = () => jeu.call('export').meta.exportText;
const importer = text => { fs.rmSync(path.join(jeu.dataDir, 'PrototypeGodot', 'Copies-securite'), { recursive: true, force: true }); return jeu.regler(jeu.regler(jeu.call('import', { text }))); };
const jour = () => lire('aiRosterJour()'), fenetre = () => lire('S.achatsPromu.fenetre');
const avancer = m => jeu.regler(jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })));
const marche = m => m.clubLife.interclubMarket;
// Joueurs achetables, du meilleur au moins bon, sans clause libératoire (payée, elle passe outre les gardes du vendeur, comme toujours).
const achetables = m => { const n = lire('Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,p.rating])))'); return marche(m).candidates.filter(c => c.available && !c.salaryWarning && c.clause === undefined).sort((a, b) => n[b.id] - n[a.id] || (a.id < b.id ? -1 : 1)); };
const offrir = (c, fee = Math.ceil(c.fee * 1.02 / 10000) * 10000) => jeu.brut('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee });
// Offre, contrat au salaire demandé, signature : les trois écrans de l'affaire.
function acheter(m) {
  for (const c of achetables(m).slice(0, 40)) {
    let r = offrir(c); let a = r.ok && r.model.meta.affaire; if (!a || a.etape !== 3) continue;
    r = jeu.brut('affaire_contrat', { id: a.id, salaire: c.salary, saisons: 1 }); a = r.ok && r.model.meta.affaire;
    if (a && a.etape === 3 && a.agent.demande) { r = jeu.brut('affaire_contrat', { id: a.id, salaire: a.agent.demande.salaire, saisons: 1 }); a = r.ok && r.model.meta.affaire; }
    if (!a || a.etape !== 4) continue;
    return { c, affaire: a, signer: () => jeu.call('affaire_signer', { id: a.id }) };
  }
  assert.fail('aucun joueur ne dit oui');
}

before(() => {
  jeu = ouvrir(options);
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, start: 'premiers-clubs', detailedLeagues: [] }));
  run('CDPreseason.open(S);CDReprise.handover(S)');
  veille = jeu.bridge.vm.etat();
  preparerFin(jeu, { premierClub: CLUB });
  run('save()'); jeu.regler(jeu.call('snapshot'));
  fin = exporter();
  const m = jeu.regler(jeu.regler(jeu.call('next_season', { confirmed: true })));
  assert.equal(lire('CDWorldCareer.leagueId(S,S.club)'), 'elite', 'montée jouée');
  assert.ok(m.meta.preseason, 'été vécu');
  ete = exporter();
});
after(() => jeu?.fermer());

test('dates : deux semaines, jamais au-delà de la veille du premier match ; tours des autres promus étalés', () => {
  assert.equal(F.fin('2027-07-19', '2027-08-28', W), '2027-08-01');
  assert.equal(F.fin('2027-08-16', '2027-08-21', W), '2027-08-20');
  const f = { ouverture: '2027-07-19', fin: '2027-08-01' }, dus = Array.from({ length: 16 }, (_, i) => F.toursDus(F.plus(f.ouverture, i), f, 8, W));
  assert.deepEqual(dus.slice(0, W.avance), Array(W.avance).fill(0), 'le manager a les premiers jours');
  assert.equal(dus[13], 8); assert.equal(dus[15], 8);
  assert.ok(dus.every((n, i) => !i || n >= dus[i - 1] && n - dus[i - 1] <= 1), 'un tour à la fois');
});

test('à l’ouverture : date de fin, courrier, budgets de la nouvelle division, écran Recrutement', () => {
  const m = importer(ete), f = fenetre();
  assert.equal(f.ouverture, jour()); assert.equal(f.fin, F.plus(jour(), W.jours - 1)); assert.equal(f.tour, 0);
  const [l] = m.clubLife.clubMail.mails.filter(x => x.type === 'fenetre_promu');
  assert.ok(l, 'courrier'); assert.equal(l.date, f.ouverture);
  const fenetreVue = marche(m).window;
  assert.equal(fenetreVue.promoted.until, f.fin); assert.ok(l.corps.includes(fenetreVue.promoted.untilLabel));
  assert.match(l.corps, /Budget de transferts : /); assert.match(l.corps, /Salaires encore libres : /); assert.doesNotMatch(l.corps, /\{|undefined|null/);
  assert.ok(lire('S.budgetSalaires.budget') >= Math.floor(lire('budgetSalairesLimite()') * W.partSalaires / 100) * 100, 'budget des salaires de la nouvelle division');
  assert.equal(m.mutations.interclub.promoted.until, f.fin);
});

test('refus : hors budget de transferts, hors budget des salaires, cadre et groupe de match, vedette, vendeur trop juste', () => {
  const m = importer(ete), c = achetables(m)[0], budget = lire('nativeBudgetTransferts.disponible(budgetTransfertsContexte().e,budgetTransfertsContexte().cash,budgetTransfertsContexte().matelas)');
  let r = offrir(c, Math.ceil(budget / 10000) * 10000 + 50000);
  assert.equal(r.ok, false); assert.match(r.error, /Hors budget de transferts/);
  const base = lire('S.budgetSalaires.budget');
  run('S.budgetSalaires.budget=Math.ceil(budgetMasse(club()))+500');
  assert.match(lire(`nativeSystems.domain('interclubMarket').devisVendeur(${JSON.stringify(c.id)},${c.clubId}).reason`), /Hors budget salaires/);
  run('S.budgetSalaires.budget=' + base);
  const raisons = marche(m).candidates.map(x => x.reason);
  for (const mot of [/cadre à l’ouverture/, /groupe de match à l’ouverture/, /personne pour le remplacer/]) assert.ok(raisons.some(x => mot.test(x)), String(mot));
  const cadre = marche(m).candidates.find(x => /cadre à l’ouverture/.test(x.reason));
  r = offrir(cadre); assert.equal(r.ok, false); assert.match(r.error, /cadre/);
  // Un joueur au-dessus d'un titulaire de la division ne vient pas, même quand notre équipe l'accueillerait.
  assert.ok(lire(`(()=>{const f=promuFenetre(),{plafond,ligue}=promuOutils(f),h=plafond(ligue.get(S.club));return S.clubs.filter(c=>c.id!==S.club).flatMap(c=>c.players).filter(p=>p.rating>h).every(p=>vedetteRefus(p)!=='');})()`));
  run(`globalThis.__e=S.clubs[${c.clubId}].players;S.clubs[${c.clubId}].players=__e.filter((p,i)=>p.id===${JSON.stringify(c.id)}||i<${M.effectifVendeur - 1}).slice(0,${M.effectifVendeur})`);
  assert.match(lire(`nativeSystems.domain('interclubMarket').devisVendeur(${JSON.stringify(c.id)},${c.clubId}).releaseReason`), /au moins/);
  run(`S.clubs[${c.clubId}].players=__e;delete globalThis.__e`);
});

// Raccord avec la marque salairesSaison (budget-salaires.cjs) : un achat qui arrive tout de suite pèse sur cette saison.
test('salaires : pendant la fenêtre, un achat est jugé sur les salaires de cette saison ; après, sur ceux de la suivante', () => {
  const m = importer(ete);
  assert.equal(lire('budgetSalairesNeufs()'), true, 'règle des salaires de la saison suivante active');
  const { c, affaire, signer } = acheter(m), w = affaire.accord.salaire, reste = lire('S.budgetSalaires.budget-budgetSalairesEngage()');
  assert.equal(affaire.accord.masseSaison, undefined, 'accord : aucune autre saison nommée');
  assert.equal(affaire.accord.masseApres, lire('Math.round(masseEngagee(club()))') + w, 'masse de cette saison');
  const juge = `budgetSalairesApres({salaire:${w},achat:true})`;
  assert.deepEqual(lire(juge), { reste: Math.floor(reste - w) }, 'négociation : ce qui reste cette saison');
  const masse = lire('budgetMasse(club())'); signer();
  assert.ok(Math.abs(lire('budgetMasse(club())') - masse - w) < 1, 'payé tout de suite');
  // Budget de cette saison plein : refusé, même si des contrats s'achèvent en fin de saison ; la raison ne parle pas d'une autre saison.
  run('S.budgetSalaires.budget=Math.ceil(budgetMasse(club()))');
  assert.ok(lire('budgetSalairesProjetee()') < lire('budgetMasse(club())'), 'des contrats s’achèvent en fin de saison');
  assert.equal(lire('a2rRefusRecrue(1000,true)'), 'Hors budget salaires : le budget du conseil est déjà engagé.');
  // Fenêtre fermée : la même offre arrive le 1er juillet, elle est jugée sur la saison suivante et la nomme.
  run('S.achatsPromu.fenetre.close=true;save()');
  assert.equal(lire('a2rRefusRecrue(1000,true)'), '');
  assert.equal(lire('budgetSalairesApres({salaire:1000,achat:true}).saison'), lire('budgetSalairesLibelle()'));
});

test('achat réussi : arrivée immédiate, vendeur payé et complet ; rechargé au milieu, même suite ; fenêtre fermée ; présent à la première journée', { timeout: 1800000 }, () => {
  let m = importer(ete);
  const premier = achetables(m)[0], devis = jeu.call('affaire_devis', { playerId: premier.id, sellerId: premier.clubId }).meta.devis.periode;
  assert.deepEqual([devis.ouverte, devis.jusqu, devis.arrivee], [true, fenetre().fin, 'immediate'], 'écran d’offre : ouvert jusqu’à la date');
  const { c, affaire, signer } = acheter(m);
  assert.equal(affaire.accord.arrivee, 'immediate');
  const avant = lire(`[S.clubs[${c.clubId}].cash,S.clubs[${c.clubId}].players.length,club().cash]`);
  m = signer();
  const apres = lire(`[S.clubs[${c.clubId}].cash,S.clubs[${c.clubId}].players.length,club().cash]`), fee = affaire.accord.indemnite;
  assert.deepEqual([apres[0] - avant[0], apres[1] - avant[1], apres[2] - avant[2]], [fee, -1, -fee], 'indemnité versée au vendeur');
  assert.ok(apres[1] >= M.effectifVendeur, 'vendeur : effectif complet');
  assert.ok(lire(`club().players.some(p=>p.id===${JSON.stringify(c.id)}&&p.joinedSeason===S.season&&p.contractEnd===S.season)`), 'dans l’effectif tout de suite');
  assert.ok(marche(jeu.call('snapshot')).candidates.filter(x => x.clubId === c.clubId && x.clause === undefined).every(x => !x.available), 'un seul départ par vendeur');
  // Accord du club obtenu pour un autre joueur : les autres promus le laissent.
  m = jeu.call('snapshot');
  const reserve = achetables(m).find(x => { const r = offrir(x); return r.ok && r.model.meta.affaire.etape === 3; });
  assert.ok(reserve);
  m = jeu.regler(jeu.call('snapshot'));
  for (let i = 0; i < 5; i++) m = avancer(m);
  assert.ok(fenetre().tour > 0 && fenetre().tour < M.signatures[1], 'fenêtre en cours, autres promus servis peu à peu : ' + fenetre().tour);
  const milieu = exporter();
  const suite = () => {
    let k = jeu.regler(jeu.call('snapshot'));
    while (jour() <= fenetre().fin) k = avancer(k);
    return { m: k, etat: lire('[S.achatsPromu,S.clubs.map(c=>[c.cash,c.players.map(p=>[p.id,p.salary,p.contractEnd])]),S.economy.freeAgents.map(p=>p.id),S.affairesTransferts,S.budgetTransferts,S.budgetSalaires]') };
  };
  const direct = suite(); importer(milieu); const repris = suite();
  assert.deepEqual(repris.etat, direct.etat, 'sauvegarde rechargée au milieu : même suite');
  m = repris.m;
  const f = fenetre();
  assert.equal(f.close, true); assert.equal(f.tour, M.signatures[1]);
  assert.ok(lire(`S.clubs[${reserve.clubId}].players.some(p=>p.id===${JSON.stringify(reserve.id)})`), 'joueur promis au manager : pas pris par un autre promu');
  assert.ok(Object.values(lire('S.affairesTransferts.affaires')).every(a => a.statut !== 'a_traiter'), 'dossiers ouverts tombés à la fermeture');
  assert.ok(Object.values(f.vendus).every(n => n <= M.parVendeur), 'un départ par vendeur, tous promus confondus');
  const servis = Object.entries(f.servis); assert.ok(servis.length, 'les autres promus ont acheté pendant la fenêtre');
  // Fermée : un achat redevient un accord pour le 1er juillet suivant.
  assert.equal(marche(m).window.promoted, undefined);
  assert.equal(lire(`nativeSystems.domain('interclubMarket').periode().immediate`), false);
  assert.ok(marche(m).candidates.filter(x => x.contractEnd === lire('S.season')).every(x => !x.available), 'dernière année de contrat : pré-contrat seulement');
  m = jusquAuMatch(jeu, m);
  while (m.next?.competitionId === 'amical') m = jusquAuMatch(jeu, jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })));
  assert.equal(m.meta.season, 2);
  assert.ok(lire(`club().players.some(p=>p.id===${JSON.stringify(c.id)})`), 'présent à la première journée');
  console.log(`acheté ${c.name} (${fee} €) ; achats des autres promus ${JSON.stringify(f.servis)} ; première journée le ${m.meta.calendarToday}`);
});

test('achats confiés au directeur sportif : il achète dans les budgets, et s’arrête à la date limite', { timeout: 900000 }, () => {
  let m = importer(ete);
  assert.equal(m.clubLife.responsabilites?.disponibles?.achats ?? lire("nativeSystems.domain('responsabilites').project().disponibles.achats"), true);
  m = jeu.regler(jeu.call('responsabilite', { key: 'achats', value: true }));
  while (jour() <= fenetre().fin) m = avancer(m);
  const f = fenetre();
  assert.ok(f.staff >= 1 && f.achats.length === f.staff && f.staff <= M.signatures[1], 'achats du directeur sportif : ' + f.staff);
  assert.ok(f.achats.every(id => lire(`club().players.some(p=>p.id===${JSON.stringify(id)})`)));
  assert.ok(lire('budgetMasse(club())') <= lire('S.budgetSalaires.budget'), 'dans le budget des salaires');
  assert.ok(lire('S.budgetTransferts.depense') > 0 && lire('nativeBudgetTransferts.disponible(budgetTransfertsContexte().e,budgetTransfertsContexte().cash,budgetTransfertsContexte().matelas)') >= 0, 'dans le budget de transferts');
  const n = f.staff; m = avancer(m); assert.equal(fenetre().staff, n, 'plus rien après la fermeture');
  // « Aller à l'ouverture du calendrier » d'un seul geste : mêmes tours, fenêtre close, aucune arrivée oubliée.
  m = importer(ete); jeu.regler(jeu.call('responsabilite', { key: 'achats', value: true }));
  jeu.regler(jeu.call('preseason_advance', { fromDate: m.meta.calendarToday, until: 'saison' }));
  const d = fenetre();
  assert.equal(d.close, true); assert.equal(d.tour, M.signatures[1]); assert.ok(d.staff >= 1 && d.achats.length === d.staff, 'achats confiés pendant le saut : ' + d.staff);
  console.log('directeur sportif : ' + n + ' achats');
});

test('jeu coupé pendant la fenêtre : le journal rejoue les mêmes achats', { timeout: 900000 }, () => {
  const dataDir = fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'rl27-fenetre-promu-')), garde = jeu;
  const etat = () => lire('[S.achatsPromu,S.preseason,S.clubs.map(c=>[c.cash,c.players.map(p=>[p.id,p.salary,p.contractEnd])]),S.economy.freeAgents.map(p=>p.id),S.budgetTransferts,S.clubMail.mails.map(m=>[m.type,m.date])]');
  try {
    jeu = ouvrir({ ...options, dataDir, savePolicy: 'mois' });
    assert.equal(lire('S?.achatsPromu??null'), null);
    let m = importer(ete); m = jeu.regler(jeu.call('save'));
    m = jeu.regler(jeu.call('responsabilite', { key: 'achats', value: true }));
    for (let i = 0; i < 5; i++) m = avancer(m);
    assert.ok(fenetre().staff > 0, 'au moins un achat confié');
    const avant = etat(); jeu.fermer();
    jeu = ouvrir({ ...options, dataDir, savePolicy: 'mois' }); jeu.call('snapshot');
    assert.deepEqual(etat(), avant);
  } finally { jeu.fermer(); jeu = garde; fs.rmSync(dataDir, { recursive: true, force: true }); }
});

test('club qui ne monte pas, et montée sans la règle : même été qu’avant, au bit près', { timeout: 900000 }, () => {
  importer(fin);
  const montee = jeu.bridge.vm.etat();
  const photo = (etat, prepare) => { jeu.bridge.vm.reprendre(etat); run(prepare); run('advanceSeason()'); return lire('[S.clubs,S.economy,S.budgetSalaires,S.budgetTransferts,S.clubDirections]'); };
  // Un autre club de la division gagne tout et monte ; celui du manager perd tout.
  jeu.bridge.vm.reprendre(veille);
  preparerFin(jeu, { premierClub: lire('S.worldMode.leagues.accession.members.find(id=>id!==S.club)'), dernierClub: CLUB });
  const reste = jeu.bridge.vm.etat(), avec = photo(reste, '0');
  assert.notEqual(lire('CDWorldCareer.leagueId(S,S.club)'), 'elite', 'le club du manager ne monte pas');
  assert.equal(lire('S.achatsPromu.fenetre??null'), null, 'aucune fenêtre');
  assert.deepEqual(avec, photo(reste, 'delete S.achatsPromu'), 'club non promu inchangé');
  // Montée d'une carrière d'avant : ni fenêtre, ni budget relevé, les autres promus achètent d'un bloc.
  photo(montee, 'delete S.achatsPromu');
  run('if(S?.achatsPromu?.fenetre)promuObserver()');
  assert.equal(lire('S.achatsPromu??null'), null);
  assert.equal(lire("nativeSystems.domain('interclubMarket').periode().immediate"), false, 'ancienne carrière : arrivée au 1er juillet');
});
