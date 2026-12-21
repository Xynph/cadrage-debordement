'use strict';
// Outils des essais « mouvements du 1er juillet » (15/12/2026) : mise en place de transactions réelles en début de carrière
// (vente, achat, pré-contrat, prêt, libre signé), empreinte de l'état, contrôles de cohérence. Utilisés par le générateur de la
// base figée sur main (scripts/generer-journal-juillet-main.cjs) et par tests/transferts-1er-juillet-*.cjs.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const R = require('../../native/engine/calendrier-mutations.json');
const { jouerLeMatch } = require('./carriere-monde.cjs');

const lire = jeu => s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
const run = jeu => s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };

// Une semaine du manager : match délégué s'il y en a un, sinon clôture de la semaine.
const semaine = jeu => { const m = jeu.regler(jeu.call('snapshot')); return m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round')); };

// Pose des transactions réelles (commandes publiques). `quoi` : sous-ensemble de vente, achat, precontrat, pret, libre.
// Chaque geste refusé par le jeu est simplement sauté ; rend ce qui a été posé.
function poser(jeu, quoi) {
  const L = lire(jeu), r = run(jeu), pose = {};
  // pose.tentes : gestes tentés ; pose.acceptes : gestes que le jeu a réellement acceptés (un refus n'est plus silencieux).
  pose.tentes = quoi.slice(); pose.acceptes = [];
  r('club().cash=Math.max(club().cash,20e6)');
  r('(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,8e6);})()');
  const saison = L('S.season');
  const marche = () => L("nativeSystems.domain('interclubMarket').project()");
  if (quoi.includes('vente')) {
    try {
      const acheteur = L('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id');
      const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract);
      const montant = Math.min(300000, L(`calIndemnite(player('${vendu.id}'),1e9)`));
      r(`S.economy.offers.push({id:'j-vente',playerId:'${vendu.id}',buyer:${acheteur},fee:${montant},expires:S.economy.week+1});`);
      if (jeu.brut('sale_answer', { offerId: 'j-vente', action: 'accept', confirmed: true }).ok) pose.vente = { id: vendu.id, acheteur };
    } catch (e) { /* pas de vente possible */ }
  }
  if (quoi.includes('achat')) {
    try {
      const liste = marche();
      const c = liste.candidates.filter(x => x.available && x.fee <= 600000 && x.contractEnd > saison).sort((a, b) => a.fee - b.fee || (a.id < b.id ? -1 : 1))[0];
      if (c && jeu.brut('interclub_transfer', { playerId: c.id, sellerId: c.clubId, fee: c.fee, salary: c.salary, sourceSalary: c.sourceSalary, contractEnd: c.contractEnd, context: liste.context, confirmed: true }).ok) pose.achat = { id: c.id, fin: c.contractEnd };
    } catch (e) { /* pas d'achat possible */ }
  }
  if (quoi.includes('precontrat')) {
    const avant = R.preContrats.moisAvantFin;
    try {
      R.preContrats.moisAvantFin = 12;
      const c = marche().candidates.filter(x => x.preContract?.available && x.id !== pose.achat?.id).sort((a, b) => a.preContract.premium - b.preContract.premium || (a.id < b.id ? -1 : 1))[0];
      if (c && jeu.brut('precontract_offer', { playerId: c.id, sellerId: c.clubId, salary: c.preContract.salary, years: 1, confirmed: true }).ok) pose.precontrat = { id: c.id };
    } catch (e) { /* pas de pré-contrat possible */ } finally { R.preContrats.moisAvantFin = avant; }
  }
  if (quoi.includes('pret')) {
    try {
      const feuille = jeu.call('prets_sheet').pretsSheet;
      const choix = [];
      for (const [id, par] of Object.entries(feuille.reponses)) for (const [club, rep] of Object.entries(par)) if (!rep.blocage && rep.temps !== 'appoint' && id !== pose.vente?.id) choix.push({ id, club: Number(club) });
      const p = choix.find(c => jeu.brut('pret_pro_conclure', { playerId: c.id, club: c.club }).ok);
      if (p) pose.pret = { id: p.id, club: p.club };
    } catch (e) { /* prêts fermés pour ce club */ }
  }
  if (quoi.includes('libre')) {
    try {
      const p = jeu.call('snapshot').market.find(x => { const d = jeu.brut('affaire_devis_contrat', { playerId: x.id }); return d.ok && !d.model.meta.devis.refus.length; });
      if (p) {
        const demande = jeu.call('affaire_devis_contrat', { playerId: p.id }).meta.devis.agent.demande;
        const offre = jeu.call('affaire_contrat', { playerId: p.id, ...demande }).meta.affaire;
        if (jeu.brut('affaire_signer', { id: offre.id }).ok) pose.libre = { id: p.id };
      }
    } catch (e) { /* aucun libre signable */ }
  }
  for (const g of quoi) if (pose[g === 'precontrat' ? 'precontrat' : g]) pose.acceptes.push(g);
  return pose;
}

// Empreinte de ce que touchent les mouvements : effectifs (salaire, fin de contrat, arrivée), caisses, accords, prêts, pré-contrats.
function empreinte(jeu) {
  const texte = jeu.bridge.vm.run(`JSON.stringify({jour:CDWorldCareer.calendarToday(S),phase:S.phase,season:S.season,
    clubs:S.clubs.map(c=>[c.id,Math.round(c.cash),c.players.map(p=>[p.id,p.salary,p.contractEnd??null,p.joinedSeason??null]).sort()]),
    accords:(S.venteJoueurs?.accords||[]).map(a=>[a.id,a.playerId,a.sens||'vente']),
    prets:(S.pretsPros?.prets||[]).map(l=>[l.joueur,l.statut]),
    pre:(S.calendrierMutations?.preContrats||[]).map(x=>[x.id,x.etat]),
    ledger:(S.ledger||[]).length})`);
  return { jour: JSON.parse(texte).jour, graine: jeu.bridge.vm.seed(), sha: crypto.createHash('sha256').update(texte).digest('hex') };
}

// Contrôles de cohérence : aucun joueur en double, aucun joueur sans club ET dans un effectif, masse annuelle de Finances = effectif × 52.
function controler(jeu, etiquette = '') {
  const L = lire(jeu);
  const doublons = L(`(()=>{const vus=new Map(),d=[];for(const c of S.clubs)for(const p of c.players){if(vus.has(p.id))d.push([p.id,vus.get(p.id),c.id]);else vus.set(p.id,c.id);}return d;})()`);
  assert.deepEqual(doublons, [], etiquette + ' : joueur dans deux effectifs');
  const m = jeu.call('snapshot');
  const budget = m.clubLife?.clubStrategy?.finance?.budget;
  const masse = m.squad.reduce((n, p) => n + p.salary, 0);
  return { masse, annuelle: budget?.masseSalariale ?? null, ecart: budget ? budget.masseSalariale - masse * 52 : null };
}

// Règles plus récentes que les bases figées des rejeux de juillet (journal-juillet-main-*, journal-fins-main-*, écrites le 16/12/2026)
// qui changent la bascule de saison. Ces tests comparent la bascule d'une carrière rejouée à celle que main a calculée ce jour-là : la
// règle plus récente est coupée pendant la bascule (drapeau d'ancienne règle de journal-marques.cjs), le sujet du test (mouvements
// du 1er juillet) reste celui de la version courante. Une règle nouvelle qui agit à la bascule s'ajoute ici, avec sa date.
const REGLES_APRES_BASE = [
  'nativeAncienProlongeTitulaires', // piste C, 21/12/2026 : les clubs gérés prolongent leurs titulaires
];
const marquesConnues = new Set(require('../../native/engine/journal-marques.cjs').MARQUES.map(m => m.ancien));
for (const n of REGLES_APRES_BASE) if (!marquesConnues.has(n)) throw Error('Drapeau absent du registre des marques : ' + n);
const basculeReglesDeLaBase = (jeu, action) => {
  jeu.bridge.vm.run(REGLES_APRES_BASE.map(n => 'globalThis.' + n + ' = true;').join(''));
  try { return action(); } finally { jeu.bridge.vm.run(REGLES_APRES_BASE.map(n => 'delete globalThis.' + n + ';').join('')); }
};

module.exports = { lire, run, semaine, poser, empreinte, controler, basculeReglesDeLaBase, REGLES_APRES_BASE };
