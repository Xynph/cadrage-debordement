'use strict';
// Budget des salaires jugé sur la saison où le joueur arrive (décision de Léo du 30/12/2026, marque `salairesSaison`,
// native/engine/budget-salaires.cjs) : achat du 1er juillet jugé sur la masse prévue, départs signés déduits ; jamais deux fois
// le même argent (deux achats, prolongation ensuite) ; 1er juillet sans dépassement ; rechargement et anciennes lignes.
// Carrière Monde (`world-champ`), Castres (club 9). Commandes publiques ; seuls l'argent et le budget du conseil sont posés.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const T = require('../native/engine/budget-salaires.cjs');
const { ouvrir, creer, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

test('Refus : la saison jugée est nommée quand ce n’est pas celle en cours', () => {
  assert.equal(T.refus(44000, 40000, 4001, '2027-28'), 'Hors budget salaires 2027-28 : il reste 4 000 € par semaine.');
  assert.equal(T.refus(44000, 45000, 100, '2027-28'), 'Hors budget salaires 2027-28 : tout est déjà engagé.');
});

test('Achat pour la saison suivante : accepté sur les départs signés, jamais deux fois le même argent', { timeout: 1200000 }, () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaires-saison-'));
  const options = { hebdomadaire: true, testVm: true, dataDir, budgetSalaires: true };
  let jeu = ouvrir(options);
  const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
  const poser = s => { run(s); jeu.call('save'); };
  // Même question posée avec l'ancienne règle (ligne de journal sans la marque).
  const avant = s => { run('globalThis.nativeAncienSalairesSaison=true'); try { return lire(s); } finally { run('delete globalThis.nativeAncienSalairesSaison'); } };
  const projetee = () => lire('budgetSalairesProjetee()'), actuelle = () => lire('budgetMasse(club())');
  const semaine = () => { const m = jeu.regler(jeu.call('snapshot')); return m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round')); };
  try {
    creer(jeu, 9);
    poser('club().cash=Math.max(club().cash,30e6);(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,20e6);})()');
    const fins = lire('club().players.filter(p=>p.contractEnd===S.season&&!p.espoirLoan).map(p=>({id:p.id,salaire:p.salary})).sort((a,b)=>b.salaire-a.salaire)');
    assert.ok(fins.length > 3 && projetee() < actuelle(), 'des fins de contrat libèrent de l’argent');
    const marche = () => lire("nativeSystems.domain('interclubMarket').project()");
    // Budget du conseil : la masse du moment, plus rien de libre cette saison.
    poser('budgetSalairesEtat(true).budget=Math.ceil(budgetMasse(club()))');
    const budget = lire('S.budgetSalaires.budget');
    const acheter = (liste, c, salaire = c.salary) => jeu.brut('interclub_transfer', { playerId: c.id, sellerId: c.clubId, fee: c.fee, salary: salaire, sourceSalary: c.sourceSalary, contractEnd: c.contractEnd, context: liste.context, confirmed: true });
    const triables = l => l.candidates.filter(x => x.available && x.contractEnd > lire('S.season')).sort((a, b) => a.fee - b.fee || (a.id < b.id ? -1 : 1));

    // 1. Refusé avant, accepté maintenant ; un joueur libre (cette saison) reste refusé.
    let liste = marche();
    const c1 = triables(liste)[0];
    assert.ok(c1, 'un joueur sous contrat ailleurs');
    assert.match(avant(`a2rRefusRecrue(${c1.salary},true)`), /^Hors budget salaires : /, 'ancienne règle : refusé');
    assert.equal(lire(`a2rRefusRecrue(${c1.salary},true)`), '');
    assert.match(lire(`a2rRefusRecrue(${c1.salary})`), /^Hors budget salaires : /, 'pour cette saison : toujours refusé');
    // Un départ seulement possible ne compte pas : une offre reçue ne change rien.
    const p0 = projetee();
    run(`S.economy.offers.push({id:'offre-seule',playerId:club().players.find(p=>p.contractEnd>S.season).id,buyer:S.clubs.find(c=>c.id!==S.club).id,fee:100000,expires:S.economy.week+1})`);
    assert.equal(projetee(), p0, 'offre reçue : rien de libéré');
    run(`S.economy.offers=S.economy.offers.filter(o=>o.id!=='offre-seule')`);

    // 2. Toujours refusé : plus que ce que la saison suivante laisse libre.
    const reste = Math.floor(budget - p0);
    const trop = Math.max(c1.salary, reste + 100);
    let r = acheter(liste, c1, trop);
    assert.equal(r.ok, false); assert.match(r.error, /^Hors budget salaires \S+ : il reste /);

    // 3. Première signature : la masse prévue monte d'autant, celle de la saison en cours ne bouge pas.
    const m0 = actuelle();
    r = acheter(liste, c1); assert.equal(r.ok, true, r.error);
    assert.equal(projetee(), p0 + c1.salary); assert.equal(actuelle(), m0);
    let vue = jeu.call('snapshot').finance.salaryBudget;
    assert.equal(vue.reste, 0, 'cette saison : rien de dépassé');
    assert.equal(vue.suivante.reste, Math.floor(budget - projetee()));
    // 4. Seconde signature : jugée après la première ; ce qui passait seul est refusé.
    liste = marche();
    const c2 = triables(liste)[0];
    poser(`budgetSalairesEtat(true).budget=Math.ceil(budgetSalairesProjetee()+${c2.salary}-1)`);
    liste = marche();
    assert.match(liste.candidates.find(x => x.id === c2.id).reason, /^Hors budget salaires /);
    assert.equal(acheter(liste, c2).ok, false, 'pas deux fois le même argent');
    poser(`budgetSalairesEtat(true).budget=Math.ceil(budgetSalairesProjetee()+${c2.salary})`);
    liste = marche(); r = acheter(liste, c2); assert.equal(r.ok, true, r.error);

    // 5. Prolongation ensuite : le salaire libéré est déjà dépensé, même sans augmentation.
    const p = fins[0], refusP = (w, s = '') => `budgetSalairesRefusProlongation(club().players.find(p=>p.id===${JSON.stringify(p.id)}),${w}${s})`;
    assert.equal(avant(refusP(p.salaire)), '', 'ancienne règle : jamais comparée');
    assert.match(lire(refusP(p.salaire)), /^Hors budget salaires \S+ : /);
    r = jeu.brut('extend_contract', { playerId: p.id, salary: p.salaire, years: 1, confirmed: true });
    assert.equal(r.ok, false); assert.match(r.error, /^Hors budget salaires /);
    // Pile la place : elle passe, avec ce que coûtent le logement et la hausse promise.
    poser(`budgetSalairesEtat(true).budget=Math.max(Math.ceil(budgetMasse(club())),Math.ceil(budgetSalairesProjetee()+${p.salaire}))`);
    const juste = lire('S.budgetSalaires.budget') - Math.ceil(projetee());
    assert.equal(lire(refusP(p.salaire)), '');
    assert.match(lire(`budgetSalairesRefus(${juste},true,{logement:500})`), /^Hors/, 'logement compté');
    assert.match(lire(`budgetSalairesRefus(${juste},true,{hausse:5})`), /^Hors/, 'hausse comptée');

    // 6. Sauvegarde rechargée : mêmes chiffres.
    const photo = () => { const f = jeu.call('snapshot').finance.salaryBudget; return { f, p: projetee(), a: actuelle(), e: lire('S.budgetSalaires'), v: lire('S.venteJoueurs') }; };
    jeu.call('save'); const avantRecharge = photo();
    jeu.fermer(); jeu = ouvrir(options);
    assert.deepEqual(photo(), avantRecharge);

    // 7. 1er juillet : les deux arrivent, la masse payée tient dans le budget et vaut ce qui était prévu.
    preparerFin(jeu, { derniereSemaine: true });
    // Fins de contrat laissées au manager : le directeur sportif ne prolonge personne.
    poser('S.manager.delegation.contracts=false;budgetSalairesEtat(true).budget=Math.max(Math.ceil(budgetSalairesProjetee()),Math.ceil(budgetMasse(club())))');
    const prevue = projetee(), plafond = lire('S.budgetSalaires.budget');
    for (let n = 0; n < 3 && !lire(`club().players.some(p=>p.id===${JSON.stringify(c1.id)})`); n++) semaine();
    assert.ok(lire(`[${JSON.stringify(c1.id)},${JSON.stringify(c2.id)}].every(id=>club().players.some(p=>p.id===id))`), 'arrivés le 1er juillet');
    const restants = lire('club().players.filter(p=>!dsContratsContinue(p)).reduce((n,p)=>n+p.salary,0)');
    assert.equal(Math.round(projetee()), Math.round(prevue), 'la prévision ne bouge pas à l’arrivée');
    assert.equal(Math.round(actuelle() - restants), Math.round(prevue), 'masse payée = masse prévue');
    assert.ok(actuelle() - restants <= plafond, 'sans dépassement');
  } finally { try { jeu.fermer(); } catch {} fs.rmSync(dataDir, { recursive: true, force: true }); }
});

test('Négociation d’un achat : saison jugée, ce qui restera, signature refusée ; vente conclue et prêté rendu déduits', { timeout: 1200000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, budgetSalaires: true });
  const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
  try {
    creer(jeu, 9);
    const { premier, second } = require('./helpers/salaires-saison.cjs').deuxAchats(jeu);
    const dossier = x => jeu.call('snapshot').clubLife.negoDonnant.dossiers[x.cle];
    const saison = lire('libelleSaison(S.season+1)'), a = dossier(premier), b = dossier(second);
    assert.deepEqual([a.salaires.saison, a.salaires.reste >= 0, a.horsSalaires], [saison, true, undefined], JSON.stringify(a.salaires));
    assert.equal(b.salaires.reste < 0, true, JSON.stringify(b.salaires));
    assert.match(b.horsSalaires, new RegExp('^Hors budget salaires ' + saison));
    assert.ok(b.manqueSalaires >= -b.salaires.reste);
    let r = jeu.brut('nego_signer', { cle: second.cle });
    assert.equal(r.ok, false); assert.match(r.error, /Hors budget salaires/);
    const libre = b.salaires.reste;
    r = jeu.brut('nego_signer', { cle: premier.cle }); assert.equal(r.ok, true, r.error);
    const accord = r.model.meta.affaire?.accord ?? jeu.call('snapshot').clubLife.affaires.affaires.find(x => x.id === premier.affaire).accord;
    assert.equal(accord.masseSaison, saison); assert.equal(accord.masseApres, Math.round(lire('budgetSalairesProjetee()')));
    assert.ok(dossier(second).salaires.reste <= libre - premier.salaire, 'le premier est compté dans le second');
    // Vente conclue : son salaire est libéré pour la saison suivante, pas pour celle en cours.
    const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract && p.contractEnd > lire('S.season'));
    const avant = [lire('budgetSalairesProjetee()'), lire('budgetSalairesActuels()')], cout = lire(`(p=>budgetSalairesCout(p.salary,budgetSalairesAvantages(p)))(player(${JSON.stringify(vendu.id)}))`);
    run(`S.economy.offers.push({id:'s-vente',playerId:${JSON.stringify(vendu.id)},buyer:S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id,fee:Math.min(300000,calIndemnite(player(${JSON.stringify(vendu.id)}),1e9)),expires:S.economy.week+1})`);
    r = jeu.brut('sale_answer', { offerId: 's-vente', action: 'accept', confirmed: true }); assert.equal(r.ok, true, r.error);
    assert.deepEqual([lire('budgetSalairesProjetee()'), lire('budgetSalairesActuels()')], [avant[0] - cout, avant[1]]);
    // Joueur emprunté : il repart, son salaire ne compte pas la saison suivante ; prêté par le club : il revient et compte.
    const p1 = lire('budgetSalairesProjetee()'), emprunte = lire(`club().players.find(p=>dsContratsContinue(p)&&!p.espoirLoan&&p.id!==${JSON.stringify(vendu.id)}).id`);
    const w = lire(`player(${JSON.stringify(emprunte)}).salary`);
    run(`globalThis.__prets=S.pretsEntrants;S.pretsEntrants={prets:[{statut:'en-cours',vers:S.club,joueur:${JSON.stringify(emprunte)}}]}`);
    assert.equal(lire('budgetSalairesProjetee()'), p1 - w);
    run('S.pretsEntrants=globalThis.__prets;delete globalThis.__prets');
    assert.equal(lire('budgetSalairesProjetee()'), p1);
  } finally { jeu.fermer(); }
});
