'use strict';
// Conditions de la dernière offre gardées par le moteur (clé explicite `memoriser`, 07/12/2026) : affaire d'un joueur libre
// (affaire_contrat) et discussion de prolongation (extend_contract). Sans la clé, l'état est identique au bit près à celui
// d'une carrière témoin (même graine) ; avec, les conditions (rôle, prime, clause) sont gardées et projetées, pour qu'un
// rechargement en pleine négociation les reprenne. Mode Monde (club 102), vitesse max.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const CLUB = 102;
const outils = jeu => ({
 lire: s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')')),
 run: s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; },
});
// État complet sans les conditions gardées (seule différence permise entre les deux carrières).
const SANS_GARDE = `(()=>{const c=JSON.parse(JSON.stringify(S));
 for(const a of Object.values(c.affairesTransferts?.affaires||{}))delete a.offreGardee;
 for(const t of Object.values(c.economy?.talks||{}))delete t.offreGardee;return c;})()`;

test('Offre gardée : sans la clé rien ne change, avec elle les conditions sont reprises', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true }), temoin = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB); creer(temoin, CLUB);
  const J = outils(jeu), T = outils(temoin);
  const riche = 'S.budgetTransferts.enveloppe=8e6;club().cash=3e7';
  J.run(riche); T.run(riche);
  assert.deepEqual(J.lire('S'), T.lire('S'), 'carrières jumelles');
  const plancher = J.lire("typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000");

  // 1. Joueur libre : première proposition basse avec rôle promis et prime au-dessus de la base.
  const snap = jeu.call('snapshot');
  const piste = snap.market.find(p => p.available && p.agent && p.salary >= plancher * 3 && p.roles?.liste?.some(r => !r.refus)
   && p.offre?.primeBornes && J.lire(`(()=>{const p=S.market.find(x=>x.id===${JSON.stringify(p.id)});return careerContractYears(p)>=2;})()`));
  assert.ok(piste, 'piste du marché avec rôles et prime libre');
  const role = piste.roles.liste.find(r => !r.refus).role;
  const prime = piste.offre.primeBornes.min + piste.offre.primeBornes.pas;
  const offre = { playerId: piste.id, salaire: Math.max(plancher, Math.ceil(piste.salary * 0.76 / 100) * 100), saisons: 2, role, prime };
  const sans = temoin.call('affaire_contrat', offre).meta.affaire;
  const avec = jeu.call('affaire_contrat', { ...offre, memoriser: true }).meta.affaire;
  assert.equal(avec.statut, 'a_traiter'); assert.equal(avec.etape, 3, 'contre-demande : ' + JSON.stringify(avec.echanges));
  assert.equal(sans.offreGardee, undefined, 'sans la clé : rien de gardé ni projeté');
  assert.deepEqual(avec.offreGardee, { role, prime }, 'avec la clé : rôle et prime gardés');
  assert.deepEqual(J.lire(SANS_GARDE), T.lire(SANS_GARDE), 'affaire : état identique hors conditions gardées');
  // Rechargement : la carrière relue donne les mêmes conditions.
  jeu.call('save');
  assert.deepEqual(jeu.call('snapshot').clubLife.affairesTransferts.affaires.find(a => a.id === avec.id).offreGardee, { role, prime });
  // Clé invalide refusée, rien d'écrit.
  const avant = J.lire('JSON.stringify(S)');
  for (const m of [false, 1, 'oui']) assert.equal(jeu.brut('affaire_contrat', { ...offre, memoriser: m }).ok, false, 'memoriser ' + JSON.stringify(m));
  assert.equal(J.lire('JSON.stringify(S)'), avant);

  // 2. Prolongation : proposition basse avec rôle promis → contre-offre, rôle gardé dans la discussion.
  const joueur = snap.squad.find(p => p.renewal?.available && p.renewal.roles?.liste?.some(r => !r.refus) && !p.renewal.negotiation);
  assert.ok(joueur, 'prolongation possible');
  const roleP = joueur.renewal.roles.liste.find(r => !r.refus).role;
  const prolong = { playerId: joueur.id, salary: plancher, years: joueur.renewal.minYears, role: roleP, confirmed: true };
  const mSans = temoin.call('extend_contract', prolong);
  const mAvec = jeu.call('extend_contract', { ...prolong, memoriser: true });
  const nego = m => m.squad.find(p => p.id === joueur.id).renewal.negotiation;
  assert.equal(nego(mAvec).status, 'counter', 'contre-offre de l’agent');
  assert.equal(nego(mSans).offreGardee, undefined, 'sans la clé : rien de gardé ni projeté');
  assert.deepEqual(nego(mAvec).offreGardee, { role: roleP }, 'avec la clé : rôle promis gardé');
  assert.deepEqual(J.lire(SANS_GARDE), T.lire(SANS_GARDE), 'prolongation : état identique hors conditions gardées');
  assert.equal(jeu.brut('extend_contract', { ...prolong, memoriser: false }).ok, false, 'memoriser false refusé');
  assert.equal(J.lire('(validateCareer(S),true)'), true);
 } finally { jeu.fermer(); temoin.fermer(); }
});
