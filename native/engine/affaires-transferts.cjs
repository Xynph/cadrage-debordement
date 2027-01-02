'use strict';
// Affaires de transfert : « un écran par offre » (décision de Léo du 29/11/2026, option 1 « Étape par étape » + fil des
// échanges + réaction de l'agent en trois mots). Une affaire suit un joueur d'un bout à l'autre : offre au club vendeur,
// réponse du club, contrat avec l'agent, accord de principe, signature. Elle ne remplace rien : elle réutilise le marché
// entre clubs (interclub-market.cjs : demande du vendeur, minimum caché, période, exécution), la négociation avec l'agent
// (ton-agent.cjs : humeur, patience cachée, relation ; dist/economy.js : salaire minimum), la vente de joueurs
// (vente-joueurs.cjs : sale_answer reste la vérité) et le courrier du club (club-mail.cjs).
// Sauvegarde : S.affairesTransferts = {version:1, suivant, affaires:{<id>:Affaire}} (aucune donnée figée, aucun dist/).
// Incertitude (règle de Léo du 23/11/2026) : le minimum du vendeur et celui de l'agent ne sont JAMAIS gardés ni projetés avant
// d'être découverts par une contre-proposition ; le staff n'annonce que des pastilles (prudent / équitable / généreux,
// bon accueil / incertain / mal parti), bruitées de façon déterministe (graine, joueur, jour) selon le niveau du recruteur ;
// le résultat réel se découvre en `delta` up/down dans les échanges.
// Valeurs de jeu : affaires-transferts.json (injecté dans la VM par native-systems.cjs : nativeAffairesReglages).
// Commandes : affaire_devis, affaire_offre, affaire_accepter_demande, affaire_devis_contrat, affaire_contrat, affaire_signer,
// affaire_abandonner, affaire_surencherir. Réponses dans meta.affaire (une ligne de la vue), meta.affaires (liste) et meta.devis (devis).
// Joueur libre (S.market, 30/11/2026) : affaire_devis_contrat {playerId, role?, cran?, prime?, clause?} (consultation),
// affaire_contrat {playerId, salaire, saisons, role?, prime?, clause?} crée l'affaire (libre:true, clubId -1, étape 3) à la
// première proposition ; affaire_signer {id} signe par la logique de recruit (gestion.cjs, nativeContratSigner).
// Joker médical (joker-medical.cjs) : affaire_devis_contrat / affaire_contrat {playerId, joker: idBlessé, salaire} ouvrent
// une affaire libre marquée `joker` (une saison, fin imposée, ni prime ni clause) ; affaire_signer passe par
// jokerMedicalSigner (plafond, refus de l'autre club, arrivée immédiate). Sans la clé `joker`, rien ne change.
// Montants libres (07/12/2026, écran « comme FM ») : affaire_devis_contrat accepte `salaire` (achat {id, salaire?}, libre
// {…, salaire?}) et rend devis.salaireLibre = {salaire, a2r, masseApres, accueil:{saisons: bon|incertain|mal}, bornes:{min,
// max, pas}}, accueil calculé comme celui des paliers ; joueur libre : `clauseMontant` (€, clauses-contrat.cjs) à la place
// de `clause`, gardée dans l'affaire et transmise à la signature.
// Projection : clubLife.affairesTransferts = {available, affaires:[ligne]}.
const REGLAGES = require('./affaires-transferts.json');
const files = Object.freeze([]);
// Concurrence (option A du directeur, 30/11/2026) : un club rival peut surgir quand le vendeur accepte notre indemnité ou
// quand l'agent accepte notre contrat (achat entre clubs seulement : le moteur n'a pas de signature IA d'un joueur libre
// réutilisable proprement). affaire_surencherir {id, palier:'leger'|'fort'} ; affaire_abandonner avec un rival en lice = perdu.
// L'offre du rival reste cachée (rival.offre, rival.transfert) : la vue ne montre que nos montants et des pastilles bruitées.
const commands = Object.freeze(['affaire_devis', 'affaire_offre', 'affaire_accepter_demande', 'affaire_devis_contrat', 'affaire_contrat', 'affaire_signer', 'affaire_abandonner', 'affaire_surencherir']);
const prelude = 'const nativeAffairesReglages=' + JSON.stringify(REGLAGES) + ';';

function factory() {
 const SENS = ['achat', 'vente', 'prolongation', 'precontrat'];
 const STATUTS = ['a_traiter', 'en_attente', 'reserve', 'conclu', 'perdu', 'refuse', 'abandonne'];
 const ORDRE = { a_traiter: 0, en_attente: 1, reserve: 2, conclu: 3, perdu: 4, refuse: 5, abandonne: 6 };
 const REACTIONS = ['satisfait', 'reserve', 'agace'];
 const HUMEUR_NIVEAU = { calme: 0, agace: 1, tendu: 2, rompu: 2 };
 const R = () => typeof nativeAffairesReglages !== 'undefined' ? nativeAffairesReglages : null;
 const vm = () => typeof S === 'undefined' ? null : S;
 const entier = x => Number.isSafeInteger(x);
 const obj = x => !!x && typeof x === 'object' && !Array.isArray(x);
 const fail = m => { throw Error('Affaires de transfert : ' + m); };
 function hache(texte) { let h = 0x811c9dc5; for (const c of String(texte)) { h ^= c.codePointAt(0); h = Math.imul(h, 0x01000193) >>> 0; } return h >>> 0; }
 const graine = s => Number.isInteger(s?.careerVariation?.seed) ? s.careerVariation.seed : 0;
 const jour = () => typeof venteJour === 'function' ? venteJour() || '' : '';
 // Date écrite (échanges, ouverture, conclusion, perte, arrivée) : le jour de la barre pendant l'avant-saison ; jour() reste pour les tirages et les fenêtres.
 const jourEcritA = () => typeof jourEcrit === 'function' ? jourEcrit() || '' : jour();
 const arrondi = (x, pas) => Math.round(x / pas) * pas;
 const IM = () => nativeSystems.domain('interclubMarket');
 const euros = n => String(Math.round(Math.abs(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' €';
 // Indices de la ligne des faits déjà enregistrée par match-notes : essais, plaquages, mètres,
 // passes, franchissements, offloads, récupérations et points. Pas de calcul de note ni de comparaison.
 const FAITS = { essais: 5, plaquages: 6, metres: 7, passes: 10, franchissements: 11, offloads: 14, recuperations: 15, points: 17 };
 const faitsParFamille = [
  ['plaquages', 'offloads'], ['plaquages', 'offloads'], ['plaquages', 'offloads'],
  ['plaquages', 'recuperations'], ['passes', 'metres'], ['passes', 'points'],
  ['essais', 'metres'], ['franchissements', 'plaquages'], ['metres', 'essais'],
 ];
 const roles = ['titulaire', 'rotation', 'espoir', 'appoint'];
 const date = x => typeof x === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(x);
 const nombre = x => entier(x) && x >= 0;
 const texteCourt = x => typeof x === 'string' && x.length <= 160;
 function suiviValide(b) {
  return obj(b) && nombre(b.club) && texteCourt(b.poste) && (b.motif === null || texteCourt(b.motif))
   && (b.role === null || roles.includes(b.role)) && (b.prevue === null || date(b.prevue))
   && (b.arrivee === null || date(b.arrivee)) && (b.annule === undefined || b.annule === true)
   && (b.entree === null || Array.isArray(b.entree) && b.entree.length === 2 && b.entree.every(nombre))
   && [b.rencontres, b.apparitions, b.minutes, b.titularisations, b.faitsMatchs].every(nombre)
   && b.titularisations <= b.rencontres && b.apparitions <= b.rencontres && b.faitsMatchs <= b.apparitions
   && Array.isArray(b.reperes) && b.reperes.length === 2 && new Set(b.reperes).size === 2
   && b.reperes.every(k => Object.hasOwn(FAITS, k))
   && obj(b.faits) && Object.keys(b.faits).every(k => b.reperes.includes(k) && nombre(b.faits[k]));
 }
 // ------------------------------------------------------------------ état
 const echangeValide = e => obj(e) && typeof e.jour === 'string' && ['nous', 'club', 'agent'].includes(e.de) && ['offre', 'contre', 'demande', 'accord', 'refus', 'signature', 'rival'].includes(e.kind)
  && Number.isFinite(e.montant) && ['eur', 'eur_sem'].includes(e.unite) && [null, 'ok', 'contre', 'non'].includes(e.verdict) && (e.delta === undefined || [null, 'up', 'down'].includes(e.delta))
  && (e.saisons === undefined || entier(e.saisons));
 const affaireValide = (a, id) => obj(a) && a.id === id && typeof id === 'string' && id.length <= 80 && SENS.includes(a.sens) && typeof a.playerId === 'string' && entier(a.clubId)
  && entier(a.etape) && a.etape >= 1 && a.etape <= 4 && STATUTS.includes(a.statut) && typeof a.ouverteJour === 'string' && (a.echeanceJour === null || typeof a.echeanceJour === 'string') && (a.reponseJour === null || typeof a.reponseJour === 'string')
  && Array.isArray(a.echanges) && a.echanges.length <= 80 && a.echanges.every(echangeValide) && obj(a.propositions) && entier(a.propositions.n) && entier(a.propositions.max)
  && (a.reaction === null || REACTIONS.includes(a.reaction)) && obj(a.club) && (a.club.demandeMin === null || Number.isFinite(a.club.demandeMin)) && obj(a.agent)
  && (a.agent.demande === null || obj(a.agent.demande) && Number.isFinite(a.agent.demande.salaire) && entier(a.agent.demande.saisons)) && (a.accord === null || obj(a.accord))
  // Joueur libre (S.market) : pas de club vendeur, étapes 3 (contrat) et 4 (accord), journée de l'affaire.
  && (a.libre === undefined || a.libre === true && a.sens === 'achat' && a.clubId === -1 && a.etape >= 3 && typeof a.journee === 'string')
  // Concurrence (champs facultatifs : une ancienne sauvegarde n'en a pas).
  && (a.rival === undefined || rivalValide(a.rival)) && (a.surprises === undefined || entier(a.surprises) && a.surprises >= 0 && a.surprises <= 9)
  && (a.suiviRecrue === undefined || a.sens === 'achat' && a.statut === 'conclu' && suiviValide(a.suiviRecrue))
  // Conditions de la dernière offre (clé `memoriser`) : joueur libre seulement.
  && (a.offreGardee === undefined || a.libre === true && obj(a.offreGardee))
  // Joker médical : affaire libre marquée.
  && (a.joker === undefined || a.libre === true && obj(a.joker) && typeof a.joker.blesseId === 'string' && date(a.joker.fin)
   && (a.joker.origine === null || entier(a.joker.origine)) && typeof a.joker.horsPlafond === 'boolean' && (a.joker.refus === undefined || a.joker.refus === 'club'));
 const fini = x => Number.isFinite(x);
 const rivalValide = r => obj(r) && entier(r.clubId) && typeof r.nom === 'string' && r.nom.length <= 120 && ['club', 'contrat'].includes(r.etape) && ['en_lice', 'ecarte', 'gagne'].includes(r.statut)
  && (r.notre === undefined || fini(r.notre)) && (r.offre === undefined || fini(r.offre)) && (r.saisons === undefined || entier(r.saisons))
  && (r.transfert === undefined || obj(r.transfert) && entier(r.transfert.fee) && entier(r.transfert.salary));
 const etatValide = e => obj(e) && e.version === 1 && entier(e.suivant) && e.suivant >= 1 && obj(e.affaires) && Object.keys(e.affaires).length <= 400 && Object.entries(e.affaires).every(([id, a]) => affaireValide(a, id));
 function etat(ecrire) {
  const s = vm();
  if (etatValide(s?.affairesTransferts)) return s.affairesTransferts;
  const neuf = { version: 1, suivant: 1, affaires: {} };
  if (ecrire && s) s.affairesTransferts = neuf;
  return neuf;
 }
 // Joueur libre : l'accord de l'agent ne tient que la journée (comme les talks du marché, dist/economy.js) ; une affaire
 // libre « à traiter » d'une journée passée est abandonnée (écrite ici, simulée à l'affichage dans toutes()).
 const journee = s => String(s.season) + ':' + String(s.economy?.week ?? '');
 // Décision d'un journal écrit avant le lot : rejouée sur les dossiers tels que l'ancien moteur les voyait.
 const rejeuAncien = () => !!globalThis.nativeRejeuAnciensTransferts;
 const perimee = (a, s) => a.libre === true && a.statut === 'a_traiter' && a.journee !== journee(s);
 function expirer(e) { const s = vm(); for (const a of Object.values(e.affaires)) if (perimee(a, s)) a.statut = 'abandonne'; }
 const offresEnCours = s => new Set((s.economy?.offers || []).filter(o => o.expires >= s.economy.week).map(o => o.id));
 const venteExpiree = (a, offres) => a.sens === 'vente' && a.statut === 'a_traiter' && a.offerId && !offres.has(a.offerId);
 // Lettres de la boîte et traces de celles parties au bout de deux semaines (club-mail.cjs, ranger) : l'historique des transferts les lit.
 const lettres = s => [...(s?.clubMail?.anciens?.lettres || []), ...(s?.clubMail?.mails || [])];
 function lettreDuDossier(m, a) {
  if (m.affaire !== a.id || m.player !== a.playerId || ORDRE[a.statut] < ORDRE.conclu) return false;
  const memeClub = id => m.club === id || m.club === String(id);
  if (a.sens === 'vente') return m.type === 'offre_transfert' && a.id === 'v:' + a.offerId && memeClub(a.clubId);
  if (a.sens !== 'achat') return false;
  if (a.statut === 'perdu') return m.type === 'affaire_perdue' && a.rival?.statut === 'gagne' && memeClub(a.rival.clubId);
  if (a.statut !== 'conclu') return false;
  return a.libre ? m.type === 'affaire_signature_libre' && m.club === undefined : m.type === 'affaire_signature' && memeClub(a.clubId);
 }
 function purger(e) {
  expirer(e);
  const max = R().gardeAffaires, ids = Object.keys(e.affaires);
  if (ids.length <= max) return;
  // Décision d'un journal écrit avant le lot : purge de l'ancien moteur (dossiers finis les plus anciens, sans exception).
  if (rejeuAncien()) {
   for (const id of ids.filter(id => ORDRE[e.affaires[id].statut] >= ORDRE.conclu).slice(0, ids.length - max)) delete e.affaires[id];
   return;
  }
  const s = vm(), offres = offresEnCours(s), finies = ids.filter(id => {
   const a = e.affaires[id];
   if (venteExpiree(a, offres)) a.statut = 'abandonne';
   if (ORDRE[a.statut] < ORDRE.conclu) return false;
   if (a.statut !== 'conclu') return true;
   if (a.sens === 'vente') return !venteDifferee(s, a);
   return a.sens !== 'achat' || !accordDiffere(s, a, a.suiviRecrue?.club ?? s.club);
  });
  for (const id of finies.slice(0, ids.length - max)) {
   const a = e.affaires[id];
   for (const m of lettres(s)) if (lettreDuDossier(m, a)) m.dossierTransfert = a;
   delete e.affaires[id];
  }
 }
 // ------------------------------------------------------------------ joueurs, staff, bruit
 function trouver(id, clubId) {
  const s = vm(), ordre = [clubId, s.club].filter(entier);
  for (const c of ordre) { const p = s.clubs[c]?.players.find(x => x.id === id); if (p) return { p, club: s.clubs[c] }; }
  for (const c of s.clubs) { const p = c.players.find(x => x.id === id); if (p) return { p, club: c }; }
  const m = trouverMarche(id); if (m) return { p: m, club: null };
  return null;
 }
 // Joueur libre : sur le marché (S.market), puis dans le club après la signature.
 const trouverMarche = id => (Array.isArray(vm().market) ? vm().market : []).find(x => x && x.id === id) || null;
 function trouverLibre(id) {
  const s = vm(), m = trouverMarche(id); if (m) return { p: m, club: null };
  const p = s.clubs[s.club]?.players.find(x => x.id === id);
  return p ? { p, club: s.clubs[s.club] } : null;
 }
 function niveauRecruteur(s) {
  const l = (s.staffCareer?.people || []).flat().filter(p => p && p.role === 'scout' && p.clubId === s.club && Number.isFinite(p.level) && p.contractEnd >= s.season).map(p => typeof CDAttributsStaff !== 'undefined' ? CDAttributsStaff.niveau(p, 'nego', s) : p.level);
  return l.length ? Math.max(...l) : null;
 }
 // Ampleur du bruit des estimations du staff (en %), selon le niveau du meilleur recruteur.
 function ampleur(s) {
  const E = R().estimation, n = niveauRecruteur(s);
  if (n === null) return E.sansRecruteur;
  const t = Math.max(0, Math.min(1, (n - E.niveauMin) / (E.niveauMax - E.niveauMin)));
  return E.bruitMax - t * (E.bruitMax - E.bruitMin);
 }
 // Bruit déterministe (graine, clé, jour) : un décalage relatif dans ±ampleur.
 const bruit = (s, cle) => ((hache(graine(s) + ':' + cle + ':' + jour()) % 2001) - 1000) / 1000 * ampleur(s) / 100;
 const RANG = { ok: 2, contre: 1, non: 0 };
 const VERDICT_ACCUEIL = { bon: 'ok', incertain: 'contre', mal: 'non' };
 const delta = (reel, estime) => RANG[reel] > RANG[estime] ? 'up' : RANG[reel] < RANG[estime] ? 'down' : null;
 // ------------------------------------------------------------------ concurrence : un club rival surgit dans l'affaire
 // Attractivité d'un club : sa réputation (monde, comme club-transfers.cjs et club-directions.cjs), sinon sa base.
 const K = () => R().concurrence;
 const RIVAL_EN_LICE = 'un club rival est en lice : surenchéris ou retire-toi';
 const reputation = c => { const w = typeof worldClub === 'function' ? worldClub(c.id) : null; return fini(w?.reputation) ? w.reputation : fini(c?.base) ? c.base : 60; };
 const attrait = (s, id) => s.clubs[id] ? reputation(s.clubs[id]) / Math.max(1, reputation(s.clubs[s.club])) : 1;
 const tirage = (s, cle) => hache(graine(s) + ':' + cle) % 10000 / 10000;
 // Rivaux éligibles (marché entre clubs : période ouverte, besoin au poste, moyens) ; aucun pour un joueur libre.
 function eligibles(a) {
  if (a.libre === true || a.clubId < 0) return [];
  try { const dv = IM().devisVendeur(a.playerId, a.clubId); return dv.releaseReason ? [] : IM().rivauxDetail(dv); } catch (e) { return []; }
 }
 // Tirage déterministe (graine, affaire, étape, joueur) : surprise ou non, puis quel rival (pondéré par besoin et attractivité).
 function surpriseTirage(a, etape) {
  const s = vm(), C = K(), liste = C ? eligibles(a) : [];
  if (!C || (a.surprises || 0) >= C.surprisesMax || !liste.length || a.rival?.etape === etape) return null;
  const besoin = o => Math.max(1, Math.min(5, o.need)), A = C.attractivite, cle = 'rival:' + a.id + ':' + etape + ':' + a.playerId;
  const poids = liste.map(o => besoin(o) * Math.pow(attrait(s, o.clubId), A.kTirage));
  const p = Math.min(C.probaMax, (C.probaBase[etape] + C.probaParRival * Math.min(C.rivauxCompte, liste.length - 1) + C.probaParBesoin * (Math.max(...liste.map(besoin)) - 1))
   * Math.pow(Math.max(...liste.map(o => attrait(s, o.clubId))), A.kProba));
  if (tirage(s, cle) >= p) return null;
  let x = tirage(s, cle + ':qui') * poids.reduce((n, w) => n + w, 0), i = 0;
  while (i < liste.length - 1 && x >= poids[i]) { x -= poids[i]; i++; }
  return { rival: liste[i], besoin: besoin(liste[i]) };
 }
 // Pose la surprise (rien si le tirage ne la donne pas) : offre du rival cachée, au-dessus de notre montant.
 function surprendre(a, etape, montant, saisons) {
  const t = surpriseTirage(a, etape);
  if (!t) return false;
  const s = vm(), C = K(), o = t.rival, club = etape === 'club';
  const u = C.ecartMin + (C.ecartMax - C.ecartMin) * tirage(s, 'rival-offre:' + a.id + ':' + etape) + C.ecartParBesoin * t.besoin;
  const offre = club ? Math.round(montant * (1 + u)) : Math.min(100000, Math.round(montant * (1 + u)));
  const transfert = club ? { fee: Math.max(1, offre), salary: Math.max(1000, Math.min(100000, Math.round(o.salary))) } : { fee: Math.max(1, Math.round(a.indemnite || o.fee)), salary: Math.max(1000, offre) };
  a.rival = { clubId: o.clubId, nom: o.club, etape, statut: 'en_lice', notre: montant, ...(saisons ? { saisons } : {}), offre, transfert };
  a.surprises = (a.surprises || 0) + 1;
  ouvrirEchange(a, { de: club ? 'club' : 'agent', kind: 'rival', montant, unite: club ? 'eur' : 'eur_sem', ...(saisons ? { saisons } : {}), verdict: null });
  return true;
 }
 // Notre nouvelle offre au palier choisi (connue : c'est la nôtre), arrondie comme les paliers de l'étape.
 function montantSurenchere(a, palier) {
  const r = a.rival, m = r.notre * K().paliers[palier];
  if (r.etape === 'club') { const pas = R().vendeur.arrondi; return Math.max(r.notre + pas, Math.ceil(m / pas) * pas); }
  return Math.min(salaireMaxAffaire(a), Math.max(r.notre + 100, Math.ceil(m / 100) * 100));
 }
 const facteurAttrait = (s, r) => { const A = K().attractivite, b = A.bornesResolution; return Math.pow(1 / Math.min(b[1], Math.max(b[0], attrait(s, r.clubId))), A.kResolution); };
 // Issue réelle (cachée) : notre offre face à celle du rival, attractivité des deux clubs et part de hasard déterministe.
 const scoreRival = (s, a, montant) => montant / a.rival.offre * facteurAttrait(s, a.rival) * (1 + ((hache(graine(s) + ':rival-issue:' + a.id + ':' + a.rival.etape) % 2001) - 1000) / 1000 * K().bruitResolution);
 // Estimation du staff (bruitée selon le recruteur) : bon / incertain / mal, jamais de chiffre.
 function estimationRival(s, a, montant) {
  const E = K().estimation, r = a.rival, x = montant / (r.offre * (1 + bruit(s, 'rival:' + a.id + ':' + r.etape))) * facteurAttrait(s, r);
  return x >= E.bon ? 'bon' : x >= E.incertain ? 'incertain' : 'mal';
 }
 function refusSurenchere(s, a, montant) {
  if (a.rival.etape === 'club') {
   const hb = horsBudget(montant); if (hb) return hb;
   return s.clubs[s.club].cash - montant < 400000 ? 'Réserve financière insuffisante.' : null;
  }
  if (montant <= a.rival.notre) return salaireMaxAffaire(a) < SALAIRE_MAX ? 'Salaire maximum du club atteint.' : 'Plafond salarial de 100 000 € atteint.';
  return typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(montant, true) || null : null;
 }
 // Vue du rival : sans son offre ni l'exécution prévue ; nos montants et les pastilles du staff seulement.
 function rivalVue(a) {
  const r = a.rival;
  if (!obj(r)) return null;
  const s = vm(), vue = { clubId: r.clubId, nom: r.nom, etape: r.etape, statut: r.statut, estimation: null, montants: null, refus: null };
  if (r.statut !== 'en_lice' || a.statut !== 'a_traiter' || !fini(r.offre)) return vue;
  const montants = { leger: montantSurenchere(a, 'leger'), fort: montantSurenchere(a, 'fort') };
  return { ...vue, montants, estimation: { leger: estimationRival(s, a, montants.leger), fort: estimationRival(s, a, montants.fort) },
   refus: { leger: refusSurenchere(s, a, montants.leger), fort: refusSurenchere(s, a, montants.fort) } };
 }
 // Le joueur d'une affaire ouverte a été pris ailleurs (club géré : transfert, accord ou pré-contrat) : affaire perdue.
 function perteExterieure(a, s) {
  if (a.sens !== 'achat' || a.libre === true || a.statut !== 'a_traiter' || !s.clubs?.[a.clubId]) return null;
  if (s.clubs[a.clubId].players.some(x => x.id === a.playerId)) {
   const acc = typeof calIAAccord === 'function' ? calIAAccord(a.playerId) : null, pre = typeof calIAPre === 'function' ? calIAPre(a.playerId) : null, x = acc || pre;
   return x && entier(x.acheteurId) && x.acheteurId !== s.club && s.clubs[x.acheteurId] ? { clubId: x.acheteurId, nom: s.clubs[x.acheteurId].name } : null;
  }
  const c = s.clubs.find(x => x.id !== s.club && x.id !== a.clubId && x.players.some(y => y.id === a.playerId));
  return c ? { clubId: c.id, nom: c.name } : null;
 }
 const avecPerte = (a, pe) => ({ ...a, statut: 'perdu', rival: { clubId: pe.clubId, nom: pe.nom, etape: a.etape <= 2 ? 'club' : 'contrat', statut: 'gagne' } });
 function constater(e) {
  const s = vm();
  for (const [id, a] of Object.entries(e.affaires)) { const pe = perteExterieure(a, s); if (pe) { e.affaires[id] = avecPerte(a, pe); e.affaires[id].perdu = jourEcritA(); } }
 }
 // Affaire perdue au profit du rival en lice : le rival prend le joueur (même exécution que l'ancienne enchère).
 function perdre(a) {
  const r = a.rival, club = r.etape === 'club';
  ouvrirEchange(a, { de: club ? 'club' : 'agent', kind: 'refus', montant: r.notre ?? 0, unite: club ? 'eur' : 'eur_sem', verdict: null });
  r.statut = 'gagne'; a.statut = 'perdu'; a.perdu = jourEcritA();
  try { IM().rivalPrend({ playerId: a.playerId, sellerId: a.clubId, buyerId: r.clubId, fee: r.transfert.fee, salary: r.transfert.salary }); } catch (e) { /* joueur déjà parti ou rival sans place : l'affaire reste perdue */ }
 }
 // ------------------------------------------------------------------ vues
 const libelle = a => R().etapes[a.libre === true ? 'libre' : a.sens === 'achat' ? 'achat' : 'vente'][a.etape] || '';
 function classement(s, c) {
  try { if (typeof ranked !== 'function') return null; const i = ranked().findIndex(x => x.id === c.id); return i >= 0 ? i + 1 : null; } catch (e) { return null; }
 }
 function venteDifferee(s, a) {
  return s.venteJoueurs?.accords?.find(m => m.sens !== 'achat' && m.playerId === a.playerId
   && m.buyer === a.clubId && m.conclu === a.conclu && m.fee === a.accord?.indemnite);
 }
 // La masse d'un accord conclu n'est pas figée à la signature : elle se relit à chaque affichage (même valeur que Finances).
 // Arrivée ou départ attendu au 1er juillet : la masse prévue de la saison suivante (budget-salaires.cjs), et son libellé pour l'écran.
 const vivant = (a, accord) => {
  if (!accord || !entier(accord.masseApres)) return accord;
  const attente = regleSaison() && accord.arrivee !== 'immediate' && (a.statut === 'a_traiter' && a.sens === 'achat' && a.etape === 4 || a.statut === 'conclu' && enAttente(a));
  if (attente) return { ...accord, masseApres: apresSaison(a.statut === 'a_traiter' ? accord.salaire || 0 : 0), masseSaison: budgetSalairesLibelle() };
  return a.statut === 'conclu' ? { ...accord, masseApres: engagee() } : accord;
 };
 const enAttente = a => !!vm().venteJoueurs?.accords?.some(x => x.playerId === a.playerId && x.bascule && x.clubId === vm().club && (x.sens === 'achat') === (a.sens === 'achat'));
 function accordVenteVue(s, a) {
  const accord = vivant(a, a.accord);
  if (!accord || fini(accord.budgetRendu)) return accord;
  // Les anciennes affaires ne gardent le crédit que tant que le mouvement payé attend son exécution.
  const vente = venteDifferee(s, a);
  return vente?.paye && fini(vente.rendu) ? { ...accord, budgetRendu: vente.rendu } : accord;
 }
 function accordAchatVue(s, a) {
  const accord = vivant(a, a.accord);
  if (!accord || a.statut !== 'conclu' || entier(accord.fin)) return accord;
  const differe = accordDiffere(s, a, a.suiviRecrue?.club ?? s.club);
  const saisonEntree = a.suiviRecrue?.entree?.[0];
  const fin = differe?.fin ?? (entier(saisonEntree) && entier(accord.saisons) ? saisonEntree + accord.saisons - 1 : null);
  return entier(fin) ? { ...accord, fin } : accord;
 }
 function ligne(a) {
  const s = vm(), t = a.joker ? trouverJoker(a) : a.libre === true ? trouverLibre(a.playerId) : trouver(a.playerId, a.clubId), c = a.clubId >= 0 ? s.clubs[a.clubId] : null;
  const fourchette = s.qualitesJoueurs?.mode === 'fourchette' && t && (!t.club || t.club.id !== s.club);
  const p = t?.p;
  const { suiviRecrue, ...publicAffaire } = a;
  const accordEnAttente = a.sens === 'achat' && a.statut === 'conclu' && !!accordDiffere(s, a, s.club);
  return { ...publicAffaire, accord: a.sens === 'vente' ? accordVenteVue(s, a) : accordAchatVue(s, a), libre: a.libre === true, etapeLibelle: libelle(a), rival: rivalVue(a),
   ...(accordEnAttente ? { accordEnAttente } : {}),
   ...(a.sens === 'achat' && a.statut === 'conclu' && !a.joker ? { bilan: bilanVue(s, a, suiviRecrue) } : {}),
   ...(a.joker ? { joker: { ...a.joker, origineNom: a.joker.origine === null ? null : s.clubs[a.joker.origine]?.name ?? null } } : {}),
   joueur: { id: a.playerId, nom: p?.name ?? a.nom ?? '', poste: p?.pos ?? a.poste ?? '', age: p?.age ?? a.age ?? null, note: p && !fourchette ? Math.round(Number(p.rating) || 0) : null, contratFin: p?.contractEnd ?? null },
   club: { ...a.club, id: a.clubId, nom: c?.name ?? '', classement: c ? classement(s, c) : null } };
 }
 // Offres reçues pas encore répondues : affaire de vente virtuelle (lecture seule), écrite à la réponse (sale_answer).
 function venteDeOffre(o, jourOuverture) {
  const s = vm(), p = s.clubs[s.club].players.find(x => x.id === o.playerId);
  return { id: 'v:' + o.id, sens: 'vente', playerId: o.playerId, clubId: o.buyer, offerId: o.id, etape: 1, statut: 'a_traiter', ouverteJour: jourOuverture || '', echeanceJour: null, reponseJour: null,
   echanges: [{ jour: jourOuverture || '', de: 'club', kind: 'offre', montant: o.fee, unite: 'eur', verdict: null }], propositions: { n: o.countered ? 1 : 0, max: 1 }, reaction: null,
   club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: p?.name ?? '', poste: p?.pos ?? '', age: p?.age ?? null };
 }
 function toutes() {
  const s = vm(), e = etat(false), res = { ...e.affaires };
  for (const o of s.economy?.offers || []) {
    if (o.expires < s.economy.week || res['v:' + o.id]) continue;
    if (!s.clubs[s.club].players.some(x => x.id === o.playerId) || !s.clubs[o.buyer]) continue;
    res['v:' + o.id] = venteDeOffre(o, jourEcritA());
  }
  // Offre disparue sans réponse (expirée) : affaire abandonnée à l'affichage.
  const offres = offresEnCours(s);
  for (const m of lettres(s)) {
   if (m.dossierTransfert && !res[m.affaire]) res[m.affaire] = m.dossierTransfert;
  }
  // Le courrier conserve l'offre d'origine, y compris dans les sauvegardes où aucune affaire n'a été écrite.
  for (const m of lettres(s)) {
   if (m.type !== 'offre_transfert' || !m.affaire?.startsWith('v:') || res[m.affaire] || !m.player || !entier(m.club)) continue;
   const montant = /^([\d ]+) €$/.exec(m.vars?.montant);
   if (!montant) continue;
   const fee = Number(montant[1].replaceAll(' ', ''));
   if (!nombre(fee)) continue;
   const a = venteDeOffre({ id: m.affaire.slice(2), playerId: m.player, buyer: m.club, fee }, m.date);
   res[m.affaire] = { ...a, statut: 'abandonne', nom: m.vars.joueur || a.nom };
  }
  for (const [id, a] of Object.entries(res)) if (venteExpiree(a, offres)) res[id] = { ...a, statut: 'abandonne' };
  // Affaire libre d'une journée passée : abandonnée à l'affichage (écrite à la prochaine commande, expirer()).
  for (const [id, a] of Object.entries(res)) if (perimee(a, s)) res[id] = { ...a, statut: 'abandonne' };
  // Joueur pris ailleurs par un club géré : perdue à l'affichage (écrite à la prochaine commande, constater()).
  for (const [id, a] of Object.entries(res)) { const pe = perteExterieure(a, s); if (pe) res[id] = avecPerte(a, pe); }
  return res;
 }
 function lignes() {
  return Object.values(toutes()).sort((a, b) => ORDRE[a.statut] - ORDRE[b.statut] || (a.ouverteJour < b.ouverteJour ? 1 : a.ouverteJour > b.ouverteJour ? -1 : 0) || (a.id < b.id ? -1 : 1)).map(ligne);
 }
 function project() {
  const s = vm();
  if (!R() || !s?.economy || !s.clubs?.[s.club] || !s.worldMode) return { available: false, affaires: [] };
  return { available: true, affaires: lignes() };
 }
 const refuserVedette = pl => { const r = typeof vedetteRefus === 'function' ? vedetteRefus(pl) : ''; if (r) throw Error(r); };
 const reponse = (a, extra = {}) => ({ affaire: a ? ligne(a) : null, affaires: lignes(), ...extra });
 // ------------------------------------------------------------------ budget et période
 function budgetVue() {
  const v = typeof budgetTransfertsVue === 'function' ? budgetTransfertsVue() : null;
  return v || { actif: false };
 }
 const arrivee = per => per.immediate ? 'immediate' : (per.date && per.date.slice(5) === '05-01' ? '1er mai' : '1er juillet');
 function rallongePour(fee) {
  const ctx = typeof budgetTransfertsContexte === 'function' ? budgetTransfertsContexte() : null;
  return ctx && typeof nativeBudgetTransferts !== 'undefined' ? nativeBudgetTransferts.demandeRallonge(ctx.e, fee, ctx.cash, ctx.matelas) : 0;
 }
 const horsBudget = fee => typeof budgetTransfertsRefus === 'function' ? budgetTransfertsRefus(fee) : null;
 // Une seule masse : celle de Finances (club-budget.cjs : salaires + avantages). « Engagée » : plus les accords déjà signés pour le 1er juillet.
 function masse() { return Math.round(typeof budgetMasse === 'function' ? budgetMasse(vm().clubs[vm().club]) : vm().clubs[vm().club].players.reduce((n, p) => n + p.salary, 0)); }
 // Hors budget des salaires du conseil (budget-salaires.cjs) : clé présente seulement quand c'est le cas.
 function horsSalaires(w, achat = false) { return typeof budgetSalairesRefus === 'function' && budgetSalairesRefus(w, achat) ? { horsSalaires: true, ...(achat && achatSuivante() ? { salairesSaison: budgetSalairesLibelle() } : {}) } : {}; }
 // Achat entre clubs : le joueur arrive au 1er juillet, c'est la masse de la saison suivante qui compte (marque salairesSaison).
 const regleSaison = () => typeof budgetSalairesNeufs === 'function' && budgetSalairesNeufs();
 const apresSaison = w => Math.round(budgetSalairesProjetee()) + w;
 // Été de la montée (fenetre-promu.cjs) : l'achat arrive tout de suite, ce sont les salaires de cette saison qui comptent.
 const achatSuivante = () => regleSaison() && !(typeof promuFenetre === 'function' && promuFenetre());
 const apresAchat = w => achatSuivante() ? apresSaison(w) : engagee() + w;
 function engagee() { return Math.round(typeof masseEngagee === 'function' ? masseEngagee(vm().clubs[vm().club]) : masse()); }
 // ------------------------------------------------------------------ achat : devis (indemnité)
 function palierIndemnite(s, dv, fee) {
  const E = R().estimation, estime = dv.plancher * (1 + bruit(s, 'indemnite:' + dv.player.id)), ratio = fee / estime;
  return {
   indemnite: ratio < E.indemnite.prudent ? 'prudent' : ratio >= E.indemnite.genereux ? 'genereux' : 'equitable',
   accueil: ratio >= E.accueil.bon ? 'bon' : ratio >= E.accueil.incertain ? 'incertain' : 'mal' };
 }
 function verdictVendeur(dv, fee) {
  if (dv.clause !== null && fee >= dv.clause || fee >= dv.plancher) return 'ok';
  return fee < dv.plancher * R().vendeur.insultant ? 'non' : 'contre';
 }
 function devisAchat(p) {
  const s = vm(), keys = Object.keys(p);
  if (keys.length !== 2 || typeof p.playerId !== 'string' || !entier(p.sellerId)) fail('devis invalide');
  const dv = IM().devisVendeur(p.playerId, p.sellerId);
  if (dv.releaseReason) throw Error(dv.releaseReason + '.');
  refuserVedette(dv.player);
  const V = R().vendeur, anchor = dv.clauseRequise ? dv.clause : dv.fee, vu = new Set();
  // Le club a dit « au moins X » : le staff le sait, tout palier en dessous est « mal parti ».
  const ouverte = Object.values(etat(false).affaires).find(a => a.sens === 'achat' && a.playerId === dv.player.id && a.statut === 'a_traiter'), connu = ouverte?.club?.demandeMin ?? null;
  const paliers = V.paliers.map(r => Math.max(10000, arrondi(anchor * r, V.arrondi))).filter(f => !vu.has(f) && vu.add(f)).map(fee => ({
   fee, ...palierIndemnite(s, dv, fee), ...(connu !== null && fee < connu ? { accueil: 'mal' } : {}), horsBudget: !!horsBudget(fee), rallonge: rallongePour(fee) }));
  const E = R().estimation, valeur = (typeof transferValue === 'function' ? transferValue(dv.player) : dv.fee) * (1 + bruit(s, 'valeur:' + dv.player.id)), rapport = dv.fee / Math.max(1, valeur);
  const per = IM().periode();
  let rivaux = [];
  try { rivaux = IM().rivaux(dv); } catch (e) { rivaux = []; }
  return { devis: { playerId: dv.player.id, sellerId: dv.seller.id, joueur: { nom: dv.player.name, poste: dv.player.pos, age: dv.player.age, contratFin: dv.contractEnd },
   club: { id: dv.seller.id, nom: dv.seller.name, classement: classement(s, dv.seller) },
   valeur: { estimee: Math.max(E.valeur.arrondi, arrondi(valeur, E.valeur.arrondi)), pastille: rapport < E.valeur.bonneAffaire ? 'bonne_affaire' : rapport > E.valeur.chere ? 'chere' : 'prix_juste' },
   paliers, rivaux, embuscade: rivaux.length > 0, periode: { immediate: per.immediate, arrivee: arrivee(per), date: per.date, ouverte: per.ouverte, rouvre: per.reopens, ...(per.jusqu ? { ouverte: true, rouvre: null, jusqu: per.jusqu } : {}) },
   budget: { ...budgetVue(), caisse: Math.round(s.clubs[s.club].cash) }, propositions: { n: ouverte ? ouverte.propositions.n : 0, max: R().propositionsMax }, affaireId: ouverte ? ouverte.id : null } };
 }
 // ------------------------------------------------------------------ achat : offre au club
 const ouvrirEchange = (a, e) => { a.echanges.push({ jour: jourEcritA(), ...e }); if (a.echanges.length > R().gardeEchanges) a.echanges.splice(0, a.echanges.length - R().gardeEchanges); };
 function offrir(p) {
  const s = vm(), keys = Object.keys(p);
  if (keys.length !== 3 || typeof p.playerId !== 'string' || !entier(p.sellerId) || !entier(p.fee) || p.fee < 10000 || p.fee > 1e9) fail('offre invalide');
  const dv = IM().devisVendeur(p.playerId, p.sellerId);
  if (dv.releaseReason) throw Error(dv.releaseReason + '.');
  // Accord déjà conclu pour ce joueur (transfert pas encore effectué) : pas de nouvelle négociation (défaut du 11/12/2026).
  if (typeof calAccordAchat === 'function' && calAccordAchat(p.playerId)) fail('accord déjà conclu pour ce joueur');
  refuserVedette(dv.player);
  const e = etat(true), max = R().propositionsMax;
  let a = Object.values(e.affaires).find(x => x.sens === 'achat' && x.playerId === p.playerId && x.clubId === p.sellerId && x.statut === 'a_traiter');
  if (a && a.etape >= 3) fail('un accord est déjà trouvé avec le club');
  if (a && a.rival?.statut === 'en_lice') fail(RIVAL_EN_LICE);
  if (a && a.propositions.n >= max) fail('trois propositions déjà faites');
  const hb = horsBudget(p.fee); if (hb) throw Error(hb);
  const avantPalier = palierIndemnite(s, dv, p.fee).accueil, reel = verdictVendeur(dv, p.fee);
  if (!a) {
   const id = 'a' + e.suivant++;
   a = e.affaires[id] = { id, sens: 'achat', playerId: p.playerId, clubId: p.sellerId, etape: 1, statut: 'a_traiter', ouverteJour: jourEcritA(), echeanceJour: null, reponseJour: null, echanges: [],
    propositions: { n: 0, max }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: dv.player.name, poste: dv.player.pos, age: dv.player.age, indemnite: null, contrat: null };
   purger(e);
  }
  a.propositions.n++;
  ouvrirEchange(a, { de: 'nous', kind: 'offre', montant: p.fee, unite: 'eur', verdict: reel, delta: delta(reel, VERDICT_ACCUEIL[avantPalier]) });
  if (reel === 'ok' && surprendre(a, 'club', p.fee)) {
   a.etape = 2;
  } else if (reel === 'ok') {
   ouvrirEchange(a, { de: 'club', kind: 'accord', montant: p.fee, unite: 'eur', verdict: null });
   a.indemnite = p.fee; a.etape = 3; a.propositions = { n: 0, max };
  } else if (reel === 'non' || a.propositions.n >= max) {
   ouvrirEchange(a, { de: 'club', kind: 'refus', montant: p.fee, unite: 'eur', verdict: null });
   a.etape = 2; a.statut = 'refuse';
  } else {
   a.club.demandeMin = dv.plancher; a.etape = 2;
   ouvrirEchange(a, { de: 'club', kind: 'contre', montant: dv.plancher, unite: 'eur', verdict: null });
  }
  return reponse(a);
 }
 function accepterDemande(p) {
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  const e = etat(true), a = e.affaires[p.id];
  if (a?.rival?.statut === 'en_lice') fail(RIVAL_EN_LICE);
  if (!a || a.sens !== 'achat' || a.statut !== 'a_traiter' || a.etape !== 2 || a.club.demandeMin === null) fail('aucune demande du club à accepter');
  const dv = IM().devisVendeur(a.playerId, a.clubId);
  if (dv.releaseReason) throw Error(dv.releaseReason + '.');
  refuserVedette(dv.player);
  const fee = a.club.demandeMin, hb = horsBudget(fee); if (hb) throw Error(hb);
  ouvrirEchange(a, { de: 'nous', kind: 'accord', montant: fee, unite: 'eur', verdict: 'ok', delta: null });
  if (surprendre(a, 'club', fee)) return reponse(a);
  a.indemnite = fee; a.etape = 3; a.propositions = { n: 0, max: R().propositionsMax };
  return reponse(a);
 }
 // ------------------------------------------------------------------ achat : contrat avec l'agent
 function affaireContrat(id, etape) {
  const a = etat(false).affaires[id];
  if (!a || a.sens !== 'achat') fail('affaire inconnue');
  if (a.statut === 'perdu') fail('le joueur a rejoint ' + (a.rival?.nom || 'un autre club'));
  if (a.statut !== 'a_traiter' || a.etape !== etape) fail('cette étape n’est pas ouverte');
  return a;
 }
 const saisonsMax = pl => typeof careerContractYears === 'function' ? Math.max(0, Math.min(3, careerContractYears(pl))) : 3;
 const saisonsVoulues = pl => R().agent.saisonsDemandees.find(x => pl.age <= x.ageMax).saisons;
 // Salaires de l'agent pour ce joueur : demande (publique) et minimum (caché, bruité par la relation, le caractère et le hasard du jour).
 function salaires(pl, years) {
  const ask = askingWage(pl, 'recruit');
  return { ask: typeof tonAgentDemandeAffaire === 'function' ? tonAgentDemandeAffaire(ask, pl.id) : ask, min: years ? minimumAgent(pl, years) : null };
 }
 // Minimum seul (ouverture de l'agent) : la demande publique, lue seulement, n'est pas recalculée pour rien.
 const minimumAgent = (pl, years) => typeof tonAgentSeuilAffaire === 'function' ? tonAgentSeuilAffaire(reservationWage(pl, 'recruit', years), pl.id) : reservationWage(pl, 'recruit', years);
 // Demande unique d'une recrue (vRecrue 1, 04/12/2026) : la demande d'OUVERTURE de l'agent est le chiffre de la liste
 // « Entre clubs », de la recherche ciblée et du pré-contrat. Seule cette ouverture change : minimum de l'agent, accord,
 // contre-demandes, paliers de la grille et contrôles d'argent restent ceux de main (marge salariale contrôlée sur le
 // salaire réellement proposé : PR à part). Ligne de journal sans marque vRecrue (moteur de main) : règle de main.
 const regleRecrueMain = () => globalThis.nativeReglesRecrueJournal === 0;
 // Index des effectifs (club-budget.cjs) ; sans lui (module seul), recherche directe.
 const sousContratAilleurs = pl => { if (typeof recrueSousContrat === 'function') return recrueSousContrat(pl); const s = vm(); return !!s && s.clubs.some(c => c.id !== s.club && c.players.some(q => q.id === pl.id)); };
 // Ouverture de l'agent pour un joueur d'un autre club : max(actuel × 1,05 ; juste) × attrait (club-budget.cjs,
 // recrueDemandeOuverture) × écart de l'agent du jour, jamais sous le salaire actuel, puis au moins le minimum de l'agent
 // pour la durée voulue (comme main) et 1 000 €/semaine. {salaire, saisons}.
 function ouvertureAgent(pl) {
  if (regleRecrueMain()) { const m = saisonsMax(pl), v = Math.min(saisonsVoulues(pl), m), base = salaires(pl, 0).ask; return m < 1 ? { salaire: base, saisons: 0 } : { salaire: Math.max(base, salaires(pl, v).min), saisons: v }; }
  const ask0 = typeof recrueDemandeOuverture === 'function' ? recrueDemandeOuverture(pl) : askingWage(pl, 'recruit');
  const ecart = typeof tonAgentDemandeAffaire === 'function' ? tonAgentDemandeAffaire(ask0, pl.id) : ask0;
  const actuel = Number.isFinite(pl.salary) && pl.salary > 0 && sousContratAilleurs(pl) ? Math.ceil(pl.salary / 10) * 10 : 0;
  const ask = Math.max(ecart, actuel), max = saisonsMax(pl);
  if (max < 1) return { salaire: Math.max(1000, ask), saisons: 0 };
  const voulues = Math.min(saisonsVoulues(pl), max);
  return { salaire: Math.max(1000, ask, minimumAgent(pl, voulues)), saisons: voulues };
 }
 // Contre-demandes ouvertes (achat entre clubs, étape 3) par joueur ET vendeur : relues une fois par passe de la liste
 // (recrueMemoValeur). Affaire perdue (joueur pris ailleurs) ou close : ignorée.
 function contreDemandes() {
  const lire = () => { const s = vm(), m = new Map(); for (const a of Object.values(etat(false).affaires)) { const k = a.playerId + ':' + a.clubId;
   if (a.sens === 'achat' && a.libre !== true && a.statut === 'a_traiter' && a.etape === 3 && a.agent.demande && !m.has(k) && !perteExterieure(a, s)) m.set(k, a); } return m; };
  return typeof recrueMemoValeur === 'function' ? recrueMemoValeur('affaires:contre', lire) : lire();
 }
 const clubDe = pl => { const s = vm(); return s?.clubs.find(c => c.id !== s.club && c.players.some(q => q.id === pl.id))?.id ?? -1; };
 // Chiffre de la liste « Entre clubs », de la recherche ciblée et du pré-contrat : celui que devisContrat annonce ce jour
 // (contre-demande de l'affaire ouverte telle quelle, comme main, sinon l'ouverture).
 function demandeRecrue(pl, clubId = clubDe(pl)) {
  const ouverte = contreDemandes().get(pl.id + ':' + clubId);
  return ouverte ? ouverte.agent.demande.salaire : ouvertureAgent(pl).salaire;
 }
 // Joueur libre (recherche ciblée) : demande courante du devis libre sans option (devisLibre, règle de main) : celle de
 // l'affaire ouverte après une contre-demande, sinon l'ouverture. Ancienne sauvegarde sans prime (price absent) : prime 0
 // le temps de ce calcul en lecture seule (la recherche ne s'arrête pas sur « Prime invalide » ; devis et signature
 // gardent la règle de main).
 function demandeLibre0(pl) {
  const ouverte = libreOuverte(etat(false), pl.id);
  if (ouverte?.agent.demande) return ouverte.agent.demande.salaire;
  const max = saisonsMax(pl), voulues = Math.min(saisonsVoulues(pl), max);
  const calcul = () => avecOffre(pl, {}, voulues || 1, () => Math.max(askingWage(pl, 'recruit'), voulues ? reservationWage(pl, 'recruit', voulues) : 0));
  if (Number.isFinite(pl.price)) return calcul();
  const avait = Object.hasOwn(pl, 'price'), avant = pl.price;
  pl.price = 0;
  try { return calcul(); } finally { if (avait) pl.price = avant; else delete pl.price; }
 }
 // Devis par joueur libre ({playerId}) ou affaire libre ({id}) : devisLibre ; sinon l'achat entre clubs, inchangé.
 const demandeLibre = p => typeof p.playerId === 'string' && p.id === undefined || typeof p.id === 'string' && etat(false).affaires[p.id]?.libre === true;
 const demandeJoker = p => p.joker !== undefined || typeof p.id === 'string' && !!etat(false).affaires[p.id]?.joker;
 function devisContrat(p) {
  if (demandeJoker(p)) return devisJoker(p);
  if (demandeLibre(p)) return devisLibre(p);
  // Clé facultative `salaire` (07/12/2026) : accueil estimé d'un salaire libre, calculé comme celui des paliers.
  if (Object.keys(p).some(k => k !== 'id' && k !== 'salaire') || typeof p.id !== 'string') fail('affaire invalide');
  if (p.salaire !== undefined && !salaireDevisValide(p.salaire, 1000)) fail('salaire invalide');
  const s = vm(), a = affaireContrat(p.id, 3), t = trouver(a.playerId, a.clubId);
  if (!t) fail('joueur introuvable');
  const pl = t.p, G = R().agent, E = R().estimation, base = salaires(pl, 0).ask, max = saisonsMax(pl);
  if (max < 1) fail('sa carrière ne permet plus de contrat');
  const vu = new Set(), paliersSalaire = G.paliers.map(r => Math.max(1000, arrondi(base * r, G.arrondi))).filter(f => !vu.has(f) && vu.add(f));
  const saisons = [1, 2, 3].filter(y => y <= max), grille = {}, estimes = {}, minimums = {};
  const accueilDe = (w, estime) => { const r = w / estime; return r >= G.accueil.bon ? 'bon' : r >= G.accueil.incertain ? 'incertain' : 'mal'; };
  for (const y of saisons) {
   const min = salaires(pl, y).min, estime = min * (1 + bruit(s, 'contrat:' + pl.id + ':' + y));
   estimes[y] = estime;
   minimums[y] = min;
   grille[y] = paliersSalaire.map(w => accueilDe(w, estime));
  }
  const actuelle = masse(), nom = typeof tonAgentNom === 'function' ? tonAgentNom(pl.id) : 'L’agent';
  // Demande d'ouverture jamais sous le minimum de l'agent pour la durée voulue (demande arrondie à la dizaine, minimum à la
  // centaine supérieure) : la reprendre telle quelle conclut l'accord au premier clic.
  const voulues = Math.min(saisonsVoulues(pl), max);
  // vRecrue 1 : sans contre-demande, l'ouverture de la demande unique (chiffre de la liste). `hors` : demande au-delà de la
  // marge salariale ou du plafond de 100 000 € ; l'écran garde alors le palier de la grille (montant proposable, comme main).
  let demande = a.agent.demande || (regleRecrueMain() ? { salaire: Math.max(base, salaires(pl, voulues).min), saisons: voulues } : ouvertureAgent(pl));
  const maximum = salaireMax(pl, a);
  if (!regleRecrueMain()) demande = { ...demande, hors: demande.salaire > maximum || (typeof a2rRefusRecrue === 'function' && !!a2rRefusRecrue(demande.salaire, true)) };
  return { devis: { id: a.id, playerId: pl.id, joueur: { nom: pl.name, poste: pl.pos, age: pl.age }, agent: { nom, demande, saisonsVoulues: Math.min(saisonsVoulues(pl), max) },
   // Arrivée si la signature se fait aujourd'hui (jauges réglementaires de l'écran).
   arrivee: arrivee(IM().periode()),
   // Demande pour chaque durée (lecture seule) : jamais sous le minimum de l'agent pour cette durée ; la reprendre conclut.
   demandes: Object.fromEntries(saisons.map(y => [y, Math.max(demande.salaire, minimums[y])])),
   saisons, paliers: paliersSalaire.map((w, i) => ({ salaire: w, a2r: typeof a2rRefusRecrue === 'function' ? !!a2rRefusRecrue(w, true) : false, ...horsSalaires(w, true), masseApres: apresAchat(w), accueil: Object.fromEntries(saisons.map(y => [y, grille[y][i]])) })),
   masse: { actuelle, caisse: Math.round(s.clubs[s.club].cash) }, indemnite: a.indemnite, propositions: { ...a.propositions },
   ...(maximum < SALAIRE_MAX ? { salaireMax: maximum } : {}),
   ...(p.salaire !== undefined ? { salaireLibre: { salaire: p.salaire, a2r: typeof a2rRefusRecrue === 'function' ? !!a2rRefusRecrue(p.salaire, true) : false, ...horsSalaires(p.salaire, true), masseApres: apresAchat(p.salaire),
    accueil: Object.fromEntries(saisons.map(y => [y, accueilDe(p.salaire, estimes[y])])), bornes: salaireBornes(1000, maximum) } } : {}) } };
 }
 function niveauReaction(ratio, humeur) {
  const G = R().agent.reaction, ecart = ratio >= G.satisfait ? 0 : ratio >= G.reserve ? 1 : 2;
  return REACTIONS[Math.max(ecart, HUMEUR_NIVEAU[humeur] ?? 0)];
 }
 function contrat(p) {
  if (demandeJoker(p)) return contratJoker(p);
  if (demandeLibre(p)) return contratLibre(p);
  if (Object.keys(p).length !== 3 || typeof p.id !== 'string' || !entier(p.salaire) || p.salaire < 1000 || p.salaire > 100000 || ![1, 2, 3].includes(p.saisons)) fail('proposition de contrat invalide');
  const s = vm(), e = etat(true), a = affaireContrat(p.id, 3), t = trouver(a.playerId, a.clubId);
  if (!t) fail('joueur introuvable');
  const pl = t.p, max = R().propositionsMax;
  if (p.saisons > saisonsMax(pl)) fail('cette durée dépasse la retraite prévue du joueur');
  if (a.rival?.statut === 'en_lice') fail(RIVAL_EN_LICE);
  if (a.propositions.n >= max) fail('trois propositions déjà faites');
  const tropHaut = salaireTropHaut(pl, a, p.salaire); if (tropHaut) throw Error(tropHaut);
  const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire, true) : ''; if (a2r) throw Error(a2r);
  const { ask, min } = salaires(pl, p.saisons);
  repondreAgent(s, a, pl, p, ask, min, () => accordAchat(s, a, p.salaire, p.saisons));
  return reponse(a);
 }
 function accordAchat(s, a, salaire, saisons) {
  const per = IM().periode(), v = budgetVue();
  return { indemnite: a.indemnite, salaire, saisons, arrivee: arrivee(per), budgetApres: v.actif ? Math.max(0, v.disponible - a.indemnite) : Math.max(0, Math.round(s.clubs[s.club].cash) - a.indemnite), masseApres: engagee() + salaire };
 }
 // Réponse de l'agent à une proposition (achat entre clubs et joueur libre) : accord, refus ou contre-demande, réaction en
 // trois mots, patience et relation (ton-agent.cjs). `accord()` rend l'accord de principe propre au sens de l'affaire.
 function repondreAgent(s, a, pl, p, ask, min, accord) {
  const G = R().agent, max = R().propositionsMax, estime = min * (1 + bruit(s, 'contrat:' + pl.id + ':' + p.saisons));
  const ratioEstime = p.salaire / estime, avant = ratioEstime >= G.accueil.bon ? 'bon' : ratioEstime >= G.accueil.incertain ? 'incertain' : 'mal';
  const reel = p.salaire >= min ? 'ok' : p.salaire < ask * G.insultant ? 'non' : 'contre';
  const n = a.propositions.n + 1, patience = typeof tonAgentPatience === 'function' ? Math.min(max, tonAgentPatience(pl.id)) : max;
  a.propositions.n = n;
  if (typeof tonAgentNoterAffaire === 'function') tonAgentNoterAffaire(pl.id);
  ouvrirEchange(a, { de: 'nous', kind: 'offre', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: reel, delta: delta(reel, VERDICT_ACCUEIL[avant]) });
  const humeur = typeof tonAgentHumeurN === 'function' ? tonAgentHumeurN(pl.id, n) : 'calme';
  const relation = d => { if (typeof tonAgentRelationAffaire === 'function') tonAgentRelationAffaire(pl.id, d); };
  if (reel === 'ok' && a.libre !== true && surprendre(a, 'contrat', p.salaire, p.saisons)) {
   // L'agent accepte mais annonce une autre offre : l'affaire reste à l'étape 3, rival en lice.
   a.reaction = 'satisfait'; a.agent.demande = null; relation(1);
  } else if (reel === 'ok') {
   ouvrirEchange(a, { de: 'agent', kind: 'accord', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: null });
   a.reaction = 'satisfait'; a.contrat = { salaire: p.salaire, saisons: p.saisons }; a.agent.demande = null; a.etape = 4; relation(1);
   a.accord = accord();
  } else if (reel === 'non' || n >= patience) {
   ouvrirEchange(a, { de: 'agent', kind: 'refus', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: null });
   a.reaction = 'agace'; a.statut = 'refuse'; relation(reel === 'non' ? -2 : -1);
  } else {
   a.agent.demande = { salaire: min, saisons: p.saisons };
   ouvrirEchange(a, { de: 'agent', kind: 'contre', montant: min, unite: 'eur_sem', saisons: p.saisons, verdict: null });
   a.reaction = niveauReaction(p.salaire / min, humeur);
  }
 }
 // ------------------------------------------------------------------ joueur libre (S.market) : affaire sans club vendeur
 // Même objet affaire (sens 'achat', libre:true, clubId -1), étapes 3 (contrat) puis 4 (accord) ; indemnite = prime à la
 // signature (contractFee). Pas d'écart de l'agent en plus : askingWage et reservationWage d'une piste du marché sont déjà
 // enveloppés par ton-agent.cjs (demande, seuil) ; rôle promis, prime en plus et clause (facultatifs) sont actifs le temps
 // du calcul, comme à la signature (gestion.cjs, nativeContratSigner) : le minimum de l'affaire est celui de negotiateContract.
 // clauseMontant (07/12/2026) : clause à montant libre en € (bornes, pas et interdiction en France : clauses-contrat.cjs).
 const CLES_OFFRE = ['role', 'prime', 'clause', 'clauseMontant'];
 function optionsOffre(p) {
  const o = {};
  if (p.role !== undefined) { if (!roles.includes(p.role)) fail('rôle inconnu'); o.role = p.role; }
  if (p.prime !== undefined) { if (!entier(p.prime) || p.prime < 0) fail('prime invalide'); o.prime = p.prime; }
  if (p.clause !== undefined) { if (!['sans', 'haute', 'moyenne', 'basse'].includes(p.clause)) fail('clause invalide'); o.clause = p.clause; }
  if (p.clauseMontant !== undefined) {
   if (!entier(p.clauseMontant) || p.clauseMontant <= 0) fail('clause invalide');
   if (o.clause !== undefined && o.clause !== 'sans') fail('clause invalide : un niveau ou un montant, pas les deux');
   o.clauseMontant = p.clauseMontant;
  }
  return o;
 }
 function avecOffre(pl, o, saisons, fn) {
  const charge = { years: saisons };
  if (o.prime !== undefined) charge.prime = o.prime;
  if (o.clause !== undefined) charge.clause = o.clause;
  if (o.clauseMontant !== undefined) charge.clauseMontant = o.clauseMontant;
  const extras = typeof clausesPreparer === 'function' ? clausesPreparer(pl, 'recruit', charge) : null;
  try { return o.role && typeof roleContratAvec === 'function' ? roleContratAvec(pl, o.role, fn) : fn(); }
  finally { if (extras && typeof clausesFin === 'function') clausesFin(); }
 }
 const libreOuverte = (e, id) => Object.values(e.affaires).find(a => a.libre === true && !a.joker && a.playerId === id && a.statut === 'a_traiter' && !perimee(a, vm())) || null;
 // Rupture avec l'agent (« coupe court ») : joueur fermé jusqu'à la journée suivante, par l'affaire ou par l'ancienne négociation.
 function fermeLibre(id) {
  const s = vm(), j = journee(s);
  if (Object.values(etat(false).affaires).some(a => a.libre === true && a.playerId === id && a.statut === 'refuse' && a.joker?.refus !== 'club' && a.journee === j)) return true;
  const t = typeof talkKey === 'function' ? s.economy?.talks?.[talkKey(id, 'recruit')] : null;
  return !!t && (t.status === 'withdrawn' || t.status === 'counter' && t.attempts >= 3);
 }
 // Refus du marché (pastilles de l'écran) : {code, raison} ; mêmes gardes que la commande recruit (gestion.cjs).
 function refusLibre(pl, prime, o) {
  const s = vm(), r = [], cal = typeof calendrierRefusRecrue === 'function' ? calendrierRefusRecrue() : '';
  if (s.live && !s.live.finished) r.push({ code: 'match', raison: 'Indisponible pendant un match.' });
  if (cal) r.push({ code: 'calendrier', raison: cal });
  const vedette = typeof vedetteRefus === 'function' ? vedetteRefus(pl) : ''; if (vedette) r.push({ code: 'ambition', raison: vedette });
  const envie = !vedette && typeof aiRosterLibreRefus === 'function' ? aiRosterLibreRefus(pl, o.role) : null; if (envie) r.push(envie);
  if (fermeLibre(pl.id)) r.push({ code: 'ferme', raison: 'Le joueur ne négociera plus avant la prochaine journée.' });
  if (typeof professionalPlaces === 'function' && professionalPlaces() <= 0) r.push({ code: 'places', raison: 'Effectif complet.' });
  if (s.clubs[s.club].cash < prime) r.push({ code: 'caisse', raison: 'Trésorerie insuffisante pour la prime.' });
  const hb = horsBudget(prime); if (hb) r.push({ code: 'budget', raison: hb, rallonge: rallongePour(prime) });
  if (saisonsMax(pl) < 1) r.push({ code: 'retraite', raison: 'Sa carrière ne permet plus de contrat.' });
  const role = o.role && typeof roleContratRefus === 'function' ? roleContratRefus(pl, o.role) : ''; if (role) r.push({ code: 'role', raison: role });
  return r;
 }
 // Affaire libre visée par {id} (étape donnée) ou ouverte cette journée pour {playerId} (null si aucune).
 function affaireLibre(p, etape) {
  if (p.id === undefined) return libreOuverte(etat(false), p.playerId);
  const a = etat(false).affaires[p.id];
  if (!a || a.libre !== true || (p.playerId !== undefined && p.playerId !== a.playerId)) fail('affaire inconnue');
  if (a.statut !== 'a_traiter' || perimee(a, vm()) || a.etape !== etape) fail(a.statut === 'a_traiter' && a.etape === 4 && etape === 3 ? 'un accord est déjà trouvé avec l’agent' : 'cette étape n’est pas ouverte');
  return a;
 }
 // Plancher hebdomadaire d'une proposition à un joueur libre (celui du budget quand il est actif).
 function plancherLibre() { return typeof budgetActif === 'function' && budgetActif() ? budgetPlancherHebdo() : 1000; }
 // Salaire libre d'un devis (clé `salaire`, 07/12/2026) : mêmes bornes que la proposition (affaire_contrat), pas de la grille.
 const SALAIRE_MAX = 100000;
 const salaireDevisValide = (w, plancher) => entier(w) && w >= plancher && w <= SALAIRE_MAX;
 const salaireBornes = (plancher, max) => ({ min: plancher, max, pas: R().agent.arrondi });
 // Maximum proposable à ce joueur (club-budget.cjs, salaireMaxProposable) : la demande en cours de l'agent reste proposable.
 const salaireMax = (pl, a) => typeof salaireMaxProposable === 'function' ? salaireMaxProposable(pl, 'recruit', [a?.agent?.demande?.salaire]) : SALAIRE_MAX;
 const salaireMaxAffaire = a => salaireMax(trouver(a.playerId, a.clubId)?.p, a);
 const salaireTropHaut = (pl, a, w) => typeof salaireMaxRefus === 'function' ? salaireMaxRefus(pl, 'recruit', w, [a?.agent?.demande?.salaire]) : '';
 function devisLibre(p) {
  if (Object.keys(p).some(k => !['id', 'playerId', 'cran', 'salaire', ...CLES_OFFRE].includes(k))) fail('affaire invalide');
  if (p.salaire !== undefined && !salaireDevisValide(p.salaire, plancherLibre())) fail('salaire invalide');
  const s = vm(), o = optionsOffre(p), ouverte = affaireLibre(p, 3), id = ouverte ? ouverte.playerId : p.playerId, pl = trouverMarche(id);
  if (!pl) fail('joueur absent du marché');
  const G = R().agent, max = saisonsMax(pl), saisons = [1, 2, 3].filter(y => y <= max), voulues = Math.min(saisonsVoulues(pl), max), plancher = plancherLibre();
  let offre = null;
  if (p.cran !== undefined) {
   if (!entier(p.cran) || p.cran < 0 || o.prime !== undefined) fail('prime invalide');
   offre = clausesOffre(pl, 'recruit');
   if (p.cran >= offre.crans[3].length) fail('prime invalide');
  }
  const durees = {}, evaluations = {};
  for (const y of saisons.length ? saisons : [1]) {
   const charge = offre ? { ...o, prime: offre.primeBase + (offre.crans[y][p.cran] ?? 0) } : o;
   avecOffre(pl, charge, y, () => {
    const prime = contractFee(pl, 'recruit');
    durees[y] = { prime, refus: refusLibre(pl, prime, o) };
    evaluations[y] = { demande: askingWage(pl, 'recruit'), seuil: reservationWage(pl, 'recruit', y) };
   });
  }
  // La demande d'ouverture respecte le minimum de la durée demandée. La grille ne ferme que si
  // même la prime la moins chère est refusée, et chaque ligne garde son propre devis.
  const souhaitee = ouverte?.agent.demande?.saisons || voulues || 1;
  const { demande: base, seuil } = evaluations[voulues || 1];
  const { prime } = durees[souhaitee] ?? durees[voulues || 1];
  const refus = Object.values(durees).reduce((a, b) => a.prime <= b.prime ? a : b).refus;
  const vu = new Set();
  const paliersSalaire = G.paliers.map(r => Math.max(plancher, arrondi(base * r, G.arrondi))).filter(f => !vu.has(f) && vu.add(f));
  const estime = Object.fromEntries(saisons.map(y => [y, evaluations[y].seuil * (1 + bruit(s, 'contrat:' + pl.id + ':' + y))]));
  const actuelle = masse(), nom = typeof tonAgentNom === 'function' ? tonAgentNom(pl.id) : 'L’agent';
  const maximum = salaireMax(pl, ouverte);
  const ouverteDemande = ouverte?.agent.demande || { salaire: Math.max(base, voulues ? seuil : 0), saisons: voulues };
  const palier = w => ({ salaire: w, a2r: typeof a2rRefusRecrue === 'function' ? !!a2rRefusRecrue(w) : false, ...horsSalaires(w), masseApres: engagee() + w,
   accueil: Object.fromEntries(saisons.map(y => [y, w / estime[y] >= G.accueil.bon ? 'bon' : w / estime[y] >= G.accueil.incertain ? 'incertain' : 'mal'])) });
  return { devis: { id: ouverte ? ouverte.id : null, libre: true, playerId: pl.id, joueur: { nom: pl.name, poste: pl.pos, age: pl.age },
   agent: { nom, demande: ouverteDemande, saisonsVoulues: voulues },
   // Demande pour chaque durée (lecture seule) : jamais sous le minimum de l'agent pour cette durée ; la reprendre conclut.
   demandes: Object.fromEntries(saisons.map(y => [y, Math.max(ouverteDemande.salaire, evaluations[y].seuil)])),
   saisons, durees, paliers: paliersSalaire.map(palier),
   masse: { actuelle, caisse: Math.round(s.clubs[s.club].cash) }, prime, indemnite: prime, refus,
   budget: { ...budgetVue(), caisse: Math.round(s.clubs[s.club].cash) }, options: offre ? { ...o, cran: p.cran } : o,
   propositions: ouverte ? { ...ouverte.propositions } : { n: 0, max: R().propositionsMax },
   ...(maximum < SALAIRE_MAX ? { salaireMax: maximum } : {}),
   ...(p.salaire !== undefined ? { salaireLibre: { ...palier(p.salaire), bornes: salaireBornes(plancher, maximum) } } : {}) } };
 }
 function contratLibre(p) {
  const plancher = plancherLibre();
  if (Object.keys(p).some(k => !['id', 'playerId', 'salaire', 'saisons', 'memoriser', ...CLES_OFFRE].includes(k)) || !entier(p.salaire) || p.salaire < plancher || p.salaire > 100000 || ![1, 2, 3].includes(p.saisons)
   || p.memoriser !== undefined && p.memoriser !== true) fail('proposition de contrat invalide');
  const s = vm(), e = etat(true);
  expirer(e);
  let a = affaireLibre(p, 3);
  if (a && a.etape !== 3) fail('un accord est déjà trouvé avec l’agent');
  const id = a ? a.playerId : p.playerId, pl = trouverMarche(id), o = optionsOffre(p), max = R().propositionsMax;
  if (!pl) fail('joueur absent du marché');
  if (p.saisons > saisonsMax(pl)) fail('cette durée dépasse la retraite prévue du joueur');
  if (a && a.propositions.n >= max) fail('trois propositions déjà faites');
  const tropHaut = salaireTropHaut(pl, a, p.salaire); if (tropHaut) throw Error(tropHaut);
  const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire) : ''; if (a2r) throw Error(a2r);
  avecOffre(pl, o, p.saisons, () => {
   const prime = contractFee(pl, 'recruit'), refus = refusLibre(pl, prime, o);
   if (refus.length) throw Error(refus[0].raison);
   const ask = askingWage(pl, 'recruit'), min = reservationWage(pl, 'recruit', p.saisons);
   if (!a) {
    const nid = 'a' + e.suivant++;
    a = e.affaires[nid] = { id: nid, sens: 'achat', libre: true, playerId: pl.id, clubId: -1, etape: 3, statut: 'a_traiter', ouverteJour: jourEcritA(), journee: journee(s), echeanceJour: null, reponseJour: null, echanges: [],
     propositions: { n: 0, max }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: pl.name, poste: pl.pos, age: pl.age, indemnite: prime, contrat: null };
    purger(e);
   }
   a.indemnite = prime;
   repondreAgent(s, a, pl, p, ask, min, () => {
    Object.assign(a.contrat, o);
    const v = budgetVue();
    return { indemnite: prime, salaire: p.salaire, saisons: p.saisons, arrivee: 'immediate', budgetApres: v.actif ? Math.max(0, v.disponible - prime) : Math.max(0, Math.round(s.clubs[s.club].cash) - prime), masseApres: engagee() + p.salaire };
   });
  });
  // Conditions de cette offre gardées dans l'affaire (clé explicite `memoriser`, écran « Contrat avec l'agent » du
  // 07/12/2026) : un rechargement en pleine négociation reprend rôle, prime et clause. Sans la clé, rien n'est écrit.
  if (p.memoriser === true) a.offreGardee = { ...o };
  return reponse(a);
 }
 // ------------------------------------------------------------------ joker médical : affaire libre marquée `joker`
 // Le joueur est sans club ou sous contrat ailleurs ; un salaire, jusqu'à une date imposée. Droit, plafond, quota de non
 // formés et réponse de l'autre club : joker-medical.cjs.
 function trouverJoker(a) {
  const t = trouver(a.playerId, a.joker.origine ?? undefined);
  if (t) return t;
  const p = vm().economy?.freeAgents?.find(x => x.id === a.playerId);
  return p ? { p, club: null } : null;
 }
 const jokerConditions = (playerId, blesseId, salaire) => typeof jokerMedicalConditions === 'function' ? jokerMedicalConditions(playerId, blesseId, salaire) : null;
 const jokerOuverte = (e, id, blesseId) => Object.values(e.affaires).find(a => a.joker?.blesseId === blesseId && a.playerId === id && a.statut === 'a_traiter' && !perimee(a, vm())) || null;
 function cibleJoker(p, cles) {
  if (Object.keys(p).some(k => !cles.includes(k))) fail('affaire invalide');
  let a;
  if (p.id !== undefined) {
   a = etat(false).affaires[p.id];
   if (!a?.joker || p.playerId !== undefined && p.playerId !== a.playerId || p.joker !== undefined && p.joker !== a.joker.blesseId) fail('affaire inconnue');
   if (a.statut !== 'a_traiter' || perimee(a, vm()) || a.etape !== 3) fail('cette étape n’est pas ouverte');
  } else {
   if (typeof p.playerId !== 'string' || typeof p.joker !== 'string') fail('affaire invalide');
   a = jokerOuverte(etat(false), p.playerId, p.joker);
   if (a && a.etape !== 3) fail('un accord est déjà trouvé avec l’agent');
  }
  const playerId = a ? a.playerId : p.playerId, blesseId = a ? a.joker.blesseId : p.joker;
  const c = jokerConditions(playerId, blesseId);
  if (!c) fail('joker médical indisponible');
  return { a, playerId, blesseId, c };
 }
 // Demande de l'agent (celle de la liste des candidats) et minimum caché, jamais au-dessus de la demande.
 function salairesJoker(c, playerId) {
  const bas = Math.round(c.demande * .93 / 100) * 100;
  const min = typeof tonAgentSeuilAffaire === 'function' ? tonAgentSeuilAffaire(bas, playerId) : bas;
  return { ask: c.demande, min: Math.max(c.plancher, Math.min(c.demande, min)) };
 }
 function devisJoker(p) {
  if (p.salaire !== undefined && !salaireDevisValide(p.salaire, plancherLibre())) fail('salaire invalide');
  const s = vm(), { a, playerId, blesseId, c } = cibleJoker(p, ['id', 'playerId', 'joker', 'salaire']);
  const G = R().agent, { ask, min } = salairesJoker(c, playerId), estime = min * (1 + bruit(s, 'contrat:' + playerId + ':1'));
  const ferme = fermeLibre(playerId) ? [{ code: 'ferme', raison: 'Le joueur ne négociera plus avant la prochaine journée.' }] : [];
  const refus = [...ferme, ...(c.blocage ? [c.blocage] : [])];
  const actuelle = masse();
  // Hors plafond ou A2R à ce salaire précis (le reste est dans `refus`).
  const palier = w => ({ salaire: w, a2r: !c.blocage && !!jokerConditions(playerId, blesseId, w)?.blocage, masseApres: engagee() + w,
   accueil: { 1: w / estime >= G.accueil.bon ? 'bon' : w / estime >= G.accueil.incertain ? 'incertain' : 'mal' } });
  const vu = new Set(), paliers = G.paliers.map(r => Math.max(c.plancher, arrondi(ask * r, G.arrondi))).filter(f => !vu.has(f) && vu.add(f));
  const demande = a?.agent.demande || { salaire: ask, saisons: 1 };
  return { devis: { id: a ? a.id : null, libre: true, playerId, joueur: { nom: c.nom, poste: c.poste, age: c.age },
   joker: { blesseId, fin: c.fin ?? a?.joker.fin ?? null, origine: c.origineId, origineNom: c.origineNom, horsPlafond: c.horsPlafond },
   agent: { nom: typeof tonAgentNom === 'function' ? tonAgentNom(playerId) : 'L’agent', demande, saisonsVoulues: 1 },
   demandes: { 1: demande.salaire }, saisons: [1], durees: { 1: { prime: 0, refus } }, paliers: paliers.map(palier),
   masse: { actuelle, caisse: Math.round(s.clubs[s.club].cash) }, prime: 0, indemnite: 0, refus, options: {},
   propositions: a ? { ...a.propositions } : { n: 0, max: R().propositionsMax },
   ...(p.salaire !== undefined ? { salaireLibre: { ...palier(p.salaire), bornes: salaireBornes(c.plancher) } } : {}) } };
 }
 function contratJoker(p) {
  const s = vm(), e = etat(true);
  expirer(e);
  const cible = cibleJoker(p, ['id', 'playerId', 'joker', 'salaire', 'saisons']);
  const { playerId, blesseId, c } = cible, max = R().propositionsMax;
  let a = cible.a;
  if (!entier(p.salaire) || p.salaire < c.plancher || p.salaire > SALAIRE_MAX || p.saisons !== 1) fail('proposition de contrat invalide');
  if (a && a.propositions.n >= max) fail('trois propositions déjà faites');
  if (fermeLibre(playerId)) throw Error('Le joueur ne négociera plus avant la prochaine journée.');
  const blocage = jokerConditions(playerId, blesseId, p.salaire).blocage;
  if (blocage) throw Error(blocage.raison);
  if (!a) {
   const nid = 'a' + e.suivant++;
   a = e.affaires[nid] = { id: nid, sens: 'achat', libre: true, playerId, clubId: -1, etape: 3, statut: 'a_traiter', ouverteJour: jourEcritA(), journee: journee(s), echeanceJour: null, reponseJour: null, echanges: [],
    propositions: { n: 0, max }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: c.nom, poste: c.poste, age: c.age, indemnite: 0, contrat: null,
    joker: { blesseId, fin: c.fin, origine: c.origineId, horsPlafond: c.horsPlafond } };
   purger(e);
  }
  const { ask, min } = salairesJoker(c, playerId);
  repondreAgent(s, a, trouverJoker(a).p, p, ask, min, () => {
   const v = budgetVue();
   return { indemnite: 0, salaire: p.salaire, saisons: 1, arrivee: 'immediate', budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: engagee() + p.salaire };
  });
  return reponse(a);
 }
 function signerJoker(p) {
  const a = etat(false).affaires[p.id];
  if (a.statut !== 'a_traiter' || perimee(a, vm()) || a.etape !== 4 || !a.contrat) fail('cette étape n’est pas ouverte');
  if (typeof jokerMedicalSigner !== 'function') fail('signature indisponible');
  const res = jokerMedicalSigner({ playerId: a.playerId, blesseId: a.joker.blesseId, salary: a.contrat.salaire }, { salaireConvenu: true });
  const signe = res.jokerMedical.status === 'signe';
  ouvrirEchange(a, signe ? { de: 'nous', kind: 'signature', montant: 0, unite: 'eur', verdict: 'ok', delta: null }
   : { de: 'club', kind: 'refus', montant: 0, unite: 'eur', verdict: null });
  a.statut = signe ? 'conclu' : 'refuse';
  if (signe) { a.accord = { ...a.accord, masseApres: engagee() }; a.conclu = jourEcritA(); }
  else a.joker.refus = 'club';
  return reponse(a, res);
 }
 // Bilan du dossier : photographie prise avant que l'effectif ne change, puis lecture des feuilles terminées.
 const recrueDuClub = (s, club, id) => s.clubs[club]?.players.find(p => p.id === id);
 const marqueEntree = p => [p?.joinedSeason, p?.joinedRound].every(nombre) ? [p.joinedSeason, p.joinedRound] : null;
 const arriveeConfirmee = (b, p, quand) => {
  if (!p || !date(quand)) return;
  b.arrivee = quand;
  b.entree = marqueEntree(p);
 };
 function preparerSuivi(s, a, p) {
  const besoin = p && typeof recruitmentNeeds === 'function'
   ? recruitmentNeeds(s.clubs[s.club]).find(n => n.need && n.pos === p.pos)
   : null;
  return {
   club: s.club, poste: p?.pos || a.poste || '', motif: besoin?.reasons?.[0] ?? null, role: a.contrat?.role ?? null,
   prevue: null, arrivee: null, entree: null, rencontres: 0, apparitions: 0, minutes: 0, titularisations: 0,
   reperes: faitsParFamille[p?.fam] || ['essais', 'plaquages'], faitsMatchs: 0, faits: {},
  };
 }
 function accordDiffere(s, a, club) {
  return s.venteJoueurs?.accords?.find(x => x.sens === 'achat' && x.clubId === club && x.seller === a.clubId
   && x.playerId === a.playerId && x.conclu === a.conclu);
 }
 function memeArrivee(b, p) {
  return !!p && (!b.entree || b.entree[0] === p.joinedSeason && b.entree[1] === p.joinedRound);
 }
 function bilanVue(s, a, b) {
  const club = b?.club ?? s.club, differe = accordDiffere(s, a, club);
  const p = b?.arrivee ? recrueDuClub(s, club, a.playerId) : null;
  const present = b?.arrivee && memeArrivee(b, p);
  const indisponibilite = present ? (p.injury > 0 ? 'blesse' : p.suspension > 0 ? 'suspendu' : null) : null;
  let etat = 'historique';
  if (differe) etat = 'attente';
  else if (b?.annule) etat = 'annule';
  else if (b?.arrivee && !present) etat = 'parti';
  else if (present) etat = b.apparitions < 3 ? 'recul' : 'suivi';
  return {
   etat, indisponibilite, poste: b?.poste || a.poste || null, motif: b?.motif ?? null, role: b?.role ?? a.contrat?.role ?? null,
   indemnite: a.accord?.indemnite ?? null, salaire: a.accord?.salaire ?? null, saisons: a.accord?.saisons ?? null,
   prevue: differe?.date ?? b?.prevue ?? null, arrivee: b?.arrivee ?? null,
   rencontres: b?.rencontres ?? 0, apparitions: b?.apparitions ?? 0,
   minutes: b?.rencontres ? b.minutes : null, titularisations: b?.rencontres ? b.titularisations : null,
   faits: b?.faits ?? {}, faitsMatchs: b?.faitsMatchs ?? 0,
  };
 }
 function recrutementsDuMatch(s, l) {
  if (!l?.finished || l.developmentRecorded || !l.worldContext || l.userSide < 0 || l.userSide !== l.pair?.indexOf(s?.club)) return [];
  const sh = l.sheets?.[l.userSide];
  if (!Array.isArray(sh?.initial) || !obj(sh.minutes)) return [];
  const recrutements = [];
  const vus = new Set();
  for (const a of Object.values(s?.affairesTransferts?.affaires || {}).reverse()) {
   const b = a.suiviRecrue, id = a.playerId;
   if (!b?.arrivee || b.club !== s.club || vus.has(id) || !memeArrivee(b, recrueDuClub(s, b.club, id))) continue;
   if (date(l.worldContext.date) && l.worldContext.date < b.arrivee) continue;
   vus.add(id);
   const minutes = sh.minutes[id] ?? 0;
   if (nombre(minutes)) recrutements.push({ b, id, minutes, titulaire: sh.initial.slice(0, 15).includes(id), avant: s.matchNotes?.detail?.[id]?.at(-1) });
  }
  return recrutements;
 }
 function renseignerMatch(s, { b, id, minutes, titulaire, avant }) {
  b.rencontres++;
  if (titulaire) b.titularisations++;
  if (!minutes) return;
  b.apparitions++;
  b.minutes += minutes;
  const ligne = s.matchNotes?.detail?.[id]?.at(-1);
  if (!ligne || ligne === avant || ligne[3] !== minutes || !b.reperes.every(k => nombre(ligne[FAITS[k]]))) return;
  b.faitsMatchs++;
  for (const k of b.reperes) b.faits[k] = (b.faits[k] ?? 0) + ligne[FAITS[k]];
 }
 // Signature d'un libre : le recrutement conserve les conditions acceptées dans ce dossier pour la journée.
 function signerLibre(p) {
  const s = vm(), a = affaireLibre(p, 4);
  if (!a || !a.contrat || !entier(a.indemnite) || a.indemnite < 0 || a.accord?.indemnite !== a.indemnite
   || a.accord.salaire !== a.contrat.salaire || a.accord.saisons !== a.contrat.saisons) fail('accord incomplet');
  if (typeof nativeContratSigner !== 'function') fail('signature indisponible');
  const charge = { playerId: a.playerId, salary: a.contrat.salaire, years: a.contrat.saisons, confirmed: true };
  for (const k of CLES_OFFRE) if (a.contrat[k] !== undefined) charge[k] = a.contrat[k];
  const suivi = preparerSuivi(s, a, trouverMarche(a.playerId));
  const historique = typeof contractRulesVersion === 'function' && contractRulesVersion() < 3;
  const res = nativeContratSigner('recruit', charge, { sansTon: true, primeConvenue: historique ? undefined : a.indemnite, clauseConvenue: true });
  if (res?.negotiation?.status !== 'signed') throw Error(res?.negotiation?.message || 'L’accord ne tient plus.');
  a.indemnite = res.negotiation.fee;
  ouvrirEchange(a, { de: 'nous', kind: 'signature', montant: a.indemnite, unite: 'eur', verdict: 'ok', delta: null });
  a.statut = 'conclu';
  const v = budgetVue();
  a.accord = { ...a.accord, indemnite: a.indemnite, arrivee: 'immediate', budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: engagee() };
  a.conclu = jourEcritA();
  arriveeConfirmee(suivi, recrueDuClub(s, s.club, a.playerId), a.conclu);
  a.suiviRecrue = suivi;
  return reponse(a, res);
 }
 // ------------------------------------------------------------------ signature et abandon
 function signer(p) {
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  if (etat(false).affaires[p.id]?.joker) return signerJoker(p);
  if (etat(false).affaires[p.id]?.libre === true) return signerLibre(p);
  const s = vm(), a = affaireContrat(p.id, 4);
  if (!a.contrat || !entier(a.indemnite)) fail('accord incomplet');
  const suivi = preparerSuivi(s, a, trouver(a.playerId, a.clubId)?.p);
  const res = IM().conclure({ playerId: a.playerId, sellerId: a.clubId, fee: a.indemnite, salary: a.contrat.salaire, years: a.contrat.saisons });
  ouvrirEchange(a, { de: 'nous', kind: 'signature', montant: a.indemnite, unite: 'eur', verdict: 'ok', delta: null });
  a.statut = 'conclu';
  const v = budgetVue(), per = IM().periode();
  a.accord = { ...a.accord, arrivee: arrivee(per), budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: engagee() };
  a.conclu = jourEcritA();
  if (res.interclubTransfer.deferred) suivi.prevue = res.interclubTransfer.date;
  else arriveeConfirmee(suivi, recrueDuClub(s, s.club, a.playerId), a.conclu);
  a.suiviRecrue = suivi;
  return reponse(a, res);
 }
 // Négociation « donnant-donnant » (nego-donnant.cjs) : l'accord est trouvé avec l'agent sur son propre écran ; l'affaire passe
 // à l'accord (étape 4) avec le salaire et la durée convenus, puis se signe par le chemin habituel (signer). Achat entre clubs :
 // {id, playerId, salaire, saisons} ; joueur libre : {playerId, salaire, saisons, role?, prime?, clauseMontant?}.
 function accordDonnant(p) {
  const s = vm(), e = etat(true);
  expirer(e);
  const achat = typeof p.id === 'string' && e.affaires[p.id]?.libre !== true;
  if (!entier(p.salaire) || p.salaire < (achat ? 1000 : plancherLibre()) || p.salaire > SALAIRE_MAX || ![1, 2, 3].includes(p.saisons)) fail('proposition de contrat invalide');
  if (achat) {
   const a = affaireContrat(p.id, 3), t = trouver(a.playerId, a.clubId);
   if (!t || a.playerId !== p.playerId) fail('joueur introuvable');
   if (a.rival?.statut === 'en_lice') fail(RIVAL_EN_LICE);
   if (p.saisons > saisonsMax(t.p)) fail('cette durée dépasse la retraite prévue du joueur');
   const tropHaut = salaireTropHaut(t.p, a, p.salaire); if (tropHaut) throw Error(tropHaut);
   const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire, true) : ''; if (a2r) throw Error(a2r);
   ouvrirEchange(a, { de: 'nous', kind: 'offre', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: 'ok', delta: null });
   ouvrirEchange(a, { de: 'agent', kind: 'accord', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: null });
   a.reaction = 'satisfait'; a.contrat = { salaire: p.salaire, saisons: p.saisons }; a.agent.demande = null; a.etape = 4;
   a.accord = accordAchat(s, a, p.salaire, p.saisons);
   if (typeof tonAgentRelationAffaire === 'function') tonAgentRelationAffaire(t.p.id, 1);
   return signer({ id: a.id });
  }
  const o = optionsOffre({ ...(p.role !== undefined ? { role: p.role } : {}), ...(p.prime !== undefined ? { prime: p.prime } : {}), ...(p.clauseMontant !== undefined ? { clauseMontant: p.clauseMontant } : {}) });
  let a = libreOuverte(e, p.playerId);
  if (a && a.etape !== 3) fail('un accord est déjà trouvé avec l’agent');
  const pl = trouverMarche(p.playerId);
  if (!pl) fail('joueur absent du marché');
  if (p.saisons > saisonsMax(pl)) fail('cette durée dépasse la retraite prévue du joueur');
  const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire) : ''; if (a2r) throw Error(a2r);
  avecOffre(pl, o, p.saisons, () => {
   const prime = contractFee(pl, 'recruit'), refus = refusLibre(pl, prime, o).filter(r => r.code !== 'ferme');
   if (refus.length) throw Error(refus[0].raison);
   if (!a) {
    const nid = 'a' + e.suivant++;
    a = e.affaires[nid] = { id: nid, sens: 'achat', libre: true, playerId: pl.id, clubId: -1, etape: 3, statut: 'a_traiter', ouverteJour: jourEcritA(), journee: journee(s), echeanceJour: null, reponseJour: null, echanges: [],
     propositions: { n: 0, max: R().propositionsMax }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: pl.name, poste: pl.pos, age: pl.age, indemnite: prime, contrat: null };
    purger(e);
   }
   a.indemnite = prime;
   ouvrirEchange(a, { de: 'nous', kind: 'offre', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: 'ok', delta: null });
   ouvrirEchange(a, { de: 'agent', kind: 'accord', montant: p.salaire, unite: 'eur_sem', saisons: p.saisons, verdict: null });
   a.reaction = 'satisfait'; a.contrat = { salaire: p.salaire, saisons: p.saisons, ...o }; a.agent.demande = null; a.etape = 4;
   const v = budgetVue();
   a.accord = { indemnite: prime, salaire: p.salaire, saisons: p.saisons, arrivee: 'immediate', budgetApres: v.actif ? Math.max(0, v.disponible - prime) : Math.max(0, Math.round(s.clubs[s.club].cash) - prime), masseApres: engagee() + p.salaire };
  });
  return signer({ id: a.id });
 }
 function abandonner(p) {
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  const a = etat(true).affaires[p.id];
  if (!a || a.sens !== 'achat') fail('affaire inconnue');
  if (a.statut !== 'a_traiter') fail('cette affaire est déjà close');
  // Se retirer face à un rival en lice : il prend le joueur.
  if (a.rival?.statut === 'en_lice') perdre(a); else a.statut = 'abandonne';
  return reponse(a);
 }
 // Surenchère face au rival en lice (clic direct) : notre nouvelle offre au palier choisi ; gagnée, l'étape suivante s'ouvre,
 // perdue, le rival prend le joueur. Budget, réserve de trésorerie et A2R vérifiés avant toute écriture.
 function surencherir(p) {
  if (Object.keys(p).length !== 2 || typeof p.id !== 'string' || !['leger', 'fort'].includes(p.palier)) fail('surenchère invalide');
  const s = vm(), a = etat(true).affaires[p.id];
  if (!a || a.sens !== 'achat') fail('affaire inconnue');
  if (a.statut !== 'a_traiter' || a.rival?.statut !== 'en_lice' || !fini(a.rival.offre)) fail('aucun club rival en lice');
  const r = a.rival, club = r.etape === 'club', montant = montantSurenchere(a, p.palier), refus = refusSurenchere(s, a, montant);
  if (refus) throw Error(refus);
  const avant = estimationRival(s, a, montant), reel = scoreRival(s, a, montant) >= 1 ? 'ok' : 'non';
  ouvrirEchange(a, { de: 'nous', kind: 'rival', montant, unite: club ? 'eur' : 'eur_sem', ...(club ? {} : { saisons: r.saisons }), verdict: reel, delta: delta(reel, VERDICT_ACCUEIL[avant]) });
  r.notre = montant;
  if (reel !== 'ok') { perdre(a); return reponse(a); }
  r.statut = 'ecarte';
  if (club) {
   ouvrirEchange(a, { de: 'club', kind: 'accord', montant, unite: 'eur', verdict: null });
   a.indemnite = montant; a.etape = 3; a.propositions = { n: 0, max: R().propositionsMax };
  } else {
   ouvrirEchange(a, { de: 'agent', kind: 'accord', montant, unite: 'eur_sem', saisons: r.saisons, verdict: null });
   a.contrat = { salaire: montant, saisons: r.saisons }; a.etape = 4; a.accord = accordAchat(s, a, montant, r.saisons);
  }
  return reponse(a);
 }
 // ------------------------------------------------------------------ vente : sale_answer reste la vérité
 function venteReponse(p, fn) {
  const s = vm(), o = typeof venteOffre === 'function' ? venteOffre(p.offerId) : null, avant = o ? { ...o } : null;
  const vAvant = avant && p.action === 'accept' && s?.worldMode && R() ? budgetVue() : null;
  const budgetAvant = vAvant ? (vAvant.actif ? vAvant.disponible : Math.round(s.clubs[s.club].cash)) : null;
  const r = fn();
  // Une relance hors plafond laisse l'offre intacte, sans enregistrer un retrait dans le dossier.
  if (r?.saleAnswer?.retained) throw Error(r.saleAnswer.message);
  if (!avant || !R() || !s.worldMode) return r;
  const e = etat(true), id = 'v:' + avant.id, ans = r?.saleAnswer;
  if (!ans) return r;
  const a = e.affaires[id] || (e.affaires[id] = venteDeOffre(avant, jourEcritA()));
  a.propositions.max = 1;
  if (ans.action === 'decline') {
   ouvrirEchange(a, { de: 'nous', kind: 'refus', montant: avant.fee, unite: 'eur', verdict: 'non', delta: null }); a.statut = 'refuse';
  } else if (ans.action === 'counter') {
   a.propositions.n = 1;
   ouvrirEchange(a, { de: 'nous', kind: 'demande', montant: ans.fee, unite: 'eur', verdict: ans.raised ? 'ok' : 'non', delta: null });
   if (ans.raised) { ouvrirEchange(a, { de: 'club', kind: 'offre', montant: ans.fee, unite: 'eur', verdict: null }); a.etape = 2; }
   else { ouvrirEchange(a, { de: 'club', kind: 'refus', montant: avant.fee, unite: 'eur', verdict: null }); a.statut = 'refuse'; }
  } else {
   ouvrirEchange(a, { de: 'nous', kind: 'accord', montant: ans.fee, unite: 'eur', verdict: 'ok', delta: null });
   const per = IM().periode(), v = budgetVue();
   a.statut = 'conclu'; a.etape = 4; a.conclu = jourEcritA();
   const budgetApres = v.actif ? v.disponible : Math.round(s.clubs[s.club].cash);
   // Décision d'un journal écrit avant le lot : accord écrit comme l'ancien moteur (ni budget d'avant ni budget rendu).
   a.accord = rejeuAncien()
    ? { indemnite: ans.fee, salaire: null, saisons: null, arrivee: ans.deferred ? arrivee(per) : 'immediate', budgetApres, masseApres: engagee() }
    : { indemnite: ans.fee, salaire: null, saisons: null, arrivee: ans.deferred ? arrivee(per) : 'immediate',
     budgetAvant, budgetApres, budgetRendu: ans.budgetReturn, masseApres: engagee() };
  }
  purger(e);
  return { ...r, affaire: ligne(a), affaires: lignes() };
 }
 // ------------------------------------------------------------------ courrier « [joueur] a signé »
 function courriers(s) {
  if (!s?.worldMode || !etatValide(s.affairesTransferts)) return [];
  return Object.values(s.affairesTransferts.affaires).filter(a => a.sens === 'achat' && a.statut === 'conclu' && a.libre !== true).map(a => {
   const c = s.clubs[a.clubId];
   return { key: 'sig:' + a.id, player: a.playerId, club: a.clubId, affaire: a.id, vars: { joueur: a.nom || '', vendeur: c?.name || '', montant: euros(a.indemnite || 0), arrivee: a.accord?.arrivee === 'immediate' ? 'tout de suite' : a.accord?.arrivee === '1er mai' ? 'le 1er mai' : 'le 1er juillet' } };
  });
 }
 // Joueur libre : gabarit sans vendeur (club-mail.json, affaire_signature_libre), prime à la signature.
 function courriersLibres(s) {
  if (!s?.worldMode || !etatValide(s.affairesTransferts)) return [];
  return Object.values(s.affairesTransferts.affaires).filter(a => a.libre === true && !a.joker && a.statut === 'conclu')
   .map(a => ({ key: 'sig:' + a.id, player: a.playerId, affaire: a.id, vars: { joueur: a.nom || '', montant: euros(a.indemnite || 0) } }));
 }
 // Courrier « [joueur] rejoint [rival] » (club-mail.json, affaire_perdue) : sans montant du rival. Perte constatée à
 // l'affichage comprise (joueur pris ailleurs, écrite à la prochaine commande) : même clé, un seul courrier.
 function courriersPerdus(s) {
  if (!s?.worldMode || !etatValide(s.affairesTransferts)) return [];
  return Object.values(s.affairesTransferts.affaires).map(a => { const pe = s === vm() ? perteExterieure(a, s) : null; return pe ? avecPerte(a, pe) : a; })
   .filter(a => a.sens === 'achat' && a.statut === 'perdu' && obj(a.rival))
   .map(a => ({ key: 'perdu:' + a.id, player: a.playerId, club: a.rival.clubId, affaire: a.id, vars: { joueur: a.nom || '', rival: a.rival.nom || '' } }));
 }
 // ------------------------------------------------------------------ domaine
 function execute(command, p) {
  const s = vm();
  if (!s || !R()) fail('aucune carrière');
  if (!s.worldMode) fail('réservé au mode Monde');
  if (!obj(p)) fail('paramètres invalides');
  if (command === 'affaire_devis') return { ...devisAchat(p), affaires: lignes() };
  if (command === 'affaire_devis_contrat') return { ...devisContrat(p), affaires: lignes() };
  if (s.live && !s.live.finished) fail('indisponible pendant un match');
  if (etatValide(s.affairesTransferts)) constater(s.affairesTransferts);
  if (command === 'affaire_offre') return offrir(p);
  if (command === 'affaire_surencherir') return surencherir(p);
  if (command === 'affaire_accepter_demande') return accepterDemande(p);
  if (command === 'affaire_contrat') return contrat(p);
  if (command === 'affaire_signer') return signer(p);
  if (command === 'affaire_abandonner') return abandonner(p);
  fail('commande inconnue');
 }
 function validate(s) {
  if (s && s.affairesTransferts !== undefined && !etatValide(s.affairesTransferts)) throw Error('Affaires de transfert invalides.');
  for (const m of lettres(s)) {
   const a = m.dossierTransfert;
   if (a !== undefined && !(affaireValide(a, m.affaire) && lettreDuDossier(m, a))) throw Error('Affaires de transfert invalides.');
  }
  return true;
 }
 function installHooks() {
  globalThis.affairesDemandeRecrue = (pl, clubId) => demandeRecrue(pl, clubId);
  globalThis.affairesDemandeLibre = pl => demandeLibre0(pl);
  globalThis.affairesAccordDonnant = p => accordDonnant(p);
  globalThis.affairesVenteReponse = (p, fn) => venteReponse(p, fn);
  globalThis.affairesTransfertsCourriers = s => courriers(s);
  globalThis.affairesTransfertsCourriersLibres = s => courriersLibres(s);
  globalThis.affairesTransfertsCourriersPerdus = s => courriersPerdus(s);
  const marche = IM();
  if (marche?.executerAchat) {
   const executer = marche.executerAchat;
   marche.executerAchat = function(accord) {
    const resultat = executer.apply(this, arguments), s = vm();
    const a = Object.values(s?.affairesTransferts?.affaires || {}).find(x => x.suiviRecrue?.club === accord.clubId
     && x.suiviRecrue.prevue === accord.date && x.clubId === accord.seller && x.playerId === accord.playerId && x.conclu === accord.conclu);
    if (a && resultat) arriveeConfirmee(a.suiviRecrue, recrueDuClub(s, accord.clubId, a.playerId), accord.bascule ? accord.date : jourEcritA());
    else if (a) a.suiviRecrue.annule = true;
    return resultat;
   };
  }
  if (typeof recordDevelopmentMatch === 'function') {
   const enregistrer = recordDevelopmentMatch;
   const enveloppe = function(l) {
    const s = vm(), recrues = l?.worldContext?.competitionId!=='amical' ? recrutementsDuMatch(s, l) : [], resultat = enregistrer.apply(this, arguments);
    for (const recrue of recrues) renseignerMatch(s, recrue);
    return resultat;
   };
   Object.assign(enveloppe, enregistrer);
   recordDevelopmentMatch = enveloppe;
  }
  return true;
 }
 // surpriseTirage : lecture pure (tests de déterminisme), rien d'écrit.
 return { project, validate, execute, installHooks, etatValide, courriers, courriersLibres, courriersPerdus, niveauReaction, ampleur, surpriseTirage: (a, etape) => { const t = surpriseTirage(a, etape); return t ? t.rival.clubId : null; } };
}
module.exports = { files, commands, factory, prelude, REGLAGES };
