'use strict';
// Salaire maximum proposable selon le club (décision de Léo, 08/12/2026), carrière Monde, vitesse max :
//  - un palier pour chaque championnat sans plafond salarial, aucun pour les championnats plafonnés ;
//  - à la création, aucun joueur sous contrat n'est payé ni ne demande au-dessus du palier de son club ;
//  - prolongation, joueur libre, affaire, surenchère, achat direct et pré-contrat refusent un salaire au-dessus ;
//  - un joueur qui demande plus que le palier reste proposable ; un championnat plafonné ne change pas ;
//  - marque de journal `vSalaireMax` : une ligne sans marque se rejoue avec la borne de 100 000 €.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('../native/engine/league-economy.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const CHAMP = 102, ELITE = 0, PALIER = 4500;
const REFUS = /^Salaire maximum du club : .+ par semaine\.$/;
const lecteur = jeu => s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));

test('Paliers : les championnats sans plafond seulement, par pays quand le championnat en réunit plusieurs', () => {
  for (const [nom, regle] of Object.entries(E.CHAMPIONNATS)) {
    assert.equal(nom in E.SALAIRE_MAX, regle.plafond === null, nom);
    const palier = E.salaireMaxPalier(nom);
    if (regle.plafond !== null) assert.equal(palier, null, nom);
    else assert.ok(palier >= 1000 && palier < 100000, nom);
  }
  assert.deepEqual([[40, 'IE'], [42, 'GB'], [44, 'GB'], [46, 'GB'], [50, 'IT'], [52, 'ZA']].map(([id, pays]) => E.salaireMaxPalier('urc', pays, id)),
    [13500, 13500, 10000, 7000, 7000, 18000]);
});

test('Championnat sans plafond : borne selon le club sur toutes les propositions, jamais sous la demande', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  try {
    let model = M.creer(jeu, CHAMP);
    const lire = lecteur(jeu), run = s => jeu.bridge.vm.run(s);
    const refus = (commande, charge) => { const r = jeu.brut(commande, charge); assert.equal(r.ok, false, commande + ' accepté'); return r.error; };

    // Données de départ : aucun joueur sous contrat au-dessus du palier de son club (sinon prolongations bridées).
    const dessus = lire(`(()=>{const moi=S.club,out=[];try{for(const c of S.clubs){const pays=CDWorldCareer.edition(S).registry.clubs.find(x=>x.id===c.id)?.country??null;
      const palier=nativeLeagueEconomy.salaireMaxPalier(budgetLigue(c.id),pays,c.id);if(palier===null)continue;S.club=c.id;
      for(const p of c.players){const d=Math.max(p.salary,askingWage(JSON.parse(JSON.stringify(p)),'renew'));if(d>palier)out.push([c.id,p.id,d,palier]);}}}finally{S.club=moi;}return out;})()`);
    assert.deepEqual(dessus, []);

    run('club().cash=5e7;(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,2e7);})()');
    model = jeu.call('save');

    // Prolongation : fiche et commande.
    const pro = model.squad.find(p => p.renewal.available && p.renewal.salary * 1.5 < PALIER);
    assert.ok(pro, 'un contrat à prolonger');
    assert.equal(pro.renewal.salaryMax, PALIER);
    const prolonger = salary => ({ playerId: pro.id, salary, years: pro.renewal.minYears, confirmed: true });
    for (const salary of [PALIER + 1, 100000]) assert.match(refus('extend_contract', prolonger(salary)), REFUS);
    assert.equal(jeu.call('extend_contract', prolonger(PALIER)).meta.negotiation.status, 'signed');

    // Joueur libre : marché, devis, proposition directe et affaire.
    const libre = model.market.find(p => p.available && p.salary * 1.5 < PALIER);
    assert.ok(libre, 'un joueur libre');
    assert.equal(libre.salaryMax, PALIER);
    assert.match(refus('recruit', { playerId: libre.id, salary: PALIER + 1, years: 1, confirmed: true }), REFUS);
    const devis = jeu.call('affaire_devis_contrat', { playerId: libre.id, salaire: PALIER }).meta.devis;
    assert.equal(devis.salaireMax, PALIER);
    assert.equal(devis.salaireLibre.bornes.max, PALIER);
    assert.match(refus('affaire_contrat', { playerId: libre.id, salaire: PALIER + 100, saisons: 1 }), REFUS);

    // Joueur sous contrat ailleurs : achat direct, puis affaire et surenchère.
    const marche = jeu.call('snapshot').clubLife.interclubMarket;
    const cible = marche.candidates.find(c => c.available && !c.clauseRequise && c.salary * 1.5 < PALIER);
    assert.ok(cible, 'un joueur à acheter');
    const offre = salary => ({ playerId: cible.id, sellerId: cible.clubId, fee: Math.ceil(cible.fee * 1.1 / 1000) * 1000, salary, sourceSalary: cible.sourceSalary, contractEnd: cible.contractEnd, context: marche.context });
    const devisDirect = jeu.call('interclub_negotiate', offre(PALIER + 1)).meta.interclubNegotiation;
    assert.equal(devisDirect.humanReady, false);
    assert.match(devisDirect.humanReason, REFUS);
    assert.match(refus('interclub_transfer', { ...offre(PALIER + 1), confirmed: true }), REFUS);

    const args = { playerId: cible.id, sellerId: cible.clubId };
    run(`nativeSystems.domain('affairesTransferts')`);
    jeu.call('affaire_devis', args);
    const affaire = jeu.call('affaire_offre', { ...args, fee: Math.ceil(cible.fee * 1.1 / 10000) * 10000 }).meta.affaire;
    if (affaire.etape === 3) {
      const d = jeu.call('affaire_devis_contrat', { id: affaire.id }).meta.devis;
      assert.equal(d.salaireMax, PALIER);
      assert.match(refus('affaire_contrat', { id: affaire.id, salaire: PALIER + 100, saisons: 1 }), REFUS);
      // Rival en lice au maximum du club : la surenchère ne passe pas au-dessus.
      run(`S.affairesTransferts.affaires[${JSON.stringify(affaire.id)}].rival={clubId:103,nom:'Rival',etape:'contrat',statut:'en_lice',notre:${PALIER},saisons:1,offre:${PALIER * 2},transfert:{fee:1,salary:${PALIER * 2}}}`);
      assert.equal(refus('affaire_surencherir', { id: affaire.id, palier: 'fort' }), 'Salaire maximum du club atteint.');
    } else assert.fail('le vendeur devait accepter 110 % de sa demande');

    // Pré-contrat (fenêtre ouverte pour l'essai).
    const fin = jeu.call('snapshot').clubLife.interclubMarket.candidates.find(c => c.contractEnd === 1 && c.preContract);
    assert.ok(fin, 'un joueur en fin de contrat');
    run('var rl27Raison=calRaisonPreContrat;calRaisonPreContrat=()=>""');
    try {
      const pre = lire(`calPreContratDevis(S.clubs[${fin.clubId}],S.clubs[${fin.clubId}].players.find(p=>p.id===${JSON.stringify(fin.id)}))`);
      assert.ok(pre.available, pre.reason);
      assert.ok(pre.salaryMax >= Math.max(PALIER, pre.salary));
      assert.match(refus('precontract_offer', { playerId: fin.id, sellerId: fin.clubId, salary: pre.salaryMax + 1, years: 1, confirmed: true }), REFUS);
    } finally { run('calRaisonPreContrat=rl27Raison'); }

    // Un joueur déjà payé au-dessus du palier reste prolongeable, avec une marge.
    const cher = jeu.call('snapshot').squad.find(p => p.id !== pro.id && p.renewal.available);
    assert.ok(cher, 'un second contrat à prolonger');
    run(`club().players.find(p=>p.id===${JSON.stringify(cher.id)}).salary=8000`);
    const fiche = jeu.call('save').squad.find(p => p.id === cher.id).renewal;
    assert.ok(fiche.salaryMax >= 12000 && fiche.salaryMax >= fiche.salary, JSON.stringify([fiche.salary, fiche.salaryMax]));
    assert.match(refus('extend_contract', { playerId: cher.id, salary: fiche.salaryMax + 1, years: fiche.minYears, confirmed: true }), REFUS);
    assert.equal(jeu.call('extend_contract', { playerId: cher.id, salary: fiche.salaryMax, years: fiche.minYears, confirmed: true }).meta.negotiation.status, 'signed');
  } finally { jeu.fermer(); }
});

test('Championnat plafonné : rien ne change', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  try {
    const model = M.creer(jeu, ELITE);
    assert.ok(model.squad.every(p => p.renewal.salaryMax === undefined));
    assert.ok(model.market.every(p => p.salaryMax === undefined));
    const libre = model.market.find(p => p.available);
    const devis = jeu.call('affaire_devis_contrat', { playerId: libre.id, salaire: 90000 }).meta.devis;
    assert.equal(devis.salaireMax, undefined);
    assert.equal(devis.salaireLibre.bornes.max, 100000);
  } finally { jeu.fermer(); }
});

test('Journal sans marque vSalaireMax : rejoué avec la borne de 100 000 €, laissé sans marque', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaire-max-journal-'));
  const options = { testVm: true, hebdomadaire: true, journal: true, deferredCommits: true, savePolicy: 'mois' };
  const dataDir = path.join(racine, 'jeu'), dir = path.join(dataDir, 'PrototypeGodot');
  const jeu = M.ouvrir({ ...options, dataDir });
  try {
    const model = M.creer(jeu, CHAMP);
    jeu.bridge.vm.run('club().cash=5e7');
    jeu.call('save');
    const pro = model.squad.find(p => p.renewal.available);
    // Partie de main : même moteur, règle de main posée comme le rejeu d'une ligne sans marque.
    jeu.bridge.vm.run('globalThis.nativeReglesSalaireMaxJournal=0');
    try {
      assert.equal(jeu.call('extend_contract', { playerId: pro.id, salary: 100000, years: pro.renewal.minYears, confirmed: true }).meta.negotiation.status, 'signed');
    } finally { jeu.bridge.vm.run('delete globalThis.nativeReglesSalaireMaxJournal'); }
    const lignes = fs.readFileSync(path.join(dir, FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l));
    const actions = lignes.filter(l => l.c);
    assert.deepEqual(actions.map(l => l.c), ['extend_contract']);
    assert.equal(actions[0].vSalaireMax, 1, 'les nouvelles lignes portent vSalaireMax 1');
    const copier = (nom, ligne) => {
      const d = path.join(racine, nom, 'PrototypeGodot');
      fs.mkdirSync(d, { recursive: true });
      fs.copyFileSync(path.join(dir, 'donnees.json'), path.join(d, 'donnees.json'));
      fs.writeFileSync(path.join(d, FILE), lignes.map(l => JSON.stringify(l.c ? ligne(l) : l)).join('\n') + '\n');
      return path.join(racine, nom);
    };
    const salaire = `club().players.find(p=>p.id===${JSON.stringify(pro.id)}).salary`;
    const rejouer = (nom, ligne, attendu) => {
      const profil = copier(nom, ligne), reprise = M.ouvrir({ ...options, dataDir: profil });
      try {
        const notice = reprise.call('snapshot').meta.autosave.notice;
        assert.deepEqual([notice.replayed, notice.total], [attendu, 1], notice.text);
        return { reprise: lecteur(reprise)(salaire), profil };
      } finally { reprise.fermer(); }
    };
    const main = rejouer('main', l => { const { vSalaireMax, ...reste } = l; return reste; }, 1);
    assert.equal(main.reprise, 100000);
    const reecrit = fs.readFileSync(path.join(main.profil, 'PrototypeGodot', FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
    assert.ok(reecrit.every(l => !Object.hasOwn(l, 'vSalaireMax')), 'ligne de main laissée sans marque');
    // La même ligne marquée est refusée par la règle neuve.
    assert.notEqual(rejouer('marque', l => l, 0).reprise, 100000);
  } finally { jeu.fermer(); fs.rmSync(racine, { recursive: true, force: true }); }
});
