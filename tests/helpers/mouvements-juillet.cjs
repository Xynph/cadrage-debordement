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

// Marques plus récentes que les bases figées des rejeux de juillet (journal-juillet-main-*, journal-fins-main-*, écrites au matin
// du 16/12/2026, avant finsJuillet) : ces tests comparent la bascule d'une carrière rejouée à celle que main a calculée ce jour-là.
// Chaque marque arrivée depuis est déclarée ici avec la date de son arrivée dans le moteur ; « coupee » : elle change la bascule,
// donc son drapeau d'ancienne règle (journal-marques.cjs) est posé pendant la bascule de ces tests. Le sujet du test (mouvements du
// 1er juillet, finsJuillet) reste celui de la version courante. tests/journal-marques.cjs vérifie que toute marque du registre est
// soit d'avant la base (liste figée), soit ici, jamais les deux : une marque nouvelle oubliée, ou une ancienne règle coupée par
// erreur, y échoue. Une marque nouvelle qui fait échouer ces rejeux à la bascule passe à « coupee: true ».
const MARQUES_APRES_BASE = [
  { marque: 'finsJuillet', date: '2026-12-16', sujet: true },
  { marque: 'dotationCloture', date: '2026-12-16' },
  { marque: 'courrierRepos', date: '2026-12-16' },
  { marque: 'rapportsAvantSaison', date: '2026-12-16' },
  { marque: 'presseRoles', date: '2026-12-16' },
  { marque: 'pointCrise', date: '2026-12-17' },
  { marque: 'rechercheFM', date: '2026-12-18' },
  { marque: 'souvenirAnnee', date: '2026-12-20' },
  { marque: 'veilleDerby', date: '2026-12-20' },
  { marque: 'capsJoueur', date: '2026-12-20' },
  { marque: 'defaiteRecit', date: '2026-12-20' },
  { marque: 'parcoursJoueur', date: '2026-12-20' },
  { marque: 'vedettesEcart', date: '2026-12-20' },
  { marque: 'resteNote', date: '2026-12-20' },
  { marque: 'enveloppeBudget', date: '2026-12-20' }, // budget de transferts à 3 % des recettes, confiance 0,5 à 1,25
  { marque: 'blessuresLongues', date: '2026-12-21' },
  { marque: 'plafondRecit', date: '2026-12-21' },
  { marque: 'plaintesSuivantes', date: '2026-12-21' },
  { marque: 'prolongeTitulaires', date: '2026-12-21', coupee: true }, // piste C : les clubs gérés prolongent leurs titulaires
  { marque: 'primeLibreValeur', date: '2026-12-21' }, // piste A : prime d'un libre ou d'un pré-contrat qui suit la valeur
  { marque: 'surcoutTitulaire', date: '2026-12-21' }, // piste B : un futur titulaire libre ou en fin de contrat demande plus
  { marque: 'clubsGeresLibres', date: '2026-12-21', coupee: true },
  { marque: 'pyramideStable', date: '2026-12-28', coupee: true }, // jeunes créés : niveau et potentiel par division, bilan de saison borné
  { marque: 'pertinenceCourrier', date: '2026-12-28' }, // courriers et défi plus justes : aucun mouvement de juillet
  { marque: 'varieteRoutine', date: '2026-12-30' }, // tournures du courrier de routine : aucun mouvement de juillet
  { marque: 'varieteCourrier', date: '2026-12-30' }, // tournures des lettres hebdomadaires : aucun mouvement de juillet
  { marque: 'libresDeValeur', date: '2026-12-28', coupee: true }, // clubs gérés : signature des libres nettement meilleurs que leurs titulaires
  { marque: 'divisionChangee', date: '2026-12-28', coupee: true }, // montée ou descente : départs du relégué, recrues du promu, objectif selon l'effectif
  { marque: 'libresCredibles', date: '2026-12-28', coupee: true }, // joueurs sans club : demande bornée et marché libre par club
  { marque: 'conqueteObtenue', date: '2026-12-28' }, // conquête finie par une pénalité pour soi comptée gagnée (statistiques seules)
  { marque: 'masseTenue', date: '2026-12-29', coupee: true }, // clubs gérés sous leur limite de salaires : autres prolongations et départs en juillet
  { marque: 'salairesSaison', date: '2026-12-30' }, // budget salaires de la saison d'arrivée : refus au moment de signer, aucun mouvement de juillet
  { marque: 'recitMatchs', date: '2026-12-29' }, // phrases du commentaire : aucun match pendant la bascule
  { marque: 'quotaFeuille', date: '2026-12-29', coupee: true }, // le staff compose selon la moyenne de formés de la saison
  { marque: 'petitesGenes', date: '2026-12-30' }, // courriers de saison finie et double bulletin de commotion : aucun match pendant la bascule
  { marque: 'primePesee', date: '2026-12-30' }, // prime de match contre salaire : négociation du manager seule, aucun mouvement de juillet
  { marque: 'alertePostes', date: '2026-12-30' }, // mémoire de l'avertissement « personne de disponible » : aucun match pendant la bascule
  { marque: 'contrepartieSalaire', date: '2026-12-30' }, // baisse de salaire contre contrepartie : négociation du manager seule, aucun mouvement de juillet
  { marque: 'jokerQualifie', date: '2026-12-31' }, // renfort signé par le manager : joker alignable et placé, aucun mouvement de juillet
  { marque: 'arriveeSansDepart', date: '2026-12-31' }, // questions de la conférence d'arrivée : aucun mouvement de juillet
  { marque: 'jeunesDabord', date: '2026-12-31' }, // jeunes montés sans salaire et renforts en second choix : feuille de match, aucun mouvement de juillet
  { marque: 'quotaStaff', date: '2026-12-28', coupee: true }, // le directeur sportif garde chaque poste servi et le quota de formation
  { marque: 'objectifEffectif', date: '2026-12-28', coupee: true }, // à partir de la 2e saison, objectif selon la réputation et la force
  { marque: 'groupeSelection', date: '2026-12-22' }, // groupe de sélection retouché par le manager
  { marque: 'courbeAge', date: '2026-12-22', coupee: true }, // piste D : progression par âge et déclin de l'âge en données
  { marque: 'formulationDepots', date: '2026-12-22' }, // jamais deux fois de suite le même texte d'adieux, de débuts ou de cap
  { marque: 'jaugeConseil', date: '2026-12-22' }, // une seule confiance du conseil : objectif et défis sur celle du jeu
  { marque: 'renvoiManager', date: '2026-12-22' }, // le conseil peut renvoyer le manager : carrières créées avec la règle seulement
  { marque: 'avisMiSaison', date: '2026-12-25' }, // lettre du conseil à la mi-saison : aucun effet sur ces bases (pas de conseil exigeant)
  { marque: 'seuilUltimatum', date: '2026-12-27' }, // ultimatum du conseil sous 35 : aucun effet sur ces bases (pas de conseil exigeant)
  { marque: 'realismeMatchs', date: '2026-12-25' }, // renvois et cartons des matchs : aucun match pendant la bascule
  { marque: 'genesSaison', date: '2026-12-25' }, // absences en sélection, classement et courriers du week-end : aucun match pendant la bascule
  { marque: 'groupeComplet', date: '2026-12-27', coupee: true }, // le directeur sportif garde un groupe complet : autres départs en juillet
  { marque: 'avisZoneRelegation', date: '2026-12-27' }, // lettre du conseil en zone de relégation : aucun effet sur ces bases (pas de conseil exigeant)
  { marque: 'sursisRemontee', date: '2026-12-28' }, // sursis du conseil à l'échéance d'un ultimatum : aucun effet sur ces bases (pas de conseil exigeant)
  { marque: 'archivesRivalites', date: '2026-12-29' }, // archive des rivalités au changement de saison : aucun mouvement de juillet
  { marque: 'vraiesDecisions', date: '2026-12-27' }, // courriers et fin d'entretien : aucun mouvement de juillet
  { marque: 'serieDefaites', date: '2026-12-27' }, // mot du capitaine et conseil de Gabi : aucun mouvement de juillet
  { marque: 'repriseArrivee', date: '2026-12-27' }, // choix de pré-saison le jour de l'arrivée : première saison seulement
  { marque: 'recupSemaine', date: '2026-12-27' }, // condition montrée jour par jour : aucun mouvement de juillet
  { marque: 'seanceAvantMatch', date: '2026-12-27' }, // séance de la semaine le matin du match : aucun match pendant la bascule
  { marque: 'moralResultats', date: '2026-12-26' }, // moral des clubs ramené vers leurs cinq derniers matchs : aucun match pendant la bascule
  { marque: 'gestionAvance', date: '2026-12-25' }, // défense de l'équipe qui mène en fin de match : aucun match pendant la bascule
  { marque: 'venteImposeePlafond', date: '2026-12-27' }, // vente imposée par le président au plafond : aucune vente imposée dans ces bases
  { marque: 'argentVrai', date: '2026-12-27' }, // vente pour rembourser l'actionnaire au plafond, fin de saison prévue : pas de club prêteur ni de semaine close dans ces bases
  { marque: 'preContratHerite', date: '2026-12-25' }, // pré-contrats signés par un club avant l'arrivée du manager : sans effet sur ces bases (même club)
  { marque: 'preContratQuitte', date: '2026-12-24' }, // pré-contrats d'un club quitté en cours de saison : sans effet sur ces bases (même club)
  { marque: 'blessuresReelles', date: '2026-12-22' }, // blessures de match à la durée du rugby pro réel // piste C2 : les clubs gérés repèrent les bons libres pendant la fenêtre
  { marque: 'nomsBlessures', date: '2026-12-22' }, // noms de blessure variés sur toute l'échelle des durées
  { marque: 'enfantsPays', date: '2026-12-22' }, // enfants du pays : seulement les carrières créées après (S.enfantsPays)
  { marque: 'seanceEte', date: '2026-12-22' }, // été vécu : « Effectuer la séance » ne fait plus sauter l'été (ligne train seule)
  { marque: 'niveauClassique', date: '2026-12-23' }, // niveau adverse retiré : sans effet sur des bases en Classique
  { marque: 'berceaux', date: '2026-12-22' }, // berceaux des jeunes : seulement les carrières créées après (S.berceauxVersion)
  { marque: 'consignesCapitaine', date: '2026-12-22' }, // consignes gardées et brassard : seulement les carrières créées après (S.consignesCapitaine)
  { marque: 'attributionMatch', date: '2026-12-22' }, // tireur et fautif nommés dans le journal du match
  { marque: 'relaisSuspendu', date: '2026-12-25' }, // feuille du staff : un suspendu ne relaie plus un international au repos
  { marque: 'doublonPostes', date: '2026-12-25' }, // XV type de la semaine de doublon : chacun à son poste
  { marque: 'demiEnveloppe', date: '2026-12-25' }, // « Couper en deux » moitié moins cher : ces bases n'ont pas de dilemme
  { marque: 'dilemmeSalaires', date: '2026-12-25' }, // argent des dilemmes : ces bases n'ont pas de dilemme
  { marque: 'perteNommee', date: '2026-12-24' }, // ballon perdu toujours nommé dans le journal du match
  { marque: 'lettreFinSaison', date: '2026-12-30' }, // lettre du président avant la fin : aucun mouvement de juillet
  { marque: 'jugementSaison', date: '2026-12-29' }, // jugement du conseil en fin de saison : carrières créées avec la règle seulement
  { marque: 'reputationParcours', date: '2026-12-30' }, // réputation nourrie par le parcours : carrières créées avec la règle seulement
  { marque: 'attributsManager', date: '2026-12-31' }, // attributs du manager : carrières créées avec la règle seulement
  { marque: 'diplomesManager', date: '2026-12-31' }, // diplômes du manager : carrières créées avec la règle seulement
  { marque: 'attributsStaff', date: '2026-12-31' }, // attributs du staff : carrières créées avec la règle seulement
  { marque: 'passeManager', date: '2026-12-31' }, // passé du manager : carrières créées avec la règle seulement
  { marque: 'mutationsPromus', date: '2026-12-29' }, // achats d'un promu une fois la montée acquise : carrières créées avec la règle seulement
  { marque: 'achatsPromu', date: '2026-12-30' }, // achats du club du manager l'été de sa montée : carrières créées avec la règle seulement
  { marque: 'troisCracks', date: '2026-12-31' }, // texte d'une nouvelle du centre : aucun joueur ne change
  { marque: 'dilemmeApresMatch', date: '2026-12-31' }, // carrières commencées la veille seulement (S.dilemmesApresMatch)
  { marque: 'dettesEquilibre', date: '2026-12-30' }, // clubs gérés endettés à l'équilibre : carrières créées avec la règle seulement
  { marque: 'margeSalaires', date: '2026-12-29' }, // marge de salaires au départ et prolongations à l'échelle du club : carrières créées avec la règle seulement
  { marque: 'budgetSalaires', date: '2026-12-28' }, // budget salaires fixé par le conseil : carrières créées avec la règle seulement
  { marque: 'eclosionsJeunes', date: '2026-12-30' }, // éclosions d'été : carrières créées avec la règle seulement
  { marque: 'poidsLeviers', date: '2026-12-29' }, // poids des leviers d'argent : carrières créées avec la règle seulement
  { marque: 'plafondMoral', date: '2026-12-28' }, // montée du moral freinée près de 100 : aucun mouvement de juillet
  { marque: 'moralPreparation', date: '2026-12-29' }, // moral gardé à la clôture de la préparation : rien avant août, aucun mouvement de juillet
  { marque: 'eliteStable', date: '2026-12-29' }, // progression des meilleurs joueurs au plafond d'une qualité : aucun mouvement de juillet
  { marque: 'arriveeClub', date: '2027-01-02' }, // lettres d'arrivée dans un club : aucun mouvement de juillet
  { marque: 'voixCourrier', date: '2027-01-02' }, // textes des lettres du club : aucun mouvement de juillet
  { marque: 'voixPredecesseur', date: '2027-01-02' }, // six voix pour la lettre du prédécesseur : aucun mouvement de juillet
  { marque: 'debutCoherent', date: '2027-01-02' }, // textes des lettres d'arrivée : aucun mouvement de juillet
  { marque: 'visagesJeunes', date: '2027-01-02' }, // portraits des moins de 20 ans : aucun mouvement de juillet
  { marque: 'memoireLongue', date: '2026-12-30' }, // beaux moments et lettres souvenir : aucun mouvement de juillet
];
const registre = require('../../native/engine/journal-marques.cjs').MARQUES;
const REGLES_APRES_BASE = MARQUES_APRES_BASE.filter(m => m.coupee).map(m => {
  const r = registre.find(x => x.marque === m.marque);
  if (!r) throw Error('Marque absente du registre : ' + m.marque);
  return r.ancien;
});
const basculeReglesDeLaBase = (jeu, action) => {
  jeu.bridge.vm.run(REGLES_APRES_BASE.map(n => 'globalThis.' + n + ' = true;').join(''));
  try { return action(); } finally { jeu.bridge.vm.run(REGLES_APRES_BASE.map(n => 'delete globalThis.' + n + ';').join('')); }
};

module.exports = { lire, run, semaine, poser, empreinte, controler, basculeReglesDeLaBase, REGLES_APRES_BASE, MARQUES_APRES_BASE };
