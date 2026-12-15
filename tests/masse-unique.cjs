'use strict';
// Une seule masse salariale (recette libres et finances, 15/12/2026) : tout écran qui affiche la masse du club joué
// affiche la valeur que le moteur recalcule (budgetMasse), au moment même du changement d'effectif et après rechargement.
// Carrière Monde ; Castres (club 9) et le club d'Élite 7 pour les prêts de pros.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const OPTIONS = { testVm: true, hebdomadaire: true };
const lire = (jeu, s) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
const arrondi = x => Math.round(x / 100) * 100;
const recalcule = jeu => lire(jeu, '({hebdo:budgetMasse(club()),hors:typeof jokerMedicalHorsPlafondHebdo==="function"?jokerMedicalHorsPlafondHebdo(S.club):0})');

// Ce que chaque écran lit dans le modèle (Finances, salaires de la semaine, masse des contrats) contre le recalcul du moteur.
function verifie(jeu, etiquette) {
  const m = jeu.call('snapshot'), budget = m.clubLife.clubStrategy.finance.budget, r = recalcule(jeu);
  assert.equal(budget.masseSalariale, r.hebdo * 52, etiquette + ' : masse annuelle de Finances');
  assert.equal(budget.margePlafond, arrondi(budget.plafondSalarial - (r.hebdo - r.hors) * 52), etiquette + ' : marge sous le plafond');
  assert.equal(m.finance.wage, r.hebdo, etiquette + ' : salaires de la semaine (finance.wage)');
  assert.equal(m.figures.payroll.joueursHebdo, r.hebdo, etiquette + ' : masse des contrats (figures.payroll)');
}
const recrue = (jeu, sauf = []) => {
  const c = jeu.call('snapshot').market.find(p => { if (sauf.includes(p.id)) return false; const r = jeu.brut('affaire_devis_contrat', { playerId: p.id }); return r.ok && !r.model.meta.devis.refus.length; });
  assert.ok(c, 'recrue libre du marché');
  return c;
};
function signer(jeu) {
  const c = recrue(jeu);
  const demande = jeu.call('affaire_devis_contrat', { playerId: c.id }).meta.devis.agent.demande;
  const offre = jeu.call('affaire_contrat', { playerId: c.id, ...demande }).meta.affaire;
  return { affaire: jeu.call('affaire_signer', { id: offre.id }).meta.affaire, salaire: demande.salaire, id: c.id };
}
const entree = (jeu, id, salaire) => jeu.bridge.vm.run(`{const j=S.clubs[S.club].players.find(p=>p.id!==${JSON.stringify(id)});j.salary+=${salaire};}`);

test('Avantage de logement : Finances, salaires de la semaine et devis comptent la même masse', () => {
  const jeu = ouvrir(OPTIONS);
  try {
    creer(jeu, 9);
    jeu.bridge.vm.run('{const p=club().players[0];p.avantagesContrat={club:S.club,fin:p.contractEnd,saison:S.season,logement:500};}');
    assert.equal(jeu.bridge.vm.run('negoAvantagesHebdo(club())'), 500, 'le logement posé est valide et compté');
    verifie(jeu, 'avec logement');
    assert.equal(recalcule(jeu).hebdo - jeu.bridge.vm.run('club().players.reduce((n,p)=>n+p.salary,0)'), 500, 'la masse des contrats contient le logement');
    const c = recrue(jeu);
    const devis = jeu.call('affaire_devis_contrat', { playerId: c.id }).meta.devis;
    assert.equal(devis.masse.actuelle, recalcule(jeu).hebdo, 'masse actuelle du devis');
    assert.ok(devis.paliers.every(p => p.masseApres === recalcule(jeu).hebdo + p.salaire), 'masse après chaque palier');
  } finally { jeu.fermer(); }
});

test('Masse de la saison suivante (directeur sportif) : le logement des joueurs qui continuent y est compté', () => {
  const jeu = ouvrir(OPTIONS);
  try {
    creer(jeu, 9);
    const suivante = () => jeu.bridge.vm.run('dsContratsMasseSuivante(club().players.filter(dsContratsContinue))');
    const avant = suivante();
    jeu.bridge.vm.run('{const p=club().players.find(dsContratsContinue);p.avantagesContrat={club:S.club,fin:p.contractEnd,saison:S.season,logement:700};}');
    assert.equal(suivante() - avant, 700, 'le logement entre dans la masse suivante');
  } finally { jeu.fermer(); }
});

test('Prêt sortant accepté, entrée d’effectif, salaires relevés : Finances suit tout de suite', () => {
  const jeu = ouvrir({ ...OPTIONS, pretsPros: true });
  try {
    creer(jeu, 7);
    verifie(jeu, 'départ');
    const ids = lire(jeu, 'S.clubs[S.club].players.filter(p=>!S.lineup.includes(p.id)&&!S.reserves.includes(p.id)&&!p.injury&&p.contractEnd>=S.season).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,6).map(p=>p.id)');
    for (const id of ids) jeu.call('pret_pro_lister', { playerId: id, oui: true });
    const acceptables = "S.pretsPros.offres.filter(o=>o.statut==='ouverte'&&nativeSystems.domain('pretsPros').reponseJoueur(S,S.clubs[S.club].players.find(p=>p.id===o.joueur),o)===null)";
    let offres = [];
    for (let w = 0; w < 8 && !offres.length; w++) { jeu.regler(jeu.call('finish_round')); offres = lire(jeu, acceptables); }
    assert.ok(offres.length > 0, 'au moins une offre acceptable en huit semaines');
    const o = offres[0];
    jeu.call('pret_pro_accepter', { offreId: o.id, partPreteur: 100 - o.partAccueil, rappel: false, rappelDoublons: false });
    verifie(jeu, 'après le prêt sortant');
    entree(jeu, 'promo-essai', 900);
    verifie(jeu, 'après une entrée d’effectif (promotion du centre, pré-contrat)');
    jeu.bridge.vm.run('{for(const p of S.clubs[S.club].players.slice(0,3))p.salary+=300;}');
    verifie(jeu, 'après des salaires relevés (directeur sportif)');
  } finally { jeu.fermer(); }
});

test('Accord conclu : la masse affichée suit l’effectif et compte les accords signés du 1er juillet', () => {
  const jeu = ouvrir(OPTIONS);
  try {
    creer(jeu, 9);
    const premier = signer(jeu);
    const affaire = () => jeu.call('snapshot').clubLife.affairesTransferts.affaires.find(x => x.id === premier.affaire.id);
    assert.equal(affaire().accord.masseApres, lire(jeu, 'masseEngagee()'), 'à la signature');
    entree(jeu, 'deuxieme-essai', 777);
    assert.equal(affaire().accord.masseApres, lire(jeu, 'masseEngagee()'), 'accord conclu : masse du moment, pas celle de la signature');
    // Accord déjà signé pour le 1er juillet : compté dans la masse engagée, donc dans la comparaison au plafond.
    const avant = (jeu.call('save'), jeu.call('snapshot'), lire(jeu, 'masseEngagee()'));
    jeu.bridge.vm.run(`{const v=venteEtat(true);v.accords.push({id:'essai-juillet',playerId:'arrivee-essai',joueur:'Arrivée essai',clubId:S.club,sens:'achat',seller:0,salary:1234,fee:1000,bascule:true,date:'2027-07-01',statut:'accepte'});}`);
    jeu.call('save');
    assert.equal((jeu.call('snapshot'), lire(jeu, 'masseEngagee()')), avant + 1234, 'arrivée du 1er juillet comptée');
    const c = recrue(jeu, [premier.id]), devis = jeu.call('affaire_devis_contrat', { playerId: c.id }).meta.devis;
    assert.deepEqual(devis.paliers.map(p => p.masseApres - p.salaire), devis.paliers.map(() => avant + 1234), 'masse après du devis = masse engagée + salaire');
    assert.equal(devis.masse.actuelle, recalcule(jeu).hebdo, 'masse actuelle du devis = masse des contrats');
  } finally { jeu.fermer(); }
});

test('Masse identique après sauvegarde et rechargement', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-masse-unique-'));
  let jeu = ouvrir({ ...OPTIONS, dataDir });
  try {
    creer(jeu, 9);
    signer(jeu);
    entree(jeu, 'reprise-essai', 555);
    jeu.call('save');
    const avant = jeu.call('snapshot').clubLife.clubStrategy.finance.budget;
    jeu.fermer();
    jeu = ouvrir({ ...OPTIONS, dataDir });
    verifie(jeu, 'après rechargement');
    const apres = jeu.call('snapshot').clubLife.clubStrategy.finance.budget;
    assert.deepEqual([apres.masseSalariale, apres.margePlafond], [avant.masseSalariale, avant.margePlafond]);
  } finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});
