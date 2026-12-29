'use strict';
// Salaires de départ, à la création d'une carrière seulement.
//
// Avant : chaque salaire sortait d'une empreinte de l'identifiant du joueur.
// Ici, un salaire part d'une valeur de référence selon le niveau, puis
// s'en écarte pour quatre raisons, comme sur un vrai marché :
//   - le poste (les deuxièmes lignes, numéros 8, ouvreurs et centres sont
//     mieux payés que les talonneurs et les ailiers) ;
//   - la politique du club (un club ambitieux paie plus cher pour attirer) ;
//   - l'âge (un jeune sous premier contrat est bon marché, un cadre coûte) ;
//   - l'histoire propre du joueur : bien ou mal négocié, signé avant de
//     progresser ou avant de décliner. C'est l'écart le plus large.
// Il y a donc des joueurs sous-payés et des joueurs surpayés dans chaque club.
//
// Repères 2023-2025 (ordres de grandeur, monde fictif) : 259 000 € brut par
// an en moyenne en première division, environ 48 000 € en deuxième ; masse
// salariale joueurs de 9,9 M€ et 3,2 M€ par club ; 190 000 à 280 000 € selon
// le poste ; une douzaine de joueurs vers 600 000 €.
const VERSION = 3;
const REFERENCE = Object.freeze([[45, 16000], [60, 30000], [66, 52000], [70, 94000], [75, 186000], [80, 300000], [85, 400000], [90, 520000], [95, 620000], [99, 700000]]);
const POSTE = Object.freeze([0.93, 0.84, 1.14, 1.0, 0.97, 1.1, 0.84, 1.1, 0.97]); // familles 0 à 8
const PLANCHER_ANNUEL = 14000;
const PLAFOND_ANNUEL = 800000;
// Les effectifs du jeu comptent les espoirs sous contrat (une vingtaine par club de
// première division). Hors des meilleurs du club, un joueur de 22 ans ou moins a un
// contrat espoir, pas un salaire de professionnel installé.
const NOYAU = 34;
const AGE_ESPOIR = 22;
const ESPOIR = Object.freeze({ elite: [18000, 46000], accession: [14000, 30000] });

function empreinte(texte) {
  let h = 2166136261;
  for (let i = 0; i < texte.length; i += 1) { h ^= texte.charCodeAt(i); h = Math.imul(h, 16777619); }
  return h >>> 0;
}
const unite = (cle) => (empreinte(cle) % 100000 + 0.5) / 100000; // ]0;1[
function normale(cle) { // loi normale centrée réduite, déterministe
  return Math.sqrt(-2 * Math.log(unite(cle + '|a'))) * Math.cos(2 * Math.PI * unite(cle + '|b'));
}

function reference(niveau) {
  const r = Math.max(REFERENCE[0][0], Math.min(REFERENCE[REFERENCE.length - 1][0], niveau));
  for (let i = 1; i < REFERENCE.length; i += 1) {
    if (r <= REFERENCE[i][0]) {
      const [r0, s0] = REFERENCE[i - 1], [r1, s1] = REFERENCE[i];
      return s0 * (s1 / s0) ** ((r - r0) / (r1 - r0));
    }
  }
  return REFERENCE[REFERENCE.length - 1][1];
}

function facteurAge(age) {
  if (!Number.isFinite(age)) return 1;
  return age <= 21 ? 0.62 : age <= 23 ? 0.8 : age <= 25 ? 0.93 : age <= 30 ? 1.04 : age <= 33 ? 1.12 : 1.02;
}

// forces : [{id, division, base}]. Un club fort de sa division paie plus ; chaque club a aussi son tempérament.
// Barème senior V2 : les notes portent déjà l'écart entre clubs (étage) ; la politique salariale du club
// pèse moitié moins, sinon les meilleurs clubs d'un championnat le paieraient deux fois.
function politiques(forces, bareme2 = false) {
  const [base, pente] = bareme2 ? [0.93, 0.15] : [0.86, 0.3];
  const resultat = new Map();
  for (const division of new Set(forces.map(club => club.division))) {
    const groupe = forces.filter(club => club.division === division);
    const min = Math.min(...groupe.map(club => club.base)), max = Math.max(...groupe.map(club => club.base));
    for (const club of groupe) {
      const rang = max === min ? 0.5 : (club.base - min) / (max - min);
      resultat.set(club.id, (base + pente * rang) * (0.92 + 0.16 * unite('club|' + club.id)));
    }
  }
  return resultat;
}

// Salaires crédibles (S.salairesCredibles, carrières créées depuis le 28/12/2026 ; audit du 28/12, gestion point 4) :
// l'histoire propre du joueur pèse moitié moins (un 75 ne gagne plus quatre fois moins qu'un 74), et chaque championnat a un
// plancher annuel réel (state.startingSalaries.plancher), entre 8 000 et 18 000 € selon le salaire moyen de la division.
// L'espoir promu signe un contrat espoir, pas 2 000 € par semaine.
const HISTOIRE = 0.27, HISTOIRE_SERREE = 0.14;
const PLANCHER_PART = 0.4, PLANCHER_HAUT = 18000;
const serre = state => state?.salairesCredibles === 1;
const MARGE = require('./budget-salaires.json').depart;
// Part du tarif normal que demande, à la prolongation, un joueur du club joué (1 sans rabais de départ).
const echelleProlongation = (state, clubId) => { const m = state.startingSalaries?.manager; return m && m.club === clubId && Number.isFinite(m.echelle) && m.echelle > 0 && m.echelle < 1 ? m.echelle + (1 - m.echelle) * MARGE.partDemande : 1; };

// Renvoie le salaire annuel et ses facteurs, pour pouvoir l'expliquer et le tester.
function detail(joueur, politique, credible = false) {
  const base = reference(Number.isFinite(joueur.rating) ? joueur.rating : 50);
  const poste = POSTE[joueur.fam] ?? 1;
  const age = facteurAge(joueur.age);
  const histoire = Math.exp(Math.max(-2.2, Math.min(2.2, normale('joueur|' + joueur.id))) * (credible ? HISTOIRE_SERREE : HISTOIRE)); // environ 0,55 à 1,8 (crédible : 0,75 à 1,32)
  const annuel = Math.min(PLAFOND_ANNUEL, Math.max(PLANCHER_ANNUEL, Math.round(base * poste * politique * age * histoire / 1000) * 1000));
  return { reference: Math.round(base), poste, politique, age, histoire, annuel };
}

function espoir(joueur, division, politique) {
  const [bas, haut] = ESPOIR[division] ?? ESPOIR.accession;
  const niveau = Math.max(0, Math.min(1, ((Number.isFinite(joueur.rating) ? joueur.rating : 55) - 55) / 22));
  const annuel = (bas + (haut - bas) * niveau) * (0.85 + 0.3 * unite('espoir|' + joueur.id)) * Math.sqrt(politique);
  return Math.max(PLANCHER_ANNUEL, Math.round(annuel / 1000) * 1000);
}

// Renvoie, pour un club, le salaire annuel de chaque joueur : identifiant -> {annuel, espoir}.
function club(joueurs, division, politique, credible = false) {
  const classes = [...joueurs].sort((a, b) => (b.rating - a.rating) || (String(a.id) < String(b.id) ? -1 : 1));
  const resultat = new Map();
  classes.forEach((joueur, rang) => {
    const contratEspoir = rang >= NOYAU && Number.isFinite(joueur.age) && joueur.age <= AGE_ESPOIR;
    resultat.set(joueur.id, { espoir: contratEspoir, annuel: contratEspoir ? espoir(joueur, division, politique) : detail(joueur, politique, credible).annuel });
  });
  return resultat;
}

// Tous les championnats suivent la même règle (courbe, poste, politique, âge, histoire, espoirs).
// Hors des deux de référence, les salaires sont mis à l'échelle à la création pour que la masse
// moyenne des clubs rejoigne celle du championnat (economie = native/engine/league-economy.cjs).
// À chaque intersaison, l'échelle de chaque championnat est recalculée : le niveau des joueurs
// monte d'une saison à l'autre, pas l'argent du championnat.
const PLANCHER_MONDE = 8000;
const categorie = (division, economie) => economie?.CHAMPIONNATS?.[division]?.espoir ?? division;
const hebdo = (annuel, facteur, plancher = 0) => Math.max(10, Math.round(Math.max(plancher, facteur === 1 ? 0 : PLANCHER_MONDE, annuel * facteur) / 52 / 10) * 10);
const plancherDe = (state, division) => { const p = serre(state) ? state.startingSalaries?.plancher?.[division] : 0; return Number.isFinite(p) && p > 0 && p <= PLANCHER_HAUT ? p : 0; };
const masseDe = salaires => [...salaires.values()].reduce((somme, x) => somme + x.annuel, 0);
const moyenne = liste => liste.reduce((somme, x) => somme + x, 0) / liste.length;
const facteurValide = f => Number.isFinite(f) && f > 0 && f < 20;
const facteurDe = (state, division) => { const f = state.startingSalaries?.calage?.[division]; return facteurValide(f) ? f : 1; };
// Plus petit salaire hebdomadaire qu'un contrat peut porter dans ce championnat (14 000 € par an là où la règle n'est pas réduite).
const plancherHebdo = (state, division) => Math.round(Math.max(plancherDe(state, division), PLANCHER_MONDE, PLANCHER_ANNUEL * Math.min(1, facteurDe(state, division))) / 52 / 10) * 10;

function brut(state, forces, economie) {
  const politique = politiques(forces, state.seniorCalibrationVersion === 2), division = new Map(forces.map(force => [force.id, force.division])), parClub = new Map();
  for (const equipe of state.clubs) {
    const p = politique.get(equipe.id);
    if (p) parClub.set(equipe.id, club(equipe.players ?? [], categorie(division.get(equipe.id), economie), p, serre(state)));
  }
  return { parClub, division };
}

// Clause de contrat d'un joueur quand son club change de division : multiplicateur de son salaire.
// sens < 0 : descente (trois joueurs sur dix n'ont pas de clause, les autres perdent 8 à 25 %) ;
// sens > 0 : montée (six sur dix ont une prime de 5 à 20 %).
function clause(joueurId, sens) {
  if (!sens) return 1;
  const tirage = unite('clause|' + joueurId), ampleur = unite('clause-ampleur|' + joueurId);
  if (sens < 0) return tirage < 0.3 ? 1 : Math.round((0.75 + 0.17 * ampleur) * 100) / 100;
  return tirage < 0.4 ? 1 : Math.round((1.05 + 0.15 * ampleur) * 100) / 100;
}

// limites : Map identifiant de club -> {limite} en euros par an (plafond de la ligue, part des recettes,
// budget). Un club dont la règle donnerait plus voit ses salaires ramenés à cette limite.
function borne(salaires, limite) {
  const masse = masseDe(salaires);
  return Number.isFinite(limite) && limite > 0 && masse > limite ? limite / masse : 1;
}

// Marge de départ (state.margeSalaires, audit du 29/12/2026) : le club joué reste à `reserve` sous sa limite ; le rabais appliqué
// (echelle) est gardé pour que ses joueurs prolongent au tarif du club et non au tarif non raboté.
function apply(state, forces, economie = null, limites = null) {
  if (!state || state.startingSalaries !== undefined) return state;
  if (!(state.season === 1 && state.round === 0 && !state.live)) throw Error('Salaires de départ : réservé à la création.');
  const { parClub, division } = brut(state, forces, economie), calage = {};
  if (economie) {
    // Barème senior V2 (nouvelles carrières Monde) : les notes de la deuxième division française montent
    // d'environ deux points ; sa masse est donc recalée comme les autres. La première division reste la référence.
    const references = state.seniorCalibrationVersion === 2 ? economie.REFERENCES.filter(nom => nom === 'elite') : economie.REFERENCES;
    for (const [nom, regle] of Object.entries(economie.CHAMPIONNATS)) {
      if (references.includes(nom)) continue;
      const masses = [...parClub].filter(([id]) => division.get(id) === nom).map(([, salaires]) => masseDe(salaires));
      if (masses.length) calage[nom] = Math.round(regle.masse / moyenne(masses) * 1000) / 1000;
    }
  }
  const plancher = {};
  if (serre(state)) for (const nom of new Set(division.values())) {
    const montants = [...parClub].filter(([id]) => division.get(id) === nom).flatMap(([, salaires]) => [...salaires.values()].map(x => x.annuel * (calage[nom] ?? 1)));
    if (montants.length) plancher[nom] = Math.round(Math.max(PLANCHER_MONDE, Math.min(PLANCHER_HAUT, moyenne(montants) * PLANCHER_PART)));
  }
  let echelle = null;
  for (const equipe of state.clubs) {
    const salaires = parClub.get(equipe.id);
    if (!salaires) continue;
    const bas = plancher[division.get(equipe.id)] ?? 0;
    const facteur = calage[division.get(equipe.id)] ?? 1, gere = state.margeSalaires === 1 && equipe.id === state.club;
    const retenue = borne(salaires, limites?.get(equipe.id)?.limite / facteur * (gere ? 1 - MARGE.reserve : 1));
    if (gere && retenue < 1) echelle = { club: equipe.id, echelle: Math.round(retenue * 1000) / 1000 };
    // Le moteur compte les salaires à la semaine : l'année est répartie sur 52 semaines.
    for (const joueur of equipe.players ?? []) joueur.salary = retenue === 1 ? hebdo(salaires.get(joueur.id).annuel, facteur, bas) : Math.max(10, Math.round(Math.max(bas, salaires.get(joueur.id).annuel * facteur * retenue) / 52 / 10) * 10);
  }
  state.startingSalaries = { version: VERSION, semaines: 52, ...(Object.keys(calage).length ? { calage } : {}), ...(Object.keys(plancher).length ? { plancher } : {}), ...(echelle ? { manager: echelle } : {}) };
  return state;
}

// Intersaison : les clubs gérés par le jeu remettent leurs contrats au niveau du marché.
// Sans cela, leurs prolongations et leurs recrues reviennent à l'ancien barème, cinq à dix fois plus cher.
//   saufClub   : club du manager, dont les contrats ne bougent pas ici ;
//   mouvements : Map club -> -1 (relégué) ou +1 (promu) : les clauses de contrat s'appliquent cette saison ;
//   limites    : Map club -> {limite}, comme à la création.
// L'échelle de chaque championnat est recalculée sur ses clubs restés en place.
function recaler(state, forces, economie = null, { saufClub = null, mouvements = null, limites = null, plafondHebdo = Infinity } = {}) {
  if (!state || state.startingSalaries === undefined) return state;
  const { parClub, division } = brut(state, forces, economie);
  if (economie) {
    const calage = { ...(state.startingSalaries.calage ?? {}) };
    for (const [nom, regle] of Object.entries(economie.CHAMPIONNATS)) {
      const masses = [...parClub].filter(([id]) => division.get(id) === nom && id !== saufClub && !mouvements?.get(id)).map(([, salaires]) => masseDe(salaires));
      if (masses.length >= 3) calage[nom] = Math.round(regle.masse / moyenne(masses) * 1000) / 1000;
    }
    state.startingSalaries = { ...state.startingSalaries, calage };
  }
  const plafondAnnuel = plafondHebdo * 52;
  for (const equipe of state.clubs) {
    const salaires = parClub.get(equipe.id);
    if (!salaires || equipe.id === saufClub) continue;
    const facteur = facteurDe(state, division.get(equipe.id)), sens = mouvements?.get(equipe.id) ?? 0;
    const annuels = new Map((equipe.players ?? []).map(joueur => [joueur.id, {
      annuel: Math.min(plafondAnnuel, salaires.get(joueur.id).annuel * facteur * clause(joueur.id, sens)),
    }]));
    const retenue = borne(annuels, limites?.get(equipe.id)?.limite);
    for (const joueur of equipe.players ?? []) joueur.salary = Math.max(10, Math.round(Math.max(PLANCHER_MONDE, plancherDe(state, division.get(equipe.id)), annuels.get(joueur.id).annuel * retenue) / 52 / 10) * 10);
  }
  return state;
}

// Club du manager qui change de division : les clauses de ses contrats jouent, une fois.
// Renvoie la masse annuelle avant et après, le nombre de clauses de montée jouées ou de baisses versées, et parmi
// elles les contrats relevés au plancher de la division d'arrivée (destination) en cas de descente.
function clauses(state, clubId, sens, plafondHebdo = Infinity, destination = null) {
  const equipe = state?.clubs?.find(c => c.id === clubId), bilan = { avant: 0, apres: 0, touches: 0 };
  if (!equipe || !sens || state.startingSalaries === undefined) return bilan;
  const plancher = sens < 0 && destination ? plancherHebdo(state, destination) : 10;
  // Descente seulement : contrats relevés au plancher de la division d'arrivée.
  if (sens < 0) { bilan.misesAuPlancher = 0; bilan.haussePlancher = 0; }
  for (const joueur of equipe.players ?? []) {
    const multiplicateur = clause(joueur.id, sens);
    const nouveau = Math.min(plafondHebdo, Math.max(plancher, Math.round(joueur.salary * multiplicateur / 10) * 10));
    bilan.avant += joueur.salary * 52; bilan.apres += nouveau * 52;
    if (sens > 0 ? multiplicateur > 1 : nouveau !== joueur.salary) {
      bilan.touches += 1;
      if (sens < 0 && joueur.salary < plancher) {
        bilan.misesAuPlancher += 1;
        bilan.haussePlancher += (nouveau - joueur.salary) * 52;
      }
    }
    joueur.salary = nouveau;
  }
  return bilan;
}

// Politiques salariales reprises tant que le tableau des forces est le même objet au même contenu : une projection
// demande des centaines de salaires d'affilée avec les mêmes forces (club-budget.cjs, budgetForcesDemande).
const politiquesMemo = new WeakMap();
function politiquesDe(forces, bareme2) {
  if (!Array.isArray(forces)) return politiques(forces, bareme2);
  const hit = politiquesMemo.get(forces);
  if (hit && hit.bareme2 === bareme2 && hit.vues.length === forces.length * 3 &&
    forces.every((f, i) => Object.is(f.id, hit.vues[3 * i]) && Object.is(f.division, hit.vues[3 * i + 1]) && Object.is(f.base, hit.vues[3 * i + 2]))) return hit.resultat;
  const resultat = politiques(forces, bareme2);
  politiquesMemo.set(forces, { bareme2, vues: forces.flatMap(f => [f.id, f.division, f.base]), resultat });
  return resultat;
}

// Même valeur que club(liste, division, politique).get(joueur.id).annuel sans classer ni chiffrer tout l'effectif : le
// rang du joueur dans le tri de club() est le nombre de joueurs classés avant lui. Ce tri est un ordre total quand les
// notes sont des nombres finis et les identifiants distincts ; sinon, calcul complet.
function annuelDans(liste, joueur, division, politique, credible = false) {
  const complet = () => club(liste, division, politique, credible).get(joueur.id).annuel;
  const id = String(joueur.id), vus = new Set();
  let rang = 0;
  for (const x of liste) {
    if (!Number.isFinite(x.rating)) return complet();
    const autre = String(x.id);
    if (vus.has(autre)) return complet();
    vus.add(autre);
    if (((joueur.rating - x.rating) || (autre < id ? -1 : 1)) < 0) rang++;
  }
  const contratEspoir = rang >= NOYAU && Number.isFinite(joueur.age) && joueur.age <= AGE_ESPOIR;
  return contratEspoir ? espoir(joueur, division, politique) : detail(joueur, politique, credible).annuel;
}

// Salaire hebdomadaire qu'un joueur demande au club donné, selon la même règle que les salaires de départ.
function demande(state, forces, clubId, joueur, economie = null) {
  const equipe = state.clubs.find(c => c.id === clubId), force = forces.find(f => f.id === clubId), politique = politiquesDe(forces, state.seniorCalibrationVersion === 2).get(clubId);
  if (!equipe || !force || !politique) throw Error('Demande salariale : club inconnu.');
  const autres = (equipe.players ?? []).filter(x => x.id !== joueur.id);
  return hebdo(annuelDans([...autres, joueur], joueur, categorie(force.division, economie), politique, serre(state)), facteurDe(state, force.division), plancherDe(state, force.division));
}

// Même résultat que demande(), pour une série de joueurs lus d'affilée (liste du marché) : l'effectif du club, sa politique
// et sa division sont lus une fois. À ne garder que tant que la carrière ne change pas. Note ou identifiant inhabituel
// (note non numérique, doublon) : calcul d'origine.
function demandeur(state, forces, clubId, economie = null) {
  const equipe = state.clubs.find(c => c.id === clubId), force = forces.find(f => f.id === clubId), politique = politiquesDe(forces, state.seniorCalibrationVersion === 2).get(clubId);
  if (!equipe || !force || !politique) throw Error('Demande salariale : club inconnu.');
  const division = categorie(force.division, economie), facteur = facteurDe(state, force.division);
  const effectif = (equipe.players ?? []).map(x => ({ brut: x.id, id: String(x.id), note: x.rating }));
  const simple = effectif.every(x => Number.isFinite(x.note)) && new Set(effectif.map(x => x.id)).size === effectif.length;
  return joueur => {
    const brut = joueur.id, id = String(brut), note = joueur.rating;
    if (!simple || !Number.isFinite(note)) return demande(state, forces, clubId, joueur, economie);
    let rang = 0;
    for (const x of effectif) {
      if (x.brut === brut) continue;
      if (x.id === id) return demande(state, forces, clubId, joueur, economie);
      if (((note - x.note) || (x.id < id ? -1 : 1)) < 0) rang++;
    }
    const contratEspoir = rang >= NOYAU && Number.isFinite(joueur.age) && joueur.age <= AGE_ESPOIR;
    return hebdo(contratEspoir ? espoir(joueur, division, politique) : detail(joueur, politique, serre(state)).annuel, facteur, plancherDe(state, force.division));
  };
}

// Premier contrat professionnel d'un jeune du centre (carrières S.salairesCredibles) : le contrat espoir du club, à son
// championnat, plancher compris ; 4 % de plus par année supplémentaire. null : carrière d'avant ou club inconnu (2 000 €).
function jeune(state, forces, clubId, joueur, economie = null, annees = 1) {
  if (!serre(state) || state.startingSalaries === undefined) return null;
  const force = forces.find(f => f.id === clubId), politique = politiquesDe(forces, state.seniorCalibrationVersion === 2).get(clubId);
  if (!force || !politique) return null;
  const annuel = espoir(joueur, categorie(force.division, economie), politique) * (1 + 0.04 * (annees - 1));
  return hebdo(annuel, facteurDe(state, force.division), plancherDe(state, force.division));
}

// Niveaux de départ du centre (mêmes carrières) : un jeune de 16-17 ans reste 10 points sous la médiane des pros de son
// club, 6 à 18 ans, 3 à 19 ans. Toute la promotion descend d'autant (le tirage de 52 à 66 garde sa variété ; un jeune tiré au-dessus est ramené à la limite) ; le potentiel
// ne change pas. centres : [{pros, jeunes}] ; ajuster : remet les qualités à la nouvelle note.
const ECART_JEUNE = Object.freeze({ 16: 10, 17: 10, 18: 6, 19: 3 }), TIRAGE_HAUT = 66, NOTE_JEUNE_BASSE = 35;
function jeunesSousLesPros(centres, ajuster = () => {}) {
  for (const { pros, jeunes } of centres) {
    const notes = pros.map(p => p.rating).filter(Number.isFinite).sort((a, b) => a - b);
    if (!notes.length) continue;
    const mediane = notes[notes.length >> 1];
    for (const p of jeunes) {
      const ecart = ECART_JEUNE[p.age], baisse = ecart === undefined ? 0 : Math.max(0, TIRAGE_HAUT - (mediane - ecart));
      if (!baisse || !Number.isFinite(p.rating)) continue;
      p.rating = Math.max(Math.min(p.rating, NOTE_JEUNE_BASSE), Math.min(p.rating - baisse, mediane - ecart));
      ajuster(p);
    }
  }
}

// Valeur de marché hebdomadaire d'un joueur sans club, pour un club moyen de la référence.
const marche = joueur => hebdo(detail(joueur, 1).annuel, 1);

module.exports = Object.freeze({ VERSION, REFERENCE, POSTE, NOYAU, AGE_ESPOIR, PLANCHER_ANNUEL, reference, facteurAge, politiques, detail, espoir, club, clause, apply, recaler, clauses, demande, demandeur, marche, plancherHebdo, jeune, jeunesSousLesPros, echelleProlongation });
