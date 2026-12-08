'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Devis Monde : le cran de prime est chiffré, évalué et contrôlé pour chaque durée', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const { playerId, primeBase, crans, disponible } = JSON.parse(vm.run(`JSON.stringify((() => {
      const p = S.market.find(p => p.age <= 28 && careerContractYears(p) >= 3);
      const demander = askingWage;
      askingWage = (joueur, kind) => joueur.id === p.id && kind === 'recruit' ? 10000 : demander(joueur, kind);
      const { primeBase, crans } = clausesOffre(p, 'recruit');
      club().cash = 30e6;
      Object.assign(S.budgetTransferts, { enveloppe: primeBase + 70000, depense: 0, report: 0, rallonge: 0, reconstitue: 0 });
      return { playerId: p.id, primeBase, crans, disponible: budgetTransfertsVue().disponible };
    })())`));
    jeu.call('save');
    assert.equal(disponible, primeBase + 70000);
    assert.deepEqual([1, 2, 3].map(duree => crans[duree][1]), [26000, 52000, 78000]);
    const prime = duree => primeBase + crans[duree][1];
    const devisAuPrix = duree => jeu.call('affaire_devis_contrat', { playerId, prime: prime(duree) }).meta.devis;
    const references = [1, 2, 3].map(devisAuPrix);
    const choix = jeu.brut('affaire_devis_contrat', { playerId, cran: 1 });
    // L'écran d'origine utilisait le devis au prix de trois ans pour ouvrir toutes ses cases.
    const devis = choix.ok ? choix.model.meta.devis : references[2];
    const salaire = devis.paliers.findLast(p => !p.a2r).salaire;
    const tropCher = jeu.brut('affaire_contrat', { playerId, salaire, saisons: 3, prime: prime(3) });
    assert.equal(tropCher.ok, false);
    assert.match(tropCher.error, /budget de transferts/i);
    const court = jeu.call('affaire_contrat', { playerId, salaire, saisons: 1, prime: prime(1) });
    assert.equal(court.meta.affaire.propositions.n, 1);

    assert.deepEqual(devis.refus, [], 'la grille doit laisser proposer le contrat d’un an finançable');
    assert.equal(choix.ok, true, choix.error);
    assert.notDeepEqual(references[0].paliers.map(p => p.accueil[1]), references[2].paliers.map(p => p.accueil[1]),
      'la prime de trois ans fausserait effectivement l’accueil estimé pour un an');
    for (const [i, reference] of references.entries()) {
      const duree = i + 1;
      assert.equal(devis.durees[duree].prime, prime(duree));
      assert.deepEqual(devis.durees[duree].refus, reference.refus);
      assert.deepEqual(devis.paliers.map(p => p.accueil[duree]), reference.paliers.map(p => p.accueil[duree]));
    }
  } finally { jeu.fermer(); }
});

// Écran « Contrat avec l'agent » à montants libres (07/12/2026) : salaire libre évalué par le moteur exactement comme les
// paliers (même estimation, même bruit, mêmes options), prime et clause libres envoyées au moteur, bornes refusées,
// devis identique après sauvegarde et rechargement, signature avec les montants libres.
test('Devis Monde : salaire libre évalué comme les paliers, prime et clause libres, rechargement puis signature', { timeout: 600000 }, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-devis-libre-'));
  const options = { hebdomadaire: true, testVm: true };
  let jeu = ouvrir({ ...options, dataDir });
  const lire = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
  const ACCUEIL = ['bon', 'incertain', 'mal'];
  try {
    const model = creer(jeu);
    jeu.bridge.vm.run('club().cash=3e7;(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,8e6);})()');
    jeu.call('save');
    const cible = model.market.filter(p => p.available && p.offre && p.maxYears >= 2).sort((a, b) => b.salary - a.salary || (a.id < b.id ? -1 : 1))[0];
    assert.ok(cible, 'un joueur libre');
    const playerId = cible.id, { primeBornes: pb, clauseBornes: cb } = cible.offre;
    const plancher = lire(`typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000`);
    const devis = charge => jeu.call('affaire_devis_contrat', { playerId, ...charge }).meta.devis;
    const refus = (commande, charge) => { const r = jeu.brut(commande, { playerId, ...charge }); assert.equal(r.ok, false, JSON.stringify(charge)); return r.error; };
    // Sans option puis avec prime libre (hors crans), clause libre et rôle : chaque palier repris en salaire libre donne
    // exactement son accueil, et le reste du devis est inchangé (ajout seulement).
    const prime = pb.min + 3000, clauseMontant = cb.min + 10000;
    assert.ok(pb.max >= 3000 && clauseMontant <= cb.max, 'bornes assez larges');
    for (const charge of [{}, { prime, clauseMontant }, { cran: 1, clauseMontant: cb.max }, { role: 'rotation', prime: pb.max }]) {
      const ref = devis(charge);
      assert.equal(ref.salaireLibre, undefined, 'sans salaire : aucune clé de plus');
      assert.equal(lire('S.affairesTransferts===undefined'), true, 'un devis n’écrit rien');
      // Maximum du club (championnat sans plafond) : sous 100 000 € et au-dessus de chaque palier proposé.
      assert.ok(ref.salaireMax < 100000 && ref.paliers.every(p => p.salaire <= ref.salaireMax), 'paliers sous le maximum du club : ' + ref.salaireMax);
      for (const p of ref.paliers) {
        const { salaireLibre, ...reste } = devis({ ...charge, salaire: p.salaire });
        assert.deepEqual(reste, ref, 'devis identique hors salaireLibre');
        assert.deepEqual(salaireLibre, { ...p, bornes: { min: plancher, max: ref.salaireMax, pas: 100 } }, JSON.stringify(charge) + ' · ' + p.salaire);
      }
      // Entre deux paliers : accueil défini pour chaque durée, jamais meilleur que le palier au-dessus ni pire que celui d'en dessous.
      const [a, b] = ref.paliers, w = Math.round((a.salaire + b.salaire) / 200) * 100, entre = devis({ ...charge, salaire: w }).salaireLibre;
      for (const y of ref.saisons) {
        assert.ok(ACCUEIL.includes(entre.accueil[y]));
        assert.ok(ACCUEIL.indexOf(entre.accueil[y]) <= ACCUEIL.indexOf(a.accueil[y]) && ACCUEIL.indexOf(entre.accueil[y]) >= ACCUEIL.indexOf(b.accueil[y]), y + ' : ' + w);
      }
    }
    // Saisies invalides refusées.
    for (const salaire of [plancher - 1, 100001, 5000.5, '5000']) assert.equal(refus('affaire_devis_contrat', { salaire }), 'Affaires de transfert : salaire invalide');
    assert.match(refus('affaire_devis_contrat', { prime: pb.min - 1000 }), /^Prime invalide : au moins/);
    assert.match(refus('affaire_devis_contrat', { prime: pb.min + 500 }), /^Prime invalide : au plus/);
    assert.match(refus('affaire_devis_contrat', { prime: pb.max + 1000 }), /^Prime invalide : au plus/);
    assert.equal(refus('affaire_devis_contrat', { clauseMontant: cb.max + 10000 }), `Clause invalide : de ${cb.min} à ${cb.max} €, par 10000 €.`);
    assert.equal(refus('affaire_devis_contrat', { clause: 'haute', clauseMontant: cb.min }), 'Affaires de transfert : clause invalide : un niveau ou un montant, pas les deux');
    assert.match(refus('affaire_contrat', { salaire: 5000, saisons: 1, prime: pb.min + 500 }), /^Prime invalide/);
    // Sauvegarde puis rechargement : même devis.
    const charge = { prime, clauseMontant }, avant = devis({ ...charge, salaire: cible.salary });
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir });
    assert.deepEqual(devis({ ...charge, salaire: cible.salary }), avant, 'même devis après rechargement');
    // Envoi réel : la demande de l'agent avec ces options, accord, signature avec la prime et la clause libres.
    const demande = avant.agent.demande;
    const a = jeu.call('affaire_contrat', { playerId, salaire: demande.salaire, saisons: demande.saisons, ...charge }).meta.affaire;
    assert.equal(a.etape, 4, JSON.stringify(a.echanges));
    assert.equal(a.accord.indemnite, prime);
    const signe = jeu.call('affaire_signer', { id: a.id });
    assert.equal(signe.meta.negotiation.status, 'signed', JSON.stringify(signe.meta.negotiation));
    assert.equal(signe.meta.negotiation.fee, prime);
    assert.equal(signe.meta.negotiation.clauseMontant, clauseMontant);
    const joueur = lire(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(playerId)})`);
    assert.equal(joueur.clauseLiberatoire.montant, clauseMontant);
    assert.equal(joueur.clauseLiberatoire.niveau, 'basse', 'repère le plus proche du plancher');
    assert.equal(lire('(validateCareer(S),true)'), true);
  } finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});

// Correctifs du 07/12/2026 (PR #1640) : la demande affichée pour une durée (devis `demandes`) est jamais sous le minimum de
// l'agent pour cette durée, l'offrir conclut l'accord ; une clause libre acceptée reste telle quelle à la signature même si
// la valeur du joueur (donc les bornes de la clause) a bougé depuis l'accord, comme la prime convenue.
test('Devis Monde : la demande de chaque durée conclut, clause acceptée gardée à la signature', { timeout: 600000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const lire = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
  try {
    const model = creer(jeu);
    jeu.bridge.vm.run('club().cash=3e7;(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,8e6);})()');
    jeu.call('save');
    const pistes = model.market.filter(p => p.available && p.offre && p.offre.clauseBornes && p.maxYears >= 3).sort((a, b) => b.salary - a.salary || (a.id < b.id ? -1 : 1));
    assert.ok(pistes.length >= 2, 'deux joueurs libres avec clause permise');
    // Demandes par durée : jamais sous le minimum de l'agent pour la durée, égale à la demande pour la durée voulue.
    for (const p of pistes.slice(0, 2)) {
      const d = jeu.call('affaire_devis_contrat', { playerId: p.id }).meta.devis;
      assert.deepEqual(Object.keys(d.demandes).map(Number), d.saisons, 'une demande par durée possible');
      assert.equal(d.demandes[d.agent.demande.saisons], d.agent.demande.salaire, 'durée voulue : la demande annoncée');
      for (const y of d.saisons) {
        const min = lire(`reservationWage(S.market.find(x=>x.id===${JSON.stringify(p.id)}),'recruit',${y})`);
        assert.ok(d.demandes[y] >= min, `durée ${y} : demande ${d.demandes[y]} sous le minimum ${min}`);
      }
    }
    // Offrir la demande d'une durée qui n'est pas la voulue, avec une clause libre : accord au premier envoi.
    const cible = pistes[0], clauseMontant = cible.offre.clauseBornes.min;
    const devis = jeu.call('affaire_devis_contrat', { playerId: cible.id, clauseMontant }).meta.devis;
    const autre = devis.saisons.find(y => y !== devis.agent.demande.saisons);
    const accord = jeu.call('affaire_contrat', { playerId: cible.id, salaire: devis.demandes[autre], saisons: autre, clauseMontant }).meta.affaire;
    assert.equal(accord.etape, 4, 'la demande affichée pour ' + autre + ' saison(s) conclut : ' + JSON.stringify(accord.echanges.at(-1)));
    // La valeur du joueur triple avant la signature : le montant convenu sort des nouvelles bornes, il est gardé tel quel.
    jeu.bridge.vm.run(`(()=>{const v=transferValue,id=${JSON.stringify(cible.id)};transferValue=function(p){const x=v.apply(this,arguments);return p&&p.id===id?x*3:x;};Object.assign(transferValue,v);})()`);
    const bornes = lire(`clausesOffre(S.market.find(x=>x.id===${JSON.stringify(cible.id)}),'recruit').clauseBornes`);
    assert.ok(bornes.min > clauseMontant, 'montant convenu hors des nouvelles bornes');
    const signe = jeu.brut('affaire_signer', { id: accord.id });
    assert.equal(signe.ok, true, signe.error);
    const joueur = lire(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(cible.id)})`);
    assert.equal(joueur.clauseLiberatoire.montant, clauseMontant, 'clause convenue gardée');
    assert.equal(joueur.salary, devis.demandes[autre]);
    assert.equal(lire('(validateCareer(S),true)'), true);
  } finally { jeu.fermer(); }
});
