'use strict';
// Négociation salariale « donnant-donnant » (maquette B choisie par Léo le 10/12/2026) : prolongations, recrues d'un autre
// club (étape « contrat avec l'agent » d'une affaire) et joueurs libres. Le salaire peut baisser en échange de concessions ;
// les priorités du joueur se découvrent ; l'agent contre-propose, recule d'un tour à l'autre, s'agace et peut rompre selon
// son caractère ; l'adjoint estime l'équilibre d'un échange sans chiffre exact ; le minimum n'est jamais montré.
//
// Modèle (valeurs : nego-donnant.json, injecté par native-systems.cjs : nativeNegoDonnantReglages) :
//  - M : minimum réel de l'agent, celui du moteur (reservationWage, enveloppé par ton-agent pour une piste ; pour une affaire
//    entre clubs, tonAgentSeuilAffaire), à la durée voulue par le joueur, rôle attendu, sans rien d'autre.
//  - Chaque sujet a des étoiles cachées (1 à 3) tirées de la graine, du joueur et de son profil ; sa valeur pour le joueur
//    (en €/semaine) = valeur de base × étoiles ; un euro de salaire vaut plus ou moins pour lui selon ses étoiles « salaire ».
//  - Il accepte un paquet si sa valeur dépasse M × (1 + marge du tour) ; la marge part de celle de son caractère et
//    recule à chaque tour. Sinon il contre-propose la plus forte baisse qu'il accepte (jamais son minimum : la marge du
//    tour reste au-dessus) ou refuse ; patience cachée (ton-agent + caractère) ; à zéro, il rompt.
//  - Prime de match contre salaire (décision de Léo du 30/12/2026, marque de journal « primePesee », réglages « primePesee ») :
//    la prime vaut ce qu'il touchera (matchs attendus selon son rôle, son âge, sa fragilité, sa blessure), pesé par son goût
//    et son agent (une prime n'est jamais sûre). L'échange où la prime entre se juge pour lui-même : la baisse ne
//    dépasse pas cette valeur (à l'humeur de l'agent près), la marge du tour ne s'y ajoute pas. Ensuite, une baisse seule reste
//    jugée comme avant, sans compter la prime : elle ne fait jamais obtenir plus. L'agent dit pourquoi (`raison`).
//  - Contrepartie (décision de Léo du 30/12/2026, marque « contrepartieSalaire », réglages « contrepartie ») : sans rien recevoir,
//    il ne lâche qu'un petit geste sur toute la négociation. La marge qu'il met dans sa demande ne s'ouvre qu'avec ce que
//    le club a donné depuis l'ouverture (dossier.depart) et à proportion ; à partir de « compte » × son minimum, c'est la baisse
//    d'avant. Ce qui est donné reste acquis : la baisse peut se demander plus tard. Reprendre un avantage donné referme
//    d'autant ; seul le retrait d'une exigence du départ se juge comme avant. L'agent dit ce qui le ferait bouger.
//  - Accord actuel : à l'ouverture, sa demande (salaire d'ouverture, ses exigences : clause de départ, départ si
//    relégation) ; chaque échange accepté le remplace. « Signer l'accord actuel » signe par les chemins existants
//    (extend_contract, affaire libre, affaire entre clubs) avec le salaire convenu.
// Clauses (chacune a un effet réel ; aucune n'est proposée sans lui) :
//  - rôle promis (role-contrat.cjs : temps de jeu suivi, moral) ; durée (fin du contrat) ; prime à la signature
//    (clauses-contrat.cjs, trésorerie) ; clause de départ (clauses-contrat.cjs : interdite aux espoirs en France, fin de
//    saison seulement, payée par un club géré : il part) ;
//  - logement (avantage en nature) : coût hebdomadaire ajouté à la masse du club (budgetMasse, club-budget.cjs) : payé avec
//    les salaires et compté dans le plafond salarial, comme en Top 14 ;
//  - prime de match : payée après chaque match du club où il a joué (recordDevelopmentMatch) ;
//  - prime de sélection : payée à chaque rassemblement de sa sélection (S.national.career.callups), seulement si la carrière
//    internationale existe et qu'il est sélectionnable (déjà appelé ou de niveau international) ;
//  - hausse par saison : +5 % à chaque nouvelle saison du contrat (advanceSeason) ;
//  - départ si relégation : seulement dans un championnat avec relégation ; le club descend, il part libre à la fin de la
//    saison (contrat arrêté avant settleContracts). En France, la convention collective l'autorise (art. 10.2.2).
// Sauvegarde : S.negoDonnant = {version:1, dossiers:{cle: Dossier}, attente:{idJoueur: termes}} ; p.avantagesContrat =
// {club, fin, saison, logement?, primeMatch?, primeSelection?, hausse?, departDescente?, payes?, hausseSaison?} rattaché à
// CE contrat (fin, club). Anciennes sauvegardes : rien à migrer ; les discussions de l'ancien écran restent lisibles.
// Commandes : nego_ouvrir {playerId, kind:'renew'|'recruit', id?}, nego_echange {cle, donne:[sujet], demande:{salaire?,
// sans?:[sujet]}}, nego_question {cle, sujet}, nego_signer {cle}, nego_rompre {cle}. Projection : clubLife.negoDonnant.
const REGLAGES = require('./nego-donnant.json');
const files = Object.freeze([]);
const commands = Object.freeze(['nego_ouvrir', 'nego_echange', 'nego_question', 'nego_signer', 'nego_rompre']);
const prelude = 'const nativeNegoDonnantReglages=' + JSON.stringify(REGLAGES) + ';';

function factory() {
 const R = () => typeof nativeNegoDonnantReglages !== 'undefined' ? nativeNegoDonnantReglages : null;
 const vm = () => typeof S === 'undefined' ? null : S;
 const entier = x => Number.isSafeInteger(x);
 const obj = x => !!x && typeof x === 'object' && !Array.isArray(x);
 const fail = m => { throw Error(m); };
 // Même empreinte que la boucle sur les points de code (String itérée, codePointAt), sans l'itérateur : appelée des milliers de fois par projection.
 function hache(t){const s=String(t);let h=0x811c9dc5;for(let i=0;i<s.length;i++){let c=s.charCodeAt(i);if(c>=0xD800&&c<=0xDBFF&&i+1<s.length){const d=s.charCodeAt(i+1);if(d>=0xDC00&&d<=0xDFFF){c=(c-0xD800)*0x400+d-0xDC00+0x10000;i++;}}h^=c;h=Math.imul(h,0x01000193)>>>0;}return h>>>0;}
 // Empreintes d'un joueur (« sujet + g », g = graine, joueur, nature) : constantes de la carrière, gardées par joueur (liste « Entre clubs »)
 // sous forme de petits entiers : reste modulo 300, le seul usage étant « % 3 » et « % 100 ».
 const TIRAGES = ['role:', 'saisons:', 'salaire:', 'prime:', 'clause?', 'clause:', 'logement:', 'primeMatch:', 'primeSelection:', 'hausse:', 'descente?', 'descente:'], RANG = new Map(TIRAGES.map((x, i) => [x, i])), empreintes = new Map();
 function hacheDe(sujet, g) {
  let e = empreintes.get(g);
  if (!e) { if (empreintes.size >= 8000) empreintes.clear(); empreintes.set(g, e = TIRAGES.map(() => -1)); }
  const i = RANG.get(sujet);
  return e[i] >= 0 ? e[i] : e[i] = hache(sujet + g) % 300;
 }
 const graine = s => Number.isInteger(s?.careerVariation?.seed) ? s.careerVariation.seed : 0;
 const c100 = x => Math.ceil(x / 100) * 100, f100 = x => Math.floor(x / 100) * 100, arr = (x, p) => Math.round(x / p) * p;
 const borne = (x, a, b) => Math.max(a, Math.min(b, x));
 const journee = s => String(s.season) + ':' + String(s.economy?.week ?? s.round ?? '');
 const ROLES = ['appoint', 'espoir', 'rotation', 'titulaire'];
 const NIV = { appoint: 0, espoir: 1, rotation: 2, titulaire: 3 };
 // Sujets : ceux que le club peut donner (jetons) et les exigences que le joueur pose d'emblée (le club peut demander leur retrait).
 const SUJETS = ['role', 'saisons', 'prime', 'clause', 'logement', 'primeMatch', 'primeSelection', 'hausse', 'departDescente'];
 const EXIGENCES = ['clause', 'departDescente'];
 const AVANTAGES = ['logement', 'primeMatch', 'primeSelection', 'hausse', 'departDescente'];

 // ------------------------------------------------------------------ état
 function etat(ecrire) {
  const s = vm();
  if (obj(s?.negoDonnant) && s.negoDonnant.version === 1) return s.negoDonnant;
  const neuf = { version: 1, dossiers: {}, attente: {} };
  if (ecrire && s) s.negoDonnant = neuf;
  return neuf;
 }
 const actif = s => !!s && !!s.worldMode && Array.isArray(s.clubs) && !!s.clubs[s.club];
 const libreMatch = s => !(s.live && !s.live.finished);

 // ------------------------------------------------------------------ joueur, pays, championnat
 function trouver(id) {
  const s = vm();
  for (const c of s.clubs) { const p = c.players.find(x => x.id === id); if (p) return { p, clubId: c.id }; }
  const m = (Array.isArray(s.market) ? s.market : []).find(x => x && x.id === id);
  return m ? { p: m, clubId: -1 } : null;
 }
 // Pays du club joué : lu une fois par passe de lecture (recrueMemoAvec, liste « Entre clubs »).
 const paysClub = s => s && s === vm() && typeof recrueMemoValeur === 'function' ? recrueMemoValeur('nego:pays', () => paysLu(s)) : paysLu(s);
 function paysLu(s) {
  try { if (typeof CDWorldCareer !== 'undefined' && CDWorldCareer.active(s)) { const r = CDWorldCareer.edition(s)?.registry?.clubs?.find(c => c.id === s.club); if (typeof r?.country === 'string') return r.country; } } catch {}
  return 'FR';
 }
 const NATION_PAYS = { FR: 'FRA', EN: 'ENG', GB: 'ENG', JP: 'JPN', IE: 'IRL', WA: 'WAL', SC: 'SCO', IT: 'ITA', ZA: 'RSA', NZ: 'NZL', AU: 'AUS' };
 const etranger = (s, p) => typeof p.nation === 'string' && p.nation !== (NATION_PAYS[paysClub(s)] || paysClub(s));
 const ligue = (s, club = s.club) => { try { return CDWorldCareer.leagueId(s, club); } catch { return null; } };
 const echelle = id => { try { return typeof nativeStaffWageBudget !== 'undefined' ? nativeStaffWageBudget.echelleStaff(id) : 1; } catch { return 1; } };
 const mouvements = s => [s.worldMode?.movement, s.worldMode?.nationale?.movement, s.worldMode?.japan?.movement].filter(obj);
 // Championnat avec relégation : zone « relégation » dans les zones de classement que le moteur applique (world-standings-zones.json).
 const relegable = s => s && s === vm() && typeof recrueMemoValeur === 'function' ? recrueMemoValeur('nego:relegable', () => relegableLu(s)) : relegableLu(s);
 function relegableLu(s) {
  const id = ligue(s); if (!id) return false;
  const z = typeof CDWorldStandingsZones !== 'undefined' ? CDWorldStandingsZones.competitions?.[id]?.zones : null;
  return Array.isArray(z) && z.some(x => x.kind === 'relegation' || x.kind === 'relegation-playoff');
 }
 // Fin de saison : le club descend (table des mouvements de la saison suivante, championnat plus modeste).
 function descend(s) {
  const id = ligue(s); if (!id) return false;
  for (const m of mouvements(s)) {
   if (Array.isArray(m.relegated) && m.relegated.includes(s.club)) return true;
   for (const [k, membres] of Object.entries(m)) if (k !== id && obj(s.worldMode?.leagues?.[k]) && Array.isArray(membres) && membres.includes(s.club)) return echelle(k) < echelle(id);
  }
  return false;
 }
 // Sélectionnable : carrière internationale active et joueur déjà appelé, ou de niveau international.
 function selectionnable(s, p) {
  const camps = s.national?.career?.callups;
  if (!Array.isArray(camps) || typeof p.nation !== 'string') return false;
  if (camps.some(c => Array.isArray(c.playerIds) && c.playerIds.includes(p.id))) return true;
  return Number(p.rating) >= R().valeurs.selectionNote;
 }
 function adjoint(s) {
  const nous = (s.staffCareer?.people || []).flat().filter(p => p && p.clubId === s.club);
  return nous.filter(p => p.role === 'assistant').sort((a, b) => b.level - a.level || (a.id < b.id ? -1 : 1))[0]
   || nous.filter(p => p.role === 'coach').sort((a, b) => b.level - a.level || (a.id < b.id ? -1 : 1))[0] || null;
 }
 const agentDe = id => { const ag = typeof agentJoueurId === 'function' ? agentJoueurId(id) : null; return ag && typeof agentJoueur === 'function' ? { id: ag, a: agentJoueur(ag) } : null; };
 const caractereDe = id => { const ag = agentDe(id); const c = ag && typeof agentJoueurCaractere === 'function' ? agentJoueurCaractere(ag.id) : ''; return Object.hasOwn(R().marges, c) ? c : ''; };

 // ------------------------------------------------------------------ cadre d'une négociation (durées, minimum, montants)
 function cadre(s, d, trouve) {
  const t = trouve || trouver(d.playerId); if (!t) return null;
  const p = t.p, kind = d.kind, max = Math.min(3, typeof careerContractYears === 'function' ? careerContractYears(p) : 3);
  const min = kind === 'renew' ? Math.max(1, p.contractEnd - contractBase() + 2) : 1;
  if (max < min) return null;
  return { p, t, min, max };
 }
 function minimum(p, kind, d, annees) {
  const base = reservationWage(p, kind === 'renew' ? 'renew' : 'recruit', annees);
  return d.affaireId && !d.libre && typeof tonAgentSeuilAffaire === 'function' ? tonAgentSeuilAffaire(base, p.id) : base;
 }
 function demandeAffichee(p, d) {
  try {
   if (d.kind === 'renew') return askingWage(p, 'renew');
   if (d.libre) return typeof affairesDemandeLibre === 'function' ? affairesDemandeLibre(p) : askingWage(p, 'recruit');
   return typeof affairesDemandeRecrue === 'function' ? affairesDemandeRecrue(p, d.vendeur) : askingWage(p, 'recruit');
  } catch { return askingWage(p, d.kind === 'renew' ? 'renew' : 'recruit'); }
 }
 const roleAttendu = p => { try { return typeof roleContratDeduire === 'function' ? roleContratDeduire(p) || 'rotation' : 'rotation'; } catch { return 'rotation'; } };
 const roleRefus = (p, role) => typeof roleContratRefus === 'function' ? roleContratRefus(p, role) : '';
 const offreClauses = (p, kind) => typeof clausesOffre === 'function' ? clausesOffre(p, kind === 'renew' ? 'renew' : 'recruit') : null;

 // ------------------------------------------------------------------ ouverture : étoiles, souhaits, accord de départ
 function etoile(sujet, g, base) { return borne(base + (hacheDe(sujet, g) % 3) - 1, 1, 3); }
 function profil(s, d, c, B0) {
  const p = c.p, V = R().valeurs, g = graine(s) + ':' + p.id + ':' + d.kind, car = caractereDe(p.id);
  const B = B0 ?? minimum(p, d.kind, d, c.max), attendu = roleAttendu(p);
  const ambition = (() => { try { return typeof nativePotentialEvolution !== 'undefined' ? nativePotentialEvolution.traits(p).ambition : 50; } catch { return 50; } })();
  // Joueur sous contrat ailleurs : la prime se règle avec son club, seules les clauses de l'offre servent.
  const of = d.kind !== 'renew' && !d.libre && typeof clausesOffreClause === 'function' ? clausesOffreClause(p) : offreClauses(p, d.kind), france = paysClub(s) === 'FR';
  const sujets = {};
  // Rôle : un cran au-dessus de l'attendu (deux pour un espoir ou un appoint), si le joueur peut le recevoir.
  // Très bon libre aux préférences (ai-roster-cycle.js) : la place qu'il exige est de l'accord dès l'ouverture.
  const minimal = d.libre && d.kind === 'recruit' && typeof aiRosterLibreRole === 'function' ? aiRosterLibreRole(p) : null;
  const exige = minimal && NIV[attendu] < NIV[minimal] && !roleRefus(p, minimal) ? minimal : null;
  const voulu = exige ?? (attendu === 'titulaire' ? null : attendu === 'rotation' ? 'titulaire' : 'rotation');
  if (voulu && !roleRefus(p, voulu)) sujets.role = { etoiles: etoile('role:', g, ambition >= 70 ? 3 : ambition >= 45 ? 2 : 1), souhait: true, valeur: voulu, ...(exige ? { exigence: true } : {}) };
  const voulues = borne(p.age >= 30 ? 3 : p.age >= 26 ? 3 : 2, c.min, c.max);
  sujets.saisons = { etoiles: etoile('saisons:', g, p.age >= 30 ? 3 : p.age >= 26 ? 2 : 1), souhait: true, valeur: voulues };
  sujets.salaire = { etoiles: etoile('salaire:', g, car === 'gourmand' || car === 'poker' ? 3 : 2), souhait: true };
  if (d.kind === 'renew' || d.libre) {
   const crans = of?.crans?.[voulues] || [], extra = crans[1] || 0;
   if (extra > 0) sujets.prime = { etoiles: etoile('prime:', g, 1), valeur: extra };
  }
  if (of && !of.clauseInterdite && of.clauses) {
   const moyenne = of.clauses.find(x => x.niveau === 'moyenne')?.montant;
   const remise = of.clauses.find(x => x.niveau === 'moyenne')?.remise ?? .04;
   if (entier(moyenne) && moyenne > 0) { const souhait = hacheDe('clause?', g) % 100 < (p.age <= 27 ? 55 : 30); sujets.clause = { etoiles: etoile('clause:', g, souhait ? 2 : 1), souhait, exigence: souhait, valeur: moyenne, remise, fin: france }; }
  }
  sujets.logement = { etoiles: etoile('logement:', g, d.kind === 'renew' ? 1 : etranger(s, p) ? 3 : 2), souhait: d.kind !== 'renew', valeur: borne(arr(B * V.logementPart, V.logementPas), V.logementMin, V.logementMax) };
  sujets.primeMatch = { etoiles: etoile('primeMatch:', g, 1), valeur: Math.max(V.primeMatchMin, arr(B * V.primeMatchPart, V.primeMatchPas)) };
  if (selectionnable(s, p)) sujets.primeSelection = { etoiles: etoile('primeSelection:', g, 3), souhait: true, valeur: Math.max(V.primeSelectionMin, arr(B * V.primeSelectionFois, V.primeSelectionPas)) };
  if (c.max >= 2) sujets.hausse = { etoiles: etoile('hausse:', g, 1), valeur: V.hausse };
  if (relegable(s)) { const souhait = hacheDe('descente?', g) % 100 < 45; sujets.departDescente = { etoiles: etoile('descente:', g, souhait ? 2 : 1), souhait, exigence: souhait, valeur: true }; }
  return { B, attendu, voulues, sujets, caractere: car };
 }
 function marge(R0, d, tour) {
  const m = R().marges[d.caractere] || R().marges[''];
  const relation = typeof tonAgentRelationCran === 'function' && agentDe(d.playerId) ? (2 - tonAgentRelationCran(agentDe(d.playerId).id)) * R().relationParCran : 0;
  const bruit = ((hache('marge:' + d.cle + ':' + d.graine) % 21) - 10) / 1000;
  // Attribut « Négociation » du manager (attributs-manager.cjs) ; 1 sans S.attributsManager.
  const agent = vm()?.attributsManager ? nativeSystems.domain('attributsManager').agent(vm()) : 1;
  return Math.max(0, (m.ouverture + relation + bruit) * Math.max(0.25, 1 - tour * m.recul)) * agent;
 }
 // Valeur (€/semaine) d'un paquet pour le joueur, au-delà du salaire : sujets accordés selon leurs étoiles.
 function valeurSujet(d, sujet, a, etoiles) {
  const V = R().valeurs, K = R().etoiles[etoiles], B = d.B, x = d.sujets[sujet];
  if (!x) return 0;
  if (sujet === 'role') return (NIV[a.role] - NIV[d.attendu]) * V.roleParCran * B * K;
  if (sujet === 'saisons') return -Math.abs(a.saisons - x.valeur) * V.saison * B * K;
  if (sujet === 'prime') return a.prime ? a.prime / (52 * a.saisons) * K : 0;
  if (sujet === 'clause') return a.clause ? x.remise * B * K : 0;
  if (sujet === 'logement') return a.logement ? a.logement * V.logementAttrait * K : 0;
  if (sujet === 'primeMatch' && a.primeMatch && primePesee()) return primeHebdo(d, a) * R().primePesee.gout[etoiles] * (R().primePesee.surete[d.caractere] ?? R().primePesee.surete['']);
  if (sujet === 'primeMatch') return a.primeMatch ? a.primeMatch * (V.partJeu[a.role] ?? .5) * V.matchsParSaison / 52 * K : 0;
  if (sujet === 'primeSelection') return a.primeSelection ? a.primeSelection * V.rassemblementsParSaison / 52 * V.primeSelectionAttrait * K : 0;
  if (sujet === 'hausse') return a.hausse && a.saisons > 1 ? B * a.hausse / 100 * (a.saisons - 1) / 2 * K : 0;
  if (sujet === 'departDescente') return a.departDescente ? V.departDescente * B * K : 0;
  return 0;
 }
 function valeur(d, a, etoilesDe = s => d.sujets[s]?.etoiles ?? 2) {
  let v = R().etoilesSalaire[d.sujets.salaire.etoiles] * a.salaire;
  for (const s of SUJETS) if (d.sujets[s]) v += valeurSujet(d, s, a, etoilesDe(s));
  return v;
 }
 // Règle d'avant (ligne de journal sans « primePesee ») : prime comptée sur le seul rôle, répliques tirées sans mémoire.
 const primePesee = () => !globalThis.nativeAncienPrimePesee && !!R().primePesee;
 // Ligne de journal sans « contrepartieSalaire » : la marge de départ se rendait à qui insistait.
 const contrepartie = () => !globalThis.nativeAncienContrepartieSalaire && !!R().contrepartie && primePesee();
 // Matchs payés par saison qu'il peut attendre avec ce contrat ; `causes` : ce qui les réduit (raisons vraies de l'agent).
 function matchsAttendus(d, a) {
  const P = R().primePesee, p = trouver(d.playerId)?.p, causes = [];
  let part = R().valeurs.partJeu[a.role] ?? .5;
  if (NIV[a.role] <= NIV.espoir) causes.push('banc');
  const age = P.ages.find(x => p && p.age >= x.des);
  if (age) { part *= age.part; causes.push('age'); }
  if (p && typeof valeurFragilite === 'function' && valeurFragilite(p) >= P.fragile.des) { part *= P.fragile.part; causes.push('fragile'); }
  let n = R().valeurs.matchsParSaison * part;
  if (p && p.injury >= P.blesse.des) { n = Math.max(0, n - Math.min(p.injury, P.blesse.max) * part / Math.max(1, a.saisons)); causes.push('blesse'); }
  return { n, causes, age: p?.age ?? null };
 }
 // Ce que la prime lui rapporte par semaine (sans goût ni prudence de l'agent) : c'est aussi ce qu'elle coûte au club.
 const primeHebdo = (d, a) => a.primeMatch * matchsAttendus(d, a).n / 52;
 const sansPrime = a => ({ ...a, primeMatch: 0 });
 const humeurPrime = d => 1 + ((hache('primePesee:' + d.cle + ':' + d.graine) % 201) / 100 - 1) * R().primePesee.humeur;
 // Baisse encore ouverte (€/semaine) par ce que le club a donné depuis l'ouverture ; la prime de match se pèse à part (baisseMax).
 const horsSalaire = (d, a) => valeur(d, { ...sansPrime(a), salaire: 0 });
 function baissePermise(d, a, r, k) {
  const C = R().contrepartie, donne = (horsSalaire(d, a) - horsSalaire(d, d.depart)) / k;
  const jeu = Math.max(0, (valeur(d, d.depart) - r) / k);
  return (C.geste[d.caractere] ?? C.geste['']) * d.ouverture + donne + jeu * borne(donne / (C.compte * d.B), 0, 1) - (d.ouverture - a.salaire);
 }
 // Plus forte baisse acceptée pour le paquet `a` pris à son salaire d'avant la demande (négative : même sans baisse, non).
 // `entre` : la prime est donnée dans cet échange.
 function baisseMax(d, a, r, k, ref, entre) {
  const nu = valeur(d, sansPrime(a)), seul = d.depart ? Math.min((nu - r) / k, baissePermise(d, a, r, k)) : (nu - r) / k;
  if (!a.primeMatch) return seul;
  const prime = valeurSujet(d, 'primeMatch', a, d.sujets.primeMatch?.etoiles ?? 2);
  const pesee = Math.min((nu + prime - r) / k, (nu - ref + prime * humeurPrime(d)) / k);
  return entre ? pesee : Math.max(seul, pesee);
 }
 const requis = (d, tour) => R().etoilesSalaire[d.sujets.salaire.etoiles] * d.B * (1 + marge(R(), d, tour));
 const memeAccord = (x, y) => JSON.stringify(x) === JSON.stringify(y);
 function accordVide(d, saisons, role) {
  return { salaire: 0, saisons, role, prime: 0, clause: 0, logement: 0, primeMatch: 0, primeSelection: 0, hausse: 0, departDescente: false };
 }

 // Salaire et exigences à l'ouverture (sans rien écrire) : sert à l'ouverture et à la demande annoncée sur la fiche.
 function composer(s, d, c, deja) {
  const pr = profil(s, d, c, deja?.minimum);
  Object.assign(d, { B: pr.B, attendu: pr.attendu, sujets: pr.sujets, caractere: pr.caractere });
  // Accord de départ : ses exigences, la durée juste sous celle qu'il veut (la saison de plus est un jeton), le rôle attendu.
  const saisons0 = borne(pr.voulues > c.min ? pr.voulues - 1 : pr.voulues, c.min, c.max);
  const a = accordVide(d, saisons0, pr.sujets.role?.exigence ? pr.sujets.role.valeur : pr.attendu);
  for (const x of EXIGENCES) if (d.sujets[x]?.exigence) a[x === 'clause' ? 'clause' : x] = d.sujets[x].valeur;
  const affiche = deja?.affiche ?? demandeAffichee(c.p, d);
  const sansSalaire = valeur(d, a);
  const k = R().etoilesSalaire[d.sujets.salaire.etoiles];
  const cible = d.B * (1 + marge(R(), d, 0) + R().ouvertureEnPlus) - (sansSalaire / k);
  a.salaire = Math.min(typeof CONTRACT_MAX_WEEKLY_WAGE !== 'undefined' ? CONTRACT_MAX_WEEKLY_WAGE : 100000, Math.max(c100(cible), entier(affiche) ? c100(affiche) : 0, 1000));
  d.ouverture = a.salaire;
  d.accord = a;
  return pr;
 }
 // Demande annoncée d'une prolongation (squad[].renewal.ouverture) : le salaire auquel l'agent ouvrira.
 function annonce(joueurId) {
  const s = vm(); if (!actif(s)) return null;
  const ancien = etat(false).dossiers['renew:' + joueurId];
  if (ancien && ancien.statut === 'ouvert' && ancien.saison === s.season) return ancien.ouverture;
  const d = { cle: 'renew:' + joueurId, playerId: joueurId, kind: 'renew', libre: false, graine: graine(s) };
  const c = cadre(s, d); if (!c) return null;
  composer(s, d, c);
  return d.ouverture;
 }

 // Demande annoncée d'un joueur libre (Recrutement, fiche, recherche) : le salaire auquel l'agent ouvrira, plancher de
 // composer() compris. `p` : joueur sans club donné par l'appelant (aucune recherche dans les effectifs, le marché de
 // saison 2 compte près de mille joueurs). Lecture seule.
 // Joueurs au plancher déjà calculés (par carrière, jusqu'au lendemain) : mémoire de lecture, jamais dans S.
 const auPlancher = new WeakMap();
 function annonceLibre(p) {
  const joueurId = p.id;
  const s = vm(); if (!actif(s)) return null;
  const ancien = etat(false).dossiers['recruit:' + joueurId];
  if (ancien && ancien.statut === 'ouvert' && ancien.saison === s.season && ancien.libre) return ancien.ouverture;
  const jour = s.season + ':' + journee(s) + ':' + s.club;
  let memo = auPlancher.get(s);
  if (!memo || memo.jour !== jour) auPlancher.set(s, memo = { jour, ids: new Set() });
  if (memo.ids.has(joueurId)) return 1000;
  const d = { cle: 'recruit:' + joueurId, playerId: joueurId, kind: 'recruit', libre: true, graine: graine(s) };
  const c = cadre(s, d, { p, clubId: -1 }); if (!c) return null;
  // Petits salaires (l'immense majorité du marché) : sous le plancher quoi qu'il demande (accord d'ouverture jamais
  // au-delà de 1,5 fois son minimum), sans composer tout son dossier à chaque vue.
  // La demande et le minimum lus ici servent aussi à composer (mêmes valeurs, rien ne change entre les deux).
  const deja = { affiche: demandeAffichee(p, d) };
  if (deja.affiche <= 1000) { deja.minimum = minimum(p, 'recruit', d, c.max); if (deja.minimum * 1.5 <= 1000) { memo.ids.add(joueurId); return 1000; } }
  composer(s, d, c, deja);
  return d.ouverture;
 }

 // Demande annoncée d'un joueur sous contrat ailleurs (liste « Entre clubs », recherche ciblée, rapports du recruteur) :
 // le salaire auquel son agent ouvrira l'étape du contrat d'une affaire d'achat (même dossier que `ouvrir`, jamais écrit).
 // `p` : le joueur, `clubId` : son club (vendeur). Lecture seule ; null hors Monde ou si sa carrière ne permet plus de contrat.
 function annonceRecrue(p, clubId) {
  const joueurId = p.id;
  const s = vm(); if (!actif(s) || !entier(clubId) || clubId === s.club) return null;
  // Contrat qui s'achève cette saison : pré-contrat (calendrier-mutations.cjs), dont le devis donne la demande affichée.
  // Sauf l'été d'une montée (fenetre-promu.cjs) : il s'achète et négocie comme un autre.
  if (p.contractEnd === s.season && !(typeof promuFenetre === 'function' && promuFenetre())) return null;
  const ancien = etat(false).dossiers['recruit:' + joueurId];
  if (ancien && ancien.statut === 'ouvert' && ancien.saison === s.season && ancien.libre === false && ancien.vendeur === clubId) return ancien.ouverture;
  // `affaireId` : seule sa présence compte (le minimum de l'agent est celui d'une affaire entre clubs).
  const d = { cle: 'recruit:' + joueurId, playerId: joueurId, kind: 'recruit', libre: false, affaireId: 'annonce', vendeur: clubId, graine: graine(s) };
  const c = cadre(s, d, { p, clubId }); if (!c) return null;
  const deja = { affiche: demandeAffichee(p, d) };
  if (deja.affiche <= 1000) { deja.minimum = minimum(p, 'recruit', d, c.max); if (deja.minimum * 1.5 <= 1000) return 1000; }
  composer(s, d, c, deja);
  return d.ouverture;
 }
 // Demande annoncée d'un joueur quelconque (rapports du recruteur déjà enregistrés) : libre ou sous contrat ailleurs ;
 // null s'il est introuvable ou dans notre effectif.
 function annonceJoueur(id) {
  const s = vm(); if (!actif(s)) return null;
  for (const c of s.clubs) {
   const p = c.players.find(x => x.id === id);
   if (!p) continue;
   if (c.id === s.club) return null;
   const ouverture = annonceRecrue(p, c.id);
   // Contrat qui s'achève (pré-contrat) : la demande du devis, chiffre de la liste « Entre clubs ».
   if (ouverture === null && p.contractEnd === s.season && globalThis.nativeReglesRecrueJournal !== 0 && typeof affairesDemandeRecrue === 'function') return Math.max(1000, affairesDemandeRecrue(p, c.id));
   return ouverture;
  }
  const p = (Array.isArray(s.market) ? s.market : []).find(x => x && x.id === id) || (s.economy?.freeAgents || []).find(x => x && x.id === id);
  return p ? annonceLibre(p) : null;
 }

 function ouvrir(p) {
  if (Object.keys(p).some(k => !['playerId', 'kind', 'id'].includes(k)) || typeof p.playerId !== 'string' || !['renew', 'recruit'].includes(p.kind) || (p.id !== undefined && typeof p.id !== 'string')) fail('Négociation invalide.');
  const s = vm(); if (!actif(s)) fail('Négociation indisponible.'); if (!libreMatch(s)) fail('Indisponible pendant un match.');
  const e = etat(true), cle = p.kind + ':' + p.playerId, ancien = e.dossiers[cle];
  if (ancien && ancien.statut === 'rompu' && ancien.journee === journee(s)) return { negoDonnant: { cle, statut: 'rompu' } };
  if (ancien && ancien.statut === 'ouvert' && ancien.saison === s.season && (ancien.affaireId || null) === (p.id || null) && cadre(s, ancien)) return { negoDonnant: { cle, statut: 'ouvert' } };
  const t = trouver(p.playerId); if (!t) fail('Joueur introuvable.');
  const envie = p.kind === 'recruit' && t.clubId === -1 && typeof aiRosterLibreRefus === 'function' ? aiRosterLibreRefus(t.p, 'titulaire') : null; if (envie) fail(envie.raison);
  if (p.kind === 'renew' && t.clubId !== s.club) fail('Ce joueur n’est pas au club.');
  if (p.kind === 'renew' && typeof pretEntrantEst === 'function' && pretEntrantEst(p.playerId)) fail('Un joueur en prêt ne se prolonge pas : son contrat reste à son club.');
  if (p.kind === 'renew' && typeof rolePromisDepart === 'function' && rolePromisDepart(p.playerId)) fail(rolePromisDepart(p.playerId));
  if (p.kind === 'recruit' && t.clubId === s.club) fail('Ce joueur est déjà au club.');
  // Affaire entre clubs : seulement à l'étape du contrat avec l'agent.
  let affaire = null;
  if (p.id) {
   affaire = s.affairesTransferts?.affaires?.[p.id];
   if (!affaire || affaire.sens !== 'achat' || affaire.playerId !== p.playerId || affaire.statut !== 'a_traiter' || affaire.etape !== 3 || affaire.joker) fail('Cette affaire n’est pas à l’étape du contrat.');
  } else if (p.kind === 'recruit' && t.clubId !== -1) fail('Joueur sous contrat : passe d’abord par son club.');
  // Ancienne discussion rompue cette journée (ancien écran) : l'agent ne reprend pas.
  const talk = typeof talkKey === 'function' ? s.economy?.talks?.[talkKey(p.playerId, p.kind)] : null;
  const d = { cle, playerId: p.playerId, kind: p.kind, ...(affaire ? { affaireId: affaire.id, vendeur: affaire.clubId } : {}), libre: p.kind === 'recruit' && !affaire,
   saison: s.season, journee: journee(s), graine: graine(s), statut: 'ouvert', tour: 0, questions: 0, patience: 0, echanges: [], connus: {}, contre: null };
  const c = cadre(s, d); if (!c) fail('Sa carrière ne permet plus ce contrat.');
  const pr = composer(s, d, c);
  // Règle de la contrepartie : attachée au dossier dès son ouverture (un dossier ouvert avant garde la règle d'avant).
  if (contrepartie()) d.depart = { ...d.accord };
  const ag = agentDe(p.playerId);
  const base = typeof tonAgentPatience === 'function' ? tonAgentPatience(p.playerId) : 3;
  d.patience = d.patienceMax = Math.max(3, base + 1 + (R().marges[d.caractere] || R().marges['']).patience);
  if (talk && talk.status === 'withdrawn' && talk.week === s.economy?.week) { d.statut = 'rompu'; d.patience = 0; }
  // La priorité la plus forte se dit d'emblée (« Il veut être titulaire. »).
  const top = ['role', 'primeSelection', 'logement', 'clause', 'departDescente', 'saisons'].filter(x => d.sujets[x]?.souhait).sort((x, y) => d.sujets[y].etoiles - d.sujets[x].etoiles)[0];
  if (top) d.connus[top] = true;
  d.agentId = ag?.id || null;
  e.dossiers[cle] = d;
  ranger(e);
  if (typeof tonAgentNoterAffaire === 'function') tonAgentNoterAffaire(p.playerId);
  return { negoDonnant: { cle, statut: d.statut } };
 }
 function ranger(e) {
  const cles = Object.keys(e.dossiers), max = R().dossiersMax;
  if (cles.length <= max) return;
  const tri = cles.sort((a, b) => (e.dossiers[a].statut === 'ouvert') - (e.dossiers[b].statut === 'ouvert') || e.dossiers[a].saison - e.dossiers[b].saison);
  for (const k of tri.slice(0, cles.length - max)) delete e.dossiers[k];
 }
 function dossier(p, ouvert = true) {
  if (typeof p.cle !== 'string') fail('Négociation invalide.');
  const s = vm(), d = etat(false).dossiers[p.cle];
  if (!d) fail('Négociation introuvable.');
  if (!libreMatch(s)) fail('Indisponible pendant un match.');
  if (ouvert && d.statut !== 'ouvert') fail(d.statut === 'rompu' ? 'L’agent a mis fin aux échanges.' : 'Négociation close.');
  if (d.saison !== s.season) fail('Négociation périmée.');
  const c = cadre(s, d); if (!c) fail('Joueur indisponible.');
  return { s, d, c };
 }

 // ------------------------------------------------------------------ jetons et demandes possibles
 function jetons(s, d) {
  const a = d.accord, out = [], c = cadre(s, d);
  if (!c) return out;
  const x = d.sujets;
  if (x.role && NIV[a.role] < NIV[x.role.valeur]) out.push({ sujet: 'role', valeur: x.role.valeur });
  if (a.saisons < c.max) out.push({ sujet: 'saisons', valeur: a.saisons + 1 });
  if (x.prime && !a.prime) out.push({ sujet: 'prime', valeur: x.prime.valeur });
  if (x.clause && !a.clause) out.push({ sujet: 'clause', valeur: x.clause.valeur });
  for (const k of ['logement', 'primeMatch', 'primeSelection', 'hausse']) if (x[k] && !a[k] && (k !== 'hausse' || a.saisons > 1)) out.push({ sujet: k, valeur: x[k].valeur });
  if (x.departDescente && !a.departDescente) out.push({ sujet: 'departDescente', valeur: true });
  return out;
 }
 // Paquet après un échange (null si invalide).
 function appliquer(s, d, donne, demande) {
  const a = { ...d.accord }, dispo = jetons(s, d);
  for (const sujet of donne) {
   const j = dispo.find(x => x.sujet === sujet); if (!j) return null;
   if (sujet === 'role') a.role = j.valeur; else if (sujet === 'saisons') a.saisons = j.valeur;
   else if (sujet === 'departDescente') a.departDescente = true; else a[sujet] = j.valeur;
  }
  for (const sujet of demande.sans || []) {
   if (!EXIGENCES.includes(sujet) && !AVANTAGES.includes(sujet) && sujet !== 'prime') return null;
   if (donne.includes(sujet)) return null;
   if (sujet === 'departDescente') { if (!a.departDescente) return null; a.departDescente = false; } else { if (!a[sujet]) return null; a[sujet] = 0; }
  }
  if (a.hausse && a.saisons < 2) a.hausse = 0;
  const baisse = demande.salaire || 0;
  a.salaire -= baisse;
  return a;
 }
 // Plancher d'un contrat : celui du championnat (prolongation, joueur libre) ; 1 000 € pour un achat entre clubs (affaire_contrat).
 const plancher = d => { const b = typeof budgetActif === 'function' && budgetActif() ? budgetPlancherHebdo() : 1000; return d?.affaireId ? Math.max(1000, b) : b; };
 function replique(d, genre, extra = {}) {
  const L = R().repliques[genre]; if (!Array.isArray(L)) return '';
  let t = L[hache(d.cle + ':' + d.tour + ':' + genre) % L.length];
  for (const [k, v] of Object.entries(extra)) t = t.replace('{' + k + '}', v);
  return t;
 }
 // Tournures à tour de rôle (compteur par situation dans S.negoDonnant.dites) : aucune ne revient avant que les autres aient servi.
 function dire(genre, extra = {}) {
  const L = R().primePesee.repliques[genre] || R().contrepartie.repliques[genre]; if (!Array.isArray(L) || !L.length) return '';
  const e = etat(true), dites = e.dites ??= {}, n = dites[genre] || 0;
  dites[genre] = n + 1;
  let t = L[(hache('dire:' + graine(vm()) + ':' + genre) + n) % L.length];
  for (const [k, v] of Object.entries(extra)) t = t.replace('{' + k + '}', v);
  return t;
 }
 const repondre = (d, genre, extra) => primePesee() ? dire(genre, extra) : replique(d, genre, extra);
 // Pourquoi l'agent ne prend pas cette prime contre cette baisse : une raison vraie, la moins dite d'abord.
 function raisonPrime(d, a, baisse) {
  const m = matchsAttendus(d, a), n = Math.round(m.n), hebdo = arr(primeHebdo(d, a), 10), causes = ['sur', ...m.causes];
  if (n >= 2 && hebdo > 0 && baisse > hebdo) causes.push('compte');
  const dites = etat(true).dites || {}, possibles = causes.filter(c => n >= 2 || c !== 'banc');
  const c = possibles.map((x, i) => [x, dites['prime:' + x] || 0, -i]).sort((x, y) => x[1] - y[1] || x[2] - y[2])[0][0];
  return dire('prime:' + c, { matchs: n, age: m.age, hebdo: euros(hebdo), baisse: euros(baisse) });
 }
 // Ce qui ferait baisser le salaire : une contrepartie encore disponible qui ouvre vraiment 100 € de plus, parmi les deux
 // meilleures pour lui, la moins dite dans cette négociation. Aucune : c'est son prix.
 function raisonContrepartie(s, d, donne, baisse, issue, possible) {
  if (donne.length && (issue === 'contre' || possible >= 100)) return dire('cp:trop', { baisse: euros(baisse) });
  const r = requis(d, d.tour), k = R().etoilesSalaire[d.sujets.salaire.etoiles], base = d.accord, dites = d.pistes ??= {};
  const max = a => f100(baisseMax(d, a, r, k, a.primeMatch ? d.primeRef ?? valeur(d, sansPrime(base)) : null, !!a.primeMatch && !base.primeMatch));
  const deja = Math.max(0, max(base));
  const pistes = d.tour >= R().toursMax ? [] : jetons(s, d).filter(j => !donne.includes(j.sujet)).map((j, i) => ({ ...j, i, gain: max({ ...base, [j.sujet]: j.valeur }) - deja })).filter(j => j.gain >= 100 && base.salaire - j.gain >= plancher(d))
   .sort((x, y) => y.gain - x.gain || x.i - y.i).slice(0, 2).sort((x, y) => (dites[x.sujet] || 0) - (dites[y.sujet] || 0));
  if (!pistes.length) return deja >= 100 ? '' : dire('cp:fond');
  const j = pistes[0]; dites[j.sujet] = (dites[j.sujet] || 0) + 1;
  return dire('piste:' + j.sujet, { role: R().contrepartie.roles[j.valeur] ?? '', montant: euros(j.valeur) });
 }
 const euros = n => String(Math.round(Math.abs(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' €';

 function echange(p) {
  if (Object.keys(p).some(k => !['cle', 'donne', 'demande'].includes(k)) || !Array.isArray(p.donne) || !obj(p.demande)
   || Object.keys(p.demande).some(k => !['salaire', 'sans'].includes(k))) fail('Échange invalide.');
  const { s, d } = dossier(p);
  const donne = [...new Set(p.donne)], sans = [...new Set(p.demande.sans || [])], baisse = p.demande.salaire ?? 0;
  if (!donne.every(x => SUJETS.includes(x)) || !sans.every(x => SUJETS.includes(x))) fail('Échange invalide.');
  if (!entier(baisse) || baisse < 0 || baisse % 100 !== 0) fail('Baisse de salaire invalide : par centaines d’euros.');
  if (!donne.length && !sans.length && !baisse) fail('Propose quelque chose.');
  if (d.tour >= R().toursMax) fail('Plus d’échange possible : signe ou romps.');
  const a = appliquer(s, d, donne, { salaire: baisse, sans });
  if (!a) fail('Échange invalide.');
  if (a.salaire < plancher(d)) fail('Salaire trop bas pour un contrat.');
  const avant = d.tour;
  d.tour++;
  // Sujets mis dans la balance : leurs étoiles se découvrent par sa réponse.
  for (const x of [...donne, ...sans]) if (d.sujets[x]) d.connus[x] = true;
  if (baisse) d.connus.salaire = true;
  const ligne = { tour: d.tour, donne, demande: { ...(baisse ? { salaire: baisse } : {}), ...(sans.length ? { sans } : {}) } };
  const reprise = d.contre && memeAccord({ donne: [...donne].sort(), sans: [...sans].sort(), salaire: baisse }, { donne: [...d.contre.donne].sort(), sans: [...d.contre.sans].sort(), salaire: d.contre.salaire });
  const v = valeur(d, a), r = requis(d, avant), k = R().etoilesSalaire[d.sujets.salaire.etoiles];
  // Valeur de l'accord sans la prime au moment où elle y est entrée : les baisses suivantes se comptent depuis là.
  const pesee = primePesee(), ref = pesee && a.primeMatch ? d.primeRef ?? valeur(d, sansPrime(d.accord)) : null;
  // Sans baisse demandée ni avantage repris, rien n'est à compenser : jugé comme avant.
  const compte = !!d.depart && pesee && (baisse > 0 || sans.some(x => !d.depart[x]));
  const max = pesee ? baisseMax(compte ? d : { ...d, depart: null }, { ...a, salaire: a.salaire + baisse }, r, k, ref, donne.includes('primeMatch')) : 0;
  const geste = compte && baisse > 0 && !donne.length && !a.primeMatch && horsSalaire(d, a) <= horsSalaire(d, d.depart) && max - baisse < 100;
  if (reprise || (pesee ? baisse <= max + 1e-6 : v >= r)) {
   d.accord = a; d.contre = null;
   if (ref !== null) d.primeRef = ref; else delete d.primeRef;
   Object.assign(ligne, { issue: 'accepte', replique: repondre(d, geste ? 'cp:geste' : 'accepte') });
  } else {
   // Plus forte baisse qu'il accepte avec les mêmes concessions (jamais son minimum : la marge du tour reste au-dessus).
   const sansBaisse = { ...a, salaire: a.salaire + baisse };
   let possible = baisse ? f100(pesee ? max : (valeur(d, sansBaisse) - r) / k) : -1;
   // Prime en jeu et demande très au-dessus de ce qu'elle rapporte : non, sans contre-proposition.
   const enPrime = pesee && baisse > 0 && (d.depart ? donne.includes('primeMatch') : !!a.primeMatch);
   const raison = issue => enPrime ? { raison: raisonPrime(d, a, baisse) } : compte && baisse > 0 ? { raison: raisonContrepartie(s, d, donne, baisse, issue, possible) } : {};
   if (enPrime && baisse > R().primePesee.ecartContre * Math.max(primeHebdo(d, a), possible)) possible = -1;
   const insulte = v < r - R().insulte * k * d.B;
   d.patience -= insulte ? 2 : 1;
   if (d.patience <= 0) {
    d.statut = 'rompu'; d.journee = journee(s);
    Object.assign(ligne, { issue: 'rupture', replique: repondre(d, 'rupture') });
    if (typeof tonAgentRelationAffaire === 'function') tonAgentRelationAffaire(d.playerId, -1);
   } else if (!insulte && possible >= 100 && possible < baisse) {
    d.contre = { donne, sans, salaire: possible };
    Object.assign(ligne, { issue: 'contre', contre: { salaire: possible }, replique: repondre(d, 'contre', { montant: euros(possible) }), ...raison('contre') });
   } else {
    d.contre = null;
    Object.assign(ligne, { issue: insulte ? 'insulte' : 'refuse', replique: repondre(d, insulte ? 'insulte' : 'refuse'), ...raison('refuse') });
   }
  }
  d.echanges.push(ligne);
  if (d.echanges.length > R().toursMax + 2) d.echanges.splice(0, d.echanges.length - R().toursMax - 2);
  return { negoDonnant: { cle: d.cle, issue: ligne.issue } };
 }
 function question(p) {
  if (Object.keys(p).some(k => !['cle', 'sujet'].includes(k)) || !SUJETS.concat(['salaire']).includes(p.sujet)) fail('Question invalide.');
  const { d } = dossier(p);
  if (!d.sujets[p.sujet]) fail('Sujet sans objet pour lui.');
  if (d.connus[p.sujet]) return { negoDonnant: { cle: d.cle } };
  if (d.questions >= R().questionsMax) fail('L’agent n’en dira pas plus.');
  d.questions++; d.connus[p.sujet] = true;
  d.echanges.push({ tour: d.tour, question: p.sujet, replique: R().repliques.question[d.sujets[p.sujet].etoiles] });
  return { negoDonnant: { cle: d.cle } };
 }
 function rompre(p) {
  if (Object.keys(p).some(k => k !== 'cle')) fail('Négociation invalide.');
  const { s, d } = dossier(p);
  d.statut = 'rompu'; d.journee = journee(s);
  d.echanges.push({ tour: d.tour, issue: 'fin', replique: '' });
  return { negoDonnant: { cle: d.cle, statut: 'rompu' } };
 }

 // ------------------------------------------------------------------ signature
 function termes(d) {
  const a = d.accord, out = {};
  for (const k of AVANTAGES) if (a[k]) out[k] = a[k] === true ? true : a[k];
  return out;
 }
 // Rassemblements déjà connus à la signature : ils ne comptent pas pour la prime de sélection.
 const campsConnus = (s, id) => (Array.isArray(s.national?.career?.callups) ? s.national.career.callups : []).filter(c => Array.isArray(c.playerIds) && c.playerIds.includes(id)).map(campCle).slice(-12);
 function avantagesPoses(s, pl, avantages) {
  return { club: s.club, fin: pl.contractEnd, saison: s.season, ...avantages, ...(avantages.primeSelection ? { payes: campsConnus(s, pl.id) } : {}) };
 }
 function poser(s, pl, d, avantages) {
  if (!pl) return false;
  if (Object.keys(avantages).length) pl.avantagesContrat = avantagesPoses(s, pl, avantages);
  else delete pl.avantagesContrat;
  return true;
 }
 // Budget des salaires du conseil : un achat entre clubs et une prolongation comptent aussi la hausse et le logement promis.
 const achatJuillet = d => !!d.affaireId && d.vendeur !== -1;
 const avantagesSalaires = d => d.kind === 'renew' || achatJuillet(d) ? { hausse: d.accord.hausse || 0, logement: d.accord.logement || 0 } : null;
 const refusSalaires = (d, pl) => d.kind === 'renew' ? budgetSalairesRefusProlongation(pl, d.accord.salaire, avantagesSalaires(d)) : budgetSalairesRefus(d.accord.salaire, achatJuillet(d), avantagesSalaires(d));
 function signer(p) {
  if (Object.keys(p).some(k => k !== 'cle')) fail('Négociation invalide.');
  const { s, d, c } = dossier(p);
  const a = d.accord, pl = c.p;
  const tropHaut = !d.affaireId && typeof salaireMaxRefus === 'function' ? salaireMaxRefus(pl, d.kind === 'renew' ? 'renew' : 'recruit', a.salaire) : '';
  if (tropHaut) fail(tropHaut);
  const horsSalaires = typeof budgetSalairesNeufs === 'function' && budgetSalairesNeufs() ? refusSalaires(d, pl) : '';
  if (horsSalaires) fail(horsSalaires);
  const avantages = termes(d);
  let res;
  if (d.kind === 'renew') {
   if (typeof nativeContratSigner !== 'function') fail('Signature indisponible.');
   // L'ancienne discussion de la journée (ancien écran) ne compte plus : l'accord vient d'ici.
   if (typeof talkKey === 'function' && s.economy?.talks) delete s.economy.talks[talkKey(d.playerId, 'renew')];
   const prime = contractFee(pl, 'renew') + (a.prime || 0);
   const charge = { playerId: d.playerId, salary: a.salaire, years: a.saisons, confirmed: true, role: a.role, ...(a.clause ? { clauseMontant: a.clause } : {}) };
   res = nativeContratSigner('extend_contract', charge, { sansTon: true, primeConvenue: prime, clauseConvenue: true });
   if (res?.negotiation?.status !== 'signed') fail(res?.negotiation?.message || 'L’accord ne tient plus.');
   poser(s, s.clubs[s.club].players.find(x => x.id === d.playerId), d, avantages);
  } else {
   if (typeof affairesAccordDonnant !== 'function') fail('Signature indisponible.');
   if (typeof talkKey === 'function' && s.economy?.talks) delete s.economy.talks[talkKey(d.playerId, 'recruit')];
   const prime = d.libre && a.prime ? (clausesOffre(pl, 'recruit')?.primeBase ?? 0) + a.prime : undefined;
   res = affairesAccordDonnant({ ...(d.affaireId ? { id: d.affaireId } : {}), playerId: d.playerId, salaire: a.salaire, saisons: a.saisons, role: a.role,
    ...(prime !== undefined ? { prime } : {}), ...(a.clause ? { clauseMontant: a.clause } : {}) });
   const ici = s.clubs[s.club].players.find(x => x.id === d.playerId);
   if (ici) poser(s, ici, d, avantages);
   // Arrivée différée (achat entre clubs pendant la saison) : termes gardés jusqu'à son arrivée au club.
   else etat(true).attente[d.playerId] = { saison: s.season, role: a.role, ...(a.clause ? { clause: a.clause } : {}), avantages };
   if (ici && d.affaireId) {
    if (typeof roleContratPoser === 'function') roleContratPoser(ici, a.role, false);
    if (a.clause) poserClause(ici, a.clause, a.saisons);
   }
  }
  d.statut = 'signe';
  d.echanges.push({ tour: d.tour, issue: 'signe', replique: repondre(d, 'accepte') });
  if (typeof tonAgentRelationAffaire === 'function' && d.kind === 'renew') tonAgentRelationAffaire(d.playerId, 1);
  return { negoDonnant: { cle: d.cle, statut: 'signe' }, ...(res && typeof res === 'object' ? res : {}) };
 }
 function poserClause(pl, montant, saisons) {
  if (typeof clausesPreparer !== 'function' || typeof clausesPoser !== 'function') return;
  try { const x = clausesPreparer(pl, 'recruit', { years: saisons, clauseMontant: montant }, undefined, true); clausesPoser(pl, x); } catch {} finally { if (typeof clausesFin === 'function') clausesFin(); }
 }
 // Termes d'une recrue arrivée plus tard (achat entre clubs à date différée).
 function appliquerAttente(s = vm()) {
  if (!s || !obj(s.negoDonnant?.attente)) return 0;
  let n = 0;
  for (const [id, t] of Object.entries(s.negoDonnant.attente)) {
   const pl = s.clubs[s.club]?.players.find(x => x.id === id);
   if (!pl) { if (t.saison < s.season - 1) delete s.negoDonnant.attente[id]; continue; }
   if (Object.keys(t.avantages || {}).length) pl.avantagesContrat = avantagesPoses(s, pl, t.avantages);
   if (t.role && typeof roleContratPoser === 'function') roleContratPoser(pl, t.role, false);
   if (t.clause) poserClause(pl, t.clause, Math.max(1, pl.contractEnd - s.season + 1));
   delete s.negoDonnant.attente[id];
   n++;
  }
  return n;
 }

 // ------------------------------------------------------------------ effets des clauses signées
 const valides = (s, p) => { const x = p?.avantagesContrat; return obj(x) && x.club === s.club && x.fin === p.contractEnd ? x : null; };
 // Logement : coût hebdomadaire du club du manager (ajouté à la masse : salaires payés et plafond salarial).
 function avantagesHebdo(c) {
  const s = vm(); if (!s || !c || c.id !== s.club) return 0;
  let n = 0;
  for (const p of c.players) { const x = valides(s, p); if (x && entier(x.logement)) n += x.logement; }
  return n;
 }
 function primesMatch(l) {
  const s = vm(); if (!s || !l || !Array.isArray(l.pair) || !Array.isArray(l.sheets)) return 0;
  const side = l.pair.indexOf(s.club); if (side < 0) return 0;
  appliquerAttente(s);
  const feuille = l.sheets[side] || {}; let total = 0;
  for (const p of s.clubs[s.club].players) {
   const x = valides(s, p); if (!x || !entier(x.primeMatch)) continue;
   const minutes = (feuille.minutes?.[p.id] || 0) - (l.devBaseline?.[side]?.[p.id] || 0);
   if (minutes > 0) { ledgerEntry('Prime de match : ' + p.name, -x.primeMatch); total += x.primeMatch; }
  }
  return total;
 }
 const campCle = c => [c.competitionId, c.nation, c.from].join('/');
 function primesSelection(s = vm()) {
  const camps = s?.national?.career?.callups; if (!Array.isArray(camps)) return 0;
  let total = 0;
  for (const p of s.clubs[s.club].players) {
   const x = valides(s, p); if (!x || !entier(x.primeSelection)) continue;
   for (const c of camps) {
    if (!Array.isArray(c.playerIds) || !c.playerIds.includes(p.id)) continue;
    const k = campCle(c); x.payes = Array.isArray(x.payes) ? x.payes : [];
    if (x.payes.includes(k)) continue;
    x.payes.push(k); x.payes = x.payes.slice(-12);
    ledgerEntry('Prime de sélection : ' + p.name, -x.primeSelection); total += x.primeSelection;
   }
  }
  return total;
 }
 // Fin de saison : départ si relégation (avant settleContracts), puis hausses de la nouvelle saison.
 function avantSaison(s) {
  if (!s?.clubs?.[s.club] || !descend(s)) return 0;
  let n = 0;
  for (const p of s.clubs[s.club].players) {
   const x = valides(s, p);
   if (x && x.departDescente && p.contractEnd > s.season) {
    p.contractEnd = s.season; n++;
    if (typeof transferEvent === 'function') transferEvent(p.name + ' fait jouer sa clause : la descente lui permet de partir libre.');
   }
  }
  return n;
 }
 function apresSaison(s) {
  if (!s?.clubs?.[s.club]) return 0;
  let n = 0;
  for (const p of s.clubs[s.club].players) {
   const x = valides(s, p);
   if (!x || !entier(x.hausse) || x.hausse <= 0 || x.saison >= s.season || x.hausseSaison === s.season || p.contractEnd < s.season) continue;
   p.salary = Math.ceil(p.salary * (100 + x.hausse) / 1000) * 10; x.hausseSaison = s.season; n++;
  }
  return n;
 }

 // ------------------------------------------------------------------ projection
 function estimation(s, d) {
  const adj = adjoint(s); if (!adj) return null;
  const A = R().adjoint, lv = typeof CDAttributsStaff !== 'undefined' ? CDAttributsStaff.niveau(adj, 'nego') : adj.level, f = lv >= A.precis ? A.flou[0] : lv >= A.moyen ? A.flou[1] : A.flou[2];
  const bruit = cle => (((hache('adjoint:' + d.graine + ':' + d.cle + ':' + adj.id + ':' + cle) % 201) / 100) - 1) * f;
  const etoilesVues = x => d.connus[x] ? d.sujets[x].etoiles : 2;
  const base = { ...d.accord }, valeurs = {};
  for (const j of jetons(s, d)) {
   const avec = { ...base }; if (j.sujet === 'role') avec.role = j.valeur; else if (j.sujet === 'saisons') avec.saisons = j.valeur; else avec[j.sujet] = j.valeur;
   valeurs[j.sujet] = Math.round((valeurSujet(d, j.sujet, avec, etoilesVues(j.sujet)) - valeurSujet(d, j.sujet, base, etoilesVues(j.sujet))) * (1 + bruit(j.sujet)));
  }
  for (const x of new Set(EXIGENCES.concat(AVANTAGES))) if (base[x]) valeurs['sans:' + x] = Math.round(valeurSujet(d, x, base, etoilesVues(x)) * (1 + bruit('sans:' + x)));
  const ks = R().etoilesSalaire[d.connus.salaire ? d.sujets.salaire.etoiles : 2];
  return { nom: adj.name, niveau: adj.level, id: adj.id, valeurs, euro: Math.round(ks * (1 + bruit('euro')) * 100) / 100, seuil: R().balance };
 }
 function humeur(d) {
  if (d.statut === 'rompu') return 'rompu';
  const r = d.patience / Math.max(1, d.patienceMax);
  return r > .6 ? 'ouvert' : r > .3 ? 'reserve' : 'agace';
 }
 function vueDossier(s, d) {
  const c = cadre(s, d) || (trouver(d.playerId) ? { p: trouver(d.playerId).p, min: null, max: null } : null), x = d.sujets, ag = agentDe(d.playerId);
  const souhaits = [];
  for (const k of ['role', 'salaire', 'clause', 'saisons', 'primeSelection', 'logement', 'departDescente']) {
   if (!x[k] || (k !== 'salaire' && k !== 'saisons' && !x[k].souhait)) continue;
   const dans = k === 'salaire' ? true : k === 'role' ? d.accord.role === x.role.valeur : k === 'saisons' ? d.accord.saisons >= x.saisons.valeur : !!d.accord[k];
   const etat = k === 'salaire' || k === 'saisons' || k === 'role' ? (dans && k !== 'salaire' ? 'acquis' : 'ouvert') : EXIGENCES.includes(k) ? (dans ? 'ouvert' : 'lache') : (dans ? 'acquis' : 'ouvert');
   souhaits.push({ sujet: k, valeur: k === 'salaire' ? d.accord.salaire : x[k].valeur, etoiles: d.connus[k] ? x[k].etoiles : null, etat, ...(k === 'clause' && x.clause.fin ? { finSaison: true } : {}) });
  }
  const sansPossibles = [...new Set(EXIGENCES.concat(AVANTAGES))].filter(k => d.accord[k]);
  // Budget des salaires du conseil (budget-salaires.cjs) : l'accord actuel passe-t-il ? (clé absente quand il passe).
  const horsSalaires = d.statut !== 'ouvert' || typeof budgetSalairesRefus !== 'function' ? ''
   : refusSalaires(d, c?.p);
  const manqueSalaires = horsSalaires && typeof budgetSalairesManque === 'function' ? budgetSalairesManque(c?.p, d.accord.salaire, d.kind === 'renew', achatJuillet(d), avantagesSalaires(d)) : 0;
  // Ce qui restera du budget après cet accord, et la saison où il pèse (clé absente sans budget du conseil).
  const salaires = d.statut === 'ouvert' && typeof budgetSalairesApres === 'function' ? budgetSalairesApres({ p: c?.p, salaire: d.accord.salaire, av: avantagesSalaires(d), prolongation: d.kind === 'renew', achat: achatJuillet(d) }) : null;
  return { ...(salaires ? { salaires } : {}), ...(horsSalaires ? { horsSalaires } : {}), ...(manqueSalaires ? { manqueSalaires: nativeBudgetSalaires.demandeRallonge(0, manqueSalaires) } : {}), cle: d.cle, playerId: d.playerId, kind: d.kind, libre: !!d.libre, ...(d.affaireId ? { affaireId: d.affaireId, vendeur: d.vendeur } : {}),
   statut: d.statut, tour: d.tour, toursMax: R().toursMax, humeur: humeur(d), questions: R().questionsMax - d.questions,
   joueur: c ? { nom: c.p.name, poste: c.p.pos, age: c.p.age, actuel: d.kind === 'renew' ? c.p.salary : null, fin: d.kind === 'renew' ? c.p.contractEnd : null } : null,
   agent: ag ? { id: ag.id, nom: ag.a?.nom || '', agence: ag.a?.agence || '', caractere: typeof tonAgentCaractereMot === 'function' ? tonAgentCaractereMot(ag.id) : '' } : null,
   ouverture: d.ouverture, accord: { ...d.accord }, attendu: d.attendu, saisons: c && c.max ? { min: c.min, max: c.max } : null,
   souhaits, connus: Object.fromEntries(Object.keys(d.connus).filter(k => d.sujets[k]).map(k => [k, d.sujets[k].etoiles])),
   jetons: d.statut === 'ouvert' ? jetons(s, d) : [], sans: d.statut === 'ouvert' ? sansPossibles : [],
   echanges: d.echanges.map(e => ({ ...e })), contre: d.contre ? { ...d.contre } : null,
   estimation: d.statut === 'ouvert' ? estimation(s, d) : null,
   plancher: plancher(d), clauseFinSaison: paysClub(s) === 'FR',
   masse: { actuelle: Math.round(typeof budgetMasse === 'function' ? budgetMasse(s.clubs[s.club]) : s.clubs[s.club].players.reduce((n, p) => n + p.salary, 0) + avantagesHebdo(s.clubs[s.club])), caisse: Math.round(s.clubs[s.club].cash) } };
 }
 function project() {
  const s = vm(); if (!actif(s)) return { available: false, dossiers: {} };
  const e = etat(false), dossiers = {};
  for (const [k, d] of Object.entries(e.dossiers)) if (d.saison === s.season) { try { dossiers[k] = vueDossier(s, d); } catch {} }
  return { available: true, context: { season: s.season, week: s.economy?.week ?? null }, dossiers };
 }
 // Clauses signées d'un joueur (lecture seule, squad[].avantagesContrat).
 function joueur(p, s = vm()) { const x = s && valides(s, p); if (!x) return null; const out = {}; for (const k of AVANTAGES) if (x[k]) out[k] = x[k]; return Object.keys(out).length ? out : null; }

 function validate(s) {
  if (s && s.negoDonnant !== undefined && !(obj(s.negoDonnant) && s.negoDonnant.version === 1 && obj(s.negoDonnant.dossiers) && obj(s.negoDonnant.attente))) throw Error('Négociations donnant-donnant invalides.');
  for (const c of Array.isArray(s?.clubs) ? s.clubs : []) for (const p of c?.players || []) {
   const x = p?.avantagesContrat;
   if (x === undefined) continue;
   if (!obj(x) || !entier(x.club) || !entier(x.saison) || !(x.fin === null || entier(x.fin))) throw Error('Clauses de contrat invalides.');
   for (const k of ['logement', 'primeMatch', 'primeSelection', 'hausse']) if (x[k] !== undefined && !(entier(x[k]) && x[k] > 0)) throw Error('Clauses de contrat invalides.');
   if (x.departDescente !== undefined && x.departDescente !== true) throw Error('Clauses de contrat invalides.');
  }
  return true;
 }
 function execute(command, p) {
  if (!obj(p)) fail('Négociation invalide.');
  if (!R()) fail('Négociation indisponible.');
  if (command === 'nego_ouvrir') return ouvrir(p);
  if (command === 'nego_echange') return echange(p);
  if (command === 'nego_question') return question(p);
  if (command === 'nego_signer') return signer(p);
  if (command === 'nego_rompre') return rompre(p);
  fail('Commande de négociation inconnue.');
 }
 let installe = false;
 function installHooks() {
  globalThis.negoAvantagesHebdo = c => avantagesHebdo(c);
  globalThis.negoAvantagesJoueur = p => joueur(p);
  globalThis.negoDemandeAnnoncee = p => { try { return annonce(p.id); } catch { return null; } };
  globalThis.negoDemandeLibre = p => { try { return annonceLibre(p); } catch { return null; } };
  globalThis.negoDemandeRecrue = (p, clubId) => { try { return annonceRecrue(p, clubId); } catch { return null; } };
  globalThis.negoDemandeJoueur = id => { try { return annonceJoueur(id); } catch { return null; } };
  if (installe) return true; installe = true;
  if (typeof recordDevelopmentMatch === 'function') {
   const avant = recordDevelopmentMatch;
   recordDevelopmentMatch = function(l) { const premier = !!l && !l.developmentRecorded, r = avant.apply(this, arguments); if (premier && l.developmentRecorded && l?.worldContext?.competitionId!=='amical') primesMatch(l); return r; };
   Object.assign(recordDevelopmentMatch, avant);
  }
  if (typeof trainWeek === 'function') {
   const avant = trainWeek;
   trainWeek = function() { const deja = typeof S !== 'undefined' && S ? !!S.trained : true; const r = avant.apply(this, arguments); if (!deja && S?.trained && S.negoDonnant) { appliquerAttente(S); primesSelection(S); } return r; };
   Object.assign(trainWeek, avant);
  }
  if (typeof advanceSeason === 'function') {
   const avant = advanceSeason;
   const enveloppe = function() {
    const s = vm(), saison = s?.season, concerne = !!s?.negoDonnant;
    if (concerne) { appliquerAttente(s); avantSaison(s); }
    const r = avant.apply(this, arguments);
    if (concerne && vm() === s && s.season === saison + 1) apresSaison(s);
    return r;
   };
   Object.assign(enveloppe, avant); advanceSeason = enveloppe;
  }
  return true;
 }
 return { project, validate, execute, installHooks, observe: () => appliquerAttente(), etat, primeHebdo, matchsAttendus, valeur, requis, marge, profil, jetons, appliquer, avantagesHebdo, avantSaison, apresSaison, primesSelection, primesMatch, joueur, descend, relegable, selectionnable };
}

const pur = factory();
module.exports = { files, commands, factory, prelude, REGLAGES };
void pur;
