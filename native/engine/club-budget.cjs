'use strict';
// Budget hebdomadaire d'un club pour les carrières créées avec les salaires
// de départ réalistes (state.startingSalaries). Les autres carrières gardent
// l'ancien calcul.
//
// Modèle : comptes cumulés des clubs professionnels, saison 2024-2025.
//   Recettes moyennes par club : 33 M€ en première division, 10,7 M€ en deuxième.
//   Première division : partenaires 45 %, ligue 19 %, billetterie 16 %,
//     boutique et buvettes 8 %, subventions et divers 12 %.
//   Deuxième division : partenaires 48 %, ligue 22 %, billetterie 8 %,
//     boutique 4 %, subventions et divers 18 %.
//   Charges : les joueurs pèsent environ 27 % ; les cotisations représentent
//     40 % des salaires ; le reste (staff, administratifs, achats, services,
//     amortissements) fait un peu moins de 60 % des recettes.
// Les salaires sont dus sur 52 semaines : chaque semaine de compétition en paie 52 / n.
//
// Ce qui fait vivre le club au-delà de ce socle :
//   - un quart du versement de la ligue dépend du classement final (prime de fin de saison) ;
//   - 40 % de la billetterie vient des abonnements, versés chaque semaine ; le reste
//     se gagne au guichet, selon les résultats récents ; les phases finales rapportent plus ;
//   - le propriétaire (mécène, entreprise, association) annonce en début de saison ce
//     qu'il comblera, et le comble en fin de saison ;
//   - la ligue plafonne les salaires des joueurs en première division (league-economy.cjs, plafondSalarial), et
//     52 % des recettes dans les deux divisions.
const ECONOMIE = require('./league-economy.cjs');
const DETTES = require('./dettes-clubs.json').equilibre;
// Une entrée par championnat de la base ; les deux divisions françaises sont relevées, les autres en partie estimées.
const DIVISIONS = Object.freeze(Object.fromEntries(Object.entries(ECONOMIE.CHAMPIONNATS).map(([nom, c]) => [nom, Object.freeze({
  moyenne: c.recettes, bas: c.bas, haut: c.haut, partenaires: c.partenaires, ligue: c.ligue, billetterie: c.billetterie, boutique: c.boutique, divers: c.divers })])));
const COTISATIONS = 0.4;
const FONCTIONNEMENT = 0.58;
// Fonctionnement dégressif (choix de Léo du 23/11/2026 : « Staff et fonctionnement » énorme chez les gros budgets, 610 000 €
// par semaine au plus gros budget du jeu) : 58 % sur les 20 premiers M€ de recettes, 45 % au-delà. Les frais d'un club
// (administration, déplacements, stade) ne grossissent pas au même rythme que ses recettes. Tous les calculs du budget
// (masse autorisée, train de vie, prévision, perte prévue) lisent ce même montant.
const SEUIL_FONCTIONNEMENT = 20e6, FONCTIONNEMENT_AU_DELA = 0.45;
const fonctionnementAnnuel = annuel => FONCTIONNEMENT * Math.min(annuel, SEUIL_FONCTIONNEMENT) + FONCTIONNEMENT_AU_DELA * Math.max(0, annuel - SEUIL_FONCTIONNEMENT);

// Salaires du staff (choix de Léo du 23/11/2026) : chaque membre est payé selon son rôle, son niveau et la division du club.
// Salaire annuel de référence en première division française, pour un niveau 54 ; repères publiés (entraîneur principal de
// Élite française : 250 000 à 500 000 € ; kinésithérapeute de club pro : 40 000 à 60 000 €). Les autres divisions suivent le rapport de
// leur masse salariale à celle du Élite française, à la puissance 0,75 (un staff se paie un peu moins bas que les joueurs : Division d’accession française × 0,43,
// Division fédérale française × 0,23).
// Niveau : × 0,6 au niveau 40, × 1 au niveau 54, × 1,46 au niveau 70, × 1,89 au niveau 85 : un meilleur kiné coûte plus cher.
// Ces salaires sortent de l'enveloppe de fonctionnement : le reste (« Fonctionnement du club ») est l'enveloppe moins le staff
// d'un club de ce rang (niveau attendu, 21 + 0,6 × base, comme l'avis des dirigeants) ; un staff meilleur que le rang du club
// coûte donc vraiment plus, un staff plus faible moins.
const STAFF_REFERENCE = Object.freeze({ chef: 320000, coach: 130000, assistant: 100000, fitnessChef: 95000, fitness: 70000, medecin: 100000, medical: 55000, soigneur: 40000,
  analyst: 55000, scoutChef: 80000, scout: 60000, formation: 80000, intendant: 35000, support: 45000 });
const CHEF = /principal|en chef|head coach|director of rugby|directeur (du rugby|sportif)|manager g[ée]n[ée]ral|general manager|capo allenatore|manager sportif|^manager$/i;
const RESPONSABLE = /responsable|head|directeur|director|lead|chief/i;
function categorieStaff(p) {
  const role = p?.role, label = String(p?.roleLabel ?? p?.role ?? '');
  if (role === 'coach' || role === 'assistant') return CHEF.test(label) ? 'chef' : role;
  if (role === 'fitness') return RESPONSABLE.test(label) ? 'fitnessChef' : 'fitness';
  if (role === 'medical') return /m[ée]decin|doctor|medico|medical|médical/i.test(label) ? 'medecin' : /soigneur|masseur|massage/i.test(label) ? 'soigneur' : 'medical';
  if (role === 'scout') return RESPONSABLE.test(label) ? 'scoutChef' : 'scout';
  if (role === 'analyst' || role === 'formation') return role;
  return /intendan|kit|magasin|property|interpr/i.test(label) ? 'intendant' : 'support';
}
const echelleStaff = division => { const d = ECONOMIE.CHAMPIONNATS[division], ref = ECONOMIE.CHAMPIONNATS.elite; return d && ref ? (d.masse / ref.masse) ** 0.75 : 0.5; };
const facteurNiveauStaff = niveau => Math.max(0.5, Math.min(2, 0.6 + ((Number.isFinite(niveau) ? niveau : 54) - 40) / 35));
const niveauAttenduStaff = base => Math.max(45, Math.min(80, Math.round(21 + 0.6 * (Number.isFinite(base) ? base : 65))));
// Salaire annuel d'un membre du staff (euros, arrondi à la centaine).
function salaireStaffCategorie(categorie, division, niveau) {
  return rond(STAFF_REFERENCE[categorie] * echelleStaff(division) * facteurNiveauStaff(niveau));
}
function salaireStaff(p, division, niveau = p?.level) {
  return salaireStaffCategorie(categorieStaff(p), division, niveau);
}
// Staff d'un club : {annuel : salaires réels, reference : mêmes postes au niveau attendu du club, membres}.
function masseStaff(membres, division, base) {
  const attendu = niveauAttenduStaff(base);
  let annuel = 0, reference = 0, n = 0;
  for (const p of membres ?? []) { if (!p) continue; annuel += salaireStaff(p, division); reference += salaireStaff(p, division, attendu); n++; }
  return { annuel, reference, membres: n };
}

// forces : [{id, division, base, billetterie?}] ; renvoie les recettes annuelles visées par club.
// billetterie (carrière Monde, billetterie réelle) : recette annuelle de son stade (abonnements et guichet d'un match moyen,
// billetterieAnnuelle) ; elle remplace la part « billetterie » du modèle dans les recettes du club. Sans elle, le petit stade
// d'un club riche (un club du championnat celte de 8 700 places à 30 M€ de recettes) perdait 4 M€ par saison sur son budget
// voté, et le grand stade d'un club modeste en gagnait autant : la masse autorisée, le fonctionnement et la prévision suivent
// maintenant les vraies recettes de son stade.
// statut (carrière Monde, budgetStatuts) : rang du club dans sa division pour ses recettes, à la place de son niveau du moment.
// Les recettes sont réparties entre le plus modeste (bas) et le plus riche (haut) de la division selon ce rang ; dans un
// championnat serré (Élite anglaise, championnat celte, Ligue du Pacifique : niveaux de 72 à 74 à la création), 1 point de niveau
// faisait passer un club de 7 à 17 M€ de recettes. Le niveau bouge chaque saison (vieillissement, espoirs, recrues) : mesure
// du 25/11/2026 (carrière Monde réelle, graines 4242, 7 et 2026), recettes d'un même club de -67 % à +146 % entre la saison 1
// et la saison 3 du championnat celte, -25 % à +36 % en Division d’accession française, et jusqu'à -39 % / +76 % en cours de saison, quand sa masse
// salariale et l'enveloppe de son propriétaire restaient celles du budget voté : la cause commune des clubs dans le rouge
// (associations jusqu'à -2,2 M€, entreprises et mécènes jusqu'à 2,6 fois leur enveloppe, club du manager à -0,57 M€ en
// saison 3). Le statut, lui, ne bouge qu'à l'intersaison et d'un quart de l'écart (budgetStatutsAvancer) : sponsors, public
// et droits suivent la réputation d'un club, pas l'état de son effectif d'une semaine à l'autre. Sans statut, le niveau.
const rangRecettes = club => Number.isFinite(club.statut) ? club.statut : club.base;
function recettes(forces) {
  const resultat = new Map();
  for (const [division, regle] of Object.entries(DIVISIONS)) {
    const groupe = forces.filter(club => club.division === division);
    if (!groupe.length) continue;
    const min = Math.min(...groupe.map(rangRecettes)), max = Math.max(...groupe.map(rangRecettes));
    const brut = groupe.map(club => regle.bas + (regle.haut - regle.bas) * (max === min ? 0.5 : (rangRecettes(club) - min) / (max - min)));
    const correction = groupe.length / brut.reduce((somme, valeur) => somme + valeur, 0);
    groupe.forEach((club, i) => { const modele = regle.moyenne * brut[i] * correction; resultat.set(club.id, Number.isFinite(club.billetterie) && club.billetterie >= 0 ? modele * (1 - regle.billetterie) + club.billetterie : modele); });
  }
  return resultat;
}

const PART_PRIME = 0.25;          // part du versement de la ligue liée au classement
const PART_ABONNEMENTS = 0.4;     // part de la billetterie vendue à l'année
const GUICHET_PHASE_FINALE = 1.5; // une phase finale à domicile remplit et se vend plus cher
const PART_TERRAIN_NEUTRE = 0.8;  // part de recette d'un match sur terrain neutre, en recette type de la division
const PLAFOND_SALARIAL = Object.freeze(Object.fromEntries(Object.entries(ECONOMIE.CHAMPIONNATS).filter(([, c]) => c.plafond !== null).map(([nom, c]) => [nom, c.plafond])));
const RATIO_SALAIRES = 0.52;
const TAUX_AMENDE = 0.5, AMENDE_MAX = 2e6;
const PROPRIETAIRES = Object.freeze({
  mecene: Object.freeze({ libelle: 'Mécène', part: 0.12 }),
  entreprise: Object.freeze({ libelle: 'Entreprise actionnaire', part: 0.06 }),
  association: Object.freeze({ libelle: 'Association', part: 0 }),
});
const TOLERANCE_DEFICIT = 0.02;   // en part des recettes : en dessous, personne ne s'en émeut
// Réserve de trésorerie (suite de #869 : la trésorerie médiane doublait en trois saisons). Un vrai club
// garde une réserve de 10 à 20 % de ses recettes, propre à lui. Le propriétaire ne comble plus des pertes
// que la réserve peut absorber (fin de l'effet cliquet), et au-delà de la réserve, l'excédent ne dort pas :
// il est réinvesti dans le club la saison suivante, ou remonte en partie à l'actionnaire.
// Suite de #875 : la réserve est dégressive. Un club la compte sur ses 20 premiers M€ de recettes
// (10 à 20 %), puis 5 % au-delà : un coussin pensé pour payer les salaires et passer une mauvaise
// passe, pas pour thésauriser. Le plus gros budget réel (47 M€ de chiffre d'affaires, résultat net de
// 0,2 à 1,5 M€ par an) ou les clubs anglais (tous en perte) n'empilent pas des dizaines de M€.
const RESERVE = Object.freeze({ min: 0.1, ecart: 0.1, seuil: 20e6, auDela: 0.05 });
// Au-delà de la moitié de la réserve, l'excédent ne dort plus : il est engagé en entier la saison
// suivante (investissements et, pour un groupe actionnaire, dividende), dans les mêmes proportions.
const EXCEDENT_DORMANT = 0.5;
const EXCEDENTS = Object.freeze({
  mecene: Object.freeze({ investi: 0.6, dividende: 0 }),
  entreprise: Object.freeze({ investi: 0.35, dividende: 0.35 }),
  association: Object.freeze({ investi: 0.5, dividende: 0 }),
});
// Deuxième division française : réserve de 20 à 30 % des recettes (league-economy.cjs, reserve). Ses clubs démarrent avec
// 20 à 33 % de leurs recettes en caisse ; avec la réserve générale, cette trésorerie de départ était tout entière engagée
// en investissements dès la deuxième saison et toute la division finissait dans le rouge (14 à 16 clubs sur 16).
// Un club de Division d’accession française garde un matelas plus large : une descente en troisième division coupe ses recettes de moitié,
// et le contrôle de gestion lui demande des garanties.
const reserveCible = (annuel, clubId, division = null) => {
  const propre = ECONOMIE.CHAMPIONNATS[division]?.reserve, regle = propre ? { ...RESERVE, ...propre } : RESERVE;
  return Math.round(((regle.min + regle.ecart * unite('reserve|' + clubId)) * Math.min(annuel, regle.seuil) +
    regle.auDela * Math.max(0, annuel - regle.seuil)) / 10000) * 10000;
};
// Part de l'excédent engagée à l'ouverture : la part propre au propriétaire, ou davantage pour qu'il
// ne reste pas plus d'une demi-réserve qui dort.
// plafond : engagement maximal de la saison (championnat encadré, engagementMax) : un bon élève de Division d’accession française qui a dégagé
// +0,5 M€ ne les réinvestit plus tous la saison suivante (il repassait dans le rouge un an sur deux) ; il reconstitue
// ses fonds propres et engage le reste au fil des saisons.
function engagement(surplus, reserve, type, plafond = Infinity) {
  const regle = EXCEDENTS[type], part = regle.investi + regle.dividende;
  if (!(surplus > 0) || !(part > 0)) return { investissement: 0, dividende: 0 };
  const engage = Math.min(surplus, Math.max(surplus * part, surplus - EXCEDENT_DORMANT * reserve), Number.isFinite(plafond) && plafond >= 0 ? plafond : Infinity);
  return { investissement: rond(engage * regle.investi / part), dividende: rond(engage * regle.dividende / part) };
}
const cibleDe = compte => Number.isFinite(compte?.reserve) ? compte.reserve : Infinity;
const perteACouvrir = (deficit, apportExceptionnel, reglesDettes) =>
  reglesDettes >= 2 ? Math.max(0, deficit - apportExceptionnel) : deficit;
// Ce que le propriétaire verse à la clôture : il comble les pertes, dans la limite promise, mais seulement
// ce qui fait passer la caisse sous la réserve du club. fin : caisse avant son versement.
function apportProprietaire(compte, deficit, fin) {
  const besoin = Math.min(deficit, Math.max(0, cibleDe(compte) - fin));
  const apport = Math.min(compte.enveloppe + (Number.isFinite(compte.rallonge) && compte.rallonge > 0 ? compte.rallonge : 0), besoin);
  return { apport, besoin, decouvert: besoin - apport, absorbe: deficit - besoin };
}

// Centre de formation (demande de Léo du 13 novembre : cohérent entre les pays).
// Le coût fait partie du fonctionnement : un centre de référence (30 Juniors, 30 Espoirs) coûte
// PART_FORMATION des recettes, ce qui est déjà dans les 58 % de fonctionnement. Ce montant est
// sorti de la ligne « Staff et fonctionnement » et montré à part ; un centre plus garni coûte plus,
// un centre réduit coûte moins. Un Espoir coûte plus qu'un Junior (indemnité, hébergement, staff).
// Repères : le plus gros club français, Cour des comptes 2024 (OCR2024-29) : environ 19 000 € par jeune et par
//   an facturés pour 35 jeunes, hors indemnités ; reversement LNR selon le classement des centres
//   (~180 000 à 260 000 €) et aide régionale de 100 000 €. Les autres pays sont estimés à partir de
//   leur organisation : académies anglaises cofinancées par la RFU, académies des fédérations
//   celtes, italienne, sud-africaine et du Pacifique financées surtout par la fédération, clubs
//   japonais d'entreprise sans aide publique.
const PART_FORMATION = 0.055;
const POIDS_JUNIORS = 0.6, POIDS_ESPOIR = 1.4, REFERENCE_JUNIORS = 30, REFERENCE_ESPOIRS = 30;
const FORMATION = Object.freeze({
  france: Object.freeze({ aide: 0.25, libelle: 'Aides LNR et région à la formation' }),
  angleterre: Object.freeze({ aide: 0.4, libelle: 'Fonds des académies de la fédération' }),
  celte: Object.freeze({ aide: 0.7, libelle: 'Prise en charge de l’académie par la fédération' }),
  pacifique: Object.freeze({ aide: 0.7, libelle: 'Prise en charge de l’académie par la fédération' }),
  japon: Object.freeze({ aide: 0, libelle: '' }),
  autre: Object.freeze({ aide: 0.3, libelle: 'Aides à la formation' }),
});
// Crédit académie du plafond salarial anglais : par joueur formé au club (arrivé avant 18 ans, moins
// de 24 ans, salaire annuel au-dessus de 50 000 £), au plus 6 joueurs. 100 000 £ ≈ 115 000 €.
const CREDIT_ACADEMIE = Object.freeze({ divisions: Object.freeze(['prem']), montant: 115000, seuil: 57500, maximum: 6, ageMax: 23 });
function reglesFormation(division) {
  return FORMATION[ECONOMIE.CHAMPIONNATS[division]?.pays] ?? FORMATION.autre;
}
// formation : {juniors, espoirs} présents au centre ; renvoie les montants annuels.
function centreFormation(annuel, division, formation) {
  const regle = reglesFormation(division);
  const reference = annuel * PART_FORMATION;
  const parPoids = reference / (REFERENCE_JUNIORS * POIDS_JUNIORS + REFERENCE_ESPOIRS * POIDS_ESPOIR);
  const juniors = Math.max(0, formation?.juniors ?? formation?.crabos ?? REFERENCE_JUNIORS), espoirs = Math.max(0, formation?.espoirs ?? REFERENCE_ESPOIRS);
  const cout = parPoids * (juniors * POIDS_JUNIORS + espoirs * POIDS_ESPOIR);
  return { reference, referenceNette: reference * (1 - regle.aide), cout, aide: cout * regle.aide, libelleAide: regle.libelle };
}
function creditAcademie(division, joueurs, clubId) {
  if (!CREDIT_ACADEMIE.divisions.includes(division)) return 0;
  const formes = (joueurs ?? []).filter(p => typeof p?.id === 'string' && p.id.startsWith('youth-' + clubId + '-') &&
    Number.isFinite(p.age) && p.age <= CREDIT_ACADEMIE.ageMax && Number.isFinite(p.salary) && p.salary * 52 > CREDIT_ACADEMIE.seuil).length;
  return Math.min(CREDIT_ACADEMIE.maximum, formes) * CREDIT_ACADEMIE.montant;
}

const rond = montant => Math.round(montant / 100) * 100;
// Tirage stable dans [0;1[ à partir d'un texte : le même club a toujours le même propriétaire.
function unite(texte) {
  let h = 2166136261;
  for (let i = 0; i < texte.length; i++) { h ^= texte.charCodeAt(i); h = Math.imul(h, 16777619); }
  h ^= h >>> 15; h = Math.imul(h, 2246822507); h ^= h >>> 13;
  return (h >>> 0) / 4294967296;
}
const eurosEntiers = montant => String(Math.round(Math.abs(montant))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' €';
function euros(montant) {
  const m = Math.abs(montant);
  if (m >= 1e6) return (Math.round(m / 1e4) / 100).toString().replace('.', ',') + ' M€';
  return eurosEntiers(m);
}
// modele : recettes du modèle de la division, sans la billetterie réelle (partenaires, ligue, subventions et boutique s'y lisent).
function regleDe(forces, clubId) {
  const force = forces.find(club => club.id === clubId), regle = force && DIVISIONS[force.division];
  if (!regle) throw Error('Budget de club : division inconnue.');
  const annuel = recettes(forces).get(clubId), reelle = Number.isFinite(force.billetterie) && force.billetterie >= 0;
  return { force, regle, annuel, modele: reelle ? (annuel - force.billetterie) / (1 - regle.billetterie) : annuel };
}

// Le propriétaire d'un club et ce qu'il promet de combler cette saison.
function proprietaire(forces, clubId, typeConnu = null) {
  // Un grand club attire un mécène ou un groupe ; l'association se rencontre chez les plus modestes.
  const { force, annuel } = regleDe(forces, clubId), tirage = unite('proprietaire|' + clubId);
  const poids = Math.max(0, Math.min(1, (force.base - 64) / 22));
  // Le type ne change pas d'une saison à l'autre : celui de la saison passée est repris.
  const type = Object.hasOwn(PROPRIETAIRES, typeConnu ?? '') ? typeConnu : tirage < 0.3 + 0.15 * poids ? 'mecene' : tirage < 0.6 + 0.4 * poids ? 'entreprise' : 'association';
  const enveloppe = Math.round(annuel * PROPRIETAIRES[type].part * (0.8 + 0.4 * unite('enveloppe|' + clubId)) / 50000) * 50000;
  // Soutien du championnat (league-economy.cjs) : en plus de l'enveloppe promise, le propriétaire comble ce supplément à la clôture ;
  // le budget voté (limites) n'y compte pas, sinon le club dépenserait aussi ce supplément.
  const soutien = ECONOMIE.CHAMPIONNATS[force.division]?.soutien ?? 1, rallonge = soutien > 1 ? Math.round(enveloppe * (soutien - 1) / 50000) * 50000 : 0;
  return { type, libelle: PROPRIETAIRES[type].libelle, enveloppe, ...(rallonge > 0 ? { rallonge } : {}) };
}

// Résultats récents ('V', 'N', 'D') -> forme dans [0;1] ; 0,5 sans match joué.
function forme(resultats) {
  const recents = (resultats ?? []).slice(-5);
  if (!recents.length) return 0.5;
  return recents.reduce((somme, r) => somme + (r === 'V' ? 1 : r === 'N' ? 0.5 : 0), 0) / recents.length;
}
// Affluence d'un match à domicile : 0,78 après cinq défaites, 1,22 après cinq victoires.
const affluence = (formeClub, alea) => 0.78 + 0.36 * formeClub + 0.08 * alea;
// Humeur des supporters (0-100, club du manager, club-strategy.cjs) : public multiplié par 0,90 (humeur 0) à 1,10
// (humeur 100), neutre à 50 ou inconnue (clubs gérés par le jeu). Choix de Léo du 23/11/2026 : effet réel et modeste.
const HUMEUR_PUBLIC = 0.10;
// Billetterie réelle (choix de Léo du 23/11/2026) : la recette d'un match à domicile = billets vendus au guichet × prix du
// billet, encaissée au match ; les abonnés paient leur place à l'année (Abonnements, chaque semaine, 30 % de remise). Le prix
// du billet suit la division (league-economy.cjs, billet) et la politique choisie par le manager ; il pèse sur l'affluence :
// sous le prix de la division, le public grossit peu (élasticité 0,4 : billet à 60 % → public × 1,23) ; au-dessus, il fond
// vite (élasticité 1,2 : billet × 1,5 → public × 0,61). L'affluence reste bornée par la vraie capacité du stade : pour une
// grosse affiche qui remplirait deux stades, monter le prix ne coûte presque aucun spectateur (prix ajusté par match).
// Préréglages (anciens boutons de la politique de prix) : accessible = billet × 0,6, premium = billet × 1,5.
const POLITIQUES_BILLET = Object.freeze({ accessible: Object.freeze({ prix: 0.6 }), equilibree: Object.freeze({ prix: 1 }), premium: Object.freeze({ prix: 1.5 }) });
const ELASTICITE_PRIX = Object.freeze({ bas: 0.4, haut: 1.2 });
// rapport : prix du billet / prix de la division ; facteur appliqué au public (0,05 à 1,35). Grosse affiche : le public tient
// mieux au match (élasticité 0,6 jusqu'à 1,5 fois le prix de la division, 1,6 au-delà) : la monter rapporte, jusqu'à un point.
function facteurPrix(rapport, affiche = false) {
  const r = Number.isFinite(rapport) && rapport > 0 ? rapport : 1;
  const f = r <= 1 ? r ** -ELASTICITE_PRIX.bas : !affiche ? r ** -ELASTICITE_PRIX.haut : r <= 1.5 ? r ** -0.6 : 1.5 ** -0.6 * (r / 1.5) ** -1.6;
  return Math.max(0.05, Math.min(1.35, f));
}
// Politique : préréglage (texte) ou rapport prix / prix de la division (nombre).
const rapportPrix = politique => Number.isFinite(politique) && politique > 0 ? politique : POLITIQUES_BILLET[politiqueBillet(politique)].prix;
// Estimation du staff (règle de Léo du 23/11/2026 : jamais d'effet chiffré exact avant d'agir) : la valeur vraie décalée de 1 à
// 3 % pour un très bon staff (niveau 80 et plus), jusqu'à 5 à 15 % pour un staff faible (niveau 45), dans un sens tiré du match.
function estimationStaff(valeur, niveau, cle, pas = 10) {
  const amplitude = Math.max(0.03, Math.min(0.15, 0.03 + (80 - (Number.isFinite(niveau) ? niveau : 55)) / 290));
  const u = unite('estimation|' + cle), signe = u < 0.5 ? -1 : 1, part = 0.35 + 0.65 * (u < 0.5 ? u : u - 0.5) * 2;
  return Math.max(0, Math.round((Number.isFinite(valeur) ? valeur : 0) * (1 + signe * amplitude * part) / pas) * pas);
}
// Conseil de prix d'un membre du staff (et prix appliqué quand le manager lui confie la billetterie) : le meilleur prix décalé
// de 25 à 100 % d'une amplitude de ±30 % au niveau 45 à ±5 % au niveau 85, jamais exact ; parfois mieux que le manager,
// parfois moins bien.
function conseilPrix(optimum, niveau, cle) {
  const amplitude = Math.max(0.05, Math.min(0.3, 0.3 - ((Number.isFinite(niveau) ? niveau : 55) - 45) * 0.00625));
  const u = unite('conseil|' + cle), signe = u < 0.5 ? -1 : 1, part = 0.25 + 0.75 * (u < 0.5 ? u : u - 0.5) * 2;
  const prix = Math.max(1, Math.round(optimum * (1 + signe * amplitude * part)));
  return prix === optimum ? prix + signe : Math.max(1, prix);
}
const REMISE_ABONNEMENT = 0.7;
const politiqueBillet = politique => Object.hasOwn(POLITIQUES_BILLET, politique ?? '') ? politique : 'equilibree';
function prixBillet(division, politique) {
  const reference = ECONOMIE.CHAMPIONNATS[division]?.billet;
  return Math.max(1, Math.round((Number.isFinite(reference) ? reference : 20) * POLITIQUES_BILLET[politiqueBillet(politique)].prix));
}
// Abonnés d'un club géré par le jeu : même règle que les abonnés de départ du club du manager (fan-experience-v111-v116.js,
// initialSubscribers) : 25 % de la capacité pour un petit club, 75 % pour un grand, ±3 points propres au club.
function abonnesEstimes(capacite, base, cle = '') {
  const places = Number.isInteger(capacite) && capacite >= 500 && capacite <= 100000 ? capacite : 12000, t = Math.max(0, Math.min(1, ((Number.isFinite(base) ? base : 70) - 60) / 26));
  let h = 2166136261; const k = String(cle);
  for (let i = 0; i < k.length; i++) { h ^= k.charCodeAt(i); h = Math.imul(h, 16777619) >>> 0; }
  return Math.max(0, Math.min(Math.round(places * Math.max(0.2, Math.min(0.78, 0.25 + 0.5 * t + ((h % 7) - 3) / 100))), places, 100000));
}
// Recette d'un match à domicile : {spectateurs, abonnes, payants, prix, recette}. finale : billet × 1,5 (phase finale).
// Abonnés présents : 85 % des abonnés (les autres places d'abonnés ne se revendent pas) ; le reste du public paie au guichet.
const PRESENCE_ABONNES = 0.85;
function guichet({ spectateurs: n, abonnes, prix, finale = false }) {
  const presents = Number.isFinite(n) ? Math.max(0, Math.round(n)) : 0, abo = Math.max(0, Math.round((Number.isFinite(abonnes) ? abonnes : 0) * PRESENCE_ABONNES));
  const payants = Math.max(0, presents - abo), tarif = finale ? Math.round(prix * GUICHET_PHASE_FINALE) : prix;
  return { spectateurs: presents, abonnes: Math.min(abo, presents), payants, prix: tarif, recette: payants * tarif };
}
// Billetterie d'une saison type (budget voté) : abonnements + guichet d'un match moyen (forme neutre, tirage médian,
// politique équilibrée) à chaque réception de saison régulière.
function billetterieAnnuelle({ capacite, abonnes, prix, receptions, demande = 1 }) {
  const n = spectateurs({ capacite, resultats: ['V', 'D'], alea: 0.5, abonnes, demande }), matchs = Math.max(0, receptions);
  return rond(Math.max(0, abonnes) * prix * REMISE_ABONNEMENT * matchs + guichet({ spectateurs: n, abonnes, prix }).recette * matchs);
}
// Abonnements de la saison, versés chaque semaine : abonnés × billet × 70 % × réceptions de saison régulière / semaines.
const abonnementsHebdo = ({ abonnes, prix, receptions, semaines }) => rond(Math.max(0, abonnes) * prix * REMISE_ABONNEMENT * Math.max(1, receptions) / Math.max(1, semaines));
const facteurHumeur = humeur => Number.isFinite(humeur) ? 1 + HUMEUR_PUBLIC * (Math.max(0, Math.min(100, humeur)) - 50) / 50 : 1;
// Spectateurs d'une rencontre (compte rendu du match, idée FM n°19) : la même affluence que la billetterie (forme du
// club qui reçoit, aléa, accueil du stade) ramenée à un remplissage de 50 % (cinq défaites) à 95 % (cinq victoires)
// en saison, 97 % en phase finale ; arrondi à la dizaine. Capacité inconnue : null. humeur : humeur des supporters du
// club qui reçoit s'il est celui du manager (facteurHumeur), sinon neutre.
// politique : préréglage de prix du club qui reçoit (accessible, equilibree, premium) ou rapport prix du billet / prix de la
// division (nombre) ; alea : tirage imposé (sinon tiré de cle).
// affiche : grosse affiche (derby, club plus fort) : 30 % de demande en plus, jusqu'au stade plein.
// abonnes : abonnés du club : les présents (85 %) occupent leurs places, le prix du billet ne joue que sur le reste du public,
// qui remplit les places restantes au même taux (0 : tout le stade est au guichet, comme avant).
// demande : appétit du public occasionnel du club (division et réputation, league-economy.cjs, public) : multiplie le
// remplissage des places hors abonnés (pas en phase finale, où le stade est plein).
function spectateurs({ capacite, resultats, cle = '', accueil = 1, phase = 'league', humeur = null, politique = null, alea = null, affiche = false, abonnes = 0, demande = 1 }) {
  if (!Number.isFinite(capacite) || capacite <= 0) return null;
  const a = affluence(forme(resultats), Number.isFinite(alea) ? alea : unite('affluence|' + cle)) * (Number.isFinite(accueil) && accueil > 0 ? accueil : 1);
  // L'humeur multiplie le public comme la billetterie (±10 % au plus), dans les mêmes bornes de remplissage ; le prix du
  // billet l'élargit ou le réduit ensuite, sans jamais dépasser la capacité. Phase finale : stade plein quel que soit le prix.
  const taux = phase !== 'league' && phase !== 'pool' ? 0.97 : Math.min(1, Math.min(affiche ? 1 : 0.95, Math.max(0.35, (0.5 + 0.45 * (a - 0.78) / 0.44) * facteurHumeur(humeur) * (affiche ? 1.3 : 1))) * facteurPrix(rapportPrix(politique), affiche));
  const presents = Math.min(capacite, Math.round(Math.max(0, Number.isFinite(abonnes) ? abonnes : 0) * PRESENCE_ABONNES));
  const part = phase !== 'league' && phase !== 'pool' ? taux : Math.min(1, taux * (Number.isFinite(demande) && demande > 0 ? demande : 1));
  return Math.round((presents + (capacite - presents) * part) / 10) * 10;
}

// Ce qu'un club géré par le jeu ajuste dans son fonctionnement, sur l'année : il réduit
// ses dépenses quand son déficit dépasse ce que le propriétaire comble, et il réinvestit
// l'essentiel de ses excédents. Positif = dépense en plus.
// marge : excédent que le budget voté vise (championnat encadré, cibleGestion) : ce n'est pas un surplus imprévu,
// le train de vie n'y touche pas ; seul ce qui le dépasse est réinvesti.
const TRAIN_DE_VIE = 0.7;
// Épargne du championnat (league-economy.cjs, epargne) : part des recettes que le train de vie ne dépense jamais ; elle
// sert de plancher à la marge (la plus haute des deux compte), pour le club du manager comme pour les clubs gérés.
// depense : ce que la saison a déjà coûté hors budget (indemnités de transfert, entretien des installations ; positif) :
// là où le championnat épargne, le train de vie ne le dépense pas une deuxième fois (24/11/2026, Division d’accession française, graine 4242 :
// un club à 22 % de salaires payait 0,73 M€ d'indemnités et son train de vie dépensait encore 0,39 M€ : -33 000 €).
const epargne = (division, annuel) => Math.max(0, (ECONOMIE.CHAMPIONNATS[division]?.epargne ?? 0) * (Number.isFinite(annuel) ? annuel : 0));
const margeTrain = (division, annuel, marge = 0, depense = 0) => Math.max(Number.isFinite(marge) ? marge : 0, epargne(division, annuel)) +
  (epargne(division, annuel) > 0 && Number.isFinite(depense) ? Math.max(0, depense) : 0);
// objectif : résultat que vise un club géré par le jeu d'un championnat encadré (objectifGestion : excédent d'une association,
// perte comblée d'une entreprise ou d'un mécène) ; null ailleurs. Sous cet objectif, il réduit son fonctionnement de ce qui lui
// manque (au plus 15 % des recettes) au lieu d'attendre que sa perte dépasse l'enveloppe du propriétaire (24/11/2026 : une
// association bien gérée finit dans le vert, une entreprise ou un mécène ne perd pas plus que ce que son propriétaire comble).
// ecart : ce que la saison a déjà changé à ce résultat (prime de classement attendue au rang du moment moins la prime moyenne,
// dépenses hors budget) : un club en bas du tableau ou qui a payé une indemnité se serre la ceinture pour tenir son objectif.
// plancher : résultat sous lequel le train de vie ne dépense plus rien et le fonctionnement se réduit, comme sous un objectif
// (club du manager : 0, il finit dans le vert s'il est géré raisonnablement) ; sans plancher, l'objectif en tient lieu. Le train de vie ne dépense jamais plus que ce que la saison connue
// (ecart compris : prime au rang du moment, dépenses hors budget, excédents réinvestis) laisse au-dessus de cette borne
// (25/11/2026, carrière Monde réelle, graines 4242, 7 et 2026, saison 3 : un club qui avait payé une indemnité ou réinvesti ses
// excédents dépensait encore 70 % de l'excédent prévu par son budget ; associations du championnat celte jusqu'à -2,2 M€).
function ajustement(annuel, masseAnnuelle, enveloppe, marge = 0, objectif = null, ecart = 0, plancher = null) {
  const resultat = annuel - fonctionnementAnnuel(annuel) - masseAnnuelle * (1 + COTISATIONS), connu = resultat + (Number.isFinite(ecart) ? ecart : 0);
  const borne = objectif !== null && Number.isFinite(objectif) ? objectif : plancher !== null && Number.isFinite(plancher) ? plancher : null;
  // Sous l'objectif, ou sous le plancher du club du manager (25/11/2026 : avec des recettes stables, le club du manager finissait
  // encore la saison 3 à -57 k€, graine 4242, son train de vie ne dépensant plus rien sans rien économiser), le fonctionnement
  // est réduit de ce qui manque, au plus 15 % des recettes.
  if (borne !== null && connu < borne) return -Math.min(0.15 * annuel, borne - connu);
  if (resultat > 0) return Math.min(TRAIN_DE_VIE * Math.max(0, resultat - Math.max(0, Number.isFinite(marge) ? marge : 0)), borne === null ? Infinity : Math.max(0, connu - borne));
  const economies = Math.min(0.15 * annuel, 0.7 * Math.max(0, -resultat - enveloppe));
  return economies > 0 ? -economies : 0;
}

// Championnat encadré (deuxième division française) : résultat annuel que vise le budget voté d'un club, en euros
// (positif : excédent visé ; négatif : perte que le propriétaire comblera). Avant (#885), tous les clubs visaient la perte
// que leur propriétaire comble : à masse moyenne réelle (3,2 M€, 30 % des recettes, le point mort), presque toute la division
// finissait dans le rouge dès la troisième saison (12 à 14 clubs sur 16, réel : 14). Chaque club a maintenant sa propre
// gestion, stable d'une saison à l'autre : une association « bon élève » reconstitue ses fonds propres (+2 à +6 % des
// recettes, Aurillac +0,50 M€ en 2024-2025), une entreprise utilise 20 à 100 % de l'enveloppe de son actionnaire (Charente,
// Valence, Colomiers près de l'équilibre), un mécène 50 à 100 % (Brive, Oyonnax). 0 hors des championnats encadrés.
function cibleGestion(forces, clubId, typeConnu = null) {
  const championnat = ECONOMIE.CHAMPIONNATS[forces.find(club => club.id === clubId)?.division];
  if (!championnat?.encadrement || !championnat.gestion) return 0;
  const { annuel } = regleDe(forces, clubId), p = proprietaire(forces, clubId, typeConnu), regle = championnat.gestion[p.type], u = unite('gestion|' + clubId);
  if (!regle) return 0;
  // sur 'recettes' : excédent visé (association par défaut) ; sur 'enveloppe' : perte que le propriétaire comble.
  return (regle.sur ?? (p.type === 'association' ? 'recettes' : 'enveloppe')) === 'recettes' ? rond(annuel * (regle.min + regle.ecart * u)) : -rond(p.enveloppe * (regle.min + regle.ecart * u));
}
// Gestion des clubs gérés partout ailleurs (règle de Léo du 25/11/2026, toutes les ligues, étrangères comprises) : une
// association finit dans le vert (+1 à +3 % de ses recettes), une entreprise ou un mécène peut perdre, jamais au-delà de
// l'enveloppe de son propriétaire (30 à 80 % pour une entreprise, 60 à 90 % pour un mécène : le reste couvre les surprises de
// fin de saison). Avant (mesure du 25/11/2026, carrière Monde réelle, graines 4242, 7 et 2026, saison 3) : hors Division d’accession française, aucun
// club géré n'avait d'objectif ; les associations du championnat celte, du Ligue du Pacifique, du Japon et du Division d’accession anglaise finissaient
// dans le rouge (jusqu'à -2,2 M€), des entreprises et mécènes jusqu'à 0,96 M€ au-delà de leur enveloppe.
// Elle ne règle que le fonctionnement (ajustement) et l'investissement des excédents (ouverture) : la masse autorisée (limites)
// garde ses bornes.
const GESTION_DEFAUT = Object.freeze({ association: Object.freeze({ min: 0.01, ecart: 0.02 }), entreprise: Object.freeze({ min: 0.3, ecart: 0.5 }), mecene: Object.freeze({ min: 0.6, ecart: 0.3 }) });
// Objectif de résultat d'un club géré (ajustement) : sa cible de gestion là où son championnat lui en donne une, sinon la
// gestion par défaut (GESTION_DEFAUT) ; null hors des championnats connus.
function objectifGestion(forces, clubId, typeConnu = null) {
  const championnat = ECONOMIE.CHAMPIONNATS[forces.find(club => club.id === clubId)?.division];
  if (!championnat) return null;
  const p = proprietaire(forces, clubId, typeConnu);
  if (championnat.encadrement && championnat.gestion?.[p.type]) return cibleGestion(forces, clubId, typeConnu);
  const regle = GESTION_DEFAUT[p.type];
  if (!regle) return null;
  const { annuel } = regleDe(forces, clubId), u = unite('gestion|' + clubId);
  return p.type === 'association' ? rond(annuel * (regle.min + regle.ecart * u)) : -rond(p.enveloppe * (regle.min + regle.ecart * u));
}

// Club géré qui doit de l'argent (décision de Léo du 30/12/2026, S.dettesEquilibre, dettes-clubs.json) : ce que sa saison doit
// dégager, l'échéance du prêt de son actionnaire et une part de sa vraie dette ; 0 s'il ne doit rien. Son objectif ne descend plus
// sous ce montant : il économise sur son fonctionnement et son train de vie. Sa limite de salaires (limites) et son budget de
// recrutement ne changent pas. Avant, l'actionnaire versait la perte et l'échéance vidait la caisse (docs/dettes-et-niveau-20261230.md).
function duAnnuel({ remboursement = 0, crise = 0 } = {}) {
  const du = v => Number.isFinite(v) && v > 0 ? v : 0;
  return rond(du(remboursement) * DETTES.echeance + Math.min(DETTES.criseMax, du(crise) * DETTES.crisePart));
}
const objectifEndette = (objectif, du) => du > 0 ? Math.max(objectif ?? 0, DETTES.vise, du) : objectif;

// Masse salariale annuelle qu'un club s'autorise : la plus basse de trois bornes — le plafond de la
// ligue, 52 % des recettes là où la règle existe, et ce que ses recettes et son propriétaire peuvent
// porter (économies de fonctionnement comprises). Chaque club garde une marge qui lui est propre ;
// de temps en temps, un club de mécène choisit de dépasser un peu la borne des recettes et de payer
// l'amende, jamais le plafond de la ligue.
// À la création, personne ne dépasse.
// remboursements : {id: remboursement annuel du prêt de l'actionnaire} (club-owner.cjs) : autant de moins pour les salaires.
function limites(forces, saison, { creation = false, types = null, credits = null, remboursements = null, clubId = null, reglesOfficielles = false, saisonPlafond = saison } = {}) {
  const annuels = recettes(forces), resultat = new Map();
  for (const force of forces) {
    if (clubId !== null && force.id !== clubId) continue;
    const regle = ECONOMIE.CHAMPIONNATS[force.division];
    if (!regle) continue;
    const annuel = annuels.get(force.id), p = proprietaire(forces, force.id, types?.[force.id]);
    // Deuxième division française (encadrement) : la masse ne s'appuie que sur les recettes et ce que le propriétaire
    // comble. Sans cela, chaque club visait ~40 % de ses recettes en salaires (point mort : 30 %), comptait sur 15 % d'économies
    // que le train de vie ne rend qu'en partie, et la Division d’accession française entière finissait dans le rouge, caisse vidée en trois saisons.
    // Repère réel (A2R/CCCP 2024-2025) : salaires des joueurs à 30 % des produits en moyenne ; 2 clubs sur 16 en bénéfice,
    // 5 ou 6 proches de l'équilibre (Charente -0,07 M€, Valence -0,13), les autres en perte, comblée par les actionnaires.
    // Marge de prudence (prudence, part des recettes, league-economy.cjs) : la saison réelle coûte plus que le budget voté
    // (recrues et jokers en cours de saison) ; un championnat encadré peut demander que la masse en tienne compte.
    // Suite (#885 → ici) : la borne suit la gestion propre du club (cibleGestion) au lieu de l'enveloppe entière du propriétaire.
    const economies = regle.encadrement ? 0 : 0.15 * annuel, prudence = ((creation && regle.prudenceDepart !== undefined ? regle.prudenceDepart : regle.prudence) ?? 0) * annuel, aPerdre = regle.encadrement && regle.gestion?.[p.type] ? -cibleGestion(forces, force.id, p.type) : p.enveloppe;
    const rembourse = Number.isFinite(remboursements?.[force.id]) ? Math.max(0, remboursements[force.id]) : 0;
    const bornes = [['budget', (annuel - fonctionnementAnnuel(annuel) - prudence + aPerdre + economies - rembourse) / (1 + COTISATIONS)]];
    const credit = credits?.[force.id] ?? 0;
    const plafondLigue = ECONOMIE.plafondSalarial(force.division, saisonPlafond, reglesOfficielles);
    if (plafondLigue !== null) bornes.push(['plafond', plafondLigue + credit]);
    if (regle.ratio) bornes.push(['recettes', annuel * RATIO_SALAIRES]);
    if (creation && regle.masseDepart) bornes.push(['budget', annuel * regle.masseDepart]);
    bornes.sort((x, y) => x[1] - y[1]);
    const rigueur = unite('rigueur|' + force.id + '|' + saison), audace = !creation && p.type === 'mecene' && unite('audace|' + force.id + '|' + saison) < 0.12;
    const tolerance = audace ? 1.01 + 0.04 * rigueur : 0.93 + 0.065 * rigueur;
    // Le plafond salarial d'une ligue n'est jamais dépassé volontairement, même par un mécène
    // audacieux (décision de Léo du 12 novembre) : l'audace ne joue que sous les autres bornes.
    const limite = plafondLigue !== null ? Math.min(plafondLigue + credit, bornes[0][1] * tolerance) : bornes[0][1] * tolerance;
    resultat.set(force.id, { limite: rond(limite), regle: bornes[0][0], tolerance, audace });
  }
  return resultat;
}

// Écritures d'une semaine de compétition.
//   domicile : le club reçoit ; neutre : match sur terrain neutre ; phase : 'league' ou une phase finale ;
//   resultats : derniers résultats du club ('V', 'N', 'D') ; alea dans [0;1] (tiré du club et de la date par défaut) ;
//   receptions : matchs de saison régulière à domicile ; gere : club géré par le jeu.
//   marge : excédent visé par le budget voté (cibleGestion), épargné par le train de vie ; 0 pour le club joué.
//   humeur : humeur des supporters du club du manager (0-100) : relève ou baisse le public payant (facteurHumeur).
//   billets : billetterie réelle {prix, abonnes, spectateurs, abonnementsHebdo} (prix et spectateurs du match de la semaine à
//     domicile, sinon null) : Abonnements = abonnementsHebdo, Billetterie = guichet ; sans billets (anciens appels), l'ancienne part des recettes.
//   staff : {annuel, reference} (masseStaff) : Salaires du staff (cotisations comprises dans Cotisations) et fonctionnement
//     du club = enveloppe − staff de référence ; sans staff, une seule ligne « Staff et fonctionnement » comme avant.
// Recettes encaissées en retard sur le budget voté (encaisse : recettes déjà comptées, ecoulees : semaines comptées) : écart
// projeté sur la saison, seulement à la baisse et après SEMAINES_AVANT_MANQUE semaines (une réception de plus ou de moins
// ne compte presque plus). Les primes de la ligue (fin de saison) ne sont pas attendues en cours de saison.
// Mesure du 25/11/2026 (carrière Monde réelle, graines 4242 et 7, saison 3, recettes lues au statut) : des associations
// finissaient encore à -10/-930 k€ en encaissant moins que leur budget voté, leur train de vie ignorant ce retard.
const SEMAINES_AVANT_MANQUE = 6;
// Marge du plancher du club du manager (part des recettes) : son train de vie s'arrête 3 % au-dessus de l'équilibre, ce que la
// fin de saison peut encore coûter (prime de classement du bas du tableau, recettes de guichet en retard). Mesure du 25/11/2026
// (carrière Monde réelle, graine 4242, saison 3, plancher 0) : train de vie de 0,38 M€, saison finie à -53 k€.
const MARGE_PLANCHER = 0.03;
// Charges au-dessus de leur référence que le résultat du budget (ajustement) ne voit pas : staff payé plus que le staff de
// référence (cotisations comprises) et centre de formation net d'aide plus cher que sa référence nette. Seulement à la hausse.
// Mesure du 25/11/2026 (carrière Monde réelle, graine 4242, saison 3, club du manager en Division d’accession française) : budget voté à +1,17 M€,
// train de vie de 0,42 M€ dépensé sur cette base, saison finie à -102 k€ ; ces charges manquaient à la saison connue.
function surcoutReference(centre, staff) {
  const annuelStaff = staff?.annuelAvantAdoption ?? staff?.annuel;
  const surStaff = Number.isFinite(annuelStaff) && Number.isFinite(staff.reference) ? (annuelStaff - staff.reference) * (1 + COTISATIONS) : 0;
  const surCentre = centre ? centre.cout - centre.aide - centre.referenceNette : 0;
  return Math.max(0, surStaff) + Math.max(0, Number.isFinite(surCentre) ? surCentre : 0);
}
function manqueRecettes({ annuel, modele, regle, semaines, aide = 0, aideCentre = 0, encaisse = null, ecoulees = 0 }) {
  if (!Number.isFinite(encaisse) || !Number.isInteger(ecoulees) || ecoulees < SEMAINES_AVANT_MANQUE || !(semaines > 0)) return 0;
  const attendu = (annuel - modele * regle.ligue * PART_PRIME + Math.max(0, Number.isFinite(aide) ? aide : 0) + Math.max(0, Number.isFinite(aideCentre) ? aideCentre : 0)) / semaines;
  return Math.min(0, encaisse - attendu * ecoulees) * semaines / ecoulees;
}
function aideRestante(aide, semaines, reste) {
  if (!Number.isFinite(aide) || aide <= 0 || reste <= 0) return 0;
  return aide - rond(aide / semaines) * (semaines - reste);
}
function semaine({ forces, clubId, masseHebdo, semaines, domicile, alea, libelle, resultats, phase = 'league', neutre = false, receptions, gere = false, repere = '', formation = null, investissement = 0, accueil = 1, marge = 0, objectif = null, depense = 0, classement = null, aideRelegation: aide = 0, remboursement = 0, humeur = null, billets = null, staff = null, plancher = null, encaisse = null, ecoulees = 0, encoursPret = null, rembourse = 0, derniereEcheance = false, derniereSemaine = ecoulees === semaines - 1 }) {
  const { force, regle, annuel, modele } = regleDe(forces, clubId);
  if (!Number.isInteger(semaines) || semaines < 1) throw Error('Budget de club : nombre de semaines invalide.');
  const salaires = rond(masseHebdo * 52 / semaines), matchs = Math.max(1, receptions ?? Math.round(semaines / 2));
  const hasard = Number.isFinite(alea) ? alea : unite('affluence|' + clubId + '|' + repere), public_ = affluence(forme(resultats), hasard) * (Number.isFinite(accueil) && accueil > 0 ? accueil : 1) * facteurHumeur(humeur);
  const billetterie = modele * regle.billetterie, finale = phase !== 'league';
  const reels = !!billets && Number.isFinite(billets.prix) && billets.prix > 0 && Number.isFinite(billets.abonnes);
  const ecritures = [
    { title: libelle + ' · Partenaires', amount: rond(modele * regle.partenaires / semaines) },
    { title: libelle + ' · Versement de la ligue', amount: rond(modele * regle.ligue * (1 - PART_PRIME) / semaines) },
    { title: libelle + ' · Subventions et divers', amount: rond(modele * regle.divers / semaines) },
    { title: libelle + ' · Abonnements', amount: reels ? (Number.isFinite(billets.abonnementsHebdo) ? billets.abonnementsHebdo : abonnementsHebdo({ abonnes: billets.abonnes, prix: billets.prix, receptions: matchs, semaines })) : rond(billetterie * PART_ABONNEMENTS / semaines) },
  ];
  if (Number.isFinite(aide) && aide > 0) {
    const versement = derniereSemaine ? aideRestante(aide, semaines, 1) : rond(aide / semaines);
    ecritures.push({ title: libelle + ' · ' + LIBELLE_AIDE_RELEGATION, amount: versement });
  }
  if (domicile && !neutre) {
    // Prix réel du match (billet de base ou des grosses affiches, phase finale comprise) : pas de majoration en plus.
    const recette = reels && Number.isFinite(billets.spectateurs) ? guichet({ spectateurs: billets.spectateurs, abonnes: billets.abonnes, prix: billets.prix }).recette : null;
    ecritures.push(finale
      ? { title: libelle + ' · Billetterie de phase finale', amount: recette ?? rond(billetterie / matchs * GUICHET_PHASE_FINALE * public_) }
      : { title: libelle + ' · Billetterie', amount: recette ?? rond(billetterie * (1 - PART_ABONNEMENTS) / matchs * public_) });
    ecritures.push({ title: libelle + ' · Boutique et buvettes', amount: rond(modele * regle.boutique / matchs * (finale ? GUICHET_PHASE_FINALE : 1) * (0.9 + 0.2 * hasard) * (Number.isFinite(accueil) && accueil > 0 ? accueil : 1)) });
  } else if (neutre) {
    ecritures.push({ title: libelle + ' · Part de recette de phase finale', amount: rond(regle.moyenne * regle.billetterie / matchs * PART_TERRAIN_NEUTRE) });
  }
  // Club géré qui a un objectif (objectif, sinon la marge visée) ou un plancher (club du manager) : prime attendue à son rang du
  // moment (classement : {rang, taille}), dépenses hors budget et excédents réinvestis cette saison (investissement, annuel).
  const vise = objectif !== null && Number.isFinite(objectif) ? objectif : marge > 0 ? marge : null, borne = vise ?? (plancher !== null && Number.isFinite(plancher) ? plancher + MARGE_PLANCHER * annuel : null);
  const rangConnu = borne !== null && Number.isInteger(classement?.rang) && Number.isInteger(classement?.taille) && classement.taille >= 2 && classement.rang >= 1 && classement.rang <= classement.taille;
  const centre = centreFormation(annuel, force.division, formation);
  const ecart = (rangConnu ? primeClassement(force.division, classement.rang, classement.taille) - rond(regle.moyenne * regle.ligue * PART_PRIME) : 0) -
    (borne !== null ? (Number.isFinite(depense) ? Math.max(0, depense) : 0) + (Number.isFinite(investissement) ? Math.max(0, investissement) : 0) : 0) +
    (borne !== null ? manqueRecettes({ annuel, modele, regle, semaines, aide, aideCentre: centre.aide, encaisse, ecoulees }) - surcoutReference(centre, staff) : 0);
  const train = gere ? ajustement(annuel, masseHebdo * 52, proprietaire(forces, clubId).enveloppe, margeTrain(force.division, annuel, marge, depense), vise, ecart, vise === null ? borne : null) : 0;
  ecritures.push({ title: libelle + ' · Salaires des joueurs', amount: -salaires });
  if (staff && Number.isFinite(staff.annuel) && Number.isFinite(staff.reference)) {
    // Staff payé sur les mêmes semaines que les joueurs ; le train de vie (excédent dépensé) a sa propre ligne, les
    // économies d'un club en déficit réduisent son fonctionnement.
    const paieStaff = rond(staff.annuel / semaines);
    if (staff.annuel > 0) ecritures.push({ title: libelle + ' · ' + LIBELLE_STAFF, amount: -paieStaff });
    ecritures.push({ title: libelle + ' · Cotisations', amount: -rond((salaires + paieStaff) * COTISATIONS) });
    const reste = fonctionnementAnnuel(annuel) - centre.referenceNette - staff.reference * (1 + COTISATIONS) + Math.min(0, train);
    ecritures.push({ title: libelle + ' · ' + LIBELLE_FONCTIONNEMENT, amount: -rond(Math.max(0, reste) / semaines) });
    if (train > 0) ecritures.push({ title: libelle + ' · ' + LIBELLE_TRAIN_DE_VIE, amount: -rond(train / semaines) });
  } else {
    ecritures.push({ title: libelle + ' · Cotisations', amount: -rond(salaires * COTISATIONS) });
    ecritures.push({ title: libelle + ' · Staff et fonctionnement', amount: -rond((fonctionnementAnnuel(annuel) + train - centre.referenceNette) / semaines) });
  }
  ecritures.push({ title: libelle + ' · Centre de formation', amount: -rond(centre.cout / semaines) });
  if (centre.aide > 0) ecritures.push({ title: libelle + ' · ' + centre.libelleAide, amount: rond(centre.aide / semaines) });
  if (Number.isFinite(investissement) && investissement > 0) ecritures.push({ title: libelle + ' · Investissements (excédents réinvestis)', amount: -rond(investissement / semaines) });
  // Prêt de l'actionnaire (club-owner.cjs) : remboursé au fil de la saison ; une sortie de caisse, pas une charge.
  if (Number.isFinite(remboursement) && remboursement > 0) {
    let echeance = rond(remboursement / semaines);
    // rembourse : prélèvements déjà faits cette saison (hors vente anticipée en règles courantes) ; la saison ne prélève
    // jamais plus que l'annuité ni que l'encours, et la dernière échéance solde ce qui reste dû sur l'annuité.
    if (encoursPret !== null) {
      const reste = Math.round(Math.min(encoursPret, remboursement - rembourse) * 100) / 100;
      echeance = derniereEcheance ? reste : Math.min(reste, echeance);
    }
    if (encoursPret === null || echeance > 0) ecritures.push({ title: libelle + ' · ' + LIBELLE_REMBOURSEMENT, amount: -echeance });
  }
  return ecritures;
}

// Prime de classement versée par la ligue en fin de saison : le premier touche 1,8 part, le dernier 0,2.
function primeClassement(division, rang, taille) {
  const regle = DIVISIONS[division];
  if (!regle || !Number.isInteger(rang) || !Number.isInteger(taille) || taille < 2 || rang < 1 || rang > taille) throw Error('Prime de classement : rang invalide.');
  return rond(regle.moyenne * regle.ligue * PART_PRIME * (1.8 - 1.6 * (rang - 1) / (taille - 1)));
}

// Les règles de la ligue, pour une masse salariale annuelle et des recettes données :
// plafond salarial là où il existe, 52 % des recettes dans les championnats français.
function regles({ division, masseAnnuelle, recettes: recettesClub, creditAcademie: credit = 0, saison = 1, reglesOfficielles = false }) {
  if (!DIVISIONS[division]) throw Error('Règles de la ligue : division inconnue.');
  const plafondBrut = ECONOMIE.plafondSalarial(division, saison, reglesOfficielles);
  const plafond = plafondBrut === null ? null : plafondBrut + credit, limiteRecettes = ECONOMIE.CHAMPIONNATS[division].ratio ? rond(recettesClub * RATIO_SALAIRES) : null;
  const depassementPlafond = plafond === null ? 0 : Math.max(0, masseAnnuelle - plafond), depassementRecettes = limiteRecettes === null ? 0 : Math.max(0, masseAnnuelle - limiteRecettes);
  const depassement = Math.max(depassementPlafond, depassementRecettes);
  return { plafond, limiteRecettes, margePlafond: plafond === null ? null : rond(plafond - masseAnnuelle), margeRecettes: limiteRecettes === null ? null : rond(limiteRecettes - masseAnnuelle),
    depassementPlafond: rond(depassementPlafond), depassementRecettes: rond(depassementRecettes), amende: rond(Math.min(AMENDE_MAX, depassement * TAUX_AMENDE)) };
}

// Comptes d'une nouvelle saison : un compteur par club. clubs : [{id, cash, masse}] ; types : propriétaires déjà connus.
// excedents : nouvelle saison (pas la création ni une réouverture) ; la part de la caisse au-dessus de la
// réserve est réinvestie pendant la saison (investissement, annuel) et, pour un groupe actionnaire, en
// partie remontée en dividende (dividende, à débiter une fois par l'appelant ; depart en tient compte).
// aides : {id: montant} aide de la ligue aux clubs relégués pour la saison (aideRelegation).
// joue : club du manager. L'investissement des excédents ne prend que ce que le budget de la saison laisse au-dessus du résultat
// visé (objectifGestion pour un club géré ; épargne du championnat, sinon 0, pour le club du manager) : la trésorerie au-dessus
// de la réserve ne se dépense plus d'un coup en une saison déficitaire (25/11/2026, carrière Monde réelle, graines 4242, 7 et
// 2026 : 1 à 2,4 M€ réinvestis en saison 2 par des clubs du Élite française, de Élite anglaise, du championnat celte et du Japon, associations
// jusqu'à -4,4 M€). Le dividende d'un groupe actionnaire ne change pas (il sort de la caisse, pas du résultat).
// dus : {id: montant} ce que la saison d'un club géré endetté doit dégager (duAnnuel) ; il ne réinvestit pas cet argent.
function ouverture({ forces, saison, clubs, types = null, excedents = false, aides = null, joue = null, dus = null }) {
  const tailles = new Map(), annuels = recettes(forces);
  for (const force of forces) tailles.set(force.division, (tailles.get(force.division) ?? 0) + 1);
  return { version: 1, saison, semaines: 0, alertes: {}, clubs: clubs.map(club => {
    const p = proprietaire(forces, club.id, types?.[club.id]), division = forces.find(force => force.id === club.id).division, taille = Math.max(2, tailles.get(division));
    const reserve = reserveCible(annuels.get(club.id), club.id, division), surplus = excedents ? Math.max(0, club.cash - reserve) : 0;
    const engage = engagement(surplus, reserve, p.type, ECONOMIE.CHAMPIONNATS[division]?.engagementMax * annuels.get(club.id)), dividende = engage.dividende;
    const annuel = annuels.get(club.id), aide = Number.isFinite(aides?.[club.id]) && aides[club.id] > 0 ? aides[club.id] : 0;
    const projete = annuel - fonctionnementAnnuel(annuel) - (Number.isFinite(club.masse) ? club.masse : 0) * (1 + COTISATIONS) + aide;
    const vise = club.id === joue ? epargne(division, annuel) : objectifEndette(objectifGestion(forces, club.id, p.type), dus?.[club.id]) ?? 0;
    // Jamais réinvesti dans une perte prévue (entreprise ou mécène dont l'objectif est une perte comblée) : 25/11/2026, graine
    // 4242, saison 3, Élite anglaise, une entreprise réinvestissait 1,07 M€ et finissait à 133 % de l'enveloppe de son propriétaire.
    const investissement = Math.min(engage.investissement, rond(Math.max(0, projete - Math.max(0, vise))));
    return { type: p.type, enveloppe: p.enveloppe, ...(p.rallonge ? { rallonge: p.rallonge } : {}), depart: club.cash - dividende, recettes: 0, charges: 0, salaires: 0, semainesComptees: 0, masse: Math.round(club.masse), division, rang: Math.ceil(taille / 2), taille,
      reserve, investissement, dividende, aideRelegation: Number.isFinite(aides?.[club.id]) && aides[club.id] > 0 ? rond(aides[club.id]) : 0 };
  }) };
}
const annonceDividende = montant => `Le groupe actionnaire a fait remonter ${euros(montant)} de la trésorerie du club : la réserve reste intacte, le surplus lui revient.`;
// Aide de la ligue à un club relégué (league-economy.cjs, aideRelegue) : montant de la saison, selon le nombre de saisons
// passées depuis la descente (0 = première saison dans la division inférieure) ; 0 hors du dispositif.
function aideRelegation(division, depuis, saisonsDepuis) {
  const regle = ECONOMIE.CHAMPIONNATS[division]?.aideRelegue;
  if (!regle || regle.depuis !== depuis || !Number.isInteger(saisonsDepuis) || saisonsDepuis < 0) return 0;
  return regle.montants[saisonsDepuis] ?? 0;
}
const LIBELLE_AIDE_RELEGATION = 'Aide de la ligue aux clubs relégués';
const LIBELLE_STAFF = 'Salaires du staff', LIBELLE_FONCTIONNEMENT = 'Fonctionnement du club', LIBELLE_TRAIN_DE_VIE = 'Train de vie du club';
const LIBELLE_REMBOURSEMENT = 'Remboursement du prêt de l’actionnaire';
const LIBELLE_APPORT_A2R = 'Apport de l’actionnaire demandé par l’A2R';
const annonceAideRelegation = (montant, premiere) => premiere
  ? `Descente : la ligue accompagne les clubs relégués. Le club touchera ${euros(montant)} de plus cette saison, versés avec la part de la ligue, puis une aide plus faible la saison prochaine.`
  : `Dernière saison de l’aide de la ligue aux relégués : ${euros(montant)}, versés avec la part de la ligue. Ensuite, le club vivra avec les seules recettes de sa division.`;
const annonceInvestissement = (montant, reserve) => `La trésorerie dépasse la réserve que le club se fixe (${euros(reserve)}). Les dirigeants réinvestiront ${euros(montant)} cette saison dans les installations, le staff et l’accueil : le président t’écrit pour en parler.`;
// Recettes de guichet imprévues (suite de #875). Le train de vie d'un club suit le budget voté : 70 % de
// l'excédent prévu y retourne (ajustement). Mais une série de victoires remplit le stade, une phase finale
// à domicile rapporte une recette entière en plus, et ces recettes-là tombaient intégralement en caisse :
// le meneur gagnait 4 à 5 M€ de plus par saison. Dans un vrai club, elles s'accompagnent de primes de
// victoire et de qualification, d'accueil, de sécurité et de déplacements : 70 % en repartent aussi.
// Écart de la semaine entre le guichet encaissé et le guichet attendu d'un match moyen (affluence 1, accueil
// du club compris) ; une phase finale n'est jamais attendue. Négatif après une série de défaites.
// billets : billetterie réelle ({attendu} : recette au guichet d'un match moyen de ce club, à forme neutre) : l'attendu est le
// plus bas des deux (sa recette moyenne, la part du budget) ; sans billets, la part des recettes du budget.
function recettesImprevues(ecritures, { forces, clubId, receptions, accueil = 1, billets = null }) {
  const { regle, modele: annuel } = regleDe(forces, clubId), matchs = Math.max(1, receptions ?? 13), facteur = Number.isFinite(accueil) && accueil > 0 ? accueil : 1;
  const titre = e => e.title.slice(e.title.lastIndexOf(' · ') + 3);
  const finale = ecritures.some(e => ['Billetterie de phase finale', 'Part de recette de phase finale'].includes(titre(e)));
  let ecart = 0;
  for (const e of ecritures) {
    const t = titre(e);
    if (t === 'Billetterie de phase finale' || t === 'Part de recette de phase finale') ecart += e.amount;
    // Billetterie réelle : un grand stade rapporte plus que la part « billetterie » du budget ; ce surplus de structure compte
    // comme imprévu (accueil, sécurité, primes : la moitié en repart), un petit stade n'est jugé que sur sa propre recette moyenne.
    else if (t === 'Billetterie') { const part = annuel * regle.billetterie * (1 - PART_ABONNEMENTS) / matchs * facteur; ecart += e.amount - (Number.isFinite(billets?.attendu) ? Math.min(billets.attendu, part) : part); }
    else if (t === 'Boutique et buvettes') ecart += e.amount - (finale ? 0 : annuel * regle.boutique / matchs * facteur);
  }
  return rond(ecart);
}
// Ce que coûtent ces recettes imprévues, cumulées sur la saison (une défaite à domicile compense une
// victoire) : 70 % du cumul positif, moins ce qui a déjà été payé. compte : compteur du club.
// Un club dont le budget voté est déjà dans le rouge s'en sert d'abord pour boucher ce trou (deficit :
// perte annuelle prévue, voir deficitPrevu) ; seul ce qui dépasse repart en primes et en frais.
function fraisDeMatch(compte, ecart, deficit = 0) {
  const imprevu = (Number.isFinite(compte?.imprevu) ? compte.imprevu : 0) + (Number.isFinite(ecart) ? ecart : 0);
  const base = imprevu - (Number.isFinite(deficit) && deficit > 0 ? deficit : 0);
  const deja = Number.isFinite(compte?.fraisMatch) ? compte.fraisMatch : 0, montant = Math.max(0, rond(PART_FRAIS_IMPREVUS * base - deja));
  return { montant, imprevu, fraisMatch: deja + montant };
}
// Perte annuelle que le budget voté d'un club prévoit avant le propriétaire (recettes moyennes, fonctionnement
// de base, salaires et cotisations) ; 0 si le budget est équilibré ou excédentaire.
function deficitPrevu(forces, clubId, masseAnnuelle) {
  const { annuel } = regleDe(forces, clubId);
  return Math.max(0, rond(masseAnnuelle * (1 + COTISATIONS) - (annuel - fonctionnementAnnuel(annuel))));
}
// Moitié seulement (décision de Léo du 17/11 : « il faut que ça reste un jeu ») : une belle saison doit se voir en caisse.
const PART_FRAIS_IMPREVUS = 0.5;
const LIBELLE_FRAIS_MATCH = 'Frais de match et primes de résultats';
// Ajoute les écritures d'une semaine au compteur d'un club ; classement : {division, rang, taille} du moment.
function compter(compte, ecritures, masseAnnuelle, classement = null) {
  for (const e of ecritures) {
    if (e.title.endsWith(LIBELLE_REMBOURSEMENT)) { compte.rembourse = (Number.isFinite(compte.rembourse) ? compte.rembourse : 0) - e.amount; continue; }
    if (e.amount > 0) compte.recettes += e.amount; else compte.charges -= e.amount;
    if (e.title.endsWith('Salaires des joueurs')) compte.salaires -= e.amount;
  }
  // Semaines comptées de la saison (manqueRecettes) ; absent d'une sauvegarde d'avant le 25/11/2026 : pas d'écart avant la
  // saison suivante.
  if (Number.isInteger(compte.semainesComptees)) compte.semainesComptees++;
  compte.masse = Math.round(masseAnnuelle);
  if (classement) { compte.division = classement.division; compte.rang = classement.rang; compte.taille = classement.taille; }
  return compte;
}

const ANNONCES = Object.freeze({
  mecene: e => `Le président finance le club sur sa fortune. Il te l’a dit en face : cette saison, il comblera jusqu’à ${euros(e)} de pertes. Au-delà, il te demandera des comptes.`,
  entreprise: e => `Le groupe actionnaire a voté son budget : il comblera jusqu’à ${euros(e)} de déficit cette saison, pas un euro de plus.`,
  association: () => 'Le club appartient à ses adhérents : personne ne comblera un déficit. Chaque euro dépensé cette saison devra être gagné.',
});
const annonce = compte => ANNONCES[compte.type](compte.enveloppe);
function annonceMasseSalariale(avant, apres, exacte = false) {
  const format = exacte ? eurosEntiers : euros;
  return `La masse salariale passe de ${format(avant)} à ${format(apres)} par an.`;
}
// Message au manager quand les clauses de montée ou de descente ont joué dans ses contrats.
function annonceClauses(sens, avant, apres, touches) {
  const clauses = sens < 0
    ? `Descente : ${touches} contrats prévoyaient une baisse de salaire en cas de relégation.`
    : `Montée : ${touches} contrats prévoyaient une prime d’accession.`;
  return euros(avant) === euros(apres) ? clauses : `${clauses} ${annonceMasseSalariale(avant, apres)}`;
}

// Prévision de la saison du club joué, mise à jour chaque semaine.
//   compte : compteur du club ; tresorerie : caisse actuelle ; reste : semaines restantes ;
//   receptionsRestantes : matchs de saison régulière à domicile encore à jouer ; rang, taille : classement actuel.
//   billets : billetterie réelle {abonnementsHebdo, attendu} (même calcul que les écritures de la semaine) ; staff : masseStaff.
function prevision({ saison = 1, reglesOfficielles = false, forces, clubId, compte, tresorerie, masseHebdo, semaines, reste, receptions, receptionsRestantes, rang, taille, billets = null, staff = null, formation = null, creditAcademie = 0, horsPlafond = 0, monde = true, reglesDettes = monde ? 2 : 1, encoursPret = null, paieNominative = 0, forfaitDejaPaye = 0 }) {
  const { force, regle, annuel, modele } = regleDe(forces, clubId), division = force.division, masseAnnuelle = Math.round(masseHebdo * 52);
  const prime = primeClassement(division, rang, taille), reels = Number.isFinite(billets?.abonnementsHebdo) && Number.isFinite(billets?.attendu);
  const aideRelegationRestante = aideRestante(compte.aideRelegation, semaines, reste);
  const fixes = modele * (regle.partenaires + regle.ligue * (1 - PART_PRIME) + regle.divers + (reels ? 0 : regle.billetterie * PART_ABONNEMENTS)) / semaines + (reels ? billets.abonnementsHebdo : 0);
  const guichetMatch = (reels ? billets.attendu : modele * regle.billetterie * (1 - PART_ABONNEMENTS) / Math.max(1, receptions)) + modele * regle.boutique / Math.max(1, receptions);
  const recettesPrevues = rond(compte.recettes + fixes * reste + aideRelegationRestante + guichetMatch * receptionsRestantes + prime);
  const ecartStaff = staff && Number.isFinite(staff.annuel) && Number.isFinite(staff.reference) ? (staff.annuel - staff.reference) * (1 + COTISATIONS) : 0;
  // Transferts, primes de signature, travaux : tout ce qui a bougé la caisse hors du budget courant.
  const rembourse = Number.isFinite(compte.rembourse) ? compte.rembourse : 0;
  const annuite = Number.isFinite(compte.remboursement) ? compte.remboursement : 0;
  let aRembourser = Math.max(0, annuite - rembourse);
  if (reglesDettes >= 2) {
    // Même calcul que les prélèvements de la semaine : l'annuité moins ce qui a déjà été prélevé hors vente anticipée,
    // dans la limite de l'encours.
    const anticipe = compte.rembourseAnticipe > 0 ? compte.rembourseAnticipe : 0;
    aRembourser = Math.max(0, annuite - Math.max(0, rembourse - anticipe));
    aRembourser = reste > 0 ? Math.min(aRembourser, encoursPret ?? aRembourser) : 0;
  }
  const horsBudget = rond(tresorerie - compte.depart - (compte.recettes - compte.charges) + rembourse);
  // Même train de vie que les écritures de la semaine (semaine, club du manager : plancher 0, prime au rang du moment, dépenses
  // hors budget et excédents réinvestis).
  const investi = Number.isFinite(compte.investissement) ? compte.investissement : 0;
  const manque = manqueRecettes({ annuel, modele, regle, semaines, aide: compte.aideRelegation, aideCentre: centreFormation(annuel, division, formation).aide, encaisse: compte.recettes,
    ecoulees: Number.isInteger(compte.semainesComptees) ? compte.semainesComptees : 0 });
  const ecartTrain = prime - rond(regle.moyenne * regle.ligue * PART_PRIME) - Math.max(0, -horsBudget) - Math.max(0, investi) + manque - surcoutReference(centreFormation(annuel, division, formation), staff);
  const fonctionnement = fonctionnementAnnuel(annuel) + ajustement(annuel, masseHebdo * 52, compte.enveloppe, margeTrain(division, annuel, 0, -horsBudget), null, ecartTrain, MARGE_PLANCHER * annuel) + investi + ecartStaff;
  const chargesPrevues = rond(compte.charges + (masseHebdo * 52 / semaines * (1 + COTISATIONS) + fonctionnement / semaines) * reste) + paieNominative * reste - (reste > 0 ? forfaitDejaPaye : 0);
  const ligue = regles({ division, masseAnnuelle: masseAnnuelle - horsPlafond, recettes: recettesPrevues, creditAcademie, saison, reglesOfficielles });
  const apportExceptionnel = reglesDettes > 0 && Number.isFinite(compte.apportExceptionnel) ? compte.apportExceptionnel : 0;
  const resultatPrevu = rond(recettesPrevues - chargesPrevues + horsBudget - ligue.amende - apportExceptionnel);
  const caissePrevue = compte.depart + resultatPrevu + apportExceptionnel - rembourse - aRembourser;
  const soutien = apportProprietaire(compte, perteACouvrir(Math.max(0, -resultatPrevu), apportExceptionnel, reglesDettes), monde && reglesDettes > 0 ? caissePrevue : compte.depart + resultatPrevu);
  const apportPrevu = soutien.apport;
  const alertes = [];
  if (ligue.depassementPlafond > 0) alertes.push({ cle: 'plafond', message: `La ligue t’a écrit : la masse salariale (${euros(masseAnnuelle)} par an) dépasse le plafond de ${euros(ligue.plafond)}. Sans départs avant la dernière journée, le club paiera une amende.` });
  if (ligue.depassementRecettes > 0) alertes.push({ cle: 'recettes', message: `Le contrôleur de gestion de la ligue t’alerte : les salaires des joueurs (${euros(masseAnnuelle)} par an) dépassent 52 % des recettes attendues (${euros(ligue.limiteRecettes)}). Sans correction avant la dernière journée, le club sera sanctionné.` });
  if (soutien.decouvert > annuel * TOLERANCE_DEFICIT) alertes.push({ cle: 'deficit', message: compte.enveloppe > 0
    ? `Le directeur financier tire la sonnette d’alarme : à ce rythme, la saison se terminera sur une perte de ${euros(resultatPrevu)}, bien plus que les ${euros(compte.enveloppe)} promis par le propriétaire.`
    : `Le trésorier tire la sonnette d’alarme : à ce rythme, la saison se terminera sur une perte de ${euros(resultatPrevu)}, et personne ne la comblera.` });
  return { alertes, prevision: {
    recettesPrevues, chargesPrevues, horsBudget, resultatPrevu,
    ...(compte.aideRelegation > 0 ? { aideRelegationRestante } : {}),
    recettesEncaissees: rond(compte.recettes), chargesPayees: rond(compte.charges),
    primeClassementPrevue: prime, rang,
    proprietaire: { type: compte.type, libelle: PROPRIETAIRES[compte.type].libelle, enveloppe: compte.enveloppe }, apportPrevu: rond(apportPrevu),
    masseSalariale: masseAnnuelle, plafondSalarial: ligue.plafond, limiteRecettes: ligue.limiteRecettes, margePlafond: ligue.margePlafond, margeRecettes: ligue.margeRecettes, amendePrevue: ligue.amende,
    tresorerie: rond(tresorerie), tresoreriePrevue: rond(caissePrevue + apportPrevu), remboursementPret: rond(aRembourser + rembourse),
    // Règles courantes : l'apport A2R déjà versé réduit la perte que le propriétaire doit couvrir (même reste que la clôture).
    ...(reglesDettes >= 2 && apportExceptionnel > 0 ? { apportExceptionnel } : {}),
  } };
}

// Écran Finances (choix 12 de Léo, 07/12) : la prévision de la saison découpée « de la recette au résultat ». Lecture
// seule, rien n'est enregistré. Les totaux restent ceux de la prévision : seuls les versements fixes (ligue, partenaires,
// subventions, aides), la prime, les salaires des joueurs et le centre de formation sont isolés ; le reste des recettes est
// le public (abonnements, guichet, boutique) et le reste des charges le staff et le fonctionnement.
//   comptees : semaines déjà passées dans le compte ; reste : semaines à venir.
function cascade({ prevision: p, compte, forces, clubId, semaines, comptees, reste, masseHebdo, formation = null }) {
  const { force, regle, annuel, modele } = regleDe(forces, clubId), centre = centreFormation(annuel, force.division, formation);
  const couvertes = Math.max(0, comptees) + Math.max(0, reste);
  const fixes = modele * (regle.partenaires + regle.ligue * (1 - PART_PRIME) + regle.divers) + centre.aide;
  const aide = Number.isFinite(compte.aideRelegation) && compte.aideRelegation > 0 ? compte.aideRelegation : 0;
  const prime = p.primeClassementPrevue, horsPrime = Math.max(0, p.recettesPrevues - prime);
  const ligue = Math.min(horsPrime, rond(fixes * couvertes / semaines + aide));
  const salaires = Math.min(p.chargesPrevues, rond((Math.max(0, compte.salaires || 0) + masseHebdo * 52 / semaines * Math.max(0, reste)) * (1 + COTISATIONS)));
  const jeunes = Math.min(p.chargesPrevues - salaires, rond(centre.cout * couvertes / semaines));
  return { ligue, public: horsPrime - ligue, prime, recettes: p.recettesPrevues,
    salaires, formation: jeunes, fonctionnement: p.chargesPrevues - salaires - jeunes, charges: p.chargesPrevues,
    horsBudget: p.horsBudget, amende: p.amendePrevue || 0, apport: p.apportExceptionnel || 0, resultat: p.resultatPrevu };
}

// Clôture de la saison d'un club : prime de classement, sanction de la ligue, apport du propriétaire.
//   tresorerie : caisse avant clôture ; joue : club du manager (messages et confiance).
function cloture({ division, compte, tresorerie, rang, taille, joue = false, creditAcademie = 0, reglesDettes = 2, saison = 1, reglesOfficielles = false }) {
  const prime = primeClassement(division, rang, taille), recettesSaison = compte.recettes + prime;
  const ligue = regles({ division, masseAnnuelle: compte.masse, recettes: recettesSaison, creditAcademie, saison, reglesOfficielles });
  const ecritures = [{ title: `Prime de classement de la ligue (${rang}${rang === 1 ? 'er' : 'e'} sur ${taille})`, amount: prime }], messages = [];
  let confiance = 0;
  if (joue) messages.push(`La ligue verse ${euros(prime)} au club pour sa ${rang}${rang === 1 ? 're' : 'e'} place.`);
  if (ligue.amende > 0) {
    const motif = ligue.depassementPlafond >= ligue.depassementRecettes ? 'dépassement du plafond salarial' : 'salaires des joueurs au-dessus de 52 % des recettes';
    ecritures.push({ title: 'Amende de la ligue (' + motif + ')', amount: -ligue.amende });
    if (joue) { confiance -= 6; messages.push(`La ligue sanctionne le club : ${euros(ligue.amende)} d’amende pour ${motif}. Tes dirigeants n’apprécient pas de voir le club épinglé.`); }
  }
  // Les remboursements du prêt de l'actionnaire sortent de la caisse sans être une perte.
  // L'apport exceptionnel de l'A2R renfloue la caisse sans améliorer le résultat de l'exercice.
  const rembourse = Number.isFinite(compte.rembourse) ? compte.rembourse : 0;
  const apportExceptionnel = reglesDettes > 0 && Number.isFinite(compte.apportExceptionnel) ? compte.apportExceptionnel : 0;
  const resultat = rond(tresorerie + prime - ligue.amende - compte.depart + rembourse - apportExceptionnel), deficit = Math.max(0, -resultat);
  // Le propriétaire ne comble que ce qui ferait passer la caisse sous la réserve du club.
  const { apport, decouvert, absorbe } = apportProprietaire(compte, perteACouvrir(deficit, apportExceptionnel, reglesDettes), tresorerie + prime - ligue.amende);
  if (apport > 0) ecritures.push({ title: 'Apport du propriétaire', amount: apport });
  if (joue) {
    const grave = decouvert > recettesSaison * TOLERANCE_DEFICIT;
    if (apport > 0 && !grave) messages.push(compte.type === 'mecene' ? `Le président a signé le chèque : ${euros(apport)} pour combler les pertes de la saison, comme promis.` : `Le groupe actionnaire a comblé les pertes de la saison : ${euros(apport)}, dans la limite annoncée.`);
    if (grave) {
      confiance -= Math.min(15, 5 + Math.round(decouvert / recettesSaison * 100));
      messages.push(compte.type === 'association'
        ? `Le club termine la saison avec ${euros(deficit)} de pertes et personne pour les combler. Le bureau de l’association t’en tient pour responsable.`
        : `Les pertes de la saison (${euros(deficit)}) dépassent de ${euros(decouvert)} ce que le propriétaire avait promis. Il a versé ${euros(apport)} et te l’a fait savoir : sa confiance en a pris un coup.`);
    } else if (reglesDettes >= 2 && apportExceptionnel > 0 && apport === 0) { /* l'apport A2R est annoncé plus bas */ }
    else if (deficit > 0 && absorbe > 0 && apport === 0) messages.push(`La saison se termine sur ${euros(deficit)} de pertes, prises sur la réserve du club : le propriétaire n’a rien eu à verser, la caisse reste au-dessus de ce qu’il exige.`);
    else if (reglesDettes >= 2 && deficit === 0 && rembourse > 0) messages.push('Le propriétaire n’a rien eu à verser.');
    else if (deficit === 0) messages.push(`Le club termine la saison dans le vert : ${euros(resultat)} de mieux en caisse qu’au départ. Le propriétaire n’a rien eu à verser.`);
    // Apport exceptionnel demandé par l'A2R : toujours nommé, à côté du soutien ordinaire s'il y en a un.
    if (reglesDettes >= 2 && apportExceptionnel > 0) messages.push(`${LIBELLE_APPORT_A2R} : ${euros(apportExceptionnel)}.`);
  }
  return { ecritures, messages, confiance, prime, amende: ligue.amende, resultat, apport, decouvert: rond(decouvert) };
}

// Leviers de redressement (reprise de l'étude économie V2, PR #352/#353) : ce que le manager peut
// réellement changer d'ici la fin de saison, et ce que chaque choix rapporte à la prévision. Purement
// consultatif : rien n'est débité, et rien n'est inventé — ni prêt, ni recette nouvelle, ni pénalité.
//   solde : marge prévue en fin de saison (négative = manque) ; objectif : 'tresorerie' (la caisse
//     doit rester positive) ou 'proprietaire' (les pertes ne doivent pas dépasser ce qu'il comble) ;
//   reste : semaines restantes ; formationHebdo : formation payée chaque semaine ; devis : prochaines
//     installations (null sans devis) ; masseHebdo : salaires des joueurs par semaine ;
//   coutSalaire : ce que coûte, sur une semaine restante, 1 € de salaire hebdomadaire (cotisations et
//     paie sur 52 semaines comprises) ; amende, depassement : amende de la ligue encourue et
//     dépassement annuel de la masse salariale qui la provoque.
const PART_MASSE_GRAVE = 0.25; // au-delà d'un quart des salaires à libérer, la saison ne se sauve plus
function leviers({ solde, objectif = 'tresorerie', reste, formationHebdo = 0, devis = null, masseHebdo = 0, coutSalaire = 1, amende = 0, depassement = 0 }) {
  if (![solde, reste, formationHebdo, masseHebdo, coutSalaire, amende, depassement].every(Number.isFinite) || reste < 0 || coutSalaire <= 0 || !['tresorerie', 'proprietaire'].includes(objectif)) throw Error('Leviers de redressement : entrées invalides.');
  const manque = rond(Math.max(0, -solde)), liste = [];
  let restant = manque;
  if (amende > 0) {
    liste.push({ cle: 'amende', titre: `Repasser sous la limite salariale de la ligue : ${euros(depassement)} de masse annuelle en moins`, effet: rond(amende),
      contrepartie: 'Un ou plusieurs départs avant la dernière journée ; l’amende tombe entièrement.' });
    restant = Math.max(0, restant - amende);
  }
  if (manque > 0 && formationHebdo > 0 && reste > 0) {
    const effet = rond(formationHebdo * reste);
    liste.push({ cle: 'formation', titre: `Suspendre la formation payée (${euros(formationHebdo)} par semaine)`, effet, commande: { command: 'club_academy_investment', amount: 0 },
      contrepartie: 'Les jeunes du centre progressent moins vite jusqu’à la reprise de l’investissement.' });
    restant = Math.max(0, restant - effet);
  }
  const travaux = Number.isFinite(devis) && devis > 0 && solde - devis < 0;
  if (travaux) liste.push({ cle: 'installations', titre: `Différer les travaux d’installations (${euros(devis)})`, effet: 0, risque: rond(devis),
    contrepartie: 'La prévision ne les compte pas : les engager maintenant creuserait d’autant le résultat de la saison.' });
  let salaires = 0;
  if (restant > 0 && reste > 0) {
    salaires = Math.ceil(restant / (reste * coutSalaire) / 100) * 100;
    liste.push({ cle: 'salaires', titre: `Libérer environ ${euros(salaires)} de salaires par semaine`, effet: rond(restant),
      contrepartie: 'Vente, prêt ou fin de contrat négociée : un effectif plus court pour finir la saison.' });
  }
  const etat = manque === 0 ? (travaux ? 'vigilance' : 'serein') : reste === 0 ? 'tard' : restant === 0 ? 'facultatif' : salaires > masseHebdo * PART_MASSE_GRAVE ? 'grave' : 'effectif';
  const cible = objectif === 'proprietaire' ? 'les pertes dépasseront de ' + euros(manque) + ' ce que le propriétaire comblera' : 'la caisse finira la saison à ' + euros(manque) + ' sous zéro';
  const conclusion = {
    serein: 'La saison est financée : aucun levier n’est nécessaire.',
    vigilance: 'La saison est financée, mais les travaux d’installations la feraient basculer dans le rouge.',
    facultatif: `À ce rythme, ${cible}. Renoncer aux dépenses facultatives suffit à redresser la barre.`,
    effectif: `À ce rythme, ${cible}. Les dépenses facultatives ne suffisent pas : il faudra alléger la masse salariale.`,
    grave: `À ce rythme, ${cible}. Il faudrait libérer plus d’un quart des salaires : la saison se terminera probablement sur une perte que le propriétaire te reprochera.`,
    tard: `La saison s’achève : ${cible}. Il est trop tard pour la redresser ; la prochaine se prépare dès l’intersaison.`,
  }[etat];
  return { etat, objectif, manque, solde: rond(solde), salairesALiberer: salaires, leviers: liste, conclusion };
}

// Code exécuté dans le moteur du jeu : il branche ce budget sur les carrières marquées
// (state.startingSalaries), en France comme dans les carrières mondiales, et laisse les autres intactes.
// Attend dans le moteur : nativeClubBudget (ce module), nativeStartingSalaries, nativeLeagueEconomy.
const BRANCHEMENT = `
const financeWeekV1=financeWeek,worldWeeklyEconomyV1=worldWeeklyEconomy,ledgerEntryV1=ledgerEntry,worldNewSeasonV1=worldNewSeason,worldPrepareRenewalLiquidityV1=worldPrepareRenewalLiquidity,salaryDemandBreakdownV1=salaryDemandBreakdown;
const budgetFrance=()=>!!S.franceMode&&typeof CDFranceClubs!=='undefined'&&typeof CDFranceCompetition!=='undefined'&&CDFranceCompetition.active(S);
const budgetMonde=()=>!S.franceMode&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S);
const budgetReglesDettes=()=>budgetMonde()?(typeof nativeReglesDettesJournal==='undefined'?2:nativeReglesDettesJournal):1;
const budgetDettesCourantes=()=>budgetReglesDettes()>=2;
const budgetActifLu=()=>!!S&&S.startingSalaries!==undefined&&(budgetFrance()||budgetMonde());
// Dans une passe de lecture (recrueMemoAvec) : lus une fois.
const budgetActif=()=>typeof recrueMemoValeur==='function'?recrueMemoValeur('budget:actif',budgetActifLu):budgetActifLu();
const budgetCopie=x=>JSON.parse(JSON.stringify(x));
// Mémoires du budget (budget…Memo) : de simples raccourcis. Une valeur retrouvée doit être celle qu'un calcul frais
// donnerait à cet instant, sinon les comptes dérivent pendant la partie et une sauvegarde rechargée (mémoires vides) ne
// redonne pas la même suite (règle de Léo du 24/11/2026 : couper le jeu ne relance pas les dés). Leur clé porte donc
// toutes leurs entrées. Vérification (tests/budget-rechargement.cjs) : budgetMemoVerifier=n recalcule une valeur retrouvée sur n
// et note tout écart dans budgetMemoEcarts.
// budgetMemoVerifier : nombre de valeurs retrouvées entre deux vérifications de la même mémoire (1 : toutes), false : aucune.
let budgetMemoVerifier=false;const budgetMemoEcarts=[],budgetMemoRetrouvees=new Map();
const budgetMemoTexte=x=>JSON.stringify(x,(k,v)=>v instanceof Map?{map:[...v]}:v);
function budgetMemoRetrouve(nom,valeur,calcul){
 if(budgetMemoVerifier){const n=(budgetMemoRetrouvees.get(nom)||0)+1;budgetMemoRetrouvees.set(nom,n);if((n-1)%budgetMemoVerifier)return valeur;const frais=calcul();if(budgetMemoTexte(frais)!==budgetMemoTexte(valeur)&&budgetMemoEcarts.length<200)budgetMemoEcarts.push({nom,saison:S.season,semaine:S.worldMode?.week??null});}
 return valeur;
}
const budgetLigueLue=id=>budgetFrance()?CDFranceCompetition.leagueId(S,id):CDWorldCareer.leagueId(S,id);
const budgetLigue=id=>typeof recrueMemoValeur==='function'?recrueMemoValeur('budget:ligue:'+id,()=>budgetLigueLue(id)):budgetLigueLue(id);
// Carrière Monde : chaque club porte la billetterie annuelle de son stade (budgetBilletterieClub), lue par ses recettes prévues.
// Statut de chaque club (recettes, nativeClubBudget.recettes) : S.clubStatuts = {id: statut}, avancé une fois par intersaison
// (budgetStatutsAvancer) ; sans lui, le niveau noté au vote du budget (saison 1, anciennes sauvegardes), sinon le niveau.
// Il ne change donc jamais en cours de saison : les recettes du budget restent celles du vote.
const budgetStatuts=()=>{const s=S.clubStatuts,b=budgetLisible(S.clubBudget)?S.clubBudget.clubs:null;
 return S.clubs.map(c=>{const x=s?.[c.id];if(Number.isFinite(x))return x;const v=b?.[c.id]?.base;return Number.isFinite(v)?v:c.base;});};
// Intersaison : chaque statut fait un quart du chemin vers le niveau actuel du club (arrondi au centième).
const STATUT_LISSAGE=0.25;
function budgetStatutsAvancer(){
 if(budgetFrance())return;
 const avant=budgetStatuts(),statuts={};
 S.clubs.forEach((c,i)=>{statuts[c.id]=Math.round((avant[i]+STATUT_LISSAGE*(c.base-avant[i]))*100)/100;});
 S.clubStatuts=statuts;
}
const budgetForces=(liguesProjetees=null)=>{
 if(budgetFrance())return CDFranceClubs.clubs.map(c=>({id:c.id,division:CDFranceCompetition.leagueId(S,c.id),base:c.base}));
 const statuts=budgetStatuts(),ligues=liguesProjetees??S.clubs.map(c=>CDWorldCareer.leagueId(S,c.id));
 return S.clubs.map((c,i)=>{const f={id:c.id,division:ligues[i],base:c.base,statut:statuts[i]},b=budgetBilletterieClub(c,{statuts,ligues,i});if(Number.isFinite(b))f.billetterie=b;return f;});
};
const budgetSemaineNo=()=>S.franceMode?S.franceMode.week:S.worldMode.week;
// Avantages en nature du club joué (logement, nego-donnant.cjs) : payés avec les salaires et comptés dans le plafond.
// Un jeune du centre monté le temps d'un match n'a ni contrat ni salaire (décision de Léo du 31/12/2026) : il ne pèse
// pas sur la masse du club joué. Lignes de journal sans « jeunesDabord » : payé comme avant.
const budgetSalaireDu=(c,p)=>p.espoirLoan&&c.id===S.club&&globalThis.nativeAncienJeunesDabord!==true?0:p.salary;
const budgetMasse=c=>c.players.reduce((s,p)=>s+budgetSalaireDu(c,p),0)+(typeof negoAvantagesHebdo==='function'?negoAvantagesHebdo(c):0);
// Masse « engagée » : celle des contrats en cours plus les arrivées déjà signées pour le 1er juillet (accords d'achat, pré-contrats).
// C'est elle que l'écran d'accord compare au plafond ; Finances affiche la masse des contrats en cours (transferts à venir non comptés).
const masseEngagee=(c=club())=>budgetMasse(c)+(c.id===S.club&&typeof calJoueMouvements==='function'?calJoueMouvements().filter(x=>x.vers===S.club&&(x.type==='achat'||x.type==='precontrat')).reduce((n,x)=>n+(x.salaire||0),0):0);
// Source unique des masses salariales affichées (Finances, Club, Bureau) : trois mesures nommées, jamais confondues.
//   joueursHebdo : somme des salaires des contrats (base de 52 semaines, celle des tables de contrats) ;
//   verseHebdo : ce même salaire versé sur les semaines de gestion de la saison ; chargeHebdo : versé + cotisations.
const chiffresMasse=()=>{
 const joueurs=budgetMasse(club()),semaines=wageForecastWeeks(),rondCent=x=>Math.round(x/100)*100;
 if(!budgetActif())return {joueursHebdo:joueurs,verseHebdo:joueurs,chargeHebdo:joueurs,cotisationsHebdo:0,annuelle:joueurs*52,semainesDePaie:semaines,tauxCotisations:0};
 const verse=rondCent(joueurs*52/semaines),cotisations=rondCent(verse*nativeClubBudget.COTISATIONS);
 return {joueursHebdo:joueurs,verseHebdo:verse,chargeHebdo:verse+cotisations,cotisationsHebdo:cotisations,annuelle:joueurs*52,semainesDePaie:semaines,tauxCotisations:nativeClubBudget.COTISATIONS};
};
// Échéances de contrat du club joué : fin de la saison en cours, et horizon (cette saison ou la suivante).
const chiffresContrats=()=>{
 const c=club(),notres=c.players.filter(p=>!(typeof pretEntrantEst==='function'&&pretEntrantEst(p.id))),fin=notres.filter(p=>p.contractEnd===S.season),horizon=notres.filter(p=>Number.isFinite(p.contractEnd)&&p.contractEnd<=S.season+1);
 return {saison:S.season,horizonSaison:S.season+1,effectif:c.players.length,finDeSaison:fin,horizon};
};
// Effectif du centre d'un club : celui du club joué, sinon celui que l'ordinateur gère pour lui.
const budgetCentre=c=>{const jeunes=c.id===S.club?S.development?.academy:S.aiRoster?.academies?.find(a=>a.clubId===c.id)?.players;
 if(!Array.isArray(jeunes))return null;let juniors=0,espoirs=0;for(const p of jeunes)if(p.age<=17)juniors++;else espoirs++;return {juniors,espoirs};};
// Une passe de lecture : l'édition de la carrière et la division de chaque club ne sont relues qu'une fois par appel.
const budgetCredits=clubProjete=>recrueMemoAvec(()=>{const credits={};for(const c of S.clubs){const joueurs=c.id===clubProjete?.id?clubProjete.players:c.players,v=nativeClubBudget.creditAcademie(budgetLigue(c.id),joueurs,c.id);if(v)credits[c.id]=v;}return credits;});
const budgetTypes=()=>budgetLisible(S.clubBudget)?S.clubBudget.clubs.map(c=>c.type):null;
const budgetRemboursements=()=>{const r={};if(typeof nativeClubOwner!=='undefined')for(const [id,p] of Object.entries(S.pretsActionnaires||{}))r[id]=nativeClubOwner.remboursementSaison(p,S.season)||Math.min(p.restant||0,p.annuite||0);return r;};
// Demandées à chaque joueur étudié par un club géré : gardées tant que la carrière, la saison et la force des clubs ne changent pas.
let budgetLimitesMemo=null;
// Limite de masse votée avec le budget de la saison (Monde, à partir de la saison 2) : le niveau de chaque club est celui
// noté à l'ouverture du budget (budgetOuvrir, juste après la remise à niveau des contrats). Le niveau qui bouge ensuite
// (arrivée des espoirs, aiRosterPopulationYouthIntake : ±2) ne recalcule plus la limite en cours de saison : les recettes
// étant réparties selon le rang de niveau dans la ligue, 2 points suffisaient à retirer 25 à 30 % de la limite d'un club
// de la Division d’accession anglaise ou de la Division fédérale française, juste après qu'il eut été recalé dessous (mesure du 20/11/2026). Sauvegarde sans niveau
// noté : niveau actuel, comme avant.
// La billetterie du club (budgetBilletterieClub : abonnés estimés et rang de réputation) est elle aussi lue avec ce niveau
// noté : lue avec le niveau actuel, elle faisait bouger la limite en cours de saison ; seule l'ancienne mémoire (clé : somme
// des niveaux notés) la figeait, à une valeur que la partie d'une traite et une sauvegarde rechargée ne notaient pas au même
// moment (mesure du 24/11/2026 : 88 limites sur 120 différentes en saison 2, graine 2026).
// Depuis le 25/11/2026, ses recettes et sa billetterie sont lues avec son statut (budgetStatuts), qui ne bouge qu'à
// l'intersaison : les forces du budget sont celles des limites, saison 1 comprise.
const budgetForcesLimites=()=>budgetForces();
// Règlement officiel 2026-27 (S.reglesOfficielles, posée à la création seulement) : plafond salarial par saison.
const budgetReglesLnr=()=>S?.reglesOfficielles?.version===1;
const budgetPlafondLigue=(division,saison=S.season)=>nativeLeagueEconomy.plafondSalarial(division,saison,budgetReglesLnr());
const budgetLimites=(creation,clubProjete)=>{
 const entrees=()=>({forces:budgetForcesLimites(creation),types:budgetTypes(),credits:budgetCredits(clubProjete),remboursements:budgetRemboursements()});
 const calcul=(x=entrees())=>nativeClubBudget.limites(x.forces,S.season,{creation:creation===true,types:x.types,credits:x.credits,remboursements:x.remboursements,reglesOfficielles:budgetReglesLnr()});
 // Clé complète : forces (division, niveau, billetterie), types de propriétaires, crédits de formation (effectifs) et
 // remboursements. L'ancienne clé (somme des niveaux) gardait la limite d'avant un départ de jeune formé ou un prêt.
 // Carrière Monde : clé « brute », relevée sans calculer la billetterie des clubs (budgetBilletterieClub, jusqu'à deux fois
 // par club et par appel : next_season passait de 10-13 s à 16-17 s, au-delà des 15 s de garde de la VM, mesure du
 // 25/11/2026). Elle porte tout ce que lisent ces forces : divisions, niveaux actuels, niveaux et divisions notés au vote
 // (niveau des limites et éventail des réputations), stades, réceptions, nom du club (abonnés estimés), puis types,
 // crédits et remboursements. Vérifiée comme les autres mémoires (budgetMemoVerifier).
 const m=budgetLimitesMemo,types=budgetTypes(),credits=budgetCredits(clubProjete),remboursements=budgetRemboursements();
 let brute=null;
 if(!budgetFrance()){
  const b=S.clubBudget,ligues=S.worldMode.leagues;
  brute=S.season+'|'+(creation===true)+'|'+S.club+'|'+(S.worldMode.fixtures?.length||0)+'|'+JSON.stringify(types)+'|'+JSON.stringify(credits)+'|'+JSON.stringify(remboursements);
  for(const k of Object.keys(ligues))brute+='|'+k+':'+ligues[k].members.join(',');
  if(types){/* budget lisible : déjà contrôlé par budgetTypes */brute+='|vote'+b.saison;for(const k of b.clubs)brute+='|v'+k.division+':'+k.base;}else brute+='|sans vote';
  brute+='|statuts'+JSON.stringify(S.clubStatuts??null);
  for(const c of S.clubs)brute+='|'+c.id+':'+c.base+':'+budgetCapacite(c)+':'+budgetReceptions(c.id)+':'+String(c.abbr??c.name??c.id);
  if(m&&m.etat===S&&m.brute===brute)return budgetMemoRetrouve('limites',m.valeur,()=>calcul());
 }
 const x={forces:budgetForcesLimites(creation),types,credits,remboursements};
 let cle=S.season+'|'+(creation===true)+'|'+S.club+'|'+JSON.stringify(x.types)+'|'+JSON.stringify(x.credits)+'|'+JSON.stringify(x.remboursements);
 for(const f of x.forces)cle+='|'+f.id+':'+f.division+':'+f.base+':'+(f.statut??'')+':'+(f.billetterie??'');
 if(m&&m.etat===S&&m.cle===cle){m.brute=brute;return budgetMemoRetrouve('limites',m.valeur,()=>calcul());}
 budgetLimitesMemo={etat:S,cle,brute,valeur:calcul(x)};
 return budgetLimitesMemo.valeur;
};
// Pour un plan de prolongations, le budget et le plafond lisent le même effectif de juillet.
function budgetBornesJuillet(c,ligues){
 const forces=budgetForces(ligues),types=budgetTypes(),remboursements=budgetRemboursements(),clubId=c.id;
 // Contrats de juillet : plafond de la saison suivante.
 const division=forces[clubId].division,plafondBrut=budgetPlafondLigue(division,S.season+1);
 const parCredit=new Map();
 return joueurs=>{
  const credit=nativeClubBudget.creditAcademie(division,joueurs,clubId);
  if(!parCredit.has(credit)){
   const l=nativeClubBudget.limites(forces,S.season,{types,credits:{[clubId]:credit},remboursements,clubId,reglesOfficielles:budgetReglesLnr(),saisonPlafond:S.season+1}).get(clubId);
   parCredit.set(credit,{limite:l?l.limite/52:Infinity,plafond:plafondBrut?(plafondBrut+credit)/52:Infinity});
  }
  return parCredit.get(credit);
 };
}
const budgetPlancherHebdo=()=>nativeStartingSalaries.plancherHebdo(S,budgetLigue(S.club));
// Premier contrat d'un jeune du centre du manager (carrières S.salairesCredibles) ; null : règle d'avant.
function salaireJeunePro(p,annees=1){return budgetActif()&&S.salairesCredibles===1?nativeStartingSalaries.jeune(S,budgetForcesDemande(),S.club,p,nativeLeagueEconomy,annees):null;}
// Salaire hebdomadaire le plus haut que le manager peut proposer à un joueur : le palier de son club dans un championnat
// sans plafond salarial (league-economy.cjs, salaireMaxPalier), jamais sous ce que le joueur demande (avec une marge), ni
// sous la contre-offre qu'il vient de faire, ni sous les montants de « demandes » (agent d'une affaire, pré-contrat).
// Championnat plafonné, carrière hors Monde ou ligne de journal sans marque vSalaireMax : la borne d'origine des contrats.
// Les clubs gérés ne la lisent pas.
function salaireMaxProposable(p,kind,demandes){
 const borne=CONTRACT_MAX_WEEKLY_WAGE;
 if(globalThis.nativeReglesSalaireMaxJournal===0||!budgetActif()||!budgetMonde()||!p)return borne;
 const palier=recrueMemoValeur('salaireMax:palier',()=>{const pays=CDWorldCareer.edition(S)?.registry?.clubs?.find(c=>c.id===S.club)?.country??null;return nativeLeagueEconomy.salaireMaxPalier(budgetLigue(S.club),pays,S.club);});
 if(palier===null)return borne;
 let demande=askingWage(p,kind);
 if(kind==='recruit'&&typeof recrueDemandeOuverture==='function')demande=Math.max(demande,recrueDemandeOuverture(p));
 if(kind==='renew')demande=Math.max(demande,p.salary);
 let max=Math.max(palier,Math.ceil(demande*nativeLeagueEconomy.SALAIRE_MAX_MARGE/100)*100);
 const t=S.economy?.talks?.[talkKey(p.id,kind)];
 if(t&&t.status==='counter'&&Number.isFinite(t.acceptedSalary))max=Math.max(max,t.acceptedSalary);
 for(const d of demandes||[])if(Number.isFinite(d))max=Math.max(max,d);
 return Math.min(borne,max);
}
// Refus d'une proposition au-dessus de ce maximum ('' : proposable, ou borne d'origine, que les commandes vérifient déjà).
const salaireMaxRefus=(p,kind,salaire,demandes)=>{const max=salaireMaxProposable(p,kind,demandes);return max<CONTRACT_MAX_WEEKLY_WAGE&&salaire>max?'Salaire maximum du club : '+money(max)+' par semaine.':'';};
// Champ salaryMax des projections (fiches de contrat, marché) : absent tant que la borne d'origine s'applique.
const salaireMaxVue=(p,kind,demandes)=>{const max=salaireMaxProposable(p,kind,demandes);return max<CONTRACT_MAX_WEEKLY_WAGE?{salaryMax:max}:{};};
// Classement, réceptions de saison régulière et réceptions restantes de chaque club, à l'instant présent.
// Calculé à chaque appel (un tri par division, peu coûteux) puis passé aux clubs de la semaine (worldWeeklyEconomy) :
// l'ancienne mémoire de la semaine (clé saison, semaine, matchs du manager) gardait le classement d'avant les
// résultats d'une journée sans match du manager.
function budgetRepere(){
 const classement={},receptions={},restantes={};
 if(budgetFrance()){
  for(const division of ['elite','accession']){
   const ordre=CDFranceCompetition.ranked(S,division),l=S.franceMode.leagues[division];
   ordre.forEach((c,i)=>{classement[c.id]={division,rang:c.played?i+1:Math.ceil(ordre.length/2),taille:ordre.length};receptions[c.id]=CDFranceCompetition.regularRounds(S,division)/2;
    restantes[c.id]=l.schedule.slice(l.round).filter(j=>j.some(p=>p[0]===c.id)).length;});
  }
 }else{
  for(const division of [...Object.keys(S.worldMode.leagues),'guest']){
   const ordre=CDWorldCareer.ranked(S,division);
   ordre.forEach((c,i)=>{classement[c.id]={division,rang:c.played?i+1:Math.ceil(ordre.length/2),taille:Math.max(2,ordre.length)};});
  }
  for(const f of S.worldMode.fixtures){
   if(f.phase!=='league'||f.neutral)continue;
   receptions[f.homeId]=(receptions[f.homeId]||0)+1;if(f.week>=S.worldMode.week)restantes[f.homeId]=(restantes[f.homeId]||0)+1;
  }
 }
 return {classement,receptions,restantes};
}
// Staff de chaque club (carrière Monde) : membres sous contrat avec le club, hors anciens membres historiques ; le club du
// manager ne repaie pas ceux que l'emploi rémunéré (staff-employment.cjs) paie déjà. Relu à chaque appel : l'ancienne mémoire
// de la semaine (clé : nombre de membres) gardait un membre parti ou oubliait une recrue arrivée en échange.
// Identifiants des membres du club du manager payés par Staff par service (projection services[].enPlus), sinon vide.
function budgetStaffPostesEnPlus(){
 try{const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('staffServices'):null,v=d&&typeof d.project==='function'?d.project():null;
  return new Set((Array.isArray(v?.services)?v.services:[]).flatMap(x=>Array.isArray(x?.enPlus)?x.enPlus:[]));}catch(e){return new Set();}
}
function budgetEmploiStaff(){
 return budgetMonde()&&S.staffEmployment&&!globalThis.nativeAnciennePaieStaffMonde?nativeSystems.domain('staffEmployment'):null;
}
function budgetPaieStaff(c,semaineCloturee=false){
 const paie=budgetEmploiStaff()?.payrollForecast(S,c.id)??{hebdo:0,dejaAuForfait:0};
 const forfait=globalThis.CDStaffServices?.forfaitForecast(S,c.id);
 if(!forfait)return paie;
 return {hebdo:paie.hebdo+forfait.hebdo,dejaAuForfait:paie.dejaAuForfait+(semaineCloturee?0:forfait.dejaAuForfait),...(semaineCloturee?{}:{semaineOuverte:true})};
}
// Semaine ouverte, séance jouée : la clôture débitera la paie ordinaire fixée par la séance (reçu, budgetStaff(c,true)), pas
// celle de la répartition du moment que la prévision compte sur toutes les semaines restantes. Écart de cette seule semaine,
// cotisations comprises (même formule que le staff dans la prévision). Journal d'avant previsionSemaineOuverte : aucun écart.
function budgetEcartSemaineStaff(c,actuel){
 if(c.id!==S.club||globalThis.nativeAncienPrevisionSemaineOuverte||!globalThis.CDStaffServices?.payesParSeance?.(S,c.id))return 0;
 const ecart=k=>k&&Number.isFinite(k.annuel)&&Number.isFinite(k.reference)?k.annuel-k.reference:0;
 return Math.round((ecart(actuel)-ecart(budgetStaff(c,true)))*(1+nativeClubBudget.COTISATIONS)/wageForecastWeeks()/100)*100;
}
// cloture : paie ordinaire débitée par la clôture de la semaine (budgetSemaine) ; ailleurs, répartition actuelle.
function budgetStaff(c,cloture=false){
 if(budgetFrance()||!Array.isArray(S.staffCareer?.people))return null;
 let gens=[];for(const p of S.staffCareer.people.flat())if(p&&p.historical!==true&&p.clubId===c.id)gens.push(p);
 if(!gens.length)return null;
 // Staff par service (PR #1192, postes en plus) : les membres tenant un poste en plus y sont payés au forfait du service
 // (« Salaires du staff · postes en plus ») ; ils ne sont pas payés une seconde fois ici. Lu sur sa projection publique.
 // Clôture d'une semaine dont la séance a laissé un reçu nominatif : exactement les renforts qu'elle a payés.
 if(c.id===S.club&&S.staffServices){const ids=(cloture?globalThis.CDStaffServices?.payesParSeance?.(S,c.id):null)??budgetStaffPostesEnPlus();if(ids.size)gens=gens.filter(p=>!ids.has(p.id));}
 const emploi=budgetEmploiStaff();
 // Un ancien journal doit retrouver les charges ordinaires effectivement comptées à l'époque.
 const contrats=emploi?emploi.contractsFor(S,c.id):c.id===S.club?S.staffEmployment?.contracts.filter(k=>k&&k.clubId===c.id&&k.endSeason>=S.season):null;
 const payes=new Set(contrats?.map(k=>k.staffId)),division=budgetLigue(c.id),base=S.clubBudget?.clubs?.[c.id]?.base;
 const masse=personnes=>nativeClubBudget.masseStaff(personnes,division,Number.isFinite(base)?base:c.base);
 const r=masse(payes.size?gens.filter(p=>!payes.has(p.id)):gens);
 if(emploi&&payes.size){
  // L'adoption remplace la paie ordinaire, en conservant la référence retranchée du fonctionnement et le calcul du train de vie.
  const adoptes=masse(gens.filter(p=>payes.has(p.id)));
  if(adoptes.membres)return {annuel:r.annuel,reference:r.reference+adoptes.reference,annuelAvantAdoption:r.annuel+adoptes.annuel};
 }
 return r.membres?{annuel:r.annuel,reference:r.reference}:null;
}
// Billetterie réelle (carrière Monde) : prix du billet (division et politique du club ; les clubs gérés restent à la politique
// équilibrée), abonnés (ceux du club du manager, sinon l'estimation par la capacité et le rang), capacité réelle du stade.
// Réceptions de saison régulière d'un club cette saison (calendrier), recomptées quand le calendrier change.
let budgetReceptionsMemo=null;
const budgetReceptionsCompte=()=>{const n=new Map();for(const f of S.worldMode?.fixtures||[]){if(f.phase!=='league'||f.neutral)continue;n.set(f.homeId,(n.get(f.homeId)||0)+1);}return n;};
function budgetReceptions(id){
 const fixtures=S.worldMode?.fixtures,m=budgetReceptionsMemo,cle=S.season+'|'+(fixtures?.length||0);
 if(m&&m.etat===S&&m.fixtures===fixtures&&m.cle===cle)return budgetMemoRetrouve('receptions',m.n,budgetReceptionsCompte).get(id)||0;
 budgetReceptionsMemo={etat:S,fixtures,cle,n:budgetReceptionsCompte()};
 return budgetReceptionsMemo.n.get(id)||0;
}
// Billetterie d'une saison type du club (budget voté) : stade, abonnés estimés, billet de la division au prix équilibré ;
// null pour un club sans réception de championnat (clubs invités) : il garde la part « billetterie » du modèle.
// statut : {statuts, ligues, i} (budgetForces) : billetterie du budget, lue avec le statut du club (abonnés estimés) et son rang
// de statut dans sa division (réputation : prix de référence et appétit du public), comme ses autres recettes ; sans lui, le niveau.
function budgetBilletterieClub(c,statut=null){
 const division=statut?statut.ligues[statut.i]:CDWorldCareer.leagueId(S,c.id);if(!nativeClubBudget.DIVISIONS[division])return null;
 const receptions=budgetReceptions(c.id);if(!receptions)return null;
 const capacite=budgetCapacite(c);
 let base=c.base,rep;
 if(statut){
  base=statut.statuts[statut.i];let min=base,max=base;
  statut.ligues.forEach((d,j)=>{if(d===division){min=Math.min(min,statut.statuts[j]);max=Math.max(max,statut.statuts[j]);}});
  rep=max>min?(base-min)/(max-min):0.5;
 }
 return nativeClubBudget.billetterieAnnuelle({capacite,abonnes:nativeClubBudget.abonnesEstimes(capacite,base,budgetCleAbonnes(c)),prix:budgetPrixReference(c,rep,division).base,receptions,demande:budgetDemande(c,rep,division)});
}
const budgetPolitique=c=>c.id===S.club&&S.v111to116&&typeof S.v111to116.price==='string'?S.v111to116.price:'equilibree';
// Tirage des abonnés estimés : il suit le sigle. Le club 17, renommé le 07/12/2026, garde le tirage d'avant (même public).
const budgetCleAbonnes=c=>{const abbr=typeof nativeClubCree!=='undefined'?nativeClubCree.cle(S,c):c.abbr;return abbr==='CAX'?'CCX':String(abbr??c.name??c.id);};
const budgetCapacite=c=>Number.isInteger(c.stadiumCapacity)&&c.stadiumCapacity>0?c.stadiumCapacity:typeof CDWorldStadiumCapacities!=='undefined'&&Number.isInteger(CDWorldStadiumCapacities[c.id])?CDWorldStadiumCapacities[c.id]:12000;
const budgetAccueil=id=>typeof investAccueil==='function'?nativeClubInvestments.facteurAccueil(investAccueil(id)):1;
// Prix de la saison du club du manager (choix de Léo du 23/11/2026) : S.billetterie = {version:1, saison, base, abonnement,
// affiche, delegue}. Trois prix fixés pour la saison : billet de base, abonnement saison, billet des grosses affiches (derby,
// club plus fort, phase finale) ; null = prix de la division (préréglage de la politique de prix pour le billet). delegue : les
// trois prix sont confiés au responsable de la billetterie (budgetResponsable), qui applique ses conseils.
const budgetBilletterieEtat=()=>{const b=S.billetterie;return b&&b.version===1?b:null;};
// Prix de référence de la division : billet, abonnement (billet × 70 % × réceptions), grosse affiche (billet × 1,5).
// Prix « juste » de chaque club (précision de Léo du 23/11/2026) : celui de sa division, surtout ajusté à sa réputation (rang de
// sa base dans la division, 0 à 1, budgetReputation : prix × 0,75 pour le plus modeste à × 1,3 pour le plus réputé). L'affluence réagit au prix autour de
// cette référence, le conseil du staff tend vers elle ; elle n'est jamais affichée.
// Éventail de la division : niveaux notés avec le budget de la saison (budgetOuvrir, S.clubBudget.clubs[].base et division),
// donc le même toute la saison et relu tel quel dans une sauvegarde. Le niveau du club, lui, est l'actuel. Sans budget de la
// saison (création, bascule), niveaux actuels. L'ancienne mémoire de saison gardait l'éventail du premier appel, que la
// partie d'une traite et une sauvegarde rechargée ne notaient pas au même moment (affluences et recettes divergentes).
let budgetReputationMemo=null;
function budgetEventailCalcul(b){
 if(budgetFrance()||!budgetLisible(b)||b.saison!==S.season||!b.clubs.every(k=>Number.isFinite(k.base)))return null;
 const parDivision=new Map();
 for(const k of b.clubs){const e=parDivision.get(k.division);if(e){e[0]=Math.min(e[0],k.base);e[1]=Math.max(e[1],k.base);}else parDivision.set(k.division,[k.base,k.base]);}
 return parDivision;
}
function budgetEventailVote(){
 const b=S.clubBudget,m=budgetReputationMemo;
 if(m&&m.etat===S&&m.budget===b&&m.saison===S.season)return budgetMemoRetrouve('eventail',m.parDivision,()=>budgetEventailCalcul(b));
 const parDivision=budgetEventailCalcul(b);
 if(parDivision)budgetReputationMemo={etat:S,budget:b,saison:S.season,parDivision};
 return parDivision;
}
function budgetReputation(c){
 const d=budgetLigue(c.id),vote=budgetEventailVote()?.get(d);
 let min,max;
 if(vote)[min,max]=vote;
 else{const bases=S.clubs.filter(x=>budgetLigue(x.id)===d).map(x=>x.base).filter(Number.isFinite);[min,max]=bases.length?[Math.min(...bases),Math.max(...bases)]:[c.base,c.base];}
 return max>min?Math.max(0,Math.min(1,(c.base-min)/(max-min))):0.5;
}
// Facteur de prix d'un club : × 0,75 (le plus modeste de sa division) à × 1,3 (le plus réputé).
// rep : réputation déjà connue (billetterie du budget, budgetBilletterieClub), sinon budgetReputation.
const budgetFacteurReputation=(c,rep)=>0.75+0.55*(Number.isFinite(rep)?rep:budgetReputation(c));
// Appétit du public occasionnel : celui de la division (league-economy.cjs, public), × 0,8 à × 1,2 selon la réputation.
const budgetDemande=(c,rep,division=budgetLigue(c.id))=>(nativeLeagueEconomy.CHAMPIONNATS[division]?.public??1)*(0.8+0.4*(Number.isFinite(rep)?rep:budgetReputation(c)));
function budgetPrixReference(c,rep,division=budgetLigue(c.id)){
 const billet=Math.max(1,Math.round(nativeClubBudget.prixBillet(division,'equilibree')*budgetFacteurReputation(c,rep)));
 return {base:billet,abonnement:Math.round(billet*nativeClubBudget.REMISE_ABONNEMENT*Math.max(1,budgetReceptions(c.id))),affiche:Math.round(billet*1.5)};
}
// Membre du staff qui tient la billetterie (le club n'a pas de directeur financier) : le meilleur de l'encadrement du club
// (team manager, direction et intendance), sinon le meilleur du staff.
function budgetResponsable(c){
 const gens=(S.staffCareer?.people||[]).flat().filter(p=>p&&p.clubId===c.id&&p.historical!==true);
 if(!gens.length)return null;
 const parNiveau=(x,y)=>(y.level||0)-(x.level||0)||(x.id<y.id?-1:1),encadrement=gens.filter(p=>p.role==='support').sort(parNiveau);
 // Billetterie confiée à un membre choisi (responsabilites.cjs) : c'est lui qui estime.
 const choisi=c.id===S.club&&typeof nativeResponsableActeur==='function'?nativeResponsableActeur('billets'):null;
 const p=choisi||encadrement[0]||gens.sort(parNiveau)[0];
 // Fiche réduite pour le portrait de l'écran (mêmes champs que l'annuaire du staff).
 const fiche=Object.fromEntries(['id','name','role','roleLabel','age','appearanceId','appearanceAge','appearanceBankVersion','portraitStatus','identityStatus','sourceKind','level'].filter(k=>p[k]!==undefined).map(k=>[k,p[k]]));
 return {id:p.id,nom:p.name,niveau:Number.isFinite(p.level)?typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'nego',S):p.level:55,fiche};
}
// Grosse affiche : phase finale, derby, ou adversaire nettement plus fort (base + 5) ou parmi les grands (base 80 et plus).
function budgetAffiche(c,f){
 if(!f)return false;
 if(f.phase&&f.phase!=='league'&&f.phase!=='pool')return true;
 const autre=f.homeId===c.id?f.awayId:f.homeId,o=S.clubs[autre];
 if(typeof isDerby==='function'&&Number.isInteger(autre)&&isDerby(S,c.id,autre))return true;
 return !!o&&Number.isFinite(o.base)&&(o.base>=80||o.base>=(c.base||0)+5);
}
// Abonnés : ceux du club (campagnes comprises) ou l'estimation par le stade et le rang, puis le prix de l'abonnement :
// moins cher, il en attire plus (élasticité 0,5), plus cher, il en perd vite (2) ; au plus 90 % des places.
function budgetAbonnes(c,capacite=budgetCapacite(c),prixAbonnement=null){
 const socle=c.id===S.club&&Number.isInteger(S.v111to116?.subscribers)?Math.min(capacite,S.v111to116.subscribers):nativeClubBudget.abonnesEstimes(capacite,c.base,budgetCleAbonnes(c));
 const ref=budgetPrixReference(c).abonnement,prix=prixAbonnement??budgetPrixSaison(c).abonnement,r=prix/ref;
 const facteur=Math.max(0.4,Math.min(1.3,r<=1?r**-0.5:r**-2));
 return Math.min(Math.round(capacite*0.9),Math.round(socle*facteur));
}
// Spectateurs d'une réception (affluence du compte rendu, world-career.cjs, et billetterie) : la demande du match au prix du
// billet (grosse affiche : plus de demande, prix des grosses affiches), jamais moins que les abonnés présents, au plus la capacité.
function budgetSpectateurs(c,f,{alea=null,resultats=null,prix=null,affiche=null,abonnes=null,saison=null,humeur}={}){
 const capacite=budgetCapacite(c),grosse=affiche??budgetAffiche(c,f),ref=budgetPrixReference(c).base;saison=saison??budgetPrixSaison(c);
 const n=nativeClubBudget.spectateurs({capacite,resultats:resultats??(Array.isArray(c.form)?c.form.slice(-5):[]),cle:c.id+'|'+S.season+'|'+(f?.id??f?.fixtureId??''),phase:f?.phase||'league',
  accueil:budgetAccueil(c.id),humeur:humeur!==undefined?humeur:c.id===S.club?budgetHumeur():null,politique:(prix??(grosse?saison.affiche:saison.base))/ref,alea,affiche:grosse,abonnes:abonnes??budgetAbonnes(c,capacite,saison.abonnement),demande:budgetDemande(c)});
 // Imprévu (imprevus-carriere.cjs) : un match déplacé pour cause de gel perd une part de son public.
 return f&&S.imprevusVersion===1?nativeSystems.domain('imprevus').billetterie(S,c,f,n):n;
}
// Spectateurs de la rencontre f (world-career.cjs, affluenceMatch).
function budgetSpectateursMatch(c,f){return budgetSpectateurs(c,f);}
// Meilleurs prix de la saison (ce que vise le conseil du staff) : billet et grosse affiche maximisent la recette au guichet
// d'un match moyen ; l'abonnement maximise la recette des abonnements.
function budgetPrixOptimaux(c){
 const ref=budgetPrixReference(c),saison=budgetPrixSaison(c,true),capacite=budgetCapacite(c);
 const humeur=c.id===S.club?budgetHumeur():null,guichet=(prix,affiche,abonnes)=>nativeClubBudget.guichet({spectateurs:budgetSpectateurs(c,null,{alea:.5,resultats:['V','D'],prix,affiche,abonnes,saison,humeur}),abonnes,prix}).recette;
 const meilleur=(min,max,pas,valeur)=>{let m=min,v=-1;for(let p=min;p<=max;p+=pas){const x=valeur(p);if(x>v){v=x;m=p;}}return m;};
 const aboActuels=budgetAbonnes(c,capacite,saison.abonnement);
 const base=meilleur(Math.max(1,Math.round(ref.base*.5)),Math.round(ref.base*2.5),1,p=>guichet(p,false,aboActuels));
 const affiche=meilleur(Math.max(1,Math.round(ref.base*.5)),Math.round(ref.base*3.5),1,p=>guichet(p,true,aboActuels));
 const pas=Math.max(1,Math.round(ref.abonnement/100));
 const abonnement=meilleur(Math.max(1,Math.round(ref.abonnement*.3)),Math.round(ref.abonnement*1.6),pas,p=>budgetAbonnes(c,capacite,p)*p);
 return {base,abonnement,affiche};
}
// Conseils du responsable de la billetterie : le meilleur prix décalé selon son niveau (±30 % au niveau 45, ±5 % au niveau 85,
// jamais exact), un tirage par saison et par prix : parfois mieux que le manager, parfois moins bien.
let budgetConseilsMemo=null;
function budgetConseils(c){
 const r=budgetResponsable(c);if(!r)return null;
 // Clé : tout ce que lisent les meilleurs prix (budgetPrixOptimaux) et le conseil. L'ancienne clé (semaine, matchs du manager)
 // gardait des conseils calculés avec l'humeur, les abonnés ou l'accueil d'un autre jour de la semaine.
 const capacite=budgetCapacite(c),cle=JSON.stringify([S.season,c.id,c.base,r,budgetBilletterieEtat(),budgetPolitique(c),budgetPrixReference(c),capacite,
  c.id===S.club?budgetHumeur():null,budgetAccueil(c.id),budgetDemande(c),c.id===S.club?S.v111to116?.subscribers??null:null]);
 const calcul=()=>{const o=budgetPrixOptimaux(c);
  return {par:{name:r.nom,level:r.fiche.level??r.niveau,person:r.fiche},base:nativeClubBudget.conseilPrix(o.base,r.niveau,S.season+'|base|'+r.id),
   abonnement:nativeClubBudget.conseilPrix(o.abonnement,r.niveau,S.season+'|abonnement|'+r.id),affiche:nativeClubBudget.conseilPrix(o.affiche,r.niveau,S.season+'|affiche|'+r.id)};};
 const m=budgetConseilsMemo;
 if(m&&m.etat===S&&m.cle===cle)return budgetMemoRetrouve('conseils',m.valeur,calcul);
 budgetConseilsMemo={etat:S,cle,valeur:calcul()};
 return budgetConseilsMemo.valeur;
}
// Prix de la saison : ceux du manager, ceux du staff si la billetterie lui est confiée, sinon ceux de la division.
// sansDelegation : prix fixés à la main (le calcul des conseils ne se lit pas lui-même).
function budgetPrixSaison(c,sansDelegation=false){
 const ref=budgetPrixReference(c),b=c.id===S.club?budgetBilletterieEtat():null,prereglage=Math.max(1,Math.round(ref.base*nativeClubBudget.POLITIQUES_BILLET[budgetPolitique(c)].prix));
 // Clubs gérés : ils fixent eux-mêmes leurs prix autour de leur référence (±8 % propres au club et à la saison).
 if(c.id!==S.club){const v=1+0.16*(nativeLeagueEconomy.unite('prix|'+c.id+'|'+S.season)-0.5),k=x=>Math.max(1,Math.round(x*v));return {base:k(ref.base),abonnement:k(ref.abonnement),affiche:k(ref.affiche)};}
 if(!b)return {base:prereglage,abonnement:ref.abonnement,affiche:ref.affiche};
 if(b.delegue===true&&!sansDelegation){const k=budgetConseils(c);if(k)return {base:k.base,abonnement:k.abonnement,affiche:k.affiche};}
 return {base:Number.isInteger(b.base)?b.base:prereglage,abonnement:Number.isInteger(b.abonnement)?b.abonnement:ref.abonnement,affiche:Number.isInteger(b.affiche)?b.affiche:ref.affiche};
}
// {prix, abonnes, spectateurs, attendu, abonnementsHebdo} ; rencontre : réception de la semaine ({affluence} lue sur le résultat).
function budgetBillets(c,rencontre,repere){
 if(budgetFrance()||!budgetReceptions(c.id))return null;
 const capacite=budgetCapacite(c),saison=budgetPrixSaison(c),abonnes=budgetAbonnes(c,capacite,saison.abonnement);
 const chez=!!rencontre&&rencontre.pair[0]===c.id&&rencontre.neutral!==true,prix=chez&&budgetAffiche(c,rencontre)?saison.affiche:saison.base;
 const spectateurs=chez?(Number.isInteger(rencontre.affluence)?rencontre.affluence:budgetSpectateurs(c,rencontre)):null;
 // Match moyen de ce club : forme neutre, tirage médian, humeur, accueil et billet de base.
 const moyen=budgetSpectateurs(c,null,{alea:.5,resultats:['V','D'],prix:saison.base,affiche:false,abonnes}),attendu=nativeClubBudget.guichet({spectateurs:moyen,abonnes,prix:saison.base}).recette;
 // Abonnements de la saison, étalés sur les semaines comme les autres recettes de la saison.
 return {prix,abonnes,spectateurs,attendu,abonnementsHebdo:Math.round(abonnes*saison.abonnement/Math.max(1,wageForecastWeeks())/100)*100};
}
// Ce que l'écran Le public montre : les trois prix de la saison, les conseils du responsable de la billetterie, et SON ESTIMATION
// du prochain match à domicile et des abonnés (règle de Léo : jamais d'effet exact avant d'agir ; estimationStaff).
function budgetBilletterieVue(){
 if(!budgetActif()||budgetFrance()||!budgetReceptions(S.club))return null;
 const c=club(),capacite=budgetCapacite(c),b=budgetBilletterieEtat(),saison=budgetPrixSaison(c),ref=budgetPrixReference(c),abonnes=budgetAbonnes(c,capacite,saison.abonnement);
 const f=(S.worldMode?.fixtures||[]).filter(x=>x.homeId===c.id&&!x.neutral&&x.week>=S.worldMode.week&&!S.history.some(r=>r.fixtureId===x.id)).sort((x,y)=>x.week-y.week)[0]||null;
 const affiche=budgetAffiche(c,f),prix=affiche?saison.affiche:saison.base,g=nativeClubBudget.guichet({spectateurs:budgetSpectateurs(c,f),abonnes,prix});
 const r=budgetResponsable(c),niveau=r?r.niveau:45,cle=(f?.id??'saison')+'|'+[saison.base,saison.abonnement,saison.affiche].join('/')+'|'+(r?.id??'')+'|'+budgetSemaineNo();
 const spectateurs=Math.min(capacite,nativeClubBudget.estimationStaff(g.spectateurs,niveau,'public|'+cle)),recette=nativeClubBudget.estimationStaff(g.recette,niveau,'recette|'+cle,100);
 const aboEstimes=Math.min(capacite,nativeClubBudget.estimationStaff(abonnes,niveau,'abonnes|'+cle));
 const conseils=budgetConseils(c),adverse=f?S.clubs[f.homeId===c.id?f.awayId:f.homeId]:null;
 // Tendance de chaque prix, autour du prix juste du club (jamais affiché) : -2 à +2 sur le public (billet, grosse affiche)
 // ou sur les abonnés (abonnement) ; aucun chiffre.
 const tendance=f=>f>=1.12?2:f>=1.03?1:f>0.97?0:f>0.88?-1:-2,rAbo=saison.abonnement/ref.abonnement;
 const trends={base:tendance(nativeClubBudget.facteurPrix(saison.base/ref.base)),affiche:tendance(nativeClubBudget.facteurPrix(saison.affiche/ref.base,true)/nativeClubBudget.facteurPrix(ref.affiche/ref.base,true)),abonnement:tendance(Math.max(0.4,Math.min(1.3,rAbo<=1?rAbo**-0.5:rAbo**-2)))};
 // Pistes des curseurs : autour du prix de la division (pas du club), pour ne rien dévoiler du prix juste.
 const div=nativeClubBudget.prixBillet(budgetLigue(c.id),'equilibree'),aboDiv=Math.round(div*nativeClubBudget.REMISE_ABONNEMENT*Math.max(1,budgetReceptions(c.id)));
 const ranges={base:{min:Math.max(1,Math.round(div*.4)),max:Math.round(div*2.5),step:1},affiche:{min:Math.max(1,Math.round(div*.6)),max:Math.round(div*4),step:1},abonnement:{min:Math.max(5,Math.round(aboDiv*.4/5)*5),max:Math.round(aboDiv*2.5/5)*5,step:5}};
 const presents=Math.min(spectateurs,Math.round(aboEstimes*nativeClubBudget.PRESENCE_ABONNES));
 return {capacity:capacite,trends,ranges,subscribersPresent:presents,ticketsSold:Math.max(0,spectateurs-presents),price:prix,prices:{base:saison.base,abonnement:saison.abonnement,affiche:saison.affiche},
  advice:conseils?{base:conseils.base,abonnement:conseils.abonnement,affiche:conseils.affiche}:null,estimatedBy:conseils?conseils.par:null,delegated:b?.delegue===true,
  expectedAttendance:spectateurs,expectedTicketRevenue:recette,expectedSubscribers:aboEstimes,demand:Math.round(100*spectateurs/capacite),
  bigMatch:affiche,fixtureId:f?.id??null,opponent:adverse?adverse.name:null,fixtureWeek:f?.week??null};
}
// Commandes du manager (club-strategy.cjs) : un des trois prix de la saison (club_ticket_price {kind, prix}) ou la billetterie
// confiée au staff (club_ticket_delegate {delegue}). Fixer un prix à la main reprend la billetterie au staff.
function budgetBilletterieCommande(command,p){
 if(!budgetActif()||budgetFrance()||!budgetReceptions(S.club))throw Error('Billetterie indisponible.');
 const b=S.billetterie=budgetBilletterieEtat()||{version:1,saison:S.season,base:null,abonnement:null,affiche:null,delegue:false};
 b.saison=S.season;
 if(command==='club_ticket_price'){
  const max=p.kind==='abonnement'?20000:500;
  if(!['base','abonnement','affiche'].includes(p.kind)||!Number.isInteger(p.prix)||p.prix<1||p.prix>max)throw Error('Prix invalide.');
  b[p.kind]=p.prix;b.delegue=false;
  // Le billet de base règle aussi l'humeur des familles (profil des tribunes) : préréglage le plus proche.
  if(p.kind==='base'&&typeof CDFanExperienceV111V116!=='undefined'){const r=p.prix/budgetPrixReference(club()).base,st=CDFanExperienceV111V116.ensure(S);if(st)st.price=r<=.8?'accessible':r>=1.25?'premium':'equilibree';}
 }else if(command==='club_ticket_delegate'){
  if(typeof p.delegue!=='boolean')throw Error('Choix invalide.');
  b.delegue=p.delegue;
 }else throw Error('Commande de billetterie inconnue.');
 return true;
}
// La masse comptée et son crédit restent associés si l'effectif change avant la clôture (fins de contrat).
// Crédit nul jamais écrit : champ absent = 0, l'état reste celui d'une partie sans crédit.
function budgetCompterCredit(compte,c){
 const credit=nativeClubBudget.CREDIT_ACADEMIE.divisions.includes(compte.division)?nativeClubBudget.creditAcademie(compte.division,c.players,c.id):0;
 if(credit)compte.creditAcademie=credit;else delete compte.creditAcademie;
}
// Un compte ouvert d'une ancienne sauvegarde n'a pas encore mémorisé le crédit de sa masse.
// Le retrouver sur l'effectif de l'exercice avant que les joueurs vieillissent ou partent.
// Un crédit nul est écrit ici (0) pour qu'une seconde capture, après les retours de prêt, ne le remplace pas ;
// la clôture, dans la même commande de fin de saison, retire ce 0.
function budgetCapturerCreditsAcademie(){
 const b=S.clubBudget;
 if(!budgetActif()||!budgetLisible(b)||b.saison!==S.season)return;
 for(const c of S.clubs){
  const compte=b.clubs[c.id];
  if(compte.clos!==true&&compte.creditAcademie==null&&nativeClubBudget.CREDIT_ACADEMIE.divisions.includes(compte.division))
   compte.creditAcademie=nativeClubBudget.creditAcademie(compte.division,c.players,c.id);
 }
}
// Dans les comptes ouverts avant le suivi de l'apport, la décision A2R conserve le montant déjà versé.
function budgetRetrouverApportA2R(compte,id,saison){
 if(budgetReglesDettes()===0||Number.isFinite(compte.apportExceptionnel))return;
 const d=S.a2r?.decisions?.[id];
 if(d?.saison===saison&&d.apport==='verse'&&Number.isFinite(d.montant))compte.apportExceptionnel=d.montant;
}
// Compte touché par le prêt de l'actionnaire ou par l'apport A2R : seul cas où les règles courantes changent la prévision.
const budgetPrevisionDettes=k=>k.remboursement>0||k.rembourse>0||k.rembourseAnticipe>0||k.apportExceptionnel>0;
function budgetCalculPrevision(forces,repere,paie=budgetPaieStaff(club())){
 const b=S.clubBudget,c=club(),compte=b.clubs[c.id],semaines=wageForecastWeeks(),k=repere.classement[c.id]||compte,staff=budgetStaff(c);
 const ecart=paie.semaineOuverte?budgetEcartSemaineStaff(c,staff):0;
 // Semaine close mais calendrier pas encore avancé : la réception de cette semaine est déjà dans les recettes du compte.
 const comptee=!globalThis.nativeAncienArgentVrai&&budgetMonde()&&b.semaines>S.worldMode.week&&S.worldMode.fixtures.some(f=>f.phase==='league'&&!f.neutral&&f.homeId===c.id&&f.week===S.worldMode.week)?1:0;
 return budgetCopie(nativeClubBudget.prevision({saison:b.saison,reglesOfficielles:budgetReglesLnr(),forces,clubId:c.id,compte,tresorerie:c.cash,masseHebdo:budgetMasse(c),semaines,reste:Math.max(0,semaines-b.semaines),monde:budgetMonde(),
  reglesDettes:budgetReglesDettes(),encoursPret:S.phase==='ended'?0:typeof pretRestant==='function'?pretRestant(c.id):null,
  receptions:repere.receptions[c.id]||12,receptionsRestantes:Math.max(0,(repere.restantes[c.id]||0)-comptee),rang:k.rang,taille:k.taille,billets:budgetBillets(c,null,repere),staff,formation:budgetCentre(c),
  creditAcademie:nativeClubBudget.creditAcademie(compte.division,c.players,c.id),
  // Joker médical d'un blessé en sélection (joker-medical.cjs) : hors plafond salarial.
  horsPlafond:typeof jokerMedicalHorsPlafondHebdo==='function'?jokerMedicalHorsPlafondHebdo(c.id)*52:0,paieNominative:paie.hebdo,forfaitDejaPaye:paie.dejaAuForfait+ecart}));
}
function budgetPrevoir(forces,repere,annoncer=true,semaineCloturee=false){
 const b=S.clubBudget,c=club(),compte=b.clubs[c.id],monde=budgetMonde();
 if(monde)budgetRetrouverApportA2R(compte,c.id,b.saison);
 const r=budgetCalculPrevision(forces,repere,budgetPaieStaff(c,semaineCloturee));
 b.prevision=r.prevision;
 // Marque posée seulement quand le prêt ou l'apport A2R change la prévision : sans eux, les règles courantes donnent la
 // même prévision que celles de main, et l'état reste celui de main (marque absente = rien à reprendre).
 if(budgetDettesCourantes()){if(budgetPrevisionDettes(compte))b.previsionVersion=2;else delete b.previsionVersion;}
 if(!annoncer)return;
 for(const a of r.alertes){const derniere=b.alertes[a.cle];if(derniere===undefined||b.semaines-derniere>=10){b.alertes[a.cle]=b.semaines;news(a.message);}}
}
function budgetRafraichirPrevision(){
 const b=S?.clubBudget;
 if(!S||!budgetDettesCourantes()||!budgetLisible(b)||b.saison!==S.season||b.clubs[S.club].clos)return false;
 budgetPrevoir(budgetForces(),budgetRepere(),false);
 return true;
}
function budgetReprendreFinances(){
 const b=S?.clubBudget;
 if(!b||b.previsionVersion===2||!budgetDettesCourantes()||!budgetLisible(b)||b.saison!==S.season||b.clubs[S.club].clos)return false;
 // Les anciennes ventes n'avaient pas de compteur séparé, et leur écriture peut être sortie des 100 dernières lignes
 // de la caisse. L'ancien moteur prélevait chaque semaine la même échéance : ce que le compteur de la saison dépasse
 // au-delà de ces prélèvements vient des ventes anticipées (annulations déjà déduites).
 const compte=b.clubs[S.club];
 // Sauvegarde de main : l'apport A2R versé n'est noté que dans la décision ; le retrouver avant de juger le compte.
 if(budgetMonde())budgetRetrouverApportA2R(compte,S.club,b.saison);
 if(!budgetPrevisionDettes(compte))return false;
 if(compte.rembourseAnticipe===undefined&&compte.rembourse>0&&compte.remboursement>0&&typeof pretRestant==='function'&&pretRestant(S.club)>0){
  const prelevements=Math.min(compte.rembourse,b.semaines*Math.round(compte.remboursement/wageForecastWeeks()/100)*100);
  const avances=compte.rembourse-prelevements;
  if(avances>0)compte.rembourseAnticipe=avances;
 }
 return budgetRafraichirPrevision();
}
// Une sauvegarde retouchée ne doit pas faire tomber la semaine : des comptes illisibles sont rouverts.
const budgetLisible=b=>!!b&&b.version===1&&Number.isInteger(b.saison)&&Number.isInteger(b.semaines)&&b.semaines>=0&&!!b.alertes&&typeof b.alertes==='object'&&!Array.isArray(b.alertes)&&Array.isArray(b.clubs)&&b.clubs.length===S.clubs.length&&
 b.clubs.every(c=>!!c&&Object.hasOwn(nativeClubBudget.PROPRIETAIRES,c.type)&&[c.enveloppe,c.depart,c.recettes,c.charges,c.salaires,c.masse].every(Number.isFinite)&&c.enveloppe>=0&&
  typeof c.division==='string'&&Object.hasOwn(nativeClubBudget.DIVISIONS,c.division)&&Number.isInteger(c.taille)&&c.taille>=2&&Number.isInteger(c.rang)&&c.rang>=1&&c.rang<=c.taille);
// Clubs gérés endettés (S.dettesEquilibre, carrières créées avec la règle) : ce que la saison doit dégager (duAnnuel), sinon 0.
// remboursement : échéance de la saison, connue dès l'ouverture ; elle reste visée même une fois le dernier versement fait.
function budgetDu(id,remboursement){
 if(S.dettesEquilibre!==1||id===S.club||!budgetMonde())return 0;
 return nativeClubBudget.duAnnuel({remboursement,crise:typeof detteDeCrise==='function'?detteDeCrise(id):0});
}
function budgetObjectif(forces,id){
 const k=S.clubBudget.clubs[id];return nativeClubBudget.objectifEndette(nativeClubBudget.objectifGestion(forces,id,k.type),budgetDu(id,k.remboursement));
}
function budgetDus(){
 if(S.dettesEquilibre!==1)return null;
 const dus={};for(const c of S.clubs){const du=budgetDu(c.id,typeof nativeClubOwner!=='undefined'?nativeClubOwner.remboursementSaison(S.pretsActionnaires?.[c.id],S.season):0);if(du>0)dus[c.id]=du;}
 return dus;
}
function budgetOuvrir(annoncer,nouvelleSaison=false){
 const forces=budgetForces(),types=budgetLisible(S.clubBudget)?S.clubBudget.clubs.map(c=>c.type):null;
 // Nouvelle saison seulement : l'excédent au-dessus de la réserve est réinvesti ou remonte à l'actionnaire.
 // Aide de la ligue aux relégués (S.aidesRelegation = {id:{depuis, saison}}, posée par worldNewSeason à la descente).
 const aides={};for(const [id,a] of Object.entries(S.aidesRelegation||{})){const v=nativeClubBudget.aideRelegation(budgetLigue(Number(id)),a?.depuis,S.season-a?.saison);if(v>0)aides[id]=v;}
 S.clubBudget=budgetCopie(nativeClubBudget.ouverture({forces,saison:S.season,types,excedents:nouvelleSaison===true,aides,dus:budgetDus(),joue:S.club,clubs:S.clubs.map(c=>({id:c.id,cash:c.cash,masse:budgetMasse(c)*52}))}));
 // Niveau des clubs noté avec le budget : la limite de masse de la saison en dépend (budgetForcesLimites).
 if(!budgetFrance())for(const c of S.clubs){const k=S.clubBudget.clubs[c.id];if(k)k.base=c.base;}
 // Prêt de l'actionnaire (club-owner.cjs) : remboursé au fil de la saison qui suit le prêt.
 if(typeof nativeClubOwner!=='undefined')for(const [id,p] of Object.entries(S.pretsActionnaires||{})){const k=S.clubBudget.clubs[id];if(k)k.remboursement=nativeClubOwner.remboursementSaison(p,S.season);}
 for(const c of S.clubs){
  const compte=S.clubBudget.clubs[c.id];budgetCompterCredit(compte,c);
  if(!(compte.dividende>0))continue;
  if(c.id===S.club)ledgerEntryV1('Dividende versé au groupe actionnaire',-compte.dividende);else c.cash-=compte.dividende;
 }
 if(annoncer){
  const compte=S.clubBudget.clubs[S.club];news(nativeClubBudget.annonce(compte));
  if(compte.dividende>0)news(nativeClubBudget.annonceDividende(compte.dividende));
  if(compte.investissement>0)news(nativeClubBudget.annonceInvestissement(compte.investissement,compte.reserve));
  if(compte.aideRelegation>0&&S.aidesRelegation?.[S.club])news(nativeClubBudget.annonceAideRelegation(compte.aideRelegation,S.season===S.aidesRelegation[S.club].saison));
 }
 budgetPrevoir(forces,budgetRepere());
}
function budgetEtat(){if(!budgetLisible(S.clubBudget)||S.clubBudget.saison!==S.season)budgetOuvrir(false);return S.clubBudget;}
// rencontre : {pair:[domicile,extérieur], neutral, phase, id, affluence} ou null. Une poule européenne compte comme une journée ordinaire.
// caisse : trésorerie du club avant la semaine (par défaut c.cash) ; ce qui l'a fait bouger hors budget depuis l'ouverture
// (indemnités, entretien) est la dépense que le train de vie ne refait pas (margeTrain).
function budgetSemaine(forces,repere,c,rencontre,libelle,caisse=c.cash){
 // Joueurs prêtés par ce club (prets-entrants.cjs) : la part de salaire qu'il garde reste dans sa masse facturée.
 const pretee=typeof pretsEntrantsMasse==='function'?pretsEntrantsMasse(c.id):0;
 const b=budgetEtat(),masse=budgetMasse(c)+pretee,billets=budgetBillets(c,rencontre,repere),k=b.clubs[c.id];
 // Le forfait de séance a déjà quitté la caisse. Son équivalent nominatif est débité plus bas.
 const forfait=c.id===S.club?budgetEmploiStaff()?.payrollForecast(S,c.id).forfaitAPayer??0:0;
 const semaines=wageForecastWeeks(),semaine=budgetSemaineNo(),rembourse=Number.isFinite(k.rembourse)?k.rembourse:0;
 const ecoulees=Number.isInteger(k.semainesComptees)?k.semainesComptees:null;
 const depense=Number.isFinite(caisse)?forfait-(caisse-k.depart-(k.recettes-k.charges)+rembourse):0;
 const ecritures=budgetCopie(nativeClubBudget.semaine({forces,clubId:c.id,masseHebdo:masse,semaines,receptions:repere.receptions[c.id]||12,
  domicile:!!rencontre&&rencontre.pair[0]===c.id,neutre:!!rencontre&&rencontre.neutral===true,phase:!rencontre||rencontre.phase==='pool'?'league':rencontre.phase,resultats:c.form.slice(-5),
  // Même train de vie pour le club joué que pour les clubs gérés (décision de Léo du 12 novembre) :
  // l'excédent de l'exercice est réinvesti à 70 % dans le staff et le fonctionnement, un déficit
  // au-delà de l'enveloppe du propriétaire est réduit par des économies.
  repere:S.season+'|'+semaine,gere:true,libelle,formation:budgetCentre(c),investissement:b.clubs[c.id].investissement||0,aideRelegation:b.clubs[c.id].aideRelegation||0,remboursement:k.remboursement||0,
  // Règles courantes : la vente anticipée réduit l'encours, pas les prélèvements dus sur l'annuité de la saison.
  encoursPret:budgetMonde()&&budgetReglesDettes()>0&&typeof pretRestant==='function'?pretRestant(c.id):null,derniereEcheance:semaine+1>=semaines,
  rembourse:budgetDettesCourantes()&&k.rembourseAnticipe>0?Math.max(0,rembourse-k.rembourseAnticipe):rembourse,
  // Recettes déjà comptées et semaines comptées : retard sur le budget voté (manqueRecettes), dont le train de vie tient compte.
  // Reliquat de l'aide de relégation à la dernière semaine : règles de contrats 3 et plus. Une journée écrite par main
  // (marquée 2 ou sans marque) est rejouée avec son échéancier (versements égaux, journal-aide-relegation-main.json).
  encaisse:k.recettes,ecoulees:ecoulees??0,derniereSemaine:contractRulesVersion()>=3&&(ecoulees??budgetSemaineNo())===semaines-1,
  // Clubs gérés d'un championnat encadré : l'excédent que vise leur budget n'est pas dépensé (le club joué fait ses propres choix).
  // Ailleurs, gestion par défaut (GESTION_DEFAUT) ; le club joué ne dépense pas en train de vie ce qui le ferait finir dans le rouge (plancher).
  marge:c.id===S.club?0:Math.max(0,budgetObjectif(forces,c.id)??0),objectif:c.id===S.club?null:budgetObjectif(forces,c.id),plancher:c.id===S.club?0:null,depense,classement:repere.classement[c.id]||null,
  // Accueil du stade relevé par les investissements des excédents (club-investments.cjs).
  accueil:typeof investAccueil==='function'?nativeClubInvestments.facteurAccueil(investAccueil(c.id)):1,
  // Humeur des supporters du club du manager (club-strategy.cjs) : public payant de ses réceptions.
  humeur:c.id===S.club?budgetHumeur():null,
  // Billetterie réelle (spectateurs × prix) et salaires du staff (choix de Léo du 23/11/2026), carrière Monde.
  billets,staff:budgetStaff(c,true)}));
 // Mode Monde : les recettes de guichet imprévues (série de victoires, phase finale) coûtent aussi des primes et des frais.
 if(!budgetFrance()){
  const compte=b.clubs[c.id],accueil=typeof investAccueil==='function'?nativeClubInvestments.facteurAccueil(investAccueil(c.id)):1;
  const frais=nativeClubBudget.fraisDeMatch(compte,nativeClubBudget.recettesImprevues(ecritures,{forces,clubId:c.id,receptions:repere.receptions[c.id]||12,accueil,billets}),
   nativeClubBudget.deficitPrevu(forces,c.id,masse*52));
  compte.imprevu=frais.imprevu;compte.fraisMatch=frais.fraisMatch;
  if(frais.montant>0)ecritures.push({title:libelle+' · '+nativeClubBudget.LIBELLE_FRAIS_MATCH,amount:-frais.montant});
 }
 nativeClubBudget.compter(b.clubs[c.id],ecritures,masse*52,repere.classement[c.id]||null);
 if(pretee>0)pretsEntrantsPaie(c.id,semaines,1+nativeClubBudget.COTISATIONS);
 budgetCompterCredit(k,c);
 if(typeof pretRembourser==='function')for(const e of ecritures)if(e.title.endsWith(nativeClubBudget.LIBELLE_REMBOURSEMENT))pretRembourser(c.id,-e.amount);
 return ecritures;
}
// Humeur des supporters du club du manager (0-100) ou null (domaine clubStrategy absent, club non géré).
function budgetHumeur(){try{const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubStrategy'):null;return d&&typeof d.humeur==='function'?d.humeur():null;}catch(e){return null;}}
financeWeek=function(m,won){
 if(!budgetActif())return financeWeekV1(m,won);
 const forces=budgetForces(),repere=budgetRepere(),f=budgetFrance()?CDFranceCompetition.userFixture(S):CDWorldCareer.userFixture(S);
 const joue=f&&!budgetFrance()?S.history.find(r=>r.fixtureId===f.id):null;
 const ecritures=budgetSemaine(forces,repere,club(),f?{pair:f.pair||[f.homeId,f.awayId],neutral:f.neutral,phase:f.phase,id:f.id,affluence:joue?.affluence}:null,label());
 budgetEmploiStaff()?.payroll(S,(s,id,montant,titre,forfait)=>{
  // Pour le club joué, les forfaits restent traités comme en séance dans le calcul du train de vie.
  s.clubBudget.clubs[id].charges+=id===s.club?montant-forfait:montant;
  if(id===s.club)ecritures.push({title:titre,amount:-montant});
  else s.clubs[id].cash-=montant;
 });
 ecritures.forEach(e=>club().cash+=e.amount);S.ledger.unshift(...ecritures);S.ledger=S.ledger.slice(0,100);careerSponsorWeek(won);
 S.clubBudget.semaines++;budgetPrevoir(forces,repere,true,true);
 if(club().cash<0){S.trust=clamp(S.trust-5,0,100);news('La trésorerie est négative. Le président demande de réduire les dépenses.')}
};
worldWeeklyEconomy=function(results){
 if(!budgetActif())return worldWeeklyEconomyV1(results);
 const avant=S.clubs.map(c=>c.cash);
 if(!worldWeeklyEconomyV1(results))return false;
 const forces=budgetForces(),repere=budgetRepere();
 for(const c of S.clubs){
  if(c.id===S.club)continue;
  const rencontre=results.find(r=>r.pair.includes(c.id))||null;
  c.cash=avant[c.id]-worldUpkeep(worldClub(c.id).facilities)+budgetSemaine(forces,repere,c,rencontre,'',avant[c.id]).reduce((s,e)=>s+e.amount,0);
 }
 return true;
};
// Historique de trésorerie : un relevé du solde du club à chaque semaine jouée (date du calendrier), gardé 70 semaines.
// L'écran Finances en tire le solde de fin de mois ; rien n'est reconstitué avant le premier relevé.
function soldeReleve(){
 try{
  const date=typeof CDWorldCareer!=='undefined'&&S.worldMode?CDWorldCareer.calendarToday(S):null;
  if(!date||!Number.isFinite(club().cash))return;
  const h=S.cashHistory=Array.isArray(S.cashHistory)?S.cashHistory:[],cash=Math.round(club().cash),dernier=h[h.length-1];
  if(dernier&&dernier.date===date)dernier.cash=cash;else h.push({date,saison:S.season,cash});
  if(h.length>70)h.splice(0,h.length-70);
 }catch(e){}
}
// Relevé hebdomadaire du groupe : moral du vestiaire et condition moyenne de l'effectif à chaque semaine jouée
// (même cadence que la trésorerie), gardé 70 semaines ; la mini-courbe au survol de ces chiffres en est tirée.
function groupeReleve(){
 try{
  const date=typeof CDWorldCareer!=='undefined'&&S.worldMode?CDWorldCareer.calendarToday(S):null;
  const joueurs=club()?.players||[];
  if(!date||!Number.isFinite(S.morale)||!joueurs.length)return;
  const condition=Math.round(joueurs.reduce((n,p)=>n+(Number.isFinite(p.condition)?p.condition:0),0)/joueurs.length);
  const h=S.groupHistory=Array.isArray(S.groupHistory)?S.groupHistory:[],dernier=h[h.length-1],releve={date,saison:S.season,morale:Math.round(S.morale),condition};
  // Confiance des joueurs envers le manager (relationships.cjs, groupTrust), même relevé : sa courbe se lit ici aussi.
  const rel=typeof nativeSystems!=='undefined'?nativeSystems.domain('relationships'):null,confiance=rel&&typeof rel.groupTrust==='function'?rel.groupTrust(S):null;
  if(Number.isInteger(confiance))releve.confiance=confiance;
  // Joueurs disponibles (ni blessés ni suspendus) à la fin de la semaine : courbe de l'infirmerie du récap de saison.
  // Ligne de journal sans la marque dispoHebdo (worker.cjs) : rien n'est ajouté, comme avant.
  if(globalThis.nativeAncienDispoHebdo!==true)releve.dispo=joueurs.filter(p=>!(p.injury>0)&&!(p.suspension>0)).length;
  if(dernier&&dernier.date===date)Object.assign(dernier,releve);else h.push(releve);
  if(h.length>70)h.splice(0,h.length-70);
 }catch(e){}
}
const budgetCalculCloture=(compte,tresorerie,joue,creditAcademie=0)=>nativeClubBudget.cloture({division:compte.division,compte:joue&&typeof jokerMedicalHorsPlafondCloture==='function'&&jokerMedicalHorsPlafondCloture(S.club,S.clubBudget?.saison??S.season)?{...compte,masse:compte.masse-jokerMedicalHorsPlafondCloture(S.club,S.clubBudget?.saison??S.season)}:compte,tresorerie,rang:compte.rang,taille:compte.taille,joue,creditAcademie,reglesDettes:budgetReglesDettes(),saison:S.clubBudget?.saison??S.season,reglesOfficielles:budgetReglesLnr()});
// Ce que la clôture versera à un club géré (prime de classement, amende, apport du propriétaire), sans rien écrire.
function budgetApportCloture(c){
 const compte=S.clubBudget?.clubs?.[c.id];
 if(!budgetLisible(S.clubBudget)||compte.clos===true)return 0;
 return budgetCalculCloture(compte,c.cash,false,compte.creditAcademie||0).ecritures.reduce((s,e)=>s+e.amount,0);
}
// Le récap anticipe les écritures de la saison close sans toucher à la caisse ni au grand livre.
function budgetBilanCloture(){
 const b=S.clubBudget;
 if(!budgetMonde())return null;
 // Carrière d'avant le budget de saison : pas de compte à clore, mais la bascule règle encore primes de prolongation et amende.
 if(!budgetActif()||!budgetLisible(b)||b.saison!==S.season)return {cash:nativeArreteClub(S).cash};
 const compte=b.clubs[S.club],quota=typeof CDJiff!=='undefined'?CDJiff.closingClub(S,S.club):null;
 const bonus=quota?.bonus||0,amende=quota?.fine||0;
 if(compte.clos===true)return {cash:nativeArreteClub(S).cash,recettes:compte.recettes+bonus,charges:compte.charges+amende};
 const bilan=nativeArreteClub(S);
 return {cash:bilan.cash,recettes:bilan.recettes+bonus,charges:bilan.charges+amende,resultat:bilan.resultat,quota:{bonus,amende}};
}
// Fin de saison : la prime de classement, la sanction éventuelle et l'apport du
// propriétaire remplacent le versement identique pour tous. Chaque club n'est clôturé qu'une fois.
function budgetCloturer(seulementGeres){
 const b=S.clubBudget;
 if(!budgetLisible(b)||(b.saison!==S.season&&b.saison!==S.season-1))return;
 for(const c of S.clubs){
  const compte=b.clubs[c.id],joue=c.id===S.club;
  if(compte.clos===true||(joue&&seulementGeres))continue;
  const creditAcademie=compte.creditAcademie||0;
  if(budgetMonde())budgetRetrouverApportA2R(compte,c.id,b.saison);
  const r=budgetCopie(budgetCalculCloture(compte,c.cash,joue,creditAcademie));
  compte.clos=true;
  if(!creditAcademie)delete compte.creditAcademie;
  // Propriétaire prêteur (club-owner.cjs) : l'apport devient un prêt, remboursé les saisons suivantes.
  if(r.apport>0&&typeof pretAccorder==='function')pretAccorder(c.id,compte,r.apport,b.saison);
  // Santé financière (club-finance-health.cjs) : résultat de la saison avant l'apport du propriétaire.
  if(typeof santeHistoriser==='function')santeHistoriser(c.id,r.resultat,b.saison);
  if(joue){r.ecritures.forEach(e=>ledgerEntryV1(e.title,e.amount));if(r.confiance)S.trust=clamp(S.trust+r.confiance,0,100);r.messages.forEach(m=>news(m));}
  else c.cash+=r.ecritures.reduce((s,e)=>s+e.amount,0);
 }
}
ledgerEntry=function(title,amount){
 if(budgetActif()&&title==='Financement de début de saison'&&amount===2500000)return budgetCloturer(false);
 return ledgerEntryV1(title,amount);
};
// Carrières mondiales : les clubs gérés sont clôturés avant les prolongations, à la place de leurs 2,5 M€.
worldPrepareRenewalLiquidity=function(){
 if(!budgetActif())return worldPrepareRenewalLiquidityV1();
 if(!budgetMonde()||S.phase!=='ended')throw Error('Financement international hors intersaison.');
 budgetCloturer(true);
 for(const c of S.clubs){if(c.id===S.club)continue;const info=worldClub(c.id);if(c.cash<0){info.debt+=-c.cash;c.cash=0;}}
};
// Aide de la ligue aux relégués : posée à la descente (division des comptes de la saison passée → division de la
// compétition), retirée quand le club quitte la division ou que l'aide est épuisée. S.aidesRelegation = {id:{depuis, saison}}.
function budgetPoserAidesRelegation(){
 if(!budgetLisible(S.clubBudget))return;
 const aides=S.aidesRelegation=S.aidesRelegation&&typeof S.aidesRelegation==='object'&&!Array.isArray(S.aidesRelegation)?S.aidesRelegation:{};
 for(const c of S.clubs){const avant=S.clubBudget.clubs[c.id].division,apres=budgetLigue(c.id);
  if(avant!==apres&&nativeClubBudget.aideRelegation(apres,avant,0)>0)aides[c.id]={depuis:avant,saison:S.season};
  else if(aides[c.id]&&nativeClubBudget.aideRelegation(apres,aides[c.id].depuis,S.season-aides[c.id].saison)<=0)delete aides[c.id];}
}
worldNewSeason=function(fundingAlreadyPaid){
 if(!budgetActif())return worldNewSeasonV1(fundingAlreadyPaid);
 const actif=worldActive();
 if(actif){
  const w=S.worldManagement;w.champion=null;w.lastFinance=null;
  for(const c of S.clubs){
   const joue=c.id===S.club;
   const info=worldClub(c.id);
   // Club joué : seul le club repris par le manager (mobilité) continue de rembourser la dette de crise qu'il portait ;
   // le manager resté dans son club garde la règle d'avant.
   const repris=joue&&S.managerMobility?.history?.at?.(-1)?.toClub===c.id;
   if(joue&&(!budgetDettesCourantes()||!repris||info.debt<=(typeof pretRestant==='function'?pretRestant(c.id):0)))continue;
   if(!joue&&c.cash<0){info.debt+=-c.cash;c.cash=0}
   // Le prêt de l'actionnaire (club-owner.cjs) a son propre échéancier, sans intérêts : seule la dette de crise passe ici.
   const pret=typeof pretRestant==='function'?Math.min(info.debt,pretRestant(c.id)):0,crise=info.debt-pret;
   // En Monde, annual borne l'échéance au solde de la dette après les intérêts et à la caisse disponible.
   const remboursement=budgetMonde()&&budgetReglesDettes()>0?250000:Math.min(250000,crise);
   const outcome=CDFinancialRecovery.annual({cash:c.cash,debt:crise,wageRoom:100000},{revenue:0,baseCosts:0,repayment:remboursement});
   info.debt=outcome.debt+pret;
   if(joue){
    if(outcome.repayment>0)ledgerEntryV1('Remboursement de la dette du club',-outcome.repayment);
    continue;
   }
   c.cash=outcome.cash;
   if(info.facilities<7&&info.debt===0&&c.cash>4500000&&w.yearbook.at(-1)?.standings.find(x=>x.id===c.id)?.position<=7){
    const quote=worldFacilityQuote(c.id);
    if(quote?.affordable){c.cash-=quote.cost;info.facilities++;w.upgrades.push({season:S.season,id:c.id,level:info.facilities,cost:quote.cost});}
   }
  }
  w.upgrades=w.upgrades.slice(-30);
 }
 // Statut des clubs (recettes de la saison qui s'ouvre) : un quart du chemin vers leur niveau, avant les limites du recalage.
 budgetStatutsAvancer();
 // Montées et descentes : la division de la saison passée est dans les comptes, la nouvelle dans la compétition.
 const mouvements=new Map(),E=nativeLeagueEconomy.CHAMPIONNATS;
 if(budgetLisible(S.clubBudget))for(const c of S.clubs){const avant=S.clubBudget.clubs[c.id].division,apres=budgetLigue(c.id);if(avant!==apres&&E[avant]&&E[apres]&&E[avant].reputation!==E[apres].reputation)mouvements.set(c.id,E[apres].reputation>E[avant].reputation?1:-1);}
 budgetPoserAidesRelegation();
 // Le club relégué perd ses joueurs trop forts pour sa nouvelle division, avant le recalage des salaires.
 const quittees=new Map([...mouvements.keys()].map(id=>[id,S.clubBudget.clubs[id].division]));
 if(mouvements.size&&typeof aiRosterRelegues==='function')aiRosterRelegues(mouvements,quittees);
 // Mécènes qui arrivent et qui partent (club-owner.cjs) : avant le recalage, qui suit le nouveau propriétaire.
 if(typeof proprietairesChanger==='function')proprietairesChanger();
 // Les clubs gérés remettent leurs contrats au niveau du marché, dans la limite de ce qu'ils s'autorisent.
 // Un club sous son effectif visé garde la place de ses recrues : sa masse recalée ne prend que la part
 // de sa limite qui correspond aux joueurs déjà sous contrat (sinon le recalage remplit toute la limite
 // et l'empêche de remplacer ses départs).
 const limitesRecalage=new Map();
 for(const [id,l] of budgetLimites(false)){
  const c=S.clubs.find(x=>x.id===id),cible=c&&id!==S.club&&typeof aiRosterTarget==='function'?aiRosterTarget(c):0;
  limitesRecalage.set(id,cible>c?.players.length?{...l,limite:Math.round(l.limite*c.players.length/cible)}:l);
 }
 nativeStartingSalaries.recaler(S,budgetForces(),nativeLeagueEconomy,{saufClub:S.club,mouvements,limites:limitesRecalage,plafondHebdo:CONTRACT_MAX_WEEKLY_WAGE});
 const sens=mouvements.get(S.club)||0;
 if(sens){
  const r=nativeStartingSalaries.clauses(S,S.club,sens,CONTRACT_MAX_WEEKLY_WAGE,budgetLigue(S.club));
  const apresClauses=r.apres-(r.haussePlancher??0),touchesClauses=r.touches-(r.misesAuPlancher??0);
  if(touchesClauses)news(nativeClubBudget.annonceClauses(sens,r.avant,apresClauses,touchesClauses));
  if(r.misesAuPlancher){
   const contrats=r.misesAuPlancher===1?'1 contrat a été relevé':r.misesAuPlancher+' contrats ont été relevés';
   news(nativeClubBudget.annonceMasseSalariale(apresClauses,r.apres,true),'Descente : '+contrats+' au salaire minimum.');
  }
 }
 budgetOuvrir(true,true);
 budgetMassesTenues();
 // Cette fonction remplace worldNewSeason : l'archive des rivalités, accrochée à l'ancienne, se fait donc ici (marque archivesRivalites).
 if(actif&&typeof CDInterclubWorld!=='undefined'&&globalThis.nativeAncienArchivesRivalites!==true)CDInterclubWorld.season(S,S.season-1);
 // Puis le promu recrute avec sa trésorerie et la limite de sa nouvelle division, et les objectifs suivent les effectifs.
 if(mouvements.size&&typeof aiRosterPromus==='function'){
  aiRosterPromus(mouvements);
  // Carrières S.mutationsPromus : il achète aussi à d'autres clubs, une fois la montée acquise.
  // Si le club du manager monte lui aussi (S.achatsPromu, fenetre-promu.cjs), ils passent tour par tour pendant sa fenêtre d'achat.
  if(!(typeof promuOuvrirFenetre==='function'&&promuOuvrirFenetre(mouvements))&&typeof aiRosterMutationsPromus==='function')aiRosterMutationsPromus(mouvements);
  if(typeof nativeClubDirections!=='undefined')nativeClubDirections.reclasser(mouvements);
 }
 return actif;
};
// Forces des clubs pour les demandes salariales : une projection en interroge des centaines d'affilée (marché, contrats).
// Même tableau tant que la carrière, les divisions et les forces des clubs sont inchangées (lu seulement par demande()).
let budgetForcesDemandeMemo=null;
// Pendant une projection (worker.cjs, nativeProjectionActive : numéro de la projection en cours), la carrière n'est pas
// modifiée : la clé vérifiée une fois vaut pour toute la projection.
const budgetForcesDemande=()=>{
 if(budgetFrance())return budgetForces();
 const projection=typeof nativeProjectionActive==='function'?nativeProjectionActive():0,m=budgetForcesDemandeMemo;
 if(projection&&m&&m.etat===S&&m.projection===projection)return budgetMemoRetrouve('forcesDemande',m.forces,budgetForces);
 // Clé : divisions, niveaux et stades des clubs, saison, budget voté (éventail des réputations) et calendrier (réceptions) :
 // tout ce que lit la billetterie de chaque club (budgetBilletterieClub).
 const ligues=S.worldMode.leagues,fixtures=S.worldMode.fixtures;let cle=S.season+'|'+(fixtures?.length||0)+'|'+S.clubs.length;
 for(const k of Object.keys(ligues))cle+='|'+k+':'+ligues[k].members.join(',');
 for(const c of S.clubs)cle+='|'+c.id+':'+c.base+':'+budgetCapacite(c);
 // Statuts des clubs (recettes et billetterie, budgetStatuts) : avancés à l'intersaison, avant le vote du nouveau budget.
 cle+='|'+JSON.stringify(S.clubStatuts??null);
 if(m&&m.etat===S&&m.cle===cle&&m.budget===S.clubBudget&&m.fixtures===fixtures){m.projection=projection;return budgetMemoRetrouve('forcesDemande',m.forces,budgetForces);}
 budgetForcesDemandeMemo={etat:S,cle,budget:S.clubBudget,fixtures,forces:budgetForces(),projection};return budgetForcesDemandeMemo.forces;
};
// Demande unique d'une recrue (vRecrue 1, décision du 04/12/2026) : la demande d'OUVERTURE de l'agent pour un joueur sous
// contrat dans un autre club part d'au moins son salaire actuel × 1,05 (affaires-transferts.json, recrue.plancherActuel),
// avant l'attrait du championnat, et jamais moins que son salaire actuel. Ce plancher ne vaut que le temps de
// recrueDemandeOuverture (liste « Entre clubs », recherche ciblée, demande d'ouverture du devis, pré-contrat) : le minimum
// de l'agent (reservationWage), ses contre-demandes, les paliers proposés et tous les contrôles d'argent gardent la règle
// de main. Ligne de journal sans marque vRecrue (moteur de main) : nativeReglesRecrueJournal === 0, aucun plancher.
const recrueRegleMain=()=>globalThis.nativeReglesRecrueJournal===0;
// Les vedettes refusent les petits clubs (choix de Léo, 07/12/2026) : un joueur nettement au-dessus de notre XV (moyenne de
// nos 15 meilleurs) ne vient pas, quel que soit le salaire. Sa force : le plus haut de son niveau et du niveau de ses
// qualités (certains joueurs libres déjà en carrière ont des qualités bien au-dessus de leur niveau). Un ambitieux accepte un
// écart plus petit, un moins ambitieux ou un joueur de 33 ans et plus un écart plus grand. Ligne de journal sans marque
// « vedettes » : moteur d'avant, personne ne refuse. Écart réglé à 5 points le 20/12/2026 (audit d'équilibre, choix de Léo :
// des joueurs notés 80 signaient au club 29 pour quelques milliers d'euros), donnée de affaires-transferts.json (vedette.ecart) ;
// une ligne de journal sans marque « vedettesEcart » se rejoue avec l'écart d'avant (VEDETTE_ECART).
// Entre l'écart réglé et l'écart d'avant, le joueur ne refuse que si un autre club, plus ambitieux, l'accueillerait : au-delà
// de l'écart d'avant il refuse toujours, comme avant.
const VEDETTE_ECART=10,VEDETTE_MOTIF='Il vise un club plus ambitieux.',VEDETTE_MARGE_QUALITES=22;
function vedetteRefus(p){
 if(globalThis.nativeAncienVedettes||!Number.isFinite(p?.rating))return '';
 // Occasion de marché (ai-roster-cycle.js) : pendant quelques semaines, il vient pour jouer, quelle que soit notre taille.
 if(typeof aiRosterOccasion==='function'&&aiRosterOccasion(p))return '';
 // Moyenne de nos 15 meilleurs : lue une fois par passe de la liste « Entre clubs » (recrueMemoValeur), même calcul.
 const moyenne=recrueMemoValeur('vedette:moyenne',()=>{const notes=(S?.clubs?.[S.club]?.players||[]).map(q=>q.rating).filter(Number.isFinite).sort((a,b)=>b-a).slice(0,15);return notes.length<15?null:notes.reduce((n,v)=>n+v,0)/notes.length;});
 if(moyenne===null)return '';
 let ambition=50;try{ambition=nativePotentialEvolution.traits(p).ambition;}catch(e){ambition=50;}
 const reglage=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.vedette?.ecart:null;
 const ecart=globalThis.nativeAncienEcartVedettes||!Number.isFinite(reglage)?VEDETTE_ECART:Math.min(reglage,VEDETTE_ECART);
 const ajuste=(ambition>=70?-2:ambition<=35?3:0)+(p.age>=33?6:0),seuil=moyenne+ecart+ajuste,seuilAncien=moyenne+VEDETTE_ECART+ajuste;
 let force=p.rating;
 // Niveau des qualités : seulement quand il peut changer la réponse (des milliers de joueurs dans la liste entre clubs).
 if(force<=seuil&&force+VEDETTE_MARGE_QUALITES>seuil&&typeof CDNiveauCalcule!=='undefined'){try{const n=recrueNiveauJoueur(p)?.niveau;if(Number.isFinite(n))force=Math.max(force,n);}catch(e){force=p.rating;}}
 if(force<=seuil)return '';
 if(force>seuilAncien)return VEDETTE_MOTIF;
 // Entre l'écart réglé et l'écart d'avant : il refuse seulement s'il vise un club plus ambitieux, c'est-à-dire s'il existe un
 // autre club dont les 15 meilleurs l'accueilleraient avec le même écart (le meilleur club du monde garde ses recrues).
 const meilleure=recrueMemoValeur('vedette:meilleure',()=>{let m=-Infinity;for(const c of S?.clubs||[]){if(!c||c.id===S.club||!Array.isArray(c.players))continue;const notes=c.players.map(q=>q.rating).filter(Number.isFinite).sort((a,b)=>b-a).slice(0,15);if(notes.length===15)m=Math.max(m,notes.reduce((n,v)=>n+v,0)/15);}return m;});
 return meilleure>moyenne&&force<=meilleure+ecart+ajuste?VEDETTE_MOTIF:'';
}

const recruePlancher=()=>{const v=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.recrue?.plancherActuel:null;return Number.isFinite(v)?v:1.05;};
// Joueurs des autres clubs (identifiants) : index refait quand un effectif change (tableau remplacé ou taille changée).
let recrueIndex={etat:null,club:-1,cles:[],ids:new Set()};
function recrueSousContrat(p){
 if(!S||!Array.isArray(S.clubs)||!p||typeof p.id!=='string')return false;
 // Dans une passe de lecture (recrueMemoAvec), les effectifs ne changent pas : fraîcheur vérifiée une fois.
 return recrueMemoValeur('sousContrat',recrueIdsAilleurs).has(p.id)&&Number.isFinite(p.salary)&&p.salary>0;
}
function recrueIdsAilleurs(){
 const x=recrueIndex;
 let frais=x.etat===S&&x.club===S.club&&x.cles.length===S.clubs.length*2;
 for(let i=0;frais&&i<S.clubs.length;i++){const l=S.clubs[i]?.players;frais=x.cles[2*i]===l&&x.cles[2*i+1]===(l?.length??-1);}
 if(!frais){
  const cles=[],ids=new Set();
  for(const c of S.clubs){const l=c?.players;cles.push(l,l?.length??-1);if(c&&c.id!==S.club&&Array.isArray(l))for(const q of l)if(q&&typeof q.id==='string')ids.add(q.id);}
  recrueIndex={etat:S,club:S.club,cles,ids};
 }
 return recrueIndex.ids;
}
let recruePlancherActif=false;
// askingWage(p,'recruit') avec le plancher de la demande d'ouverture (enveloppes du rôle, des notes et de l'agent comprises).
globalThis.recrueDemandeOuverture=p=>{if(recruePlancherActif)return askingWage(p,'recruit');recruePlancherActif=true;try{return askingWage(p,'recruit');}finally{recruePlancherActif=false;}};
// Mémoire d'une passe de lecture (liste « Entre clubs », recherche ciblée) : rien ne change dans la carrière pendant fn.
// recrueMemoValeur(cle, fn) : valeur calculée une fois par passe (index des affaires ouvertes, affaires-transferts.cjs).
let recrueMemo=null,recrueMemoValeurs=null;
globalThis.recrueMemoAvec=fn=>{if(recrueMemo)return fn();recrueMemo=[new Map(),new Map()];recrueMemoValeurs=new Map();try{return fn();}finally{recrueMemo=null;recrueMemoValeurs=null;}};
// fn hors de la passe en cours : ni lecture ni écriture de sa mémoire (state-versions.cjs, derive).
globalThis.recrueMemoSans=fn=>{const a=recrueMemo,b=recrueMemoValeurs;recrueMemo=null;recrueMemoValeurs=null;try{return fn();}finally{recrueMemo=a;recrueMemoValeurs=b;}};
// Premier élément de liste() dont le joueur est id et que garde(x) accepte, null sinon. Dans une passe : la liste (accords et
// pré-contrats, de plus en plus longue au fil des saisons) est rangée une fois par joueur, au lieu d'être parcourue pour
// chacun des milliers de joueurs lus.
globalThis.recrueMemoTrouver=(cle,liste,garde,id)=>{
 if(!recrueMemoValeurs)return liste().find(x=>x.playerId===id&&garde(x))||null;
 return recrueMemoValeur(cle,()=>{const m=new Map();for(const x of liste())if(!m.has(x.playerId)&&garde(x))m.set(x.playerId,x);return m;}).get(id)||null;
};
globalThis.recrueMemoValeur=(cle,fn)=>{if(!recrueMemoValeurs)return fn();if(!recrueMemoValeurs.has(cle))recrueMemoValeurs.set(cle,fn());return recrueMemoValeurs.get(cle);};
// Niveau calculé d'un joueur (niveau-calcule.cjs), lu par la vedette et par la lettre « Niv. » de la même ligne : une fois
// par joueur et par passe (même objet rendu, lu seulement ; une erreur est rendue telle quelle à chaque lecture).
globalThis.recrueNiveauJoueur=p=>{
 if(!recrueMemoValeurs||!p||typeof p!=='object')return CDNiveauCalcule.niveauJoueur(p);
 const m=recrueMemoValeur('niveaux',()=>new Map());let r=m.get(p);
 if(!r){try{r={v:CDNiveauCalcule.niveauJoueur(p)};}catch(e){r={e};}m.set(p,r);}
 if('e' in r)throw r.e;return r.v;
};
// Salaire demandé au club joué : même règle que les salaires de départ, puis l'attrait du championnat pour une recrue.
salaryDemandBreakdown=function(p,kind='renew',s=S){
 if(recrueMemo&&kind==='recruit'&&s===S&&p&&typeof p==='object'){
  const m=recrueMemo[recruePlancherActif?1:0],v=m.get(p);if(v)return v;
  const r=demandeOccasion(demandeSurcout(demandeLibreCredible(salaryDemandBreakdownRecrue(p,kind,s),p,kind,s),p,kind,s),p,kind,s);m.set(p,r);return r;
 }
 return demandeOccasion(demandeSurcout(demandeLibreCredible(salaryDemandBreakdownRecrue(p,kind,s),p,kind,s),p,kind,s),p,kind,s);
};
// Libres crédibles (audit du 28/12/2026, marque libresCredibles ; réglages affaires-transferts.json libre.credible) : un joueur
// sans club ne demande pas plus que ce que touchent ses pairs sous contrat (niveau à ±ecartNote, au rang « centile » des salaires),
// et rabat ses exigences de baisseParMois par mois sans club après moisSansBaisse, jusqu'à baisseMax.
function libresCredibles(){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.credible:null;
 return r&&globalThis.nativeAncienLibresCredibles!==true?r:null;
}
function salaireDesPairs(note,r,lu=recrueMemoValeur){
 const tous=lu('libres:pairs',()=>{const t=[];for(const c of S.clubs)for(const q of c.players)if(q.salary>0&&Number.isFinite(q.rating))t.push([q.rating,q.salary]);return t;});
 const n=Math.round(note);
 return lu('libres:pairs:'+n,()=>{
  let ecart=r.ecartNote,v=[];
  for(;ecart<100;ecart++){v=tous.filter(x=>Math.abs(x[0]-n)<=ecart);if(v.length>=r.pairsMin)break;}
  if(!v.length)return Infinity;
  const s=v.map(x=>x[1]).sort((a,b)=>a-b);
  return s[Math.min(s.length-1,Math.floor(r.centile*s.length))];
 });
}
function rabaisSansClub(p,r){
 const depuis=p.population?.availableSince;
 if(!Number.isFinite(depuis))return 1;
 const mois=Math.floor(Math.max(0,(S.season-depuis)*52+(S.round||0))/4);
 return Math.max(1-r.baisseMax,1-r.baisseParMois*Math.max(0,mois-r.moisSansBaisse));
}
function demandeLibreCredible(res,p,kind,s){
 const r=libresCredibles();
 if(!r||kind!=='recruit'||s!==S||!budgetActif()||!p||typeof p.id!=='string'||!Number.isFinite(res?.asked)||recrueSousContrat(p))return res;
 // Une demande au-dessus du maximum légal déjà annoncée dans la négociation de la semaine tient jusqu'à son terme.
 if(typeof talkKey==='function'&&S.economy?.talks?.[talkKey(p.id,'recruit')]?.demandeExterne)return res;
 const plancher=budgetPlancherHebdo();
 const asked=Math.max(plancher,Math.round(Math.min(res.asked,salaireDesPairs(p.rating,r))*rabaisSansClub(p,r)/10)*10);
 return asked<res.asked?{...res,asked}:res;
}
// Surcoût d'un futur titulaire (surcoutTitulaire, piste B) sur la demande finale, arrondi à la dizaine comme elle.
// Occasion de marché (ai-roster-cycle.js) : il veut jouer, sa demande reste à notre portée le temps de l'occasion.
function demandeOccasion(r,p,kind,s){
 if(kind!=='recruit'||s!==S||typeof aiRosterOccasion!=='function'||!aiRosterOccasion(p)||!Number.isFinite(r?.asked))return r;
 const asked=Math.min(r.asked,aiRosterOccasionSalaire());
 return asked<r.asked?{...r,asked}:r;
}
function demandeSurcout(r,p,kind,s){
 const k=kind==='renew'?1:surcoutTitulaire(p,s);
 return k===1||!Number.isFinite(r?.asked)?r:{...r,asked:Math.max(r.asked+10,Math.round(r.asked*k/10)*10)};
}
// La liste « Entre clubs » interroge des milliers de joueurs à chaque rafraîchissement : dans une passe, les forces et
// notre effectif sont lus une fois, et le salaire juste de chaque joueur calculé une fois (avec et sans plancher).
function recrueJuste(p){
 const justes=recrueMemoValeur('justes',()=>new Map());
 let juste=justes.get(p);
 if(juste===undefined)justes.set(p,juste=recrueMemoValeur('demandeur',()=>nativeStartingSalaries.demandeur(S,budgetForcesDemande(),S.club,nativeLeagueEconomy))(p));
 return juste;
}
function salaryDemandBreakdownRecrue(p,kind,s){
 // Dans une passe de lecture, la demande avec plancher (ouverture de l'agent) et sans plancher (son minimum) partagent le
 // calcul de base et l'attrait du championnat : calculés une fois par joueur (seul le plancher les distingue).
 const commun=recrueMemo&&kind==='recruit'&&s===S&&p&&typeof p==='object'?recrueMemoValeur('recrue:commun',()=>new Map()):null;
 let c=commun?commun.get(p):undefined;
 if(!c){c={r:salaryDemandBreakdownV1(p,kind,s)};if(commun)commun.set(p,c);}
 const r=c.r;
 const plancher=recruePlancherActif&&kind==='recruit'&&s===S&&!recrueRegleMain()&&recrueSousContrat(p)?p.salary*recruePlancher():0;
 if(s!==S||!budgetActif()||!p||typeof p.id!=='string')return plancher?{...r,asked:Math.max(r.asked,Math.round(plancher/10)*10)}:r;
 const juste=recrueMemo?recrueJuste(p):nativeStartingSalaries.demande(S,budgetForcesDemande(),S.club,p,nativeLeagueEconomy);
 if(kind==='renew'){const base=Math.max(p.salary,juste*nativeStartingSalaries.echelleProlongation(s,S.club));return {...r,base,asked:Math.max(p.salary,Math.round(base*(1+(r.modifier||0))/10)*10)};}
 const attrait=()=>{
  const clubNomme=nom=>typeof nativeClubCree!=='undefined'?nativeClubCree.designe(S,nom):S.clubs.find(x=>x.name===nom);
  const parNom=nom=>{const c=clubNomme(nom);return c?budgetLigue(c.id):null;},passe=nativeLeagueEconomy.dernierClub(p);
  return nativeLeagueEconomy.attrait({origine:nativeLeagueEconomy.origine(p,id=>S.clubs[id]?budgetLigue(id):null,parNom),destination:budgetLigue(S.club),joueurId:p.id,age:p.age,situation:nativeLeagueEconomy.situation(p,S.season,S.club,passe&&clubNomme(passe)?.id===S.club?passe:club().name)});
 };
 const a=c.a??(c.a=attrait());
 if(plancher)return {...r,base:juste,asked:Math.max(Math.ceil(p.salary/10)*10,Math.round(Math.max(juste,plancher)*a.multiplicateur/10)*10)};
 return {...r,base:juste,asked:Math.max(10,Math.round(juste*a.multiplicateur/10)*10)};
}
// Plancher des offres de contrat : le moteur refuse tout salaire sous 1 000 € par semaine. Pour les
// carrières marquées, la même fonction est reprise avec le plancher de la règle des salaires.
// Si le texte attendu n'y est plus, l'ancien plancher reste en place (un test le signale).
const budgetReprise=(fonction,ancien,nouveau)=>{const source=fonction.toString();return source.split(ancien).length===2?(0,eval)('('+source.replace(ancien,nouveau)+')'):null;};
const negotiateContractV1=negotiateContract,negotiateContractV2=budgetReprise(negotiateContract,'wage<1000','wage<budgetPlancherHebdo()');
negotiateContract=function(...args){return budgetActif()&&negotiateContractV2?negotiateContractV2(...args):negotiateContractV1(...args);};
const counterofferQuoteV1=counterofferQuote,counterofferQuoteV2=budgetReprise(counterofferQuote,'wage<1000','wage<budgetPlancherHebdo()');
counterofferQuote=function(s,request,horizon,priorityIndex){return s===S&&budgetActif()&&counterofferQuoteV2?counterofferQuoteV2(s,request,horizon,priorityIndex):counterofferQuoteV1(s,request,horizon,priorityIndex);};
// Clubs gérés : ce qu'ils s'autorisent en salaires suit les règles de la ligue et leurs moyens,
// plus l'ancienne fourchette fixe ; un joueur sans club vaut le salaire de son niveau.
const aiRosterWageLimitV1=aiRosterWageLimit,aiRosterPoolEntryV1=aiRosterPoolEntry,aiRosterSmallClubPlayerV1=aiRosterSmallClubPlayer;
aiRosterWageLimit=function(c){
 if(!budgetActif())return aiRosterWageLimitV1(c);
 // Ligne du journal sans marque vMarche : limite de main, lue sur l’effectif réel du club.
 const l=budgetLimites(S.season===1,globalThis.nativeReglesMarcheJournal===0?undefined:c).get(c.id);
 return l?Math.round(l.limite/52):aiRosterWageLimitV1(c);
};
// Plafond de la ligue d'un club géré (crédit de formation compris, comme sa limite) et plancher de contrat :
// les arrivées, renouvellements et retours de prêt s'y arrêtent avant que la retenue forcée ne serve.
const budgetPlafondAnnuel=(c,joueurs=c.players,l=budgetLigue(c.id),saison=S.season)=>{const p=budgetPlafondLigue(l,saison);return p?p+nativeClubBudget.creditAcademie(l,joueurs,c.id):null;};
const aiRosterLeagueCapV1=aiRosterLeagueCap,aiRosterFloorWageV1=aiRosterFloorWage;
aiRosterLeagueCap=function(c){const p=budgetActif()&&c.id!==S.club?budgetPlafondAnnuel(c):null;return p?Math.floor(p/52):aiRosterLeagueCapV1(c);};
aiRosterFloorWage=function(c){return budgetActif()?nativeStartingSalaries.plancherHebdo(S,budgetLigue(c.id)):aiRosterFloorWageV1(c);};
// Arrivée chez un club géré (urgence : poste non couvert, espoir promu faute de titulaire ; ou promotion au mérite) : sans plafond de ligue,
// elle passait à n'importe quel salaire (aiRosterFitWage : « l'urgence passe comme avant »). À la bascule, un club dont la
// moitié du groupe s'achève (contrats de départ de 3 ans, caisse trop basse pour prolonger) promouvait ses espoirs à 2 000 €
// par semaine, après la remise à niveau des contrats : 7 clubs de la Division d’accession anglaise et de la Division fédérale française finissaient 5 à 80 % au-dessus de
// leur limite (mesure du 20/11/2026). Le contrat d'urgence se signe au plus à ce qui reste sous la limite du club, jamais sous le plancher.
const aiRosterFitWageV1=aiRosterFitWage;
aiRosterFitWage=function(c,p,urgent=false){
 const ok=aiRosterFitWageV1(c,p,urgent);
 if(!ok||!budgetActif()||c.id===S.club||!p||!Number.isFinite(p.salary))return ok;
 // Le club garde de quoi remplir son groupe minimal au plancher (effectif minimal de 40, professional-depth) : sans cela, les
 // premiers espoirs promus épuisaient la limite et les 20 à 30 joueurs de complément qui suivaient la dépassaient.
 const dedans=c.players.some(q=>q.id===p.id),plancher=aiRosterFloorWage(c),minimum=typeof nativeProfessionalDepth!=='undefined'?nativeProfessionalDepth.minimum:0;
 const payroll=aiRosterPayroll(c)-(dedans?p.salary:0),aRemplir=Math.max(0,minimum-c.players.length-(dedans?0:1)),reste=aiRosterWageLimit(c)-payroll-aRemplir*plancher;
 if(p.salary<=reste)return ok;
 // Hors urgence (promotion au mérite, besoin de profondeur) : pas de promotion qui prendrait la place du groupe minimal.
 if(!urgent)return false;
 const wage=Math.max(plancher,Math.floor(reste/10)*10);
 if(wage<p.salary){p.salary=wage;aiRosterCapTally('urgence-sous-limite',c);}
 // Même au plancher, il ferait franchir la limite : un remplaçant bien payé lui laisse la place.
 if(aiRosterMasseTenue()){const trop=payroll+p.salary-aiRosterMasseMax(c);if(trop>0)aiRosterMakeRoom(c,trop,new Set([p.id]));}
 return ok;
};
// Masse tenue (décision de Léo du 29/12/2026, marque masseTenue ; dist/ai-roster-cycle.js) : Monde, budget de saison.
aiRosterMasseTenue=function(){return globalThis.nativeAncienMasseTenue!==true&&globalThis.nativeReglesMarcheJournal!==0&&budgetMonde()&&budgetActif();};
// Une fois les contrats remis à niveau (création, intersaison), les arrondis et les salaires au plancher laissaient un club
// jusqu'à 3 % au-dessus de sa limite : l'écart se reprend sur la part des salaires au-dessus du plancher.
function budgetMassesTenues(){
 if(!aiRosterMasseTenue())return 0;
 let n=0;
 for(const c of S.clubs)if(c.id!==S.club&&budgetMasseArrondir(c))n++;
 return n;
}
// Rabais proportionnel, 10 € à la fois, en commençant par les mieux payés. partMax : en cours de saison, seuls les restes de
// quelques euros se reprennent ainsi (1 % de la limite au plus) ; un vrai dépassement passe par des départs.
function budgetMasseArrondir(c,partMax=Infinity){
 const max=aiRosterMasseMax(c),trop=aiRosterPayroll(c)-max;if(trop<=0||trop>max*partMax)return false;
 const plancher=aiRosterFloorWage(c),libre=c.players.reduce((s,p)=>s+Math.max(0,p.salary-plancher),0);
 if(libre<=0)return false;
 let reste=trop;
 for(const p of c.players.slice().sort((a,b)=>b.salary-a.salary||(a.id<b.id?-1:1))){
  if(reste<=0)break;
  const dessus=p.salary-plancher;if(dessus<=0)break;
  const baisse=Math.min(dessus,Math.ceil(dessus*Math.min(1,trop/libre)/10)*10);
  p.salary-=baisse;reste-=baisse;
 }
 return true;
}
const budgetValeur=p=>{if(budgetActif()&&p&&typeof p.id==='string'&&Number.isFinite(p.rating)){p.salary=nativeStartingSalaries.marche(p);p.price=Math.max(0,Math.round(p.salary*2/1000)*1000);}return p;};
// Prime de signature d'un joueur libre (piste A, 21/12/2026, marque primeLibreValeur) : au moins une part de sa valeur sous
// contrat (affaires-transferts.json, libre : 15 % dès la note 75, progressive depuis 65), au lieu de deux semaines de salaire
// seulement (un titulaire noté 78 signait pour 6 000 à 13 000 € alors qu'il vaut environ 360 000 € sous contrat). Le club joué
// seul la paie (kind « recruit » : joueurs libres) ; ligne de journal sans la marque : règle d'avant. Appliqué au cœur de
// contractFee (dist/economy.js), sous les suppléments de clauses (clauses-contrat.cjs) et d'indemnité de formation.
// Même plancher pour la prime d'un pré-contrat (calendrier-mutations.cjs) : la valeur d'un contrat qui s'achève (transferValue × 0,65).
// Salaire demandé par un joueur qui serait titulaire chez nous (piste B, 21/12/2026, marque surcoutTitulaire) : un libre ou un
// joueur en fin de contrat (pré-contrat) classé parmi nos rangPlus meilleurs (roleNote) demande +15 % (rang 15) à +25 % (rang 1)
// au-dessus de son salaire de marché (affaires-transferts.json, libre.surcoutTitulaire). Appliqué au cœur de la demande
// (salaryDemandBreakdown ci-dessous : demande d'ouverture et minimum de l'agent), sous le rôle promis, les notes et le ton de
// l'agent (enveloppes d'askingWage) ; jamais aux clubs gérés, qui ne passent pas par cette demande.
function surcoutTitulaire(p,s){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.surcoutTitulaire:null;
 if(!r||globalThis.nativeAncienSurcoutTitulaire===true||!p?.id||typeof roleNote!=='function')return 1;
 const club=s?.clubs?.[s.club];
 if(!club?.players||(p.contractEnd!=null&&p.contractEnd!==s.season))return 1;
 // Notre effectif lu une fois par passe de lecture : la liste « Entre clubs » pose la question pour des milliers de joueurs.
 const lire=()=>({ids:new Set(club.players.map(q=>q.id)),notes:club.players.map(q=>roleNote(q))});
 const {ids,notes}=s===S?recrueMemoValeur('surcout:effectif',lire):lire();
 if(ids.has(p.id))return 1;
 const note=roleNote(p),rang=1+notes.filter(n=>n>note).length;
 if(rang>r.rangPlus)return 1;
 return 1+r.debut+(r.plein-r.debut)*(r.rangPlus-rang)/Math.max(1,r.rangPlus-1);
}
function primeValeurPlancher(p){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre:null;
 if(!r||globalThis.nativeAncienPrimeLibreValeur===true||!p?.dev||!Number.isFinite(p.rating))return 0;
 const part=r.partValeur*Math.max(0,Math.min(1,(p.rating-r.noteDebut)/Math.max(1,r.notePleine-r.noteDebut)));
 return part>0?Math.round(part*transferValue(p)/1000)*1000:0;
}
aiRosterSmallClubPlayer=function(slot,index){return budgetValeur(aiRosterSmallClubPlayerV1(slot,index));};
aiRosterPoolEntry=function(p,origin,clubId=null){if(budgetActif()&&origin!=='released')budgetValeur(p);return aiRosterPoolEntryV1(p,origin,clubId);};
// Un joueur libéré d'un club à échelle réduite (Division fédérale française, Japon…) arrive sur le marché libre avec son salaire de club,
// parfois sous le plancher de la règle : libre, il redemande au moins ce plancher (14 000 € par an, 270 € par semaine).
const aiRosterTrimFreeAgentsV1=aiRosterTrimFreeAgents;
aiRosterTrimFreeAgents=function(){
 if(budgetActif()&&S.economy&&Array.isArray(S.economy.freeAgents)){
  const plancher=nativeStartingSalaries.plancherHebdo(S,null);
  // Partie rechargée : la fiche du marché est une copie de celle du vivier. Les deux changent ensemble, sinon la sauvegarde est
  // refusée (« Identité du marché différente du vivier disponible »).
  const marche=new Map((S.market||[]).map(p=>[p.id,p]));
  const poser=(p,salary,price)=>{for(const q of [p,marche.get(p.id)])if(q){q.salary=salary;q.price=price;}};
  for(const p of S.economy.freeAgents)if(p&&Number.isFinite(p.salary)&&p.salary<plancher)poser(p,plancher,Math.max(p.price||0,Math.round(plancher*2/1000)*1000));
  // Le salaire d'un joueur sans club n'est plus celui de son ancien contrat : au plus sa valeur de marché et ce que touchent ses
  // pairs, moins le temps passé sans club (jamais en hausse : un nouvel appel ne cumule rien).
  const r=libresCredibles();
  // Les pairs sont les joueurs sous contrat : lus une fois pour tout le tri, et relus si le joueur corrigé est encore dans un
  // effectif (son salaire compte alors parmi eux).
  const pairs=new Map(),lu=(cle,fn)=>{if(!pairs.has(cle))pairs.set(cle,fn());return pairs.get(cle);};
  const sousContrat=r?new Set(S.clubs.flatMap(c=>c.players)):null;
  if(r)for(const p of S.economy.freeAgents){
   if(!p||!Number.isFinite(p.salary)||!Number.isFinite(p.rating))continue;
   const cible=Math.max(plancher,Math.round(Math.min(nativeStartingSalaries.marche(p),salaireDesPairs(p.rating,r,lu))*rabaisSansClub(p,r)/10)*10);
   if(cible<p.salary){if(sousContrat.has(p))pairs.clear();poser(p,cible,Math.max(0,Math.round(cible*2/1000)*1000));}
  }
 }
 return aiRosterTrimFreeAgentsV1();
};
// Renforts pour compléter la feuille de match du club joué (suite de #869 : des renforts au plancher, gardés
// plusieurs saisons, faisaient fondre la masse salariale de 7,4 à 0,35 M€ en trois saisons). Pour chaque place
// vide, le directeur sportif engage d'abord un joueur libre du poste, au salaire qu'il demande, si la masse
// que le club s'autorise le permet ; sinon un espoir monte, payé au salaire de son niveau. Dans les deux cas,
// un contrat de dépannage jusqu'à la fin de la saison : rien ne s'accumule au plancher d'une saison à l'autre.
const budgetJokerNiveau=c=>Math.max(55,c.base-12);
// Un joker doit pouvoir être aligné au prochain match : ni blessé, ni suspendu, ni parti en sélection. Sans cela le devis
// proposait un joueur que la feuille refuse, et « Signer les renforts » échouait (marque jokerQualifie).
function budgetJokerAbsent(p){
 if(globalThis.nativeAncienJokerQualifie===true)return p.injury>0;
 return !clubMatchEligible(p)||typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&!!CDWorldCareer.clubReleaseOn(S,p.id);
}
// noteAuPoste (second choix derrière les jeunes) : le libre est jugé à cette note, et écarté s'il n'en a pas. Sans elle,
// rien ne change : note générale.
function budgetJoker(slot,exclus,minimum=0,noteAuPoste=null){
 const c=club(),l=budgetLimites(false).get(c.id),limite=l?l.limite:Infinity,masse=budgetMasse(c)*52,niveau=Math.max(noteAuPoste?0:minimum,budgetJokerNiveau(c));
 let meilleur=null,salaire=0,meilleureNote=-Infinity;
 // Une passe de lecture ; le refus des vedettes (le plus coûteux : il range les effectifs) ne vient qu'après les filtres
 // immédiats. Il a ralenti chaque étape d'une semaine dès qu'une feuille avait des trous, saisons avancées.
 recrueMemoAvec(()=>{for(const p of S.economy?.freeAgents||[]){
  if(!p||exclus.has(p.id)||budgetJokerAbsent(p)||!(p.rating>=niveau)||!slotEligible(p,slot)||p.age>=(p.dev?.retireAge??40))continue;
  // La note au poste ne dépasse la note générale que d'un point : inutile de la calculer pour les autres.
  const note=!noteAuPoste?p.rating:p.rating+2<minimum?null:noteAuPoste(p);
  if(note===null||noteAuPoste&&note<minimum||meilleur&&note<=meilleureNote||vedetteRefus(p))continue;
  // Un très bon libre qui nous refuserait (préférences, ai-roster-cycle.js) ne vient pas en dépannage.
  if(typeof aiRosterLibreRefus==='function'&&aiRosterLibreRefus(p))continue;
  const demande=salaryDemandBreakdown(p,'recruit').asked;
  if(!Number.isFinite(demande))continue;
  const salairePropose=contractRulesVersion()<0?demande:Math.min(demande,CONTRACT_MAX_WEEKLY_WAGE);
  if(masse+salairePropose*52>limite)continue;
  meilleur=p;salaire=salairePropose;meilleureNote=note;
 }});
 return meilleur?{p:meilleur,salaire,note:meilleureNote}:null;
}
// Engagement d'un joueur libre retenu par budgetJoker ; en devis, une copie du joueur entre dans le brouillon.
function budgetSignerJoker(choix,apercu){
 const p=apercu?{...choix.p}:choix.p;
 p.salary=choix.salaire;p.contractEnd=S.season;p.joinedSeason=S.season;p.joinedRound=S.round;p.condition=100;
 S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==p.id);S.market=(S.market||[]).filter(x=>x.id!==p.id);
 if(typeof satisfactionActive==='function'&&satisfactionActive())ensureSatisfaction(p);
 club().players.push(p);
 if(!apercu)transferEvent(p.name+' rejoint le club comme joker jusqu’à la fin de la saison, à '+money(p.salary)+' par semaine.');
 return p;
}
const budgetNouvelleJokers=(jokers,apercu)=>{if(!apercu&&jokers.length)news('Le directeur sportif a engagé '+jokers.length+' joueur'+(jokers.length>1?'s':'')+' libre'+(jokers.length>1?'s':'')+' jusqu’à la fin de la saison pour compléter la feuille de match.');};
const promoteCoverV1=promoteCover;
promoteCover=function(apercu=false){
 if(!budgetActif())return promoteCoverV1(apercu);
 // Carrières France marquées : ancien renfort, au plancher de la règle.
 if(!budgetMonde()){const avant=new Set(club().players.map(p=>p.id)),r=promoteCoverV1(),salaire=budgetPlancherHebdo();for(const p of club().players)if(!avant.has(p.id))p.salary=salaire;return r;}
 if(S.live)return;
 repairSheet();
 const vides=[...S.lineup,...S.reserves].filter(id=>!id).length;
 if(vides>professionalPlaces())return false;
 const c=club(),avant=new Set(c.players.map(p=>p.id)),exclus=new Set(),jokers=[];
 for(let i=0;i<23;i++){
  const banc=i>=15,j=banc?i-15:i,liste=banc?S.reserves:S.lineup;
  if(liste[j])continue;
  const slot=banc?[1,0,2,3,5,8,9,10][j]:j,choix=budgetJoker(slot,exclus);
  if(!choix)continue;
  const p=budgetSignerJoker(choix,apercu);exclus.add(p.id);liste[j]=p.id;jokers.push(p);
 }
 budgetNouvelleJokers(jokers,apercu);
 let resultat=true;
 if([...S.lineup,...S.reserves].some(id=>!id))resultat=promoteCoverV1(apercu);
 else if(!apercu){save();render();}
 const plancher=budgetPlancherHebdo();
 for(const p of c.players)if(!avant.has(p.id)&&!exclus.has(p.id)){p.salary=Math.max(plancher,nativeStartingSalaries.marche(p));p.contractEnd=S.season;}
 return resultat;
};
// Les jeunes du centre montent d'abord (décision de Léo du 31/12/2026). Un renfort n'est engagé à leur place que s'il est
// nettement meilleur : BUDGET_JOKER_ECART points de niveau de plus. Les places sans jeune gardent le renfort habituel.
const BUDGET_JOKER_ECART=5;
function budgetComplementer(apercu=false){
 const domaine=nativeSystems.domain('espoirsMatch'),montes=new Set(domaine.monter(S));
 const exclus=new Set(),jokers=[],remplaces=new Map();
 if(budgetMonde()&&!(typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub(S,S.club)))for(let i=0;i<23;i++){
  const banc=i>=15,j=banc?i-15:i,liste=banc?S.reserves:S.lineup,id=liste[j];
  if(!montes.has(id))continue;
  // Il doit jouer au poste de la place, et l'écart se mesure à ce poste.
  const jeune=club().players.find(p=>p.id===id),duJeune=domaine.noteAt(jeune,i);
  const choix=budgetJoker(banc?[1,0,2,3,5,8,9,10][j]:j,exclus,duJeune+BUDGET_JOKER_ECART,p=>domaine.noteAuPoste(p,i));
  if(!choix)continue;
  // Essai : le renfort à la place du jeune ne doit pas rendre la feuille plus fautive (quota de joueurs formés).
  const avant=sheetErrors().length;
  club().players.push({...choix.p});liste[j]=choix.p.id;
  const pire=sheetErrors().length>avant;
  club().players.pop();liste[j]=id;
  if(pire)continue;
  const p=budgetSignerJoker(choix,apercu);exclus.add(p.id);liste[j]=p.id;jokers.push(p);
  remplaces.set(p.id,{jeune,niveau:choix.note});
 }
 budgetNouvelleJokers(jokers,apercu);
 if([...S.lineup,...S.reserves].some(id=>!id))promoteCover(apercu);
 // Le jeune remplacé par un renfort repart au centre.
 domaine.returnOwn(S);
 if(!apercu){save();render();}
 return remplaces;
}
// Le devis suit la même sélection que la signature, y compris le tirage du niveau des espoirs.
// Seuls le groupe, la feuille et les listes de recrutement sont utilisés comme brouillon.
// complement : devis des renforts quand les jeunes montent (nom, poste, niveau et jeune remplacé joints pour l'écran ;
// le niveau sous un autre nom que celui de la fiche : la ligne le dit même d'un joueur jamais observé).
function budgetDevisRenforts(complement=false){
 const etat=S,equipe=club(),avant=equipe.players.length,libres=new Set((S.economy?.freeAgents||[]).map(p=>p.id));
 const brouillon={...etat,clubs:etat.clubs.slice(),economy:{...etat.economy},lineup:etat.lineup.slice(),reserves:etat.reserves.slice()};
 brouillon.clubs[etat.club]={...equipe,players:budgetCopie(equipe.players)};
 if(complement){brouillon.brouillonJeunes=true;brouillon.development={...etat.development,academy:budgetCopie(etat.development.academy)};}
 try{
  S=brouillon;
  return nativeRandomPreview(()=>{
   const remplaces=complement?budgetComplementer(true):(promoteCover(true),null);
   const ligne=p=>{const r=remplaces?.get(p.id);return {name:p.name,poste:p.pos,niveau:r?r.niveau:p.rating,...(r?{remplaceId:r.jeune.id,remplaceNom:r.jeune.name}:{})};};
   const feuille=[...S.lineup,...S.reserves];
   return club().players.slice(avant).filter(p=>!p.espoirLoan).map(p=>({id:p.id,slot:feuille.indexOf(p.id)+1,salary:p.salary,joker:libres.has(p.id),...(complement?ligne(p):{})}));
  });
 }finally{S=etat;}
}
// Joueurs ajoutés pour garder 40 professionnels par club : ils signaient à 1 400–2 200 € par semaine quel que soit
// le club. Pour les carrières marquées, ils signent au salaire de la règle dans leur club.
// Filet de sécurité, après chaque commande : un club géré d'une ligue plafonnée qui dépasse le
// plafond (renfort d'urgence promu, prolongation indispensable) ramène ses contrats sous le
// plafond, comme à l'intersaison (même retenue proportionnelle, jamais sous le plancher).
function budgetConformite(){
 let touche=false;
 for(const c of S.clubs){
  if(c.id===S.club)continue;
  const plafond=budgetPlafondAnnuel(c);
  if(!plafond)continue;
  const masse=budgetMasse(c)*52;
  if(masse<=plafond)continue;
  const plancher=nativeStartingSalaries.plancherHebdo(S,budgetLigue(c.id));
  // Retenue calculée sur la part au-dessus du plancher, arrondie vers le bas.
  const libre=c.players.reduce((n,p)=>n+Math.max(0,p.salary-plancher),0)*52,retenue=libre>0?Math.max(0,1-(masse-plafond)/libre):0;
  for(const p of c.players)if(p.salary>plancher)p.salary=Math.max(plancher,Math.floor((plancher+(p.salary-plancher)*retenue)/10)*10);
  // Filet de dernier recours : chaque passage est compté (mesure), il ne doit presque jamais servir.
  if(typeof nativeClubDirections!=='undefined')nativeClubDirections.tally('plafond:retenue-forcee',c.id);
  touche=true;
 }
 return touche;
}
// Le moteur appelle budgetAvantProfondeur(), puis nativeProfessionalDepth.fill(S) tel quel, puis budgetProfondeur() :
// hors carrières marquées, ces deux appels ne font rien et le remplissage reste celui d'origine, à l'identique.
let budgetTaillesAvant=null;
function budgetAvantProfondeur(){budgetTaillesAvant=budgetActif()&&!S.live?S.clubs.map(c=>c.players.length):null;}
function budgetProfondeur(){
 const tailles=budgetTaillesAvant;budgetTaillesAvant=null;
 if(!tailles||!budgetActif()||S.live||tailles.length!==S.clubs.length)return;
 let forces=null;
 S.clubs.forEach((c,i)=>{
  if(c.players.length<=tailles[i])return;
  forces=forces||budgetForces();
  const nouveaux=c.players.slice(tailles[i]);
  for(const p of nouveaux)p.salary=nativeStartingSalaries.demande(S,forces,c.id,p,nativeLeagueEconomy);
  // Un club géré ne franchit pas sa masse autorisée (au plus le plafond de la ligue) pour un joueur de
  // complément : il le signe sous le salaire de la règle, jamais sous le plancher.
  if(c.id!==S.club){
   const limite=aiRosterWageLimit(c),autres=budgetMasse(c)-nouveaux.reduce((n,p)=>n+p.salary,0);
   if(autres+nouveaux.reduce((n,p)=>n+p.salary,0)>limite){
    const plancher=nativeStartingSalaries.plancherHebdo(S,budgetLigue(c.id)),part=Math.floor((limite-autres)/nouveaux.length/10)*10;
    for(const p of nouveaux)p.salary=Math.max(plancher,Math.min(p.salary,part));
   }
   // Même au plancher, le complément ferait franchir le plafond : le club libère un joueur cher et non
   // indispensable, remplacé par un complément au plancher (au plus trois fois).
   const plafond=aiRosterMasseMax(c),plancher=aiRosterFloorWage(c);
   for(let n=0;n<3&&budgetMasse(c)>plafond&&typeof nativeProfessionalDepth!=='undefined';n++){
    if(!aiRosterMakeRoom(c,budgetMasse(c)-plafond,new Set(nouveaux.map(p=>p.id)),plancher))break;
    const occupes=new Set([...S.clubs.flatMap(x=>x.players),...S.market,...S.economy.freeAgents,...(S.development?.academy??[]),...(S.development?.retired??[]),...(S.aiRoster?.academies??[]).flatMap(a=>a.players)].map(p=>p.id));
    for(const p of nativeProfessionalDepth.additions(c.id,c.players,S.season,occupes)){
     p.salary=plancher;p.joinedSeason=S.season;p.joinedRound=S.round;if(S.phase==='ended')p.contractEnd=S.season+1;
     c.players.push(p);nouveaux.push(p);
    }
    if(typeof nativeClubDirections!=='undefined')nativeClubDirections.tally('plafond:complement-remplace',c.id);
   }
   if(aiRosterMasseTenue())budgetMasseArrondir(c,.01);
  }
 });
 if(budgetConformite())forces=forces||budgetForces();
 // La prévision du club joué suit son effectif complété.
 if(forces&&budgetLisible(S.clubBudget)&&S.clubBudget.saison===S.season){S.clubBudget.clubs.forEach((k,i)=>{const c=S.clubs[i];k.masse=Math.round(budgetMasse(c)*52);budgetCompterCredit(k,c);});budgetPrevoir(forces,budgetRepere());}
}
// Ce que l'écran Finances lit : mêmes champs qu'avant, remplis par le budget de la saison.
function budgetFinance(hebdoFormation,hebdoPartenaire,entretien){
 const b=S.clubBudget;
 if(!budgetActif()||!budgetLisible(b)||b.saison!==S.season||!b.prevision)return null;
 const forces=budgetForces(),c=club(),masse=budgetMasse(c),semaines=wageForecastWeeks(),paie=budgetPaieStaff(c);
 const repere=budgetRepere(),compte=b.clubs[c.id];
 const creditManquant=compte.creditAcademie==null&&nativeClubBudget.CREDIT_ACADEMIE.divisions.includes(compte.division);
 const aideNonVentilee=compte.aideRelegation>0&&b.prevision.aideRelegationRestante===undefined;
 // À la reprise, l'affichage corrige le compte ouvert sans écrire dans le journal.
 // Les changements de contrat ou de postes entre deux clôtures comptent aussitôt dans Finances.
 const postesEnPlus=budgetMonde()&&!globalThis.nativeAncienForfaitStaff&&S.staffServices?.club===c.id;
 // Effectif changé depuis la dernière prévision (prêt, promotion, prolongation, signature…) : la prévision se recalcule ici, sans rien écrire.
 const masseChangee=Math.round(b.prevision.masseSalariale)!==Math.round(masse*52);
 // Caisse changée depuis la dernière prévision : une dépense décidée dans la semaine (projet, campagne, indemnité) réduit aussi le
 // train de vie, ce que l'ancienne lecture n'apprenait qu'à la clôture suivante.
 const caisseChangee=!globalThis.nativeAncienArgentVrai&&Math.abs(c.cash-b.prevision.tresorerie)>50;
 const prevision=compte.clos!==true&&(creditManquant||aideNonVentilee||masseChangee||caisseChangee)||postesEnPlus||budgetEmploiStaff()&&S.staffEmployment.clubs.some(e=>e.clubId===c.id)?budgetCalculPrevision(forces,repere,paie).prevision:b.prevision;
 const staff=budgetStaff(c),type=budgetCopie(nativeClubBudget.semaine({forces,clubId:c.id,masseHebdo:masse,semaines,domicile:false,alea:0.5,libelle:'',gere:true,formation:budgetCentre(c),billets:budgetBillets(c,null,repere),staff})),somme=f=>type.filter(f).reduce((s,e)=>s+e.amount,0);
 // Charges hors joueurs : tout ce que la semaine type débite, moins les salaires des joueurs et leurs cotisations.
 const salaires=chiffresMasse().chargeHebdo,fonctionnement=Math.max(0,-somme(e=>e.amount<0)-salaires)+paie.hebdo,centre=-somme(e=>/Centre de formation/.test(e.title)),recettes=somme(e=>e.amount>0)+hebdoPartenaire;
 // Ce qu'une réception rapporte en plus d'une semaine sans match à domicile (prévision semaine par semaine).
 const reception=nativeClubBudget.semaine({forces,clubId:c.id,masseHebdo:masse,semaines,domicile:true,alea:0.5,libelle:'',gere:true,formation:budgetCentre(c),billets:budgetBillets(c,null,repere),staff});
 const gainReception=Math.max(0,reception.reduce((s,e)=>s+Math.max(0,e.amount),0)-somme(e=>e.amount>0));
 const staffHebdo=-somme(e=>e.title.endsWith(nativeClubBudget.LIBELLE_STAFF)),staffCharge=Math.round(staffHebdo*(1+nativeClubBudget.COTISATIONS)/100)*100+paie.hebdo;
 return {weeklyWages:salaires,weeklyIncome:recettes,weeklyCosts:salaires+fonctionnement+hebdoFormation+entretien,baseForecast:prevision.tresoreriePrevue,
  notice:'Prévision de fin de saison : recettes, charges, prime de classement et soutien du propriétaire compris ; transferts à venir non comptés.',
  budget:{...budgetCopie(prevision),fonctionnementHebdo:fonctionnement,centreFormationHebdo:centre,staffHebdo:staffCharge,semainesDePaie:semaines,plancherSalaire:budgetPlancherHebdo(),
   depart:compte.depart,recettesCompte:compte.recettes,chargesCompte:compte.charges,rembourseCompte:compte.rembourse||0,gainReception,
   cascade:budgetCopie(nativeClubBudget.cascade({prevision,compte,forces,clubId:c.id,semaines,comptees:Number.isInteger(compte.semainesComptees)?compte.semainesComptees:b.semaines,reste:Math.max(0,semaines-b.semaines),masseHebdo:masse,formation:budgetCentre(c)}))}};
}
`;

// À exécuter dans le moteur avant tout autre habillage de validateCareer : la sauvegarde refuse une
// discussion de contrat sous 1 000 € par semaine. Pour les carrières marquées seulement, la même
// validation est reprise avec le plancher technique des salaires (10 €). Les autres carrières
// gardent la fonction d'origine, à l'identique.
const VALIDATION = `{
 const source=validateCareer.toString(),ancien='saveInt(t.salary,1000,100000)&&saveInt(t.acceptedSalary,1000,100000)';
 if(source.split(ancien).length===2){
  const origine=validateCareer,souple=(0,eval)('('+source.replace(ancien,'saveInt(t.salary,10,100000)&&saveInt(t.acceptedSalary,10,100000)')+')');
  validateCareer=function(s){return s!==null&&typeof s==='object'&&s.startingSalaries!==undefined?souple(s):origine(s);};
 }
}`;

module.exports = Object.freeze({ fonctionnementAnnuel, SEUIL_FONCTIONNEMENT, FONCTIONNEMENT_AU_DELA, STAFF_REFERENCE, categorieStaff, echelleStaff, facteurNiveauStaff, niveauAttenduStaff, salaireStaff, salaireStaffCategorie, masseStaff,
  POLITIQUES_BILLET, ELASTICITE_PRIX, facteurPrix, rapportPrix, estimationStaff, conseilPrix, REMISE_ABONNEMENT, PRESENCE_ABONNES, billetterieAnnuelle, politiqueBillet, prixBillet, abonnesEstimes, guichet, abonnementsHebdo, LIBELLE_STAFF, LIBELLE_FONCTIONNEMENT, LIBELLE_TRAIN_DE_VIE,
  PART_FORMATION, FORMATION, CREDIT_ACADEMIE, centreFormation, creditAcademie, ECONOMIE, DIVISIONS, COTISATIONS, FONCTIONNEMENT, PART_PRIME, PART_ABONNEMENTS, PLAFOND_SALARIAL, RATIO_SALAIRES, PROPRIETAIRES, BRANCHEMENT, VALIDATION,
  aideRelegation, annonceAideRelegation, LIBELLE_AIDE_RELEGATION, LIBELLE_REMBOURSEMENT, LIBELLE_APPORT_A2R,
  RESERVE, EXCEDENTS, EXCEDENT_DORMANT, TRAIN_DE_VIE, reserveCible, engagement, apportProprietaire, annonceDividende, annonceInvestissement,
  recettesImprevues, fraisDeMatch, PART_FRAIS_IMPREVUS, deficitPrevu, LIBELLE_FRAIS_MATCH, SEMAINES_AVANT_MANQUE, manqueRecettes, surcoutReference,
  recettes, semaine, proprietaire, cibleGestion, objectifGestion, duAnnuel, objectifEndette, limites, annonceClauses, annonceMasseSalariale, forme, affluence, spectateurs, ajustement, primeClassement, regles, ouverture, compter, annonce, prevision, cascade, cloture, leviers, euros, facteurHumeur, HUMEUR_PUBLIC });
