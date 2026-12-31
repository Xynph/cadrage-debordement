'use strict';
// Identité du manager choisie à la création (écran « Qui es-tu ? », 07/12/2026) : champ facultatif `manager` de
// new_career, écrit tel quel (normalisé) dans S.identiteManager. Aucun tirage du hasard ; ce que ces choix changent dans la
// partie est à part (passe-manager.cjs, S.passeManager) : une carrière sans la clé se joue au bit près comme avant.
//
// S.identiteManager = {version:1 (2 avec des réglages de visage), genre:'f'|'h', prenom, nom, naissance:'AAAA-MM-JJ', nation, visage, passe, poste,
//   diplome, rugby, caractere, clubCoeur}
//   visage = {type:'banque', id:'manager-f07'} ou {type:'photo', id:'manager-f07', fichier:'<sha256>.webp'}
//     (photo importée, copie locale dans le dossier des données du jeu ; `id` = visage de la banque de repli quand le
//     fichier manque).
//   Atelier du visage (07/12/2026) : un visage de la banque peut porter `reglages` (REGLAGES ci-dessous), dessinés par
//   l'écran seul (ui/visage_atelier.gd) : aucun effet de jeu, et sans la clé la carrière s'écrit comme avant.
//   poste : 1 à 9 (pilier … arrière) pour un passé de joueur, null sinon ; clubCoeur : id d'un club ou null.
//   Écran « Personnage » (07/12/2026) : champ facultatif `personnage` = {surnom ('' = aucun), ville ('' = non dite),
//   pays (NATIONS), specialites (liste sans doublon), appel, tenue, teinte, accessoire} ; présentation seule, aucun effet
//   de jeu. Absent (écran non touché, carrières d'avant) : rien n'est écrit.
const GENRES = Object.freeze(['f', 'h']);
const NATIONS = Object.freeze(['FRA', 'ENG', 'IRL', 'RSA', 'NZL', 'SCO', 'WAL', 'ITA', 'AUS', 'ARG', 'FIJ', 'SAM', 'TGA', 'JPN', 'GEO', 'ESP', 'POR', 'ROU', 'USA', 'CAN']);
const PASSES_JOUEUR = Object.freeze(['international', 'pro', 'amateur']);
const PASSES = Object.freeze([...PASSES_JOUEUR, 'formateur', 'preparateur', 'analyste']);
const DIPLOMES = Object.freeze(['initial', 'confirme', 'avance', 'elite']);
const RUGBY = Object.freeze(['conquete', 'large', 'occupation', 'equilibre']);
const CARACTERES = Object.freeze(['calme', 'passionne', 'methodique', 'franc']);
// Âges couverts par la banque de visages (8 visages par genre et par tranche de dix ans), révolus au début de la
// carrière Monde (lundi 13 juillet 2026, worker.cjs ; l'écran calcule l'âge à la même date).
const AGE_MIN = 30, AGE_MAX = 69, DEBUT_CARRIERE = '2026-07-13';
const CLES = Object.freeze(['genre', 'prenom', 'nom', 'naissance', 'nation', 'visage', 'passe', 'poste', 'diplome', 'rugby', 'caractere', 'clubCoeur']);
// Réglages du visage : clé absente = comme sur la photo. L'ordre est celui de l'écriture dans la carrière.
const REGLAGES = Object.freeze({
  cheveux: ['courte', 'carre', 'tondu'], teinte: ['blonds', 'gris'], barbe: ['rase', 'moustache', 'bouc'], barbeGrise: [true],
  yeux: ['bleus', 'verts'], lunettes: [true], tenue: ['rouge', 'bordeaux', 'vert', 'noir'], casquette: [true], micro: [true],
});
// Personnage : listes fermées ; l'ordre des spécialités est celui de l'écriture dans la carrière.
const SPECIALITES = Object.freeze(['preparation', 'video', 'formation', 'melee', 'pied', 'mental']);
const APPELS = Object.freeze(['coach', 'patron', 'prenom', 'surnom', 'civilite']);
const TENUES = Object.freeze(['costume', 'survetement', 'polo', 'coupevent', 'doudoune']);
const TEINTES = Object.freeze(['club', 'noir', 'marine', 'gris']);
const ACCESSOIRES = Object.freeze(['rien', 'casquette', 'bonnet', 'echarpe']);
const CLES_PERSONNAGE = Object.freeze(['surnom', 'ville', 'pays', 'specialites', 'appel', 'tenue', 'teinte', 'accessoire']);
const objet = v => !!v && typeof v === 'object' && !Array.isArray(v);
// Lettres (accents compris), espace, apostrophe et trait d'union ; 1 à 24 caractères, sans espace au bord.
const NOM = /^[\p{L}](?:[\p{L}' ’-]{0,22}[\p{L}])?$/u;

function invalide(quoi) { return Error('Identité du manager invalide : ' + quoi + '.'); }

// Âge révolu à une date AAAA-MM-JJ.
function age(naissance, date) {
  const [a, m, j] = naissance.split('-').map(Number), [A, M, J] = date.split('-').map(Number);
  return A - a - (M < m || (M === m && J < j) ? 1 : 0);
}

function dateValide(texte) {
  if (typeof texte !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(texte)) return false;
  const d = new Date(texte + 'T00:00:00Z');
  return Number.isFinite(d.getTime()) && d.toISOString().slice(0, 10) === texte;
}

// Coupe courte et barbe : hommes ; carré : femmes. Jamais une autre couleur de cheveux sous la casquette ou sur un crâne
// tondu, ni une barbe grise rasée.
function reglages(r, genre) {
  if (!objet(r) || !Object.keys(r).length) throw invalide('réglages du visage');
  for (const k of Object.keys(r)) if (!Object.hasOwn(REGLAGES, k) || !REGLAGES[k].includes(r[k])) throw invalide('réglage ' + k);
  if ((r.cheveux === 'courte' && genre !== 'h') || (r.cheveux === 'carre' && genre !== 'f')) throw invalide('réglage cheveux');
  if (genre !== 'h' && (r.barbe !== undefined || r.barbeGrise !== undefined)) throw invalide('réglage barbe');
  if (r.teinte !== undefined && (r.casquette || r.cheveux === 'tondu')) throw invalide('réglage teinte');
  if (r.barbeGrise && r.barbe === 'rase') throw invalide('réglage barbeGrise');
  return Object.fromEntries(Object.keys(REGLAGES).filter(k => Object.hasOwn(r, k)).map(k => [k, r[k]]));
}

function visage(v, genre) {
  if (!objet(v)) throw invalide('visage');
  const banque = typeof v.id === 'string' && new RegExp('^manager-' + genre + '(0[1-9]|[12][0-9]|3[0-2])$').test(v.id);
  if (v.type === 'banque' && Object.keys(v).length === 2 && banque) return { type: 'banque', id: v.id };
  if (v.type === 'banque' && Object.keys(v).length === 3 && banque && Object.hasOwn(v, 'reglages'))
    return { type: 'banque', id: v.id, reglages: reglages(v.reglages, genre) };
  if (v.type === 'photo' && Object.keys(v).length === 3 && banque && typeof v.fichier === 'string' && /^[0-9a-f]{64}\.webp$/.test(v.fichier))
    return { type: 'photo', id: v.id, fichier: v.fichier };
  throw invalide('visage');
}

function personnage(p) {
  if (!objet(p)) throw invalide('personnage');
  for (const k of Object.keys(p)) if (!CLES_PERSONNAGE.includes(k)) throw invalide('champ du personnage ' + k);
  for (const k of CLES_PERSONNAGE) if (!Object.hasOwn(p, k)) throw invalide('champ du personnage ' + k + ' manquant');
  for (const k of ['surnom', 'ville']) if (typeof p[k] !== 'string' || (p[k] !== '' && !NOM.test(p[k]))) throw invalide(k);
  if (!NATIONS.includes(p.pays)) throw invalide('pays d’origine');
  const s = p.specialites;
  if (!Array.isArray(s) || new Set(s).size !== s.length || !s.every(v => SPECIALITES.includes(v))) throw invalide('spécialités');
  if (!APPELS.includes(p.appel) || (p.appel === 'surnom' && p.surnom === '')) throw invalide('appel');
  if (!TENUES.includes(p.tenue)) throw invalide('tenue');
  if (!TEINTES.includes(p.teinte)) throw invalide('couleurs de la tenue');
  if (!ACCESSOIRES.includes(p.accessoire)) throw invalide('accessoire');
  return {
    surnom: p.surnom, ville: p.ville, pays: p.pays, specialites: SPECIALITES.filter(v => s.includes(v)),
    appel: p.appel, tenue: p.tenue, teinte: p.teinte, accessoire: p.accessoire,
  };
}

// Contrôle strict de `manager` (new_career) ; `debut` = date de début de carrière (âge couvert par les visages),
// `clubValide(id)` = club de cœur proposé. Rend l'objet à écrire dans S.identiteManager.
function valider(m, debut, clubValide = () => false) {
  if (!objet(m)) throw invalide('format');
  for (const k of Object.keys(m)) if (!CLES.includes(k) && k !== 'personnage') throw invalide('champ ' + k);
  for (const k of CLES) if (!Object.hasOwn(m, k)) throw invalide('champ ' + k + ' manquant');
  if (!GENRES.includes(m.genre)) throw invalide('genre');
  for (const k of ['prenom', 'nom']) if (typeof m[k] !== 'string' || !NOM.test(m[k])) throw invalide(k);
  if (!dateValide(m.naissance)) throw invalide('date de naissance');
  if (dateValide(debut)) { const a = age(m.naissance, debut); if (a < AGE_MIN || a > AGE_MAX) throw invalide('âge'); }
  if (!NATIONS.includes(m.nation)) throw invalide('nationalité');
  if (!PASSES.includes(m.passe)) throw invalide('passé');
  if (PASSES_JOUEUR.includes(m.passe) ? !(Number.isInteger(m.poste) && m.poste >= 1 && m.poste <= 9) : m.poste !== null) throw invalide('ancien poste');
  if (!DIPLOMES.includes(m.diplome)) throw invalide('diplôme');
  if (!RUGBY.includes(m.rugby)) throw invalide('ton rugby');
  if (!CARACTERES.includes(m.caractere)) throw invalide('caractère');
  if (m.clubCoeur !== null && !(Number.isInteger(m.clubCoeur) && clubValide(m.clubCoeur))) throw invalide('club de cœur');
  const choisi = visage(m.visage, m.genre);
  return {
    version: choisi.reglages ? 2 : 1, genre: m.genre, prenom: m.prenom, nom: m.nom, naissance: m.naissance, nation: m.nation,
    visage: choisi, passe: m.passe, poste: m.poste, diplome: m.diplome, rugby: m.rugby,
    caractere: m.caractere, clubCoeur: m.clubCoeur,
    ...(Object.hasOwn(m, 'personnage') ? { personnage: personnage(m.personnage) } : {}),
  };
}

module.exports = { valider, age, REGLAGES, SPECIALITES, APPELS, TENUES, TEINTES, ACCESSOIRES, DEBUT_CARRIERE, GENRES, NATIONS, PASSES, PASSES_JOUEUR, DIPLOMES, RUGBY, CARACTERES, AGE_MIN, AGE_MAX };
