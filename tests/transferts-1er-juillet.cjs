'use strict';
// Mouvements « le 1er juillet » (15/12/2026) : les courriers et les fiches annoncent une arrivée ou un départ au 1er juillet ;
// le mouvement doit avoir lieu CE jour-là (calJuilletObserver, branché après chaque commande qui avance le temps), pas au clic
// « Saison suivante ». Carrière Monde, Castres (club 9). Une partie : achat, vente, prêt de pro, pré-contrat, prolongation décidée
// par le directeur sportif et libre signé sont posés en début de carrière, puis la dernière semaine de la saison (28 juin)
// est jouée jusqu'à la fin (5 juillet), qui franchit le 1er juillet.
// Contrôles : avant le 1er juillet rien ne bouge ; après, chaque joueur est au bon club avec son salaire et son contrat, la masse
// salariale de l'écran Finances suit l'effectif ; la sauvegarde puis le rechargement redonnent le même état ; la bascule
// (« Saison suivante ») n'exécute rien une seconde fois ; une ancienne ligne de journal (sans marque `juillet`) se rejoue comme avant.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const R = require('../native/engine/calendrier-mutations.json');
const { ouvrir, creer, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

const CLUB = 9;
const copie = x => JSON.parse(JSON.stringify(x));

test('Le 1er juillet : achat, vente, prêt, pré-contrat, prolongation et libre signé sont exécutés à la date annoncée', { timeout: 900000 }, () => {
  const reglages = copie(R);
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-'));
  const options = { hebdomadaire: true, testVm: true, dataDir };
  let jeu = ouvrir(options);
  const vm = () => jeu.bridge.vm;
  const lire = s => JSON.parse(vm().run('JSON.stringify(' + s + ')'));
  const run = s => { const r = vm().run(s); jeu.call('save'); return r; };
  const semaine = () => { const m = jeu.regler(jeu.call('snapshot')); return m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round')); };
  try {
    creer(jeu, CLUB);
    run('club().cash=Math.max(club().cash,20e6)');
    run('(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,8e6);})()');
    const saison = lire('S.season');

    // --- Vente : accord conclu et payé, le joueur part le 1er juillet.
    const acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id');
    const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract);
    const montant = Math.min(300000, lire(`calIndemnite(player('${vendu.id}'),1e9)`));
    run(`S.economy.offers.push({id:'juillet-vente',playerId:'${vendu.id}',buyer:${acheteur},fee:${montant},expires:S.economy.week+1});`);
    assert.equal(jeu.brut('sale_answer', { offerId: 'juillet-vente', action: 'accept', confirmed: true }).ok, true);

    // --- Achat à un autre club, arrivée le 1er juillet.
    const marche = () => lire("nativeSystems.domain('interclubMarket').project()");
    let liste = marche();
    const cible = liste.candidates.filter(c => c.available && c.fee <= 600000 && c.contractEnd > saison).sort((a, b) => a.fee - b.fee || (a.id < b.id ? -1 : 1))[0];
    assert.ok(cible, 'joueur sous contrat abordable');
    let r = jeu.brut('interclub_transfer', { playerId: cible.id, sellerId: cible.clubId, fee: cible.fee, salary: cible.salary, sourceSalary: cible.sourceSalary, contractEnd: cible.contractEnd, context: liste.context, confirmed: true });
    assert.equal(r.ok, true, r.error);

    // --- Pré-contrat entrant (joueur en fin de contrat chez un autre club).
    R.preContrats.moisAvantFin = 12;
    liste = marche();
    const pc = liste.candidates.filter(c => c.preContract?.available && c.id !== cible.id).sort((a, b) => a.preContract.premium - b.preContract.premium || (a.id < b.id ? -1 : 1))[0];
    assert.ok(pc, 'pré-contrat possible');
    r = jeu.brut('precontract_offer', { playerId: pc.id, sellerId: pc.clubId, salary: pc.preContract.salary, years: 1, confirmed: true });
    assert.equal(r.ok, true, r.error);

    // --- Prêt d'un joueur du club (Castres, club français) : revient le 1er juillet.
    const feuille = jeu.call('prets_sheet').pretsSheet;
    const choix = [];
    for (const [id, par] of Object.entries(feuille.reponses)) for (const [club, rep] of Object.entries(par)) if (!rep.blocage && rep.temps !== 'appoint' && id !== vendu.id) choix.push({ id, club: Number(club) });
    const prete = choix.find(c => jeu.brut('pret_pro_conclure', { playerId: c.id, club: c.club }).ok);
    assert.ok(prete, 'un prêt de départ');

    // --- Libre signé : arrive tout de suite (aucun mouvement le 1er juillet).
    const libre = jeu.call('snapshot').market.find(p => { const d = jeu.brut('affaire_devis_contrat', { playerId: p.id }); return d.ok && !d.model.meta.devis.refus.length; });
    assert.ok(libre, 'recrue libre du marché');
    const demande = jeu.call('affaire_devis_contrat', { playerId: libre.id }).meta.devis.agent.demande;
    const offre = jeu.call('affaire_contrat', { playerId: libre.id, ...demande }).meta.affaire;
    jeu.call('affaire_signer', { id: offre.id });
    assert.equal(lire(`club().players.some(p=>p.id==='${libre.id}')`), true, 'le libre signé est là tout de suite');

    // Le club est à la veille de la dernière semaine (28 juin) ; l'état est rechargé comme après une sauvegarde.
    preparerFin(jeu, { derniereSemaine: true });
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    jeu.call('snapshot');
    assert.equal(lire('CDWorldCareer.calendarToday(S)'), (2026 + saison) + '-06-28');

    // Prolongation décidée par le directeur sportif (posée à la veille, les contrats du jeu bougent en cours de saison).
    const prolonge = lire(`(()=>{
      const p=club().players.find(q=>q.id!=='${vendu.id}'&&q.id!=='${prete.id}'&&q.contractEnd>S.season&&!dsContratsBureau().decisions.some(x=>x.id===q.id));
      p.contractEnd=S.season+2;
      const e={id:p.id,name:p.name,pos:p.pos,age:p.age,d:'prolonge',raison:'cadre',oldSalary:p.salary,oldEnd:S.season,salary:p.salary+700,end:p.contractEnd,fee:7000,date:calJour(),etat:'actif',final:false};
      dsContratsBureau().decisions.push(e);
      return {id:p.id,ancien:p.salary,nouveau:e.salary};
    })()`);

    jeu.call('save');
    const etat = () => lire(`(()=>{
      const c=club(),at=id=>{const p=c.players.find(q=>q.id===id);return p?{salaire:p.salary,fin:p.contractEnd,saison:p.joinedSeason}:null;};
      const ailleurs=id=>{const k=S.clubs.find(x=>x.players.some(q=>q.id===id));return k?k.id:null;};
      return {jour:CDWorldCareer.calendarToday(S),phase:S.phase,
        vendu:{ici:!!at('${vendu.id}'),chez:ailleurs('${vendu.id}')},
        achete:{ici:at('${cible.id}'),chez:ailleurs('${cible.id}')},
        precontrat:{ici:at('${pc.id}'),chez:ailleurs('${pc.id}')},
        prete:{ici:!!at('${prete.id}'),chez:ailleurs('${prete.id}'),statut:S.pretsPros.prets.find(l=>l.joueur==='${prete.id}').statut},
        prolonge:at('${prolonge.id}'),libre:at('${libre.id}'),
        accords:S.venteJoueurs.accords.length,
        masse:c.players.reduce((n,p)=>n+p.salary,0),
        masseAffichee:S.clubStrategy?null:null};
    })()`);
    const masseEcran = () => { const b = jeu.call('snapshot').clubLife.clubStrategy.finance.budget; return b.masseSalariale; };

    // Avant le 1er juillet : tout est encore à sa place.
    const avant = etat();
    assert.equal(avant.vendu.ici, true, 'vendu encore là le 28 juin');
    assert.equal(avant.achete.ici, null);
    assert.equal(avant.precontrat.ici, null);
    assert.equal(avant.prete.ici, false);
    assert.equal(avant.prete.statut, 'en-cours');
    assert.equal(avant.prolonge.salaire, prolonge.ancien);
    assert.ok(avant.libre);
    assert.equal(avant.accords > 0, true);
    assert.equal(masseEcran(), avant.masse * 52, 'Finances : masse annuelle = effectif du 28 juin');

    // La dernière semaine franchit le 1er juillet (28 juin → 5 juillet).
    semaine();
    const pendant = etat();
    assert.ok(pendant.jour > (2026 + saison) + '-07-01', 'après le 1er juillet : ' + pendant.jour);
    assert.equal(pendant.vendu.ici, false, 'le vendu n’est plus au club le 1er juillet');
    assert.equal(pendant.vendu.chez, acheteur);
    assert.ok(pendant.achete.ici, 'l’acheté est arrivé');
    assert.equal(pendant.achete.ici.saison, saison + 1);
    assert.equal(pendant.achete.ici.fin, cible.contractEnd);
    assert.equal(pendant.achete.chez, CLUB);
    assert.ok(pendant.precontrat.ici, 'le pré-contrat est arrivé');
    assert.equal(pendant.precontrat.ici.saison, saison + 1);
    assert.equal(pendant.prete.ici, true, 'le prêté est revenu');
    assert.equal(pendant.prete.statut, 'termine');
    assert.equal(pendant.prolonge.salaire, prolonge.nouveau, 'nouveau salaire de la prolongation');
    assert.ok(pendant.libre, 'le libre signé est toujours là');
    assert.equal(pendant.accords, 0, 'plus aucun accord en attente');
    assert.equal(masseEcran(), pendant.masse * 52, 'Finances : masse annuelle = effectif après le 1er juillet');
    assert.notEqual(pendant.masse, avant.masse);
    const marque = lire('S.calendrierMutations.juillet');
    assert.equal(marque.saison, saison);
    assert.ok(marque.arrivees.includes(cible.id) && marque.arrivees.includes(pc.id) && marque.departs.includes(vendu.id));
    const caisse = lire('club().cash');

    // Sauvegarde puis rechargement : même état.
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    jeu.call('snapshot');
    assert.deepEqual(etat(), pendant, 'état identique après rechargement');
    assert.equal(masseEcran(), pendant.masse * 52);

    // La bascule ne rejoue rien : aucune seconde exécution, aucun argent de plus.
    const avantBascule = lire('({cash:club().cash,n:club().players.length,ids:club().players.map(p=>p.id).sort()})');
    vm().run('settleContracts()');
    const apresBascule = lire('({n:club().players.length,ids:club().players.map(p=>p.id).sort()})');
    for (const id of [cible.id, pc.id, libre.id, prolonge.id]) assert.ok(apresBascule.ids.includes(id), 'toujours là à la bascule : ' + id);
    assert.ok(!apresBascule.ids.includes(vendu.id));
    assert.ok(Math.abs(apresBascule.n - avantBascule.n) <= 12, 'les fins de contrat seules partent à la bascule');
    assert.equal(lire('S.ledger.filter(l=>l.label&&String(l.label).startsWith("Indemnité rendue")).length'), 0);
    assert.equal(caisse, avantBascule.cash);
  } finally {
    for (const k of Object.keys(reglages)) R[k] = copie(reglages[k]);
    try { jeu.fermer(); } catch (e) { /* déjà fermé */ }
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Ancien journal et ancienne sauvegarde : une ligne sans la marque `juillet` se rejoue comme avant, le rattrapage vient ensuite', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' });
  try {
    creer(jeu, CLUB);
    const vm = jeu.bridge.vm;
    const lire = s => JSON.parse(vm.run('JSON.stringify(' + s + ')'));
    const semaine = () => { const m = jeu.regler(jeu.call('snapshot')); return m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round')); };
    vm.run('club().cash=Math.max(club().cash,20e6)');
    const acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id');
    const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract);
    const montant = Math.min(300000, lire(`calIndemnite(player('${vendu.id}'),1e9)`));
    vm.run(`S.economy.offers.push({id:'juillet-vente',playerId:'${vendu.id}',buyer:${acheteur},fee:${montant},expires:S.economy.week+1});`);
    assert.equal(jeu.brut('sale_answer', { offerId: 'juillet-vente', action: 'accept', confirmed: true }).ok, true);
    preparerFin(jeu, { derniereSemaine: true });
    jeu.call('save');
    // Rejeu d'une ligne d'avant le correctif : le 1er juillet passe sans rien déplacer.
    vm.run('globalThis.nativeAncienJuillet = true');
    semaine();
    vm.run('delete globalThis.nativeAncienJuillet');
    assert.ok(lire('CDWorldCareer.calendarToday(S)') > (2026 + lire('S.season')) + '-07-01');
    assert.equal(lire(`club().players.some(p=>p.id==='${vendu.id}')`), true, 'ancien rejeu : encore là après le 1er juillet');
    const journal = fs.readFileSync(path.join(jeu.call('snapshot').meta.dataDir, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(JSON.parse);
    const avance = journal.filter(l => l.c === 'finish_round' || l.c === 'begin_match');
    assert.ok(avance.length > 0 && avance.every(l => l.juillet === true), 'marque `juillet` écrite sur les lignes qui avancent le temps');
    // Ancienne sauvegarde faite entre le 1er juillet et la bascule : la première avance du nouveau moteur rattrape.
    assert.equal(vm.run('calJuilletObserver()'), true, 'rattrapage');
    assert.equal(lire(`club().players.some(p=>p.id==='${vendu.id}')`), false);
    assert.equal(vm.run('calJuilletObserver()'), false, 'une seule fois');
  } finally { jeu.fermer(); }
});
