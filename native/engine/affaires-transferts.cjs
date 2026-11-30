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
// affaire_abandonner. Réponses dans meta.affaire (une ligne de la vue), meta.affaires (liste) et meta.devis (devis).
// Joueur libre (S.market, 30/11/2026) : affaire_devis_contrat {playerId, role?, prime?, clause?} (consultation, devis.refus),
// affaire_contrat {playerId, salaire, saisons, role?, prime?, clause?} crée l'affaire (libre:true, clubId -1, étape 3) à la
// première proposition ; affaire_signer {id} signe par la logique de recruit (gestion.cjs, nativeContratSigner).
// Projection : clubLife.affairesTransferts = {available, affaires:[ligne]}.
const REGLAGES = require('./affaires-transferts.json');
const files = Object.freeze([]);
const commands = Object.freeze(['affaire_devis', 'affaire_offre', 'affaire_accepter_demande', 'affaire_devis_contrat', 'affaire_contrat', 'affaire_signer', 'affaire_abandonner']);
const prelude = 'const nativeAffairesReglages=' + JSON.stringify(REGLAGES) + ';';

function factory() {
 const SENS = ['achat', 'vente', 'prolongation', 'precontrat'];
 const STATUTS = ['a_traiter', 'en_attente', 'reserve', 'conclu', 'refuse', 'abandonne'];
 const ORDRE = { a_traiter: 0, en_attente: 1, reserve: 2, conclu: 3, refuse: 4, abandonne: 5 };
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
 const arrondi = (x, pas) => Math.round(x / pas) * pas;
 const IM = () => nativeSystems.domain('interclubMarket');
 const euros = n => String(Math.round(Math.abs(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' €';
 // ------------------------------------------------------------------ état
 const echangeValide = e => obj(e) && typeof e.jour === 'string' && ['nous', 'club', 'agent'].includes(e.de) && ['offre', 'contre', 'demande', 'accord', 'refus', 'signature'].includes(e.kind)
  && Number.isFinite(e.montant) && ['eur', 'eur_sem'].includes(e.unite) && [null, 'ok', 'contre', 'non'].includes(e.verdict) && (e.delta === undefined || [null, 'up', 'down'].includes(e.delta))
  && (e.saisons === undefined || entier(e.saisons));
 const affaireValide = (a, id) => obj(a) && a.id === id && typeof id === 'string' && id.length <= 80 && SENS.includes(a.sens) && typeof a.playerId === 'string' && entier(a.clubId)
  && entier(a.etape) && a.etape >= 1 && a.etape <= 4 && STATUTS.includes(a.statut) && typeof a.ouverteJour === 'string' && (a.echeanceJour === null || typeof a.echeanceJour === 'string') && (a.reponseJour === null || typeof a.reponseJour === 'string')
  && Array.isArray(a.echanges) && a.echanges.length <= 80 && a.echanges.every(echangeValide) && obj(a.propositions) && entier(a.propositions.n) && entier(a.propositions.max)
  && (a.reaction === null || REACTIONS.includes(a.reaction)) && obj(a.club) && (a.club.demandeMin === null || Number.isFinite(a.club.demandeMin)) && obj(a.agent)
  && (a.agent.demande === null || obj(a.agent.demande) && Number.isFinite(a.agent.demande.salaire) && entier(a.agent.demande.saisons)) && (a.accord === null || obj(a.accord))
  // Joueur libre (S.market) : pas de club vendeur, étapes 3 (contrat) et 4 (accord), journée de l'affaire.
  && (a.libre === undefined || a.libre === true && a.sens === 'achat' && a.clubId === -1 && a.etape >= 3 && typeof a.journee === 'string');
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
 const perimee = (a, s) => a.libre === true && a.statut === 'a_traiter' && a.journee !== journee(s);
 function expirer(e) { const s = vm(); for (const a of Object.values(e.affaires)) if (perimee(a, s)) a.statut = 'abandonne'; }
 function purger(e) {
  expirer(e);
  const max = R().gardeAffaires, ids = Object.keys(e.affaires);
  if (ids.length <= max) return;
  const finies = ids.filter(id => ORDRE[e.affaires[id].statut] >= ORDRE.conclu);
  for (const id of finies.slice(0, ids.length - max)) delete e.affaires[id];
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
  const l = (s.staffCareer?.people || []).flat().filter(p => p && p.role === 'scout' && p.clubId === s.club && Number.isFinite(p.level) && p.contractEnd >= s.season).map(p => p.level);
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
 // ------------------------------------------------------------------ vues
 const libelle = a => R().etapes[a.libre === true ? 'libre' : a.sens === 'achat' ? 'achat' : 'vente'][a.etape] || '';
 function classement(s, c) {
  try { if (typeof ranked !== 'function') return null; const i = ranked().findIndex(x => x.id === c.id); return i >= 0 ? i + 1 : null; } catch (e) { return null; }
 }
 function ligne(a) {
  const s = vm(), t = a.libre === true ? trouverLibre(a.playerId) : trouver(a.playerId, a.clubId), c = a.clubId >= 0 ? s.clubs[a.clubId] : null;
  const fourchette = s.qualitesJoueurs?.mode === 'fourchette' && t && (!t.club || t.club.id !== s.club);
  const p = t?.p;
  return { ...a, libre: a.libre === true, etapeLibelle: libelle(a),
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
    res['v:' + o.id] = venteDeOffre(o, jour());
  }
  // Offre disparue sans réponse (expirée) : affaire abandonnée à l'affichage.
  const offres = new Set((s.economy?.offers || []).filter(o => o.expires >= s.economy.week).map(o => o.id));
  for (const [id, a] of Object.entries(res)) if (a.sens === 'vente' && a.statut === 'a_traiter' && a.offerId && !offres.has(a.offerId)) res[id] = { ...a, statut: 'abandonne' };
  // Affaire libre d'une journée passée : abandonnée à l'affichage (écrite à la prochaine commande, expirer()).
  for (const [id, a] of Object.entries(res)) if (perimee(a, s)) res[id] = { ...a, statut: 'abandonne' };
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
 function masse() { return Math.round(typeof totalWages === 'function' ? totalWages() : vm().clubs[vm().club].players.reduce((n, p) => n + p.salary, 0)); }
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
   paliers, rivaux, periode: { immediate: per.immediate, arrivee: arrivee(per), date: per.date, ouverte: per.ouverte, rouvre: per.reopens },
   budget: { ...budgetVue(), caisse: Math.round(s.clubs[s.club].cash) }, propositions: { n: ouverte ? ouverte.propositions.n : 0, max: R().propositionsMax }, affaireId: ouverte ? ouverte.id : null } };
 }
 // ------------------------------------------------------------------ achat : offre au club
 const ouvrirEchange = (a, e) => { a.echanges.push({ jour: jour(), ...e }); if (a.echanges.length > R().gardeEchanges) a.echanges.splice(0, a.echanges.length - R().gardeEchanges); };
 function offrir(p) {
  const s = vm(), keys = Object.keys(p);
  if (keys.length !== 3 || typeof p.playerId !== 'string' || !entier(p.sellerId) || !entier(p.fee) || p.fee < 10000 || p.fee > 1e9) fail('offre invalide');
  const dv = IM().devisVendeur(p.playerId, p.sellerId);
  if (dv.releaseReason) throw Error(dv.releaseReason + '.');
  const e = etat(true), max = R().propositionsMax;
  let a = Object.values(e.affaires).find(x => x.sens === 'achat' && x.playerId === p.playerId && x.clubId === p.sellerId && x.statut === 'a_traiter');
  if (a && a.etape >= 3) fail('un accord est déjà trouvé avec le club');
  if (a && a.propositions.n >= max) fail('trois propositions déjà faites');
  const hb = horsBudget(p.fee); if (hb) throw Error(hb);
  const avantPalier = palierIndemnite(s, dv, p.fee).accueil, reel = verdictVendeur(dv, p.fee);
  if (!a) {
   const id = 'a' + e.suivant++;
   a = e.affaires[id] = { id, sens: 'achat', playerId: p.playerId, clubId: p.sellerId, etape: 1, statut: 'a_traiter', ouverteJour: jour(), echeanceJour: null, reponseJour: null, echanges: [],
    propositions: { n: 0, max }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: dv.player.name, poste: dv.player.pos, age: dv.player.age, indemnite: null, contrat: null };
   purger(e);
  }
  a.propositions.n++;
  ouvrirEchange(a, { de: 'nous', kind: 'offre', montant: p.fee, unite: 'eur', verdict: reel, delta: delta(reel, VERDICT_ACCUEIL[avantPalier]) });
  if (reel === 'ok') {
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
  if (!a || a.sens !== 'achat' || a.statut !== 'a_traiter' || a.etape !== 2 || a.club.demandeMin === null) fail('aucune demande du club à accepter');
  const dv = IM().devisVendeur(a.playerId, a.clubId);
  if (dv.releaseReason) throw Error(dv.releaseReason + '.');
  const fee = a.club.demandeMin, hb = horsBudget(fee); if (hb) throw Error(hb);
  ouvrirEchange(a, { de: 'nous', kind: 'accord', montant: fee, unite: 'eur', verdict: 'ok', delta: null });
  a.indemnite = fee; a.etape = 3; a.propositions = { n: 0, max: R().propositionsMax };
  return reponse(a);
 }
 // ------------------------------------------------------------------ achat : contrat avec l'agent
 function affaireContrat(id, etape) {
  const a = etat(false).affaires[id];
  if (!a || a.sens !== 'achat') fail('affaire inconnue');
  if (a.statut !== 'a_traiter' || a.etape !== etape) fail('cette étape n’est pas ouverte');
  return a;
 }
 const saisonsMax = pl => typeof careerContractYears === 'function' ? Math.max(0, Math.min(3, careerContractYears(pl))) : 3;
 const saisonsVoulues = pl => R().agent.saisonsDemandees.find(x => pl.age <= x.ageMax).saisons;
 // Salaires de l'agent pour ce joueur : demande (publique) et minimum (caché, bruité par la relation, le caractère et le hasard du jour).
 function salaires(pl, years) {
  const ask = askingWage(pl, 'recruit');
  return { ask: typeof tonAgentDemandeAffaire === 'function' ? tonAgentDemandeAffaire(ask, pl.id) : ask,
   min: years ? (typeof tonAgentSeuilAffaire === 'function' ? tonAgentSeuilAffaire(reservationWage(pl, 'recruit', years), pl.id) : reservationWage(pl, 'recruit', years)) : null };
 }
 // Devis par joueur libre ({playerId}) ou affaire libre ({id}) : devisLibre ; sinon l'achat entre clubs, inchangé.
 const demandeLibre = p => typeof p.playerId === 'string' && p.id === undefined || typeof p.id === 'string' && etat(false).affaires[p.id]?.libre === true;
 function devisContrat(p) {
  if (demandeLibre(p)) return devisLibre(p);
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  const s = vm(), a = affaireContrat(p.id, 3), t = trouver(a.playerId, a.clubId);
  if (!t) fail('joueur introuvable');
  const pl = t.p, G = R().agent, E = R().estimation, base = salaires(pl, 0).ask, max = saisonsMax(pl);
  if (max < 1) fail('sa carrière ne permet plus de contrat');
  const vu = new Set(), paliersSalaire = G.paliers.map(r => Math.max(1000, arrondi(base * r, G.arrondi))).filter(f => !vu.has(f) && vu.add(f));
  const saisons = [1, 2, 3].filter(y => y <= max), grille = {};
  for (const y of saisons) {
   const min = salaires(pl, y).min, estime = min * (1 + bruit(s, 'contrat:' + pl.id + ':' + y));
   grille[y] = paliersSalaire.map(w => { const r = w / estime; return r >= G.accueil.bon ? 'bon' : r >= G.accueil.incertain ? 'incertain' : 'mal'; });
  }
  const actuelle = masse(), nom = typeof tonAgentNom === 'function' ? tonAgentNom(pl.id) : 'L’agent';
  // Demande d'ouverture jamais sous le minimum de l'agent pour la durée voulue (demande arrondie à la dizaine, minimum à la
  // centaine supérieure) : la reprendre telle quelle conclut l'accord au premier clic.
  const voulues = Math.min(saisonsVoulues(pl), max);
  const demande = a.agent.demande || { salaire: Math.max(base, salaires(pl, voulues).min), saisons: voulues };
  return { devis: { id: a.id, playerId: pl.id, joueur: { nom: pl.name, poste: pl.pos, age: pl.age }, agent: { nom, demande, saisonsVoulues: Math.min(saisonsVoulues(pl), max) },
   saisons, paliers: paliersSalaire.map((w, i) => ({ salaire: w, a2r: typeof a2rRefusRecrue === 'function' ? !!a2rRefusRecrue(w) : false, masseApres: actuelle + w * 1, accueil: Object.fromEntries(saisons.map(y => [y, grille[y][i]])) })),
   masse: { actuelle, caisse: Math.round(s.clubs[s.club].cash) }, indemnite: a.indemnite, propositions: { ...a.propositions } } };
 }
 function niveauReaction(ratio, humeur) {
  const G = R().agent.reaction, ecart = ratio >= G.satisfait ? 0 : ratio >= G.reserve ? 1 : 2;
  return REACTIONS[Math.max(ecart, HUMEUR_NIVEAU[humeur] ?? 0)];
 }
 function contrat(p) {
  if (demandeLibre(p)) return contratLibre(p);
  if (Object.keys(p).length !== 3 || typeof p.id !== 'string' || !entier(p.salaire) || p.salaire < 1000 || p.salaire > 100000 || ![1, 2, 3].includes(p.saisons)) fail('proposition de contrat invalide');
  const s = vm(), e = etat(true), a = affaireContrat(p.id, 3), t = trouver(a.playerId, a.clubId);
  if (!t) fail('joueur introuvable');
  const pl = t.p, max = R().propositionsMax;
  if (p.saisons > saisonsMax(pl)) fail('cette durée dépasse la retraite prévue du joueur');
  if (a.propositions.n >= max) fail('trois propositions déjà faites');
  const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire) : ''; if (a2r) throw Error(a2r);
  const { ask, min } = salaires(pl, p.saisons);
  repondreAgent(s, a, pl, p, ask, min, () => {
   const per = IM().periode(), v = budgetVue();
   return { indemnite: a.indemnite, salaire: p.salaire, saisons: p.saisons, arrivee: arrivee(per), budgetApres: v.actif ? Math.max(0, v.disponible - a.indemnite) : Math.max(0, Math.round(s.clubs[s.club].cash) - a.indemnite), masseApres: masse() + p.salaire };
  });
  return reponse(a);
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
  if (reel === 'ok') {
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
 const CLES_OFFRE = ['role', 'prime', 'clause'];
 function optionsOffre(p) {
  const o = {};
  if (p.role !== undefined) { if (!['titulaire', 'rotation', 'espoir', 'appoint'].includes(p.role)) fail('rôle inconnu'); o.role = p.role; }
  if (p.prime !== undefined) { if (!entier(p.prime) || p.prime < 0) fail('prime invalide'); o.prime = p.prime; }
  if (p.clause !== undefined) { if (!['sans', 'haute', 'moyenne', 'basse'].includes(p.clause)) fail('clause invalide'); o.clause = p.clause; }
  return o;
 }
 function avecOffre(pl, o, saisons, fn) {
  const charge = { years: saisons };
  if (o.prime !== undefined) charge.prime = o.prime;
  if (o.clause !== undefined) charge.clause = o.clause;
  const extras = typeof clausesPreparer === 'function' ? clausesPreparer(pl, 'recruit', charge) : null;
  try { return o.role && typeof roleContratAvec === 'function' ? roleContratAvec(pl, o.role, fn) : fn(); }
  finally { if (extras && typeof clausesFin === 'function') clausesFin(); }
 }
 const libreOuverte = (e, id) => Object.values(e.affaires).find(a => a.libre === true && a.playerId === id && a.statut === 'a_traiter' && !perimee(a, vm())) || null;
 // Rupture avec l'agent (« coupe court ») : joueur fermé jusqu'à la journée suivante, par l'affaire ou par l'ancienne négociation.
 function fermeLibre(id) {
  const s = vm(), j = journee(s);
  if (Object.values(etat(false).affaires).some(a => a.libre === true && a.playerId === id && a.statut === 'refuse' && a.journee === j)) return true;
  const t = typeof talkKey === 'function' ? s.economy?.talks?.[talkKey(id, 'recruit')] : null;
  return !!t && (t.status === 'withdrawn' || t.status === 'counter' && t.attempts >= 3);
 }
 // Refus du marché (pastilles de l'écran) : {code, raison} ; mêmes gardes que la commande recruit (gestion.cjs).
 function refusLibre(pl, prime, o) {
  const s = vm(), r = [], cal = typeof calendrierRefusRecrue === 'function' ? calendrierRefusRecrue() : '';
  if (s.live && !s.live.finished) r.push({ code: 'match', raison: 'Indisponible pendant un match.' });
  if (cal) r.push({ code: 'calendrier', raison: cal });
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
 function devisLibre(p) {
  if (Object.keys(p).some(k => !['id', 'playerId', ...CLES_OFFRE].includes(k))) fail('affaire invalide');
  const s = vm(), o = optionsOffre(p), ouverte = affaireLibre(p, 3), id = ouverte ? ouverte.playerId : p.playerId, pl = trouverMarche(id);
  if (!pl) fail('joueur absent du marché');
  const G = R().agent, max = saisonsMax(pl), saisons = [1, 2, 3].filter(y => y <= max), voulues = Math.min(saisonsVoulues(pl), max), plancher = plancherLibre();
  // Minimum de l'agent sur la durée voulue, calculé comme contratLibre (mêmes options) : la demande d'ouverture n'est jamais
  // en dessous (demande arrondie à la dizaine, minimum à la centaine supérieure : 290 demandés, 300 exigés).
  const minVoulu = voulues >= 1 ? avecOffre(pl, o, voulues, () => reservationWage(pl, 'recruit', voulues)) : 0;
  return avecOffre(pl, o, saisons.at(-1) || 1, () => {
   const base = askingWage(pl, 'recruit'), prime = contractFee(pl, 'recruit'), vu = new Set();
   // Paliers jamais sous le plancher hebdomadaire que contratLibre exige (une case sous le plancher serait refusée).
   const paliersSalaire = G.paliers.map(r => Math.max(plancher, arrondi(base * r, G.arrondi))).filter(f => !vu.has(f) && vu.add(f)), grille = {};
   for (const y of saisons) {
    const estime = reservationWage(pl, 'recruit', y) * (1 + bruit(s, 'contrat:' + pl.id + ':' + y));
    grille[y] = paliersSalaire.map(w => { const r = w / estime; return r >= G.accueil.bon ? 'bon' : r >= G.accueil.incertain ? 'incertain' : 'mal'; });
   }
   const actuelle = masse(), nom = typeof tonAgentNom === 'function' ? tonAgentNom(pl.id) : 'L’agent';
   return { devis: { id: ouverte ? ouverte.id : null, libre: true, playerId: pl.id, joueur: { nom: pl.name, poste: pl.pos, age: pl.age },
    agent: { nom, demande: ouverte?.agent.demande || { salaire: Math.max(base, minVoulu), saisons: voulues }, saisonsVoulues: voulues },
    saisons, paliers: paliersSalaire.map((w, i) => ({ salaire: w, a2r: typeof a2rRefusRecrue === 'function' ? !!a2rRefusRecrue(w) : false, masseApres: actuelle + w, accueil: Object.fromEntries(saisons.map(y => [y, grille[y][i]])) })),
    masse: { actuelle, caisse: Math.round(s.clubs[s.club].cash) }, prime, indemnite: prime, refus: refusLibre(pl, prime, o),
    budget: { ...budgetVue(), caisse: Math.round(s.clubs[s.club].cash) }, options: o,
    propositions: ouverte ? { ...ouverte.propositions } : { n: 0, max: R().propositionsMax } } };
  });
 }
 function contratLibre(p) {
  const plancher = plancherLibre();
  if (Object.keys(p).some(k => !['id', 'playerId', 'salaire', 'saisons', ...CLES_OFFRE].includes(k)) || !entier(p.salaire) || p.salaire < plancher || p.salaire > 100000 || ![1, 2, 3].includes(p.saisons)) fail('proposition de contrat invalide');
  const s = vm(), e = etat(true);
  expirer(e);
  let a = affaireLibre(p, 3);
  if (a && a.etape !== 3) fail('un accord est déjà trouvé avec l’agent');
  const id = a ? a.playerId : p.playerId, pl = trouverMarche(id), o = optionsOffre(p), max = R().propositionsMax;
  if (!pl) fail('joueur absent du marché');
  if (p.saisons > saisonsMax(pl)) fail('cette durée dépasse la retraite prévue du joueur');
  if (a && a.propositions.n >= max) fail('trois propositions déjà faites');
  const a2r = typeof a2rRefusRecrue === 'function' ? a2rRefusRecrue(p.salaire) : ''; if (a2r) throw Error(a2r);
  avecOffre(pl, o, p.saisons, () => {
   const prime = contractFee(pl, 'recruit'), refus = refusLibre(pl, prime, o);
   if (refus.length) throw Error(refus[0].raison);
   const ask = askingWage(pl, 'recruit'), min = reservationWage(pl, 'recruit', p.saisons);
   if (!a) {
    const nid = 'a' + e.suivant++;
    a = e.affaires[nid] = { id: nid, sens: 'achat', libre: true, playerId: pl.id, clubId: -1, etape: 3, statut: 'a_traiter', ouverteJour: jour(), journee: journee(s), echeanceJour: null, reponseJour: null, echanges: [],
     propositions: { n: 0, max }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: pl.name, poste: pl.pos, age: pl.age, indemnite: prime, contrat: null };
    purger(e);
   }
   a.indemnite = prime;
   repondreAgent(s, a, pl, p, ask, min, () => {
    Object.assign(a.contrat, o);
    const v = budgetVue();
    return { indemnite: prime, salaire: p.salaire, saisons: p.saisons, arrivee: 'immediate', budgetApres: v.actif ? Math.max(0, v.disponible - prime) : Math.max(0, Math.round(s.clubs[s.club].cash) - prime), masseApres: masse() + p.salaire };
   });
  });
  return reponse(a);
 }
 // Signature d'un libre : la logique de la commande recruit (gestion.cjs), sans recompter l'essai ni la relation (déjà
 // comptés par l'affaire). L'accord ne tient que la journée ; negotiateContract retrouve le minimum de l'affaire.
 function signerLibre(p) {
  const s = vm(), a = affaireLibre(p, 4);
  if (!a || !a.contrat || !entier(a.indemnite)) fail('accord incomplet');
  if (typeof nativeContratSigner !== 'function') fail('signature indisponible');
  const charge = { playerId: a.playerId, salary: a.contrat.salaire, years: a.contrat.saisons, confirmed: true };
  for (const k of CLES_OFFRE) if (a.contrat[k] !== undefined) charge[k] = a.contrat[k];
  const res = nativeContratSigner('recruit', charge, { sansTon: true });
  if (res?.negotiation?.status !== 'signed') throw Error(res?.negotiation?.message || 'L’accord ne tient plus.');
  a.indemnite = res.negotiation.fee;
  ouvrirEchange(a, { de: 'nous', kind: 'signature', montant: a.indemnite, unite: 'eur', verdict: 'ok', delta: null });
  a.statut = 'conclu';
  const v = budgetVue();
  a.accord = { ...a.accord, indemnite: a.indemnite, arrivee: 'immediate', budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: masse() };
  a.conclu = jour();
  return reponse(a, res);
 }
 // ------------------------------------------------------------------ signature et abandon
 function signer(p) {
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  if (etat(false).affaires[p.id]?.libre === true) return signerLibre(p);
  const s = vm(), e = etat(true), a = affaireContrat(p.id, 4);
  if (!a.contrat || !entier(a.indemnite)) fail('accord incomplet');
  const res = IM().conclure({ playerId: a.playerId, sellerId: a.clubId, fee: a.indemnite, salary: a.contrat.salaire, years: a.contrat.saisons });
  ouvrirEchange(a, { de: 'nous', kind: 'signature', montant: a.indemnite, unite: 'eur', verdict: 'ok', delta: null });
  a.statut = 'conclu';
  const v = budgetVue(), per = IM().periode();
  a.accord = { ...a.accord, arrivee: arrivee(per), budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: masse() + (res.interclubTransfer.deferred ? a.contrat.salaire : 0) };
  a.conclu = jour();
  return reponse(a, res);
 }
 function abandonner(p) {
  if (Object.keys(p).length !== 1 || typeof p.id !== 'string') fail('affaire invalide');
  const a = etat(true).affaires[p.id];
  if (!a || a.sens !== 'achat') fail('affaire inconnue');
  if (a.statut !== 'a_traiter') fail('cette affaire est déjà close');
  a.statut = 'abandonne';
  return reponse(a);
 }
 // ------------------------------------------------------------------ vente : sale_answer reste la vérité
 function venteReponse(p, fn) {
  const s = vm(), o = typeof venteOffre === 'function' ? venteOffre(p.offerId) : null, avant = o ? { ...o } : null;
  const r = fn();
  if (!avant || !R() || !s.worldMode) return r;
  const e = etat(true), id = 'v:' + avant.id, ans = r?.saleAnswer;
  if (!ans) return r;
  const a = e.affaires[id] || (e.affaires[id] = venteDeOffre(avant, jour()));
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
   a.statut = 'conclu'; a.etape = 4; a.conclu = jour();
   a.accord = { indemnite: ans.fee, salaire: null, saisons: null, arrivee: ans.deferred ? arrivee(per) : 'immediate', budgetApres: v.actif ? v.disponible : Math.round(s.clubs[s.club].cash), masseApres: masse() };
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
  return Object.values(s.affairesTransferts.affaires).filter(a => a.libre === true && a.statut === 'conclu')
   .map(a => ({ key: 'sig:' + a.id, player: a.playerId, club: -1, affaire: a.id, vars: { joueur: a.nom || '', montant: euros(a.indemnite || 0) } }));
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
  if (command === 'affaire_offre') return offrir(p);
  if (command === 'affaire_accepter_demande') return accepterDemande(p);
  if (command === 'affaire_contrat') return contrat(p);
  if (command === 'affaire_signer') return signer(p);
  if (command === 'affaire_abandonner') return abandonner(p);
  fail('commande inconnue');
 }
 function validate(s) {
  if (s && s.affairesTransferts !== undefined && !etatValide(s.affairesTransferts)) throw Error('Affaires de transfert invalides.');
  return true;
 }
 function installHooks() {
  globalThis.affairesVenteReponse = (p, fn) => venteReponse(p, fn);
  globalThis.affairesTransfertsCourriers = s => courriers(s);
  globalThis.affairesTransfertsCourriersLibres = s => courriersLibres(s);
  return true;
 }
 return { project, validate, execute, installHooks, etatValide, courriers, courriersLibres, niveauReaction, ampleur };
}
module.exports = { files, commands, factory, prelude, REGLAGES };
