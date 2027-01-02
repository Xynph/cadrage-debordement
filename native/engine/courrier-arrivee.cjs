'use strict';
// Arrivée dans un club (décision de Léo du 01/01/2027) : treize lettres qui
// présentent le club au manager, à la nouvelle carrière et à chaque changement de club. Elles s'AJOUTENT au courrier du jour :
// aucune autre lettre n'est retirée, changée ni décalée (identifiants à part, hors des plafonds de club-mail.cjs).
//
//  - Calendrier (courrier-arrivee.json) : version longue avant le championnat, courte une fois commencé. Deux lettres d'arrivée
//    au plus par jour. Celles du jour de l'arrivée (président, Gabi) partent toujours ce jour-là ; les suivantes, jamais la veille ni le
//    jour d'un match du club (amicaux compris) : elles attendent le lendemain.
//  - Chaque lettre porte `arrivee`, photographie figée à l'envoi (faits lus dans la carrière, inconnu = null ; jamais un niveau ni
//    un potentiel) et le même message en texte. Tournures choisies par empreinte : aucun tirage dans le hasard de la carrière.
//  - Promesse au président : une seule réponse à donner. Tenue +2, rompue −2, rien sans réponse ; jugée trente jours après le choix
//    (ou le lendemain du premier match s'il n'y en a pas eu). Changer de club l'efface. « Ne rien promettre » (`rien`) : aucun effet, aucun
//    bilan ; c'est toujours la réponse de Gabi, qui ne promet jamais à la place du manager.
//
// Marque de journal `arriveeClub` (toutes les commandes sauf set_tactics) : sans elle (nativeAncienArriveeClub), rien n'est écrit.
// Une carrière commencée avant ne reçoit donc rien avant son prochain changement de club.
// État : S.arriveeClub = {version:1, club, saison, jour (AAAA-MM-JJ, null jusqu'au premier relevé), mode:'longue'|'courte'|null,
//  retour:bool, vu (dernier jour traité)|null, seq (numéro des lettres, toutes arrivées), envoyes:{type:jour|''} ('' : rien à dire),
//  promesse:null|{mail, jour, options:[id], choix|null, fin:null|'tenue'|'rompue'|'sans_reponse'|'sans_promesse', et après le choix : le, saison,
//   echeance, joueurs:[id], faits:[id], reperes:{id:clé}, centre:[id], dejaJoues:[rencontre], perdu, jeune, match, avant},
//  clubs:{id:{saison, places, installations}} (clubs quittés, pour dire ce qui a changé au retour), calendrier?:2 (arrivée avec voixPredecesseur)}.
const DATA = require('./courrier-arrivee.json');
const files = Object.freeze([]), commands = Object.freeze([]);
// Histoire des clubs d'avant la carrière, sans la présentation : fondation, dernier résultat de 2025-26, titres.
const HISTOIRE = Object.fromEntries(Object.entries(require('./club-history.json')).map(([id, h]) => [id, {
  fonde: Number.isSafeInteger(h?.founded) ? h.founded : null,
  titres: (h?.results || []).reduce((n, r) => n + (Number.isSafeInteger(r.titles) && r.titles > 0 ? r.titles : 0), 0),
  dernier: Math.max(0, ...(h?.results || []).filter(r => r.titles > 0 && Number.isSafeInteger(r.year)).map(r => r.year)) || null,
  passee: (r => r ? { ligue: r.competition, rang: Number.isSafeInteger(r.rank) ? r.rank : r.titles > 0 ? 1 : null, titre: r.titles > 0 } : null)((h?.results || [])
    .filter(r => r.year === 2026 && !['champions', 'challenge'].includes(r.competition) && (r.rank > 0 || r.titles > 0))[0]),
}]));
const LEGENDES = Object.fromEntries(Object.entries(require('./records-historiques.json').clubs || {}).map(([id, c]) => [id,
  (c?.legendes || []).filter(l => l?.nom).map(l => ({ id: l.id ?? null, nom: l.nom, poste: l.poste ?? null, de: l.de ?? null, a: l.a ?? null, matchs: Number.isSafeInteger(l.matchs) ? l.matchs : null }))])
  .filter(([, l]) => l.length));
const prelude = 'const nativeArriveeData=JSON.parse(' + JSON.stringify(JSON.stringify({ ...DATA, histoire: HISTOIRE, legendes: LEGENDES })) + ');';

function factory() {
  const D = typeof nativeArriveeData !== 'undefined' ? nativeArriveeData : null, PR = D?.promesse, EFFET = PR?.effet ?? 2;
  const obj = x => !!x && typeof x === 'object' && !Array.isArray(x), arr = x => Array.isArray(x) ? x : [];
  const int = (x, a, b) => Number.isSafeInteger(x) && x >= a && x <= b;
  const date = x => typeof x === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(x);
  const texte = (x, max = 180) => typeof x === 'string' && x.length <= max;
  const check = (ok, m) => { if (!ok) throw Error('Arrivée au club : ' + m + '.'); };
  const borne = (n, a, b) => Math.max(a, Math.min(b, n));
  const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
  const ecart = (a, b) => Math.round((Date.parse(b + 'T00:00:00Z') - Date.parse(a + 'T00:00:00Z')) / 86400000);
  const hash = t => { let h = 2166136261; for (const c of String(t)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619) >>> 0; } return h >>> 0; };
  const sur = (f, repli = null) => { try { return f() ?? repli; } catch (e) { return repli; } };
  const nombre = n => Math.round(n).toLocaleString('fr-FR').replace(/[\u202f\u00a0]/g, ' ');
  const ordinal = n => n + (n === 1 ? 'er' : 'e'), pluriel = (n, mot) => n + ' ' + mot + (n > 1 ? 's' : '');
  const jourMois = iso => iso.slice(8, 10) + '/' + iso.slice(5, 7);
  const annee = saison => 2026 + saison;
  const propre = nom => String(nom || '').split(' ').map(m => m.length > 1 && m === m.toUpperCase() ? m.split('-').map(x => x[0] + x.slice(1).toLowerCase()).join('-') : m).join(' ');
  const famille = nom => { const m = String(nom || '').split(' '); return propre(m.length > 1 ? m.slice(1).join(' ') : m[0]); };
  const majuscule = t => t ? t[0].toUpperCase() + t.slice(1) : t;
  const domaine = k => nativeSystems.domain(k);
  const etat = () => typeof S === 'undefined' ? null : S;
  const actif = () => globalThis.nativeAncienArriveeClub !== true;
  const monde = s => typeof CDWorldCareer !== 'undefined' && CDWorldCareer.active(s) && s.worldMode?.day !== undefined;
  const aUnClub = s => s.national?.role?.club !== false;
  // Jour vu par le manager : en avant-saison, celui de l'avant-saison (le monde est déjà à l'ouverture du calendrier).
  const jourVu = s => sur(() => (typeof CDPreseason !== 'undefined' ? CDPreseason.pending(s)?.today : null) || CDWorldCareer.calendarToday(s));
  const club = s => s.clubs[s.club];
  const nomClub = (s, id) => s.clubs?.[id]?.name || '';

  // ------------------------------------------------------------------ arrivée
  function arriver(s) {
    if (!actif() || !monde(s)) return false;
    const avant = obj(s.arriveeClub) ? s.arriveeClub : null;
    // Un sélectionneur sans club au départ n'a jamais dirigé le club de fond de sa carrière : ce n'est pas un retour.
    const jamais = s.national?.role?.history?.[0]?.club === false, retour = arr(s.managerMobility?.history).some((h, i) => h.fromClub === s.club && (i > 0 || !jamais));
    s.arriveeClub = { version: 1, club: s.club, saison: s.season, jour: null, mode: null, retour, vu: null, seq: avant?.seq ?? 0, envoyes: {}, promesse: null, clubs: avant?.clubs ?? {} };
    // Arrivée vécue avec la marque `voixPredecesseur` : la lettre du prédécesseur vient le jour même (calendrierVoix).
    if (globalThis.nativeAncienVoixPredecesseur !== true) s.arriveeClub.calendrier = 2;
    return true;
  }
  const installations = s => sur(() => domaine('clubStrategy').project().finance.facility.level);
  const places = s => sur(() => domaine('clubStrategy').project().fans.capacity);
  function installHooks() {
    if (typeof managerMobilityOnSeasonStart !== 'function' || managerMobilityOnSeasonStart.__arriveeClub) return true;
    const prior = managerMobilityOnSeasonStart, wrapped = function () {
      const s = etat(), ancien = s?.club, note = s && actif() && s.managerMobility?.pending && (aUnClub(s) || s.arriveeClub?.club === ancien) && s.managerMobility.pending.toClub !== ancien
        ? { saison: s.season, places: places(s), installations: installations(s) } : null;
      const pris = prior.apply(this, arguments);
      // Vrai : un poste vient d'être pris (autre club, ou le club de fond d'un sélectionneur qui n'en dirigeait aucun).
      if (pris === true && s === etat() && arriver(s) && note && s.club !== ancien) s.arriveeClub.clubs[ancien] = note;
      return pris;
    };
    Object.assign(wrapped, prior); wrapped.__arriveeClub = true; managerMobilityOnSeasonStart = wrapped;
    return true;
  }

  // ------------------------------------------------------------------ textes
  function accorder(t) { return t.replace(/\[([^|\]]*)\|([^\]]*)\]/g, (_, m, f) => accordManager(m, f)); }
  // Tournure : empreinte du club, du jour d'arrivée et de la lettre, parmi celles dont toutes les variables sont connues et qui tiennent.
  function choisir(liste, vars, graine, max = D.mot) {
    const pretes = arr(liste).filter(t => [...t.matchAll(/\{([^}]+)\}/g)].every(([, k]) => vars[k] !== null && vars[k] !== undefined && vars[k] !== ''))
      .map(t => accorder(t).replace(/\{([^}]+)\}/g, (_, k) => String(vars[k]))).filter(t => t.length <= max);
    return pretes.length ? pretes[hash(graine) % pretes.length] : '';
  }
  const graine = (s, cle) => [s.careerVariation?.seed ?? 0, s.club, s.arriveeClub?.jour, cle].join('|');
  // Ligne de journal sans la marque `voixCourrier` : textes d'avant (D.avant), au mot près.
  const ancien = () => globalThis.nativeAncienVoixCourrier === true, sujetsDe = cle => (ancien() ? D.avant.sujets[cle] : null) ?? D.sujets[cle];
  // Marque `debutCoherent` (02/01/2027) : l'objectif dit comme partout (« top 12 », « le titre »), pas de « 1 premiers », et
  // la promesse ne nomme personne parti en tournée ou en sélection. Sans elle, les lettres d'avant, au mot près.
  const coherent = () => globalThis.nativeAncienDebutCoherent !== true;
  const objectifDit = n => n === 1 ? 'le titre' : n >= 14 ? n + 'e ou mieux' : 'le top ' + n;
  const attenteSupporters = label => {
    const n = parseInt(label.replace(/\D/g, ''), 10);
    if (label !== 'Classement ≤ ' + n) return label;
    if (!coherent()) return 'Finir dans les ' + n + ' premiers';
    return n === 1 ? 'Finir premier' : n >= 14 ? 'Finir ' + n + 'e ou mieux' : 'Finir dans le top ' + n;
  };
  function auLoin(s, jour) {
    if (!coherent()) return new Set();
    const tournee = sur(() => CDReprise.absentees(s).map(p => p.id), []);
    const appeles = arr(s.national?.career?.callups).filter(c => (!c.from || c.from <= jour) && c.through >= jour).flatMap(c => arr(c.playerIds));
    return new Set([...tournee, ...appeles]);
  }
  const accroches = retour => (ancien() ? D.avant : D)[retour ? 'accroches_retour' : 'accroches'];
  // Le président parle selon son tempérament : ses six tournures vont deux par deux (jovial, ambitieux, bourru).
  const DU_PRESIDENT = ['arrivee_club', 'arrivee_promesse', 'sans_promesse', 'arrivee_bilan'];
  const ton = s => { const i = ['jovial', 'ambitieux'].indexOf(conseil(s).find(p => p.key === 'pres')?.temper); return i < 0 ? 2 : i; };
  function mot(s, type, situation, vars = {}) {
    const T = (ancien() ? D.avant.textes[type] : null) ?? D.textes[type], liste = T?.[situation] ?? T?.ordinaire, g = graine(s, type + ':' + situation);
    const siens = !ancien() && DU_PRESIDENT.includes(type) ? choisir(arr(liste).filter((_, i) => Math.floor(i / 2) === ton(s)), vars, g) : '';
    return siens || choisir(liste, vars, g);
  }

  // Lettre du prédécesseur (02/01/2027, marque `voixPredecesseur`) : une voix par carrière et par club, puis une de ses lettres ENTIÈRES
  // (celle du retour si l'on revient), signée par la voix ; choix par empreinte, aucun tirage. Sans joueur ou sans match : le repli du paragraphe.
  const JOURS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi'], MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  const dateEntiere = iso => { const d = new Date(iso + 'T00:00:00Z'); return JOURS[d.getUTCDay()] + ' ' + (d.getUTCDate() === 1 ? '1er' : d.getUTCDate()) + ' ' + MOIS[d.getUTCMonth()]; };
  function composer(cle, { retour = false, club = null, nom = null, adv = null, date = null }) {
    const noms = Object.keys(D.lettre.voix), voix = noms[hash(cle('voix')) % noms.length], v = D.lettre.voix[voix];
    const rang = retour ? null : hash(cle('lettre')) % v.lettres.length, vars = { club, nom, adv, date: date ? dateEntiere(date) : null }, existe = { joueur: !!vars.nom, match: !!(vars.adv && vars.date) };
    const blocs = (retour ? v.retour : v.lettres[rang]).blocs.map(b => accorder(typeof b === 'string' ? b : existe[b.selon] ? b.texte : b.repli).replace(/\{([a-z]+)\}/g, (_, k) => String(vars[k])));
    return { voix, rang, blocs, signature: v.signature };
  }

  // Situation d'où part chaque tournure qui juge : seuils en un seul endroit, lus sur les vrais chiffres.
  const ASSEZ_JOUE = 3; // un classement ne se juge pas avant trois matchs
  const SITUATIONS = {
    classement: (rang, clubs, joues) => rang === null || !joues ? 'avant' : joues < ASSEZ_JOUE ? 'debut' : rang <= clubs / 3 ? 'haut' : rang > clubs * 2 / 3 ? 'bas' : 'milieu',
    vestiaire: ({ retour = false, tristes, moral, defaites, victoires, commence }) => retour ? 'retour' : tristes >= 3 || moral < 50 ? 'tendu' : defaites >= 2 ? 'defaites' : moral >= 80 || victoires >= 2 && moral >= 65 ? 'bien' : commence ? 'normal' : 'avant',
    accueil: (humeur, retour = false) => retour ? 'retour' : humeur === null ? 'tiede' : humeur >= 65 ? 'chaude' : humeur < 45 ? 'froide' : 'tiede',
    sante: (blesses, condition) => blesses >= 6 ? 'infirmerie' : condition < 75 ? 'fatigue' : blesses <= 3 && condition >= 85 ? 'bien' : 'moyen',
    contrats: (etiquette, fins) => etiquette === 'fragile' ? 'caisse' : fins >= 8 ? 'fins' : fins >= 4 ? 'quelques' : 'calme',
    centre: ages => ages.some(a => a >= 18) ? 'prets' : 'jeunes',
    effectif: moyenne => moyenne <= 1 / 3 ? 'fort' : moyenne > 2 / 3 ? 'faible' : 'moyen',
    ligne: (rang, clubs) => rang > clubs / 2 ? 'faible' : 'solide',
  };

  // ------------------------------------------------------------------ faits
  const niveau = p => sur(() => CDNiveauCalcule.niveauJoueur(p).niveau, Number(p.rating) || 0);
  const fiche = (p, suite = {}) => ({ joueur: p.id, nom: String(p.name || ''), poste: String(p.pos || ''), age: Number(p.age) || null, ...suite });
  const conseil = s => sur(() => nativeClubDirections.boardPeople(s.club), []);
  const siege = (s, cle) => { const p = conseil(s).find(x => x.key === cle); return p ? { id: p.id, nom: p.name } : null; };
  const LIGNES = [['Piliers', /^Pilier/, 2], ['Talonneur', /^Talonneur/, 1], ['Deuxième ligne', /^Deuxième/, 2], ['Troisième ligne', /^(Troisième|Numéro)/, 3],
    ['Mêlée', /^Demi de m/, 1], ['Ouverture', /ouverture$/, 1], ['Centres', /^Centre/, 2], ['Trois du fond', /^(Ailier|Arrière)/, 3]];
  const LES = { 'Piliers': 'les piliers', 'Talonneur': 'le talonneur', 'Deuxième ligne': 'la deuxième ligne', 'Troisième ligne': 'la troisième ligne', 'Mêlée': 'le demi de mêlée',
    'Ouverture': 'l’ouverture', 'Centres': 'les centres', 'Trois du fond': 'les ailiers et l’arrière' };
  function faits(s, jour) {
    const F = domaine('clubMail').faits(s, CDWorldCareer.calendarToday(s)), ligue = CDWorldCareer.leagueId(s);
    const rows = F.rows(), i = rows.findIndex(r => r.clubId === s.club), commence = i >= 0 && rows[i].played > 0;
    const membres = arr(s.worldMode.leagues?.[ligue]?.members);
    const staff = sur(() => domaine('staffCareer').project().teams.find(t => t.id === s.club).members, []);
    const strat = sur(() => domaine('clubStrategy').project(), {}), sante = sur(() => santeFiche(s.club));
    const F2 = { s, jour, F, ligue, rows, commence, rang: commence ? i + 1 : null, joues: commence ? rows[i].played : 0, points: commence ? rows[i].points : null, clubs: membres.length || rows.length, membres, staff, strat, sante, captain: domaine('clubMail').capitaine(F) };
    F2.parNiveau = club(s).players.map(p => [niveau(p), p]).sort((a, b) => b[0] - a[0] || (a[1].id < b[1].id ? -1 : 1)).map(x => x[1]);
    F2.lignes = null;
    return F2;
  }
  // Rang de chaque ligne dans le championnat : moyenne des un à trois meilleurs du poste dans chaque club.
  function lignes(x) {
    if (x.lignes) return x.lignes;
    const force = (c, re, n) => arr(c?.players).filter(p => re.test(p.pos)).map(p => p.rating).sort((a, b) => b - a).slice(0, n).reduce((a, b) => a + b, 0) / n;
    return x.lignes = LIGNES.map(([nom, re, n]) => { const notre = force(club(x.s), re, n); return { nom, rang: 1 + x.membres.filter(c => force(x.s.clubs[c], re, n) > notre).length, clubs: x.clubs }; });
  }
  const triLignes = x => lignes(x).map((l, i) => [l, i]).sort((a, b) => a[0].rang - b[0].rang || a[1] - b[1]).map(l => l[0]);
  function xvType(s, x) {
    const pris = new Set(), xv = Array(15).fill(null), valides = x.parNiveau.filter(p => !(p.injury > 0));
    // Postes où l'on a le moins de monde d'abord, puis les autres ; un poste sans spécialiste prend le meilleur restant de la famille d'avants ou de trois-quarts.
    for (const slot of [8, 9, 1, 0, 2, 14, 7, 3, 4, 5, 6, 11, 12, 10, 13]) { const p = valides.find(q => !pris.has(q.id) && naturalSlot(q, slot)); if (p) { pris.add(p.id); xv[slot] = p; } }
    for (let slot = 0; slot < 15; slot++) if (!xv[slot]) { const p = valides.find(q => !pris.has(q.id) && (q.fam <= 4) === (slot < 8)) ?? valides.find(q => !pris.has(q.id)); if (p) { pris.add(p.id); xv[slot] = p; } }
    return xv.map((p, i) => p ? { numero: i + 1, ...fiche(p) } : null).filter(Boolean);
  }
  const finContrat = (s, p) => p.contractEnd === null || p.contractEnd === undefined ? null : annee(p.contractEnd);
  const enFin = (s, p) => Number.isFinite(p.contractEnd) && p.contractEnd <= s.season;
  const personne = m => m ? { id: m.id, name: m.name, age: m.age ?? null, appearanceId: m.appearanceId ?? null } : null;
  const role = (x, ...motifs) => { for (const re of motifs) { const m = x.staff.find(p => re.test(String(p.roleLabel || '').normalize('NFD').replace(/[\u0300-\u036f]/g, ''))); if (m) return m; } return null; };
  const intendant = x => role(x, /intendant/i, /team manager/i);
  const ETAGE = { elite: 0, accession: 1, nationale: 2, prem: 0, champ: 1, 'jlo-d1': 0, 'jlo-d2': 1 };
  const histoire = s => s.clubCree?.clubId === s.club ? null : D.histoire[s.club] ?? null;
  // Saison d'avant : relevé annuel du monde, ou 2025-26 pour une première saison ; null si rien n'est connu.
  function passee(s) {
    const y = arr(s.worldMode.yearbook).find(z => z.season === s.season - 1);
    if (y) for (const [ligue, t] of Object.entries(y.standings || {})) { const i = arr(t).indexOf(s.club); if (i >= 0) return { ligue, rang: i + 1, clubs: t.length, titre: y.champions?.[ligue] === s.club }; }
    const h = s.season === 1 ? histoire(s)?.passee : null;
    return h ? { ligue: h.ligue, rang: h.rang, clubs: null, titre: h.titre } : null;
  }
  function mouvement(x) {
    const p = passee(x.s), a = ETAGE[p?.ligue], b = ETAGE[x.ligue];
    return a === undefined || b === undefined || a === b ? null : a < b ? 'relegue' : 'promu';
  }
  function situation(x) {
    const e = x.sante?.etiquette;
    if (x.s.arriveeClub.retour) return 'retour';
    const m = mouvement(x); if (m) return m;
    if (e === 'fragile' || (club(x.s).cash ?? 0) < 0) return 'dette';
    if (e === 'riche' || e === 'saine' && x.sante?.proprietaire?.type === 'mecene') return 'riche';
    return basDeTableau(x) ? 'bas' : 'ordinaire';
  }
  const classement = x => SITUATIONS.classement(x.rang, x.clubs, x.joues), basDeTableau = x => classement(x) === 'bas';
  function palmares(s) {
    const h = histoire(s), y = new Map([...arr(s.worldMode.annualResults), ...arr(s.worldMode.yearbook)].map(z => [z.season, z]));
    let n = h?.titres ?? 0, dernier = h?.dernier ?? null;
    for (const z of y.values()) { const k = Object.values(z.champions || {}).filter(c => c === s.club).length + Object.values(z.europe || {}).filter(c => c?.champion === s.club).length; if (k) { n += k; dernier = Math.max(dernier ?? 0, annee(z.season)); } }
    return n ? { texte: pluriel(n, 'titre'), detail: dernier ? 'Le dernier en ' + dernier : null } : { texte: 'À écrire', detail: 'Aucun titre pour l’instant' };
  }
  const ville = s => sur(() => CDWorldCareer.edition(s).registry.clubs[s.club].city) || sur(() => { const p = domaine('enfantsPays').project(); return p.bassins.find(b => b.id === p.bassin).nom; });
  const stade = x => ({ nom: String(club(x.s).stadium || '') || null, places: x.strat.fans?.capacity ?? null });
  const centre = s => arr(s.development?.academy);
  // Jeunes du centre à suivre, du plus avancé au moins avancé ; `jouables` : en âge d'être appelés avec les pros et en état.
  function pepites(s, jouables = false) {
    const l = centre(s).slice().sort((a, b) => b.rating - a.rating || (a.id < b.id ? -1 : 1));
    if (jouables) return l.filter(p => p.age >= 18 && !(p.injury > 0));
    // Ceux que le centre vient de nommer dans ses nouvelles passent après les autres.
    const dits = arr(s.news).slice(0, 20).join(' '), neufs = l.slice(0, 8).filter(p => !dits.includes(p.name));
    return neufs.length >= 3 ? neufs : l;
  }
  function cadres(x) {
    const r = sur(() => domaine('relationships').project(), null), rang = h => arr(r?.players).filter(p => p.discussion?.hierarchie === h).sort((a, b) => (b.personality?.leadership ?? 0) - (a.personality?.leadership ?? 0) || (a.id < b.id ? -1 : 1)).map(p => p.id);
    const par = new Map(club(x.s).players.map(p => [p.id, p])), l = [...new Set([...rang('relais'), ...rang('cadre')])].map(id => par.get(id)).filter(Boolean);
    return { liste: l.length >= 3 ? l : [...new Set([...l, ...x.parNiveau.slice().sort((a, b) => (b.attributesV2?.leadership ?? 0) - (a.attributesV2?.leadership ?? 0) || (a.id < b.id ? -1 : 1))])].slice(0, 5), relations: r };
  }
  const classementCourt = x => x.rang === null ? '' : ordinal(x.rang) + ' sur ' + x.clubs;
  const place = x => x.rang === null ? null : ordinal(x.rang);
  const phrase = l => l.filter(Boolean).join(' ');

  // Lettre d'avant les voix (trois conseils), gardée pour le rejeu des lignes sans `voixPredecesseur`.
  function conseilsAvant(x, chef) {
    const { s } = x, conseils = [];
    if (chef) conseils.push({ genre: 'joueur', ...fiche(chef), texte: mot(s, 'conseil_joueur', 'leader', { nom: propre(chef.name) }) });
    const avenir = x.F.own.filter(f => f.date > x.jour && !f.neutral).slice(0, 12), adv = f => f.homeId === s.club ? f.awayId : f.homeId;
    const m = avenir.find(f => x.F.derby(adv(f))) ?? avenir[1] ?? avenir[0];
    if (m) conseils.push({ genre: 'match', club: adv(m), nom: nomClub(s, adv(m)), date: m.date, domicile: m.homeId === s.club, derby: !!x.F.derby(adv(m)),
      texte: mot(s, 'conseil_match', x.F.derby(adv(m)) ? 'derby' : m.homeId === s.club ? 'domicile' : 'exterieur', { adv: nomClub(s, adv(m)) }) });
    // Une autre ligne que celle de Gabi.
    const l = triLignes(x).at(-2);
    if (l) conseils.push({ genre: 'ligne', nom: l.nom, rang: l.rang, clubs: l.clubs, texte: mot(s, 'conseil_ligne', SITUATIONS.ligne(l.rang, l.clubs), { ligne: LES[l.nom] }) });
    return conseils.length ? { de: 'Lettre non signée', arrivee: { auteur: null, mot: mot(s, 'arrivee_predecesseur', 'ordinaire'), conseils }, faits: conseils.map(c => '— ' + c.texte).join(' ') } : null;
  }

  // ------------------------------------------------------------------ les lettres : {de, arrivee, faits, joueur?, sujet?} ou null (rien à dire)
  const LETTRES = {
    arrivee_club(x) {
      const { s } = x, pres = siege(s, 'pres'), sit = situation(x), cap = sur(() => domaine('capPresident').project()), obj_ = arr(x.strat.board?.objectives).find(o => o.type === 'rank')?.target ?? null;
      const bt = sur(() => budgetTransfertsVue()), h = histoire(s), P = palmares(s), st = stade(x), caisse = Math.round(club(s).cash);
      const a = { accroche: choisir(accroches(s.arriveeClub.retour), {}, graine(s, 'accroche')), stade: st, fonde: h?.fonde ?? null, president: pres, mot: mot(s, 'arrivee_club', sit, { rang: place(x) }), rang: x.rang, clubs: x.clubs,
        objectif: Number.isInteger(obj_) ? { rang: obj_ } : null, cap: cap?.court ? { court: cap.court, annee: cap.annee } : null, palmares: P,
        supporters: Number.isFinite(x.strat.fans?.subscribers) ? { abonnes: x.strat.fans.subscribers, detail: Number.isFinite(x.strat.fans.expectedAttendance) ? nombre(x.strat.fans.expectedAttendance) + ' attendus par match' : null } : null,
        // Comme le Bureau : ce qui peut vraiment être dépensé ; le vote plus haut est dit quand la caisse le retient.
        transferts: Number.isFinite(bt?.reste) ? coherent() ? bt.disponible : bt.reste : null,
        ...(coherent() && bt?.reste > bt?.disponible ? { transfertsVotes: bt.reste } : {}), proprietaire: x.sante?.proprietaire?.libelle ?? null, sante: x.sante?.etiquette ? { etiquette: x.sante.etiquette, libelle: x.sante.libelle, caisse } : null, situation: sit };
      return { de: pres?.nom ?? 'Le président', arrivee: a, sujet: s.arriveeClub.retour ? 'arrivee_club_retour' : 'arrivee_club', faits: phrase([
        st.nom ? st.nom + (st.places ? ', ' + nombre(st.places) + ' places' : '') + '.' : '', P.detail && P.texte !== 'À écrire' ? P.texte + ', ' + P.detail[0].toLowerCase() + P.detail.slice(1) + '.' : '',
        a.objectif ? 'Objectif de la saison : ' + (coherent() ? objectifDit(obj_) : obj_ === 1 ? 'la première place' : 'les ' + obj_ + ' premières places') + '.' : '', a.cap ? 'Mon cap : ' + a.cap.court[0].toLowerCase() + a.cap.court.slice(1) + ', en ' + a.cap.annee + '.' : '',
        a.transferts === null ? '' : a.transfertsVotes ? 'Pour les transferts, ' + nombre(a.transfertsVotes) + ' € sont votés, mais la caisse n’en permet que ' + nombre(a.transferts) + ' pour l’instant.' : 'Pour les transferts, il reste ' + nombre(a.transferts) + ' €.']) };
    },
    arrivee_effectif(x) {
      const { s } = x, tri = triLignes(x), fort = tri[0], faible = tri.at(-1), moyenne = tri.reduce((n, l) => n + l.rang, 0) / tri.length / x.clubs;
      const patron = x.parNiveau[0], jeune = x.parNiveau.find(p => p.age <= 21 && p !== patron) ?? null; if (!patron) return null;
      const fin = p => finContrat(s, p) ? 'Contrat : juin ' + finContrat(s, p) : null;
      const a = { mot: mot(s, 'arrivee_effectif', SITUATIONS.effectif(moyenne), { fort: LES[fort.nom], Fort: majuscule(LES[fort.nom]), faible: LES[faible.nom], nom: propre(patron.name) }), lignes: lignes(x), xv: xvType(s, x),
        noms: [{ titre: 'Le patron', ...fiche(patron), detail: fin(patron) }, jeune ? { titre: 'Le jeune à suivre', ...fiche(jeune), detail: fin(jeune) } : null,
          { titre: 'À renforcer', joueur: null, nom: faible.nom, poste: null, age: null, detail: ordinal(faible.rang) + ' sur ' + faible.clubs + '. C’est là qu’un renfort change tout.' }].filter(Boolean) };
      return { de: 'Gabi, ton adjoint', arrivee: a, faits: phrase(['Nos lignes, comparées aux autres : ' + lignes(x).map(l => l.nom.toLowerCase() + ' ' + ordinal(l.rang)).join(', ') + '.', 'Le patron : ' + propre(patron.name) + '.', jeune ? 'Le jeune à suivre : ' + propre(jeune.name) + '.' : '']) };
    },
    arrivee_vestiaire(x) {
      const { s } = x, cap = x.captain, { liste, relations: r } = cadres(x); if (!cap) return null;
      const info = p => fiche(p, enFin(s, p) ? { detail: 'contrat : juin', alerte: true } : { detail: p.age + ' ans', alerte: false });
      const C = liste.slice(0, 5), ids = new Set(C.map(p => p.id)), R = x.parNiveau.filter(p => p.age <= 23).slice(0, 8).filter(p => !ids.has(p.id)).slice(0, 5);
      const tristes = club(s).players.filter(p => Number.isFinite(p.satisfaction?.score) && p.satisfaction.score < 40).length, fins = C.filter(p => enFin(s, p)).length, moral = Math.round(s.morale ?? 70);
      const sit = SITUATIONS.vestiaire({ retour: s.arriveeClub.retour, tristes, moral, defaites: x.F.streak('D'), victoires: x.F.streak('V'), commence: x.commence });
      const cause = r?.moraleCause?.texte ?? sur(() => domaine('moralVestiaire').cause()?.texte);
      const a = { capitaine: cap.id, capitaineFiche: fiche(cap), mot: mot(s, 'arrivee_vestiaire', sit), cadres: C.map(info), relais: R.map(info), moral, moralCause: cause ?? null, mecontents: tristes,
        mecontentsDetail: tristes ? 'À recevoir vite' : 'Personne ne se plaint', cadresFin: fins, cadresFinDetail: fins ? 'À voir avant juin' : 'Rien ne presse' };
      return { de: propre(cap.name) + ', capitaine', joueur: cap.id, arrivee: a, faits: phrase(['Les cadres : ' + C.map(p => propre(p.name)).join(', ') + '.', R.length ? 'Ceux qui poussent : ' + R.map(p => propre(p.name)).join(', ') + '.' : '', 'Moral du groupe : ' + moral + ' sur 100.', tristes ? pluriel(tristes, 'joueur') + (tristes > 1 ? ' ne sont pas contents.' : ' n’est pas content.') : '']) };
    },
    arrivee_accueil(x) {
      const { s } = x, f = x.strat.fans, att = arr(f?.supporters?.expectations).filter(e => e.importance >= 2).slice(0, 3).map(e => attenteSupporters(e.label));
      if (!att.length) return null;
      const h = Number.isFinite(f.humeur) ? Math.round(f.humeur) : null, a = { humeur: h, attentes: att, abonnes: f.subscribers ?? null, reputation: sur(() => domaine('reputationManager').project().mot), journal: null,
        mot: mot(s, 'arrivee_accueil', SITUATIONS.accueil(h, s.arriveeClub.retour)) };
      return { de: 'Service de presse', arrivee: a, faits: phrase(['Ce qu’ils attendent : ' + att.map(t => t[0].toLowerCase() + t.slice(1)).join(' ; ') + '.', a.abonnes ? nombre(a.abonnes) + ' abonnés.' : '', a.reputation ? 'Ta réputation : ' + a.reputation.toLowerCase() + '.' : '']) };
    },
    arrivee_promesse(x) {
      const { s } = x, pres = siege(s, 'pres'), options = optionsPromesse(x), faute = options.length < 2; if (!pres || faute) return null;
      return { de: pres.nom, attente: true, arrivee: { president: pres, mot: mot(s, 'arrivee_promesse', s.arriveeClub.retour ? 'retour' : basDeTableau(x) ? 'bas' : 'ordinaire'), jours: PR.jours, options },
        faits: 'Je te laisse choisir. On en reparle dans trente jours. Sans réponse d’ici une semaine, on n’en parle plus.' };
    },
    arrivee_predecesseur(x) {
      const { s } = x, dits = new Set([x.parNiveau[0]?.id, x.parNiveau.find(p => p.age <= 21 && p !== x.parNiveau[0])?.id, x.captain?.id]);
      const chef = cadres(x).liste.find(p => !dits.has(p.id)) ?? cadres(x).liste[0];
      // Une ligne de journal d'avant les voix (`voixPredecesseur` absente) se rejoue avec les trois conseils, au mot près.
      if (globalThis.nativeAncienVoixPredecesseur === true) return conseilsAvant(x, chef);
      // Club créé par le joueur et fondé cette saison : il n'y a jamais eu d'ancien coach, donc pas de lettre.
      if (s.clubCree?.clubId === s.club && s.clubCree.annee >= annee(s.season) - 1) return null;
      const adv = f => f.homeId === s.club ? f.awayId : f.homeId, m = aDomicile(x), nomAdv = m ? nomClub(s, adv(m)) : '';
      const t = composer(k => k === 'voix' ? [s.careerVariation?.seed ?? 0, s.club, 'voix'].join('|') : graine(s, 'predecesseur:' + k),
        { retour: s.arriveeClub.retour, club: nomClub(s, s.club), nom: chef ? propre(chef.name) : null, adv: nomAdv || null, date: m?.date ?? null });
      return { de: 'L’ancien coach', sujet: 'arrivee_predecesseur_voix',
        arrivee: { voix: t.voix, auteur: t.signature, ici: nomClub(s, s.club), mot: t.blocs[0], blocs: t.blocs, joueur: chef ? fiche(chef) : null, match: nomAdv ? { club: adv(m), nom: nomAdv, date: m.date } : null, stade: stade(x) },
        faits: [...t.blocs.slice(1), '— ' + t.signature].join(' ') };
    },
    arrivee_visite(x) {
      const { s } = x, g = intendant(x), st = stade(x), blesses = club(s).players.filter(p => p.injury > 0).length, niv = x.strat.finance?.facility?.level ?? null, form = role(x, /responsable de la formation/i);
      const avant = s.arriveeClub.retour ? s.arriveeClub.clubs[s.club] : null, change = avant ? [Number.isFinite(avant.installations) && niv !== null && niv !== avant.installations ? 'installations au niveau ' + niv + ' (elles étaient au niveau ' + avant.installations + ')' : '',
        Number.isFinite(avant.places) && st.places && st.places !== avant.places ? 'stade à ' + nombre(st.places) + ' places (' + nombre(avant.places) + ' à ton départ)' : ''].filter(Boolean).join(', ') || 'rien de neuf côté murs' : null;
      const a = { stade: st, ville: ville(s), installations: niv, blesses, jeunes: centre(s).length, responsableCentre: personne(form), guide: personne(g), changement: change,
        mot: mot(s, 'arrivee_visite', s.arriveeClub.retour ? 'retour' : st.places >= 15000 ? 'grand' : st.places && st.places < 6000 ? 'petit' : 'ordinaire', { places: st.places ? nombre(st.places) : null }) };
      return { de: g ? g.name + (/intendant/i.test(g.roleLabel) ? ', intendant' : '') : 'L’intendance', arrivee: a, faits: phrase([st.nom ? st.nom + (a.ville ? ', ' + a.ville : '') + (st.places ? ' : ' + nombre(st.places) + ' places' : '') + '.' : '',
        niv !== null ? 'Installations : niveau ' + niv + '.' : '', blesses ? 'À l’infirmerie : ' + pluriel(blesses, 'joueur') + '.' : 'L’infirmerie est vide.', form ? 'Au centre, ton interlocuteur : ' + form.name + '.' : '', change ? 'Depuis ton départ : ' + change + '.' : '']) };
    },
    arrivee_contrats(x) {
      const { s } = x, ds = siege(s, 'ds'), pros = club(s).players, sal = p => fiche(p, { salaire: Math.round(p.salary) }), fins = x.parNiveau.filter(p => enFin(s, p)), cher = pros.slice().sort((a, b) => b.salary - a.salary || (a.id < b.id ? -1 : 1)).slice(0, 3);
      if (!ds) return null;
      const faibles = triLignes(x).slice(-2).reverse(), reperes = LIGNES.filter(l => faibles.some(f => f.nom === l[0])).map(l => l[1]), mediane = x.parNiveau[Math.floor(pros.length / 2)]?.rating ?? 0;
      const libres = arr(s.market).filter(p => p.contractEnd == null && !(p.injury > 0) && reperes.some(re => re.test(p.pos)) && p.rating >= mediane && !sur(() => vedetteRefus(p), ''))
        .sort((a, b) => hash(graine(s, a.id)) - hash(graine(s, b.id)) || (a.id < b.id ? -1 : 1)).slice(0, 3).map(p => fiche(p));
      const a = { directeur: ds, masse: Math.round(pros.reduce((n, p) => n + p.salary, 0)), effectif: { occupees: pros.length, max: sur(() => professionalCapacity(club(s), s)) }, fins: { n: fins.length, joueurs: fins.slice(0, 4).map(sal) }, salaires: cher.map(sal), besoins: faibles.map(l => l.nom), libres,
        mot: mot(s, 'arrivee_contrats', SITUATIONS.contrats(x.sante?.etiquette, fins.length)) };
      return { de: ds.nom + ', directeur sportif', arrivee: a, faits: phrase(['Salaires : ' + nombre(a.masse) + ' € par semaine pour ' + pluriel(pros.length, 'joueur') + '.', fins.length ? 'À trancher en premier : ' + fins.slice(0, 4).map(p => propre(p.name)).join(', ') + '.' : '',
        'À renforcer : ' + faibles.map(l => LES[l.nom]).join(' et ') + '.', libres.length ? 'Libres à regarder : ' + libres.map(p => propre(p.nom)).join(', ') + '.' : '']) };
    },
    arrivee_sante(x) {
      const { s } = x, med = role(x, /medecin/i), prepa = role(x, /preparateur physique/i), pros = club(s).players, frag = p => sur(() => domaine('fragilite').valeur(p), p.fragilite ?? 0);
      const blesses = pros.filter(p => p.injury > 0).sort((a, b) => b.injury - a.injury || (a.id < b.id ? -1 : 1)), condition = Math.round(pros.reduce((n, p) => n + (Number(p.condition) || 0), 0) / Math.max(1, pros.length));
      const fragiles = pros.slice().sort((a, b) => frag(b) - frag(a) || (a.id < b.id ? -1 : 1)).slice(0, 3), anciens = pros.filter(p => p.age >= 33).sort((a, b) => b.age - a.age || (a.id < b.id ? -1 : 1));
      const a = { medecin: personne(med), preparateur: personne(prepa), condition, blesses: blesses.map(p => fiche(p, { semaines: Math.round(p.injury) })), fragiles: fragiles.map(p => fiche(p, { fragilite: frag(p) })), anciens: anciens.map(p => p.id), anciensFiches: anciens.slice(0, 6).map(p => fiche(p)),
        mot: mot(s, 'arrivee_sante', SITUATIONS.sante(blesses.length, condition)) };
      return { de: med ? med.name + ', médecin' : 'Le service médical', arrivee: a, faits: phrase(['Condition moyenne : ' + condition + ' %.', blesses.length ? 'À l’infirmerie : ' + blesses.slice(0, 5).map(p => propre(p.name) + ' (' + Math.round(p.injury) + ' sem.)').join(', ') + '.' : 'Personne à l’infirmerie.', 'À ménager : ' + fragiles.map(p => propre(p.name)).join(', ') + '.']) };
    },
    arrivee_centre(x) {
      const { s } = x, resp = role(x, /responsable de la formation/i, /formation|centre/i), l = pepites(s).slice(0, 3); if (!l.length) return null;
      const a = { responsable: personne(resp), total: centre(s).length, pepites: l.map(p => fiche(p)), installations: x.strat.finance?.facility?.level ?? null, mot: mot(s, 'arrivee_centre', SITUATIONS.centre(l.map(p => p.age))) };
      return { de: resp ? resp.name + ', centre de formation' : 'Le centre de formation', arrivee: a, faits: 'Trois noms : ' + l.map(p => p.name + ' (' + String(p.pos).toLowerCase() + ', ' + p.age + ' ans)').join(', ') + '.' };
    },
    arrivee_saison(x) {
      const { s } = x, an = role(x, /analyste/i), p = passee(s), adv = f => f.homeId === s.club ? f.awayId : f.homeId, rangDe = id => { const i = x.rows.findIndex(r => r.clubId === id); return x.commence && i >= 0 ? i + 1 : null; };
      const prochains = x.F.own.filter(f => f.date > x.jour).slice(0, 3).map(f => ({ date: f.date, domicile: f.homeId === s.club, club: adv(f), nom: nomClub(s, adv(f)), rang: f.competitionId === x.ligue ? rangDe(adv(f)) : null }));
      const voisins = x.rang === null ? [] : [x.rang - 1, x.rang + 1].filter(n => x.rows[n - 1]).map(n => ({ club: x.rows[n - 1].clubId, nom: nomClub(s, x.rows[n - 1].clubId), rang: n, points: x.rows[n - 1].points }));
      if (!prochains.length && !p) return null;
      const nomLigue = p ? (typeof nativeClubMailCompetitions !== 'undefined' ? nativeClubMailCompetitions[p.ligue] : null) ?? null : null;
      const a = { analyste: personne(an), passee: p ? { saison: (annee(s.season) - 2) + '-' + String(annee(s.season) - 1).slice(2), ligue: p.ligue, nom: nomLigue, rang: p.rang, clubs: p.clubs, titre: p.titre } : null, rang: x.rang, clubs: x.clubs, points: x.points, prochains, voisins,
        mot: mot(s, 'arrivee_saison', classement(x), { rang: place(x) }) };
      return { de: an ? an.name + ', analyste' : 'La cellule d’analyse', arrivee: a, faits: phrase([p ? 'La saison passée : ' + (p.titre ? 'champions' : p.rang ? ordinal(p.rang) : 'place inconnue') + (nomLigue ? ' (' + nomLigue + ')' : '') + '.' : '', classementCourt(x) ? 'Aujourd’hui : ' + classementCourt(x) + ', ' + pluriel(x.points, 'point') + '.' : '',
        prochains.length ? 'Les prochains : ' + prochains.map(f => f.nom + ' le ' + jourMois(f.date) + (f.domicile ? ' chez nous' : ' là-bas')).join(', ') + '.' : '']) };
    },
    arrivee_legende(x) {
      const { s } = x, g = intendant(x), ici = new Set(club(s).players.map(p => p.id)), dec = l => l.de === null ? l.a === null ? null : 'jusqu’en ' + l.a : l.a === null ? 'depuis ' + l.de : l.a === l.de ? String(l.de) : l.de + '-' + l.a;
      const connus = (s.clubCree?.clubId === s.club ? [] : D.legendes[s.club] ?? []).filter(l => !l.id || !ici.has(l.id));
      const ancien = s.arriveeClub.retour ? joueurEntraine(s, ici) : null;
      const tri = connus.slice().sort((a, b) => (b.matchs ?? -1) - (a.matchs ?? -1) || (b.poste && b.de ? 1 : 0) - (a.poste && a.de ? 1 : 0) || (a.nom < b.nom ? -1 : 1)), l = ancien ?? tri[0];
      if (!l) return null;
      const vue = y => ({ nom: y.nom, matchs: y.matchs ?? null, periode: y.periode ?? dec(y), poste: y.poste ?? null }), a = { legende: { ...vue(l), ancienJoueur: !!ancien }, autres: tri.filter(y => y !== l).slice(0, 3).map(vue), raconte: personne(g),
        mot: mot(s, 'arrivee_legende', ancien ? 'ancien' : l.matchs ? 'matchs' : 'epoque', { matchs: l.matchs ? nombre(l.matchs) : null }) };
      return { de: g ? g.name + (/intendant/i.test(g.roleLabel) ? ', intendant' : '') : 'L’intendance', arrivee: a, faits: phrase([propre(l.nom) + [l.poste ? l.poste.toLowerCase() : '', a.legende.periode ?? '', l.matchs ? nombre(l.matchs) + ' matchs' : ''].filter(Boolean).map(t => ', ' + t).join('') + '.',
        a.autres.length ? 'D’autres noms à connaître : ' + a.autres.map(y => propre(y.nom)).join(', ') + '.' : '']) };
    },
  };
  // Retour dans un ancien club : le joueur parti depuis, le plus utilisé sous ses ordres ici (mémoire des joueurs du club).
  function joueurEntraine(s, ici) {
    const m = s.memoireJoueurs, minutes = {}, ans = {};
    for (const z of arr(m?.saisons)) if (z.club === s.club) for (const [id, n] of arr(z.joueurs)) { minutes[id] = (minutes[id] || 0) + n; (ans[id] ??= []).push(annee(z.saison)); }
    const id = Object.keys(minutes).filter(k => minutes[k] >= 400 && !ici.has(k) && m.fiches?.[k]).sort((a, b) => minutes[b] - minutes[a] || (a < b ? -1 : 1))[0];
    return id ? { id, nom: m.fiches[id][0], poste: m.fiches[id][1], matchs: null, periode: ans[id].length > 1 ? (ans[id][0] - 1) + '-' + ans[id].at(-1) : 'saison ' + (ans[id][0] - 1) + '-' + String(ans[id][0]).slice(2) } : null;
  }

  // ------------------------------------------------------------------ promesse
  const fenetreOuverte = s => sur(() => calInterclub().ouverte, false) === true || sur(() => !!promuFenetre(), false);
  const aDomicile = x => x.F.own.find(f => f.homeId === x.s.club && !f.neutral && f.date >= x.jour && !x.F.results.some(r => r.fixtureId === f.id)) ?? null;
  function optionsPromesse(x) {
    const { s } = x, effets = jauge => ({ tenue: jauge + ' +' + EFFET, rompue: '−' + EFFET }), noms = l => l.map(p => p.id), vue = (id, titre, mesure, l, jauge, suite = {}) => ({ id, titre, mesure, joueurs: noms(l), fiches: l.map(p => fiche(p)), ...effets(jauge), ...suite });
    const loin = auLoin(s, x.jour), valides = p => !(p.injury >= 5) && !loin.has(p.id), C = cadres(x).liste.filter(valides).slice(0, 3), J = pepites(s, true).filter(p => !loin.has(p.id)).slice(0, 3), G = x.parNiveau.filter(p => !signeDepart(s, p.id)).slice(0, 3), out = [];
    if (C.length) out.push(vue('ecoute', 'Voir les cadres', 'Un tête-à-tête avec chacun', C, 'moral'));
    if (J.length && Number.isFinite(s.pressRelations?.fanTrust)) out.push(vue('jeunes', 'Lancer un jeune', 'Un joueur du centre sur le terrain', J, 'supporters'));
    const m = fenetreOuverte(s) ? null : aDomicile(x);
    if (m) out.push(vue('domicile', 'Gagner à la maison', 'Le prochain match officiel chez nous', [], 'confiance', { match: { club: m.awayId, nom: nomClub(s, m.awayId), date: m.date } }));
    else if (G.length) out.push(vue('garder', 'Garder nos meilleurs', G.length > 1 ? 'Aucun des ' + ['deux', 'trois'][G.length - 2] + ' ne part' : 'Il ne part pas', G, 'confiance'));
    return out;
  }
  // Joueur nommé parti ou blessé pour longtemps avant le choix : retiré de la lettre ; option sans joueur : plus proposée.
  function rafraichirOptions(s, m) {
    const pros = new Map(club(s).players.map(p => [p.id, p])), jeunes = new Map(centre(s).map(p => [p.id, p])), loin = auLoin(s, jourVu(s));
    for (const o of m.arrivee.options) {
      if (o.id === 'domicile') continue;
      const reste = o.joueurs.filter(id => { const p = pros.get(id) ?? (o.id === 'jeunes' ? jeunes.get(id) : null); return p && !(o.id !== 'garder' && (p.injury >= 5 || loin.has(id))); });
      if (reste.length !== o.joueurs.length) { o.joueurs = reste; o.fiches = o.fiches.filter(f => reste.includes(f.joueur)); if (o.id === 'garder') o.mesure = reste.length > 1 ? 'Aucun des deux ne part' : 'Il ne part pas'; }
    }
  }
  const lettre = (s, id) => arr(s.clubMail?.mails).find(m => m.id === id) ?? null;
  function refus(s, m, choix) {
    if (choix === 'rien') return '';
    const o = arr(m.arrivee?.options).find(y => y.id === choix);
    if (!o || s.arriveeClub?.promesse?.mail !== m.id || s.arriveeClub.promesse.choix || s.arriveeClub.promesse.fin) return 'Ce choix n’est plus proposé.';
    if (choix === 'domicile') return aDomicile(faits(s, jourVu(s))) ? '' : 'Plus de match à domicile à jouer cette saison.';
    return o.joueurs.length ? '' : 'Les joueurs nommés ne sont plus disponibles.';
  }
  const repere = (s, id) => { const p = club(s).players.find(y => y.id === id), r = p?.satisfaction?.coachMeeting; return (r ? r.season + ':' + r.week : '-') + '|' + (s.conversations?.connus?.[id] ?? 0); };
  const jauges = (s, x) => ({ rang: x.rang, moral: Math.round(s.morale ?? 70), confiance: Math.round(s.trust ?? 50) });
  // Rend la réaction du président quand le manager préfère ne rien promettre, sinon rien.
  function promettre(s, m, choix) {
    if (choix === 'rien') {
      const p = s.arriveeClub?.promesse;
      if (p?.mail === m.id) { p.choix = 'rien'; p.fin = 'sans_promesse'; }
      return ancien() ? choisir(D.avant.textes.sans_promesse.ordinaire, {}, graine(s, 'rien:' + m.id)) : mot(s, 'sans_promesse', 'ordinaire');
    }
    const raison = refus(s, m, choix); check(!raison, raison.replace(/\.$/, ''));
    const o = m.arrivee.options.find(y => y.id === choix), jour = jourVu(s), x = faits(s, jour);
    Object.assign(s.arriveeClub.promesse, { choix, le: jour, saison: s.season, echeance: plus(jour, PR.jours), joueurs: o.joueurs.slice(), faits: [], reperes: choix === 'ecoute' ? Object.fromEntries(o.joueurs.map(id => [id, repere(s, id)])) : {},
      centre: choix === 'jeunes' ? centre(s).map(p => p.id) : [], dejaJoues: x.F.results.map(r => r.fixtureId).filter(Boolean).slice(-60), perdu: null, jeune: null, match: null, avant: jauges(s, x) });
  }
  const signeDepart = (s, id) => arr(s.venteJoueurs?.accords).some(a => a.clubId === s.club && a.sens !== 'achat' && a.playerId === id) || arr(s.calendrierMutations?.preContrats).some(a => a.sens === 'depart' && a.etat === 'signe' && a.clubId === s.club && a.playerId === id)
    || arr(s.calendrierMutations?.ia).some(a => a.vendeurId === s.club && a.etat === 'signe' && a.playerId === id);
  // Après chaque commande : ce qui fait tenir ou rompre la promesse (rien d'autre n'est lu ni écrit).
  function suivre(s, p, jour) {
    if (p.choix === 'ecoute') { for (const id of p.joueurs) if (!p.faits.includes(id) && repere(s, id) !== p.reperes[id]) p.faits.push(id); }
    else if (p.choix === 'garder' && !p.perdu) {
      const la = new Set(club(s).players.map(q => q.id)), id = p.joueurs.find(k => !la.has(k) || signeDepart(s, k));
      if (id) p.perdu = id;
    } else if (p.choix === 'jeunes' && !p.jeune) {
      const ids = new Set([...p.centre, ...centre(s).map(q => q.id)]), l = s.live, cote = l?.finished && Array.isArray(l.pair) ? l.pair.indexOf(s.club) : -1;
      let trouve = null;
      if (cote >= 0) for (const [id, n] of Object.entries(l.sheets?.[cote]?.minutes || {})) if (n > 0 && ids.has(id) && !(trouve?.minutes >= n)) trouve = { joueur: id, minutes: Math.round(n), club: l.pair[1 - cote] };
      const am = s.reprise?.amicaux;
      if (!trouve && am?.club === s.club && am.season === s.season) for (const m of arr(am.matchs)) if (m.r && m.date >= p.le && m.date <= jour) for (const [id, n] of Object.entries(m.r.jeunes || {})) if (n > 0 && ids.has(id) && !(trouve?.minutes >= n)) trouve = { joueur: id, minutes: Math.round(n), club: m.adv };
      if (trouve) { const q = [...club(s).players, ...centre(s)].find(y => y.id === trouve.joueur); p.jeune = { ...trouve, ...(q ? fiche(q) : { nom: '', poste: '', age: null }), minutes: trouve.minutes }; }
    } else if (p.choix === 'domicile' && !p.match && !(s.live && !s.live.finished)) {
      const r = domaine('clubMail').faits(s, CDWorldCareer.calendarToday(s)).results.find(y => y.home && y.fixtureId && !p.dejaJoues.includes(y.fixtureId) && y.date && y.date >= p.le);
      if (r) p.match = { club: r.opp, nom: nomClub(s, r.opp), date: r.date, pour: r.us, contre: r.them };
    }
  }
  function aJoue(s, p, x) {
    return x.F.results.some(r => r.fixtureId && !p.dejaJoues.includes(r.fixtureId) && r.date >= p.le) || sur(() => CDReprise.amicauxVus(s), []).some(m => m.score && m.date >= p.le && m.date < x.jour);
  }
  function bilan(x, p) {
    const { s } = x, pres = siege(s, 'pres'), nom = id => club(s).players.find(q => q.id === id) ?? centre(s).find(q => q.id === id) ?? null;
    const figes = new Map(arr(lettre(s, p.mail)?.arrivee?.options).flatMap(o => arr(o.fiches)).map(f => [f.joueur, f])), ligne = (id, fait) => { const q = nom(id); return { ...(q ? fiche(q) : figes.get(id) ?? { joueur: id, nom: '', poste: '', age: null }), fait }; };
    const detail = p.choix === 'ecoute' ? p.joueurs.map(id => ligne(id, p.faits.includes(id))) : p.choix === 'garder' ? p.joueurs.map(id => ligne(id, id !== p.perdu))
      : p.choix === 'jeunes' ? p.jeune ? [{ joueur: p.jeune.joueur, nom: p.jeune.nom, poste: p.jeune.poste, age: p.jeune.age, minutes: p.jeune.minutes, club: p.jeune.club, adversaire: nomClub(s, p.jeune.club), fait: true }] : p.joueurs.map(id => ligne(id, false)) : [{ ...p.match, fait: p.match.pour > p.match.contre }];
    // Un cadre parti entre-temps ne peut plus être reçu : il ne compte pas contre le manager.
    const tenue = p.choix === 'ecoute' ? p.joueurs.every(id => p.faits.includes(id) || !club(s).players.some(q => q.id === id)) : p.choix === 'garder' ? !p.perdu : detail.every(d => d.fait);
    const jauge = { ecoute: 'moral', jeunes: 'supporters', garder: 'confiance', domicile: 'confiance' }[p.choix], v = tenue ? EFFET : -EFFET;
    if (jauge === 'moral') s.morale = borne((s.morale ?? 70) + v, 25, 98);
    else if (jauge === 'confiance') s.trust = borne((s.trust ?? 50) + v, 0, 100);
    else if (Number.isFinite(s.pressRelations?.fanTrust)) s.pressRelations.fanTrust = borne(s.pressRelations.fanTrust + v, 0, 100);
    const dit = { ecoute: tenue ? 'Tu as reçu les cadres que tu avais nommés.' : 'Tous les cadres n’ont pas eu leur tête-à-tête : ' + detail.filter(d => !d.fait).map(d => propre(d.nom)).join(', ') + '.',
      jeunes: tenue ? propre(detail[0].nom) + ' a joué ' + pluriel(detail[0].minutes, 'minute') + ' contre ' + detail[0].adversaire + '.' : 'Aucun jeune du centre n’est entré sur le terrain.',
      garder: tenue ? 'Nos meilleurs sont toujours là.' : propre(detail.find(d => !d.fait)?.nom) + ' s’en va.', domicile: p.match ? (tenue ? 'Victoire ' : p.match.pour === p.match.contre ? 'Match nul ' : 'Défaite ') + p.match.pour + '-' + p.match.contre + ' contre ' + p.match.nom + '.' : '' }[p.choix];
    const a = { president: pres, choix: p.choix, tenue, detail, effet: { jauge, valeur: v }, avant: p.avant, apres: jauges(s, x), mot: mot(s, 'arrivee_bilan', tenue ? 'tenue' : 'rompue'), texte: dit };
    p.fin = tenue ? 'tenue' : 'rompue';
    return { de: pres?.nom ?? 'Le président', sujet: 'arrivee_bilan_' + p.fin, arrivee: a, faits: phrase([dit, majuscule(jauge === 'supporters' ? 'confiance des supporters' : jauge === 'confiance' ? 'confiance du conseil' : 'moral') + ' : ' + (v > 0 ? '+' : '−') + EFFET + '.']) };
  }

  // ------------------------------------------------------------------ jour après jour
  function envoyer(s, type, jour, l) {
    const st = s.arriveeClub, sujets = sujetsDe(l.sujet ?? type);
    const id = domaine('clubMail').deposerArrivee(s, jour, { type, numero: ++st.seq, joueur: l.joueur ?? null, attente: l.attente === true, arrivee: l.arrivee,
      vars: { expediteur: l.de, sujet: sujets[hash(graine(s, 'sujet:' + type)) % sujets.length], mot: l.arrivee.mot ?? '', faits: l.faits } });
    st.envoyes[type] = jour;
    return id;
  }
  const jourDeMatch = (x, jour) => [jour, plus(jour, 1)].some(d => x.F.own.some(f => f.date === d) || sur(() => CDReprise.amicauxVus(x.s), []).some(m => m.date === d));
  function observe(commande) {
    const s = etat();
    if (!D || !s || !actif() || commande === 'set_tactics' || !monde(s) || !aUnClub(s)) return false;
    if (commande === 'new_career') arriver(s);
    const st = s.arriveeClub;
    if (!obj(st) || st.club !== s.club || s.live && !s.live.finished) return false;
    const jour = jourVu(s), p = st.promesse; if (!date(jour)) return false;
    if (p?.choix && !p.fin) suivre(s, p, jour);
    if (s.phase === 'ended' || st.vu === jour) return false;
    let x = null; const lire = () => x ??= faits(s, jour);
    if (st.jour === null) { st.jour = jour; st.mode = lire().commence ? 'courte' : 'longue'; }
    st.vu = jour;
    // Promesse sans réponse : la lettre est classée après sept jours, sans aucun effet.
    if (p && !p.choix && !p.fin) {
      const m = lettre(s, p.mail);
      if (!m || m.status !== 'nouveau' || jour > plus(p.jour, PR.reponse)) { if (m?.status === 'nouveau') m.status = 'classe'; p.fin = 'sans_reponse'; }
      else rafraichirOptions(s, m);
    }
    const cle = st.mode === 'courte' ? 'court' : 'long', dues = (st.calendrier === 2 ? D.calendrierVoix : D.calendrier).filter(c => c[cle] !== null && st.envoyes[c.type] === undefined && ecart(st.jour, jour) >= c[cle]);
    const juger = !!p?.choix && !p.fin && jour >= p.echeance;
    if (!dues.length && !juger) return true;
    // Jour de l'arrivée : l'accueil n'attend pas, même la veille ou le jour d'un match.
    const libre = !jourDeMatch(lire(), jour), partent = libre ? dues : dues.filter(c => c[cle] === 0);
    let n = 0;
    if (libre && juger && aJoue(s, p, x) && (p.choix !== 'domicile' || p.match)) { envoyer(s, 'arrivee_bilan', jour, bilan(x, p)); st.promesse = { mail: p.mail, jour: p.jour, options: p.options, choix: p.choix, fin: p.fin }; n++; }
    for (const c of partent) {
      if (n >= D.parJour) break;
      const l = LETTRES[c.type](x);
      if (!l || !l.arrivee.mot) { st.envoyes[c.type] = ''; continue; }
      const id = envoyer(s, c.type, jour, l);
      if (c.type === 'arrivee_promesse') st.promesse = { mail: id, jour, options: l.arrivee.options.map(o => o.id), choix: null, fin: null };
      n++;
    }
    return true;
  }
  function validate(s) {
    const st = s?.arriveeClub; if (st === undefined) return true;
    const TYPES = D.calendrier.map(c => c.type).concat('arrivee_bilan'), p = st?.promesse, CHOIX = ['ecoute', 'jeunes', 'garder', 'domicile', 'rien'], ids = l => Array.isArray(l) && l.length <= 200 && l.every(k => texte(k));
    check(obj(st) && st.version === 1 && Object.keys(st).every(k => ['version', 'club', 'saison', 'jour', 'mode', 'retour', 'vu', 'seq', 'envoyes', 'promesse', 'clubs', 'calendrier'].includes(k)) && (st.calendrier === undefined || st.calendrier === 2) && int(st.club, 0, s.clubs.length - 1) && int(st.saison, 1, s.season) && (st.jour === null || date(st.jour))
      && [null, 'longue', 'courte'].includes(st.mode) && typeof st.retour === 'boolean' && (st.vu === null || date(st.vu)) && int(st.seq, 0, 999999) && obj(st.envoyes) && Object.entries(st.envoyes).every(([k, v]) => TYPES.includes(k) && (v === '' || date(v))), 'état invalide');
    check(obj(st.clubs) && Object.entries(st.clubs).every(([k, v]) => /^\d{1,4}$/.test(k) && obj(v) && int(v.saison, 1, s.season) && ['places', 'installations'].every(c => v[c] === null || Number.isFinite(v[c]))), 'clubs quittés invalides');
    check(p === null || obj(p) && texte(p.mail, 40) && date(p.jour) && Array.isArray(p.options) && p.options.every(o => CHOIX.includes(o)) && (p.choix === null || CHOIX.includes(p.choix)) && [null, 'tenue', 'rompue', 'sans_reponse', 'sans_promesse'].includes(p.fin) && (p.choix === 'rien') === (p.fin === 'sans_promesse'), 'promesse invalide');
    if (p?.choix && !p.fin) check(date(p.le) && date(p.echeance) && int(p.saison, 1, s.season) && ids(p.joueurs) && ids(p.faits) && ids(p.centre) && ids(p.dejaJoues) && obj(p.reperes) && Object.values(p.reperes).every(k => texte(k, 60)) && (p.perdu === null || texte(p.perdu)) && (p.jeune === null || obj(p.jeune) && texte(p.jeune.joueur)) && (p.match === null || obj(p.match) && Number.isFinite(p.match.pour) && Number.isFinite(p.match.contre)) && obj(p.avant), 'promesse en cours invalide');
    return true;
  }
  return { project: () => null, validate, execute() { throw Error('Arrivée au club : commande inconnue.'); }, installHooks, observe, arriver, refus, promettre, situations: SITUATIONS, composer };
}
module.exports = { files, commands, factory, prelude, DATA };
