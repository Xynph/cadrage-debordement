'use strict';
// Traits singuliers des joueurs (manies, goûts, rituels, façons d'être, liens) : de quoi s'attacher à un joueur par des
// détails (leçon Dwarf Fortress, captures/sites-utiles/SYNTHESE.md, action n°4). Récit seulement : un trait ne change
// AUCUNE note ni valeur de jeu (une seule note par joueur).
//
// LECTURE PURE : aucune écriture dans la carrière, aucun tirage, rejeu des anciennes carrières inchangé (aucune marque de
// journal nécessaire). Les traits d'un joueur sont dérivés de son identifiant (même graine que sa personnalité de vestiaire,
// CDLivingLockerRoom.personality) : stables entre sauvegarde et rechargement, jamais tirés dans le flux du journal.
//  - 2 traits propres, plus un 3e : le lien avec un coéquipier s'il existe (paire symétrique, stable tant que l'autre est au
//    club), sinon un 3e trait propre pour un joueur sur deux. Les catégories d'un joueur sont toutes différentes.
//  - Apparition progressive, sans état : le 1er trait se voit dès l'arrivée au club, le 2e après ~10 semaines, le 3e après
//    ~30 (arrivée lue dans S.memoireJoueurs ; sans arrivée notée, depuis le début de la carrière). « nouveau » : révélé
//    depuis moins de 4 semaines. Un joueur d'un autre club n'a rien de visible.
// Projection : clubLife.traitsSinguliers = {version:1, joueurs:{id:{traits:[{id,genre,texte,lien?,nouveau?}], restants:n}}}.
// Tout le code vit dans factory() : le moteur la recopie telle quelle dans la machine virtuelle du jeu.
const files = Object.freeze([]), commands = Object.freeze([]);

function factory() {
 // Catalogue : AJOUT SEUL (un trait se retrouve par sa position dans sa catégorie : la changer déplace les joueurs).
 // `pour` : personnalités de vestiaire compatibles (absent = toutes). Aucun fait réel, aucun nom.
 const CATALOGUE = Object.freeze({
  manie: [
   ['Arrive toujours le premier à l’entraînement'], ['Range son sac avant tout le monde'], ['Mâchonne un brin d’herbe à l’échauffement'],
   ['Ne se sépare jamais de sa gourde cabossée'], ['Lace ses crampons trois fois'], ['Chantonne sous la douche'],
   ['Compte les poteaux en entrant sur le terrain'], ['Garde ses chaussettes de la saison passée'], ['Parle à son ballon'],
   ['Salue l’arbitre par son prénom'], ['Dort dans le car, toujours au même siège'], ['Reprend toujours le même coin du vestiaire'],
   ['Tape deux fois dans ses mains avant chaque mêlée'], ['Ramasse les cônes après la séance'], ['Dessine sur ses strappings'],
   ['Oublie chaque semaine son maillot d’échauffement'], ['Marche pieds nus sur l’herbe avant le match'], ['Note tout dans un petit carnet'],
   ['Connaît l’anniversaire de tout le groupe'], ['Arrive avec des viennoiseries le lundi'], ['Ne boit que de l’eau tiède'],
   ['Fait craquer ses doigts, un par un'],
  ],
  gout: [
   ['Fan de musique des années 80'], ['Collectionne les vieux fanions de clubs de village'], ['Joue aux échecs dans le car'],
   ['Cuisine pour le groupe le dimanche'], ['Amateur de cinéma muet'], ['Passionné de jardinage'], ['Lit des polars dans le car'],
   ['Pêche à la mouche le lundi'], ['Ne jure que par le jazz'], ['Restaure un vieux scooter'], ['Grand amateur de westerns'],
   ['Fait son propre pain'], ['Dessine les portraits de ses coéquipiers'], ['Apprend le piano en cachette'],
   ['Fou de cyclisme sur route'], ['Collectionne les timbres'], ['Joue de l’harmonica au fond du car'], ['Passionné de botanique'],
   ['Adore les jeux de société'], ['Élève des abeilles'], ['Fan de blues'], ['Cultive un potager derrière chez lui'],
  ],
  rituel: [
   ['Écoute le même morceau avant chaque coup d’envoi'], ['Entre sur le terrain du pied droit'], ['Mange ses pâtes à la même heure'],
   ['Se fait bander la cheville par le même soigneur'], ['Touche le poteau en sortant du tunnel'], ['Garde un porte-bonheur dans sa chaussette'],
   ['Enfile son maillot en dernier'], ['Fait trois pompes avant l’hymne'], ['Ferme les yeux pendant l’hymne'],
   ['Croque un carré de chocolat à la mi-temps'], ['Se rase la veille du match'], ['S’isole quinze minutes avant l’échauffement'],
   ['Dépose un galet dans son sac, toujours le même'], ['Serre la main de chaque remplaçant'], ['Boit un thé avant l’échauffement'],
   ['Tourne deux fois sur lui-même avant le coup d’envoi'], ['Arrive au stade deux heures avant tout le monde'],
   ['Relit la même lettre avant chaque match'], ['Se couvre les oreilles pendant la causerie'], ['Passe la nuit d’avant-match chez sa grand-mère'],
  ],
  maniere: [
   ['Parle peu, très écouté', ['Discret', 'Loyal', 'Exigeant', 'Protecteur']], ['Rit fort, jamais le dernier', ['Collectif', 'Competiteur', 'Ambitieux', 'Protecteur']],
   ['Chambre tout le monde avec tendresse', ['Collectif', 'Protecteur', 'Loyal']], ['Ne hausse jamais le ton', ['Discret', 'Loyal', 'Protecteur', 'Sensible']],
   ['Raconte des histoires interminables', ['Collectif', 'Sensible', 'Loyal']], ['Surnomme tout le monde', ['Collectif', 'Protecteur', 'Competiteur']],
   ['Pose des questions précises au staff', ['Exigeant', 'Ambitieux', 'Competiteur']], ['Fait taire le vestiaire d’un regard', ['Exigeant', 'Competiteur', 'Protecteur']],
   ['Sourit en encaissant les coups', ['Competiteur', 'Ambitieux', 'Loyal']], ['Accueille chaque jeune comme un frère', ['Protecteur', 'Loyal', 'Collectif']],
   ['Tutoie le staff dès le premier jour', ['Collectif', 'Ambitieux', 'Competiteur']], ['Reste le dernier à saluer les supporters', ['Loyal', 'Collectif', 'Sensible']],
   ['Prend les jeunes sous son aile', ['Protecteur', 'Loyal']], ['Garde le silence après une défaite', ['Discret', 'Exigeant', 'Sensible']],
   ['Râle, puis aide à tout ranger', ['Exigeant', 'Competiteur', 'Loyal']], ['Distribue des conseils sans qu’on lui demande', ['Exigeant', 'Protecteur', 'Ambitieux']],
   ['Pleure aux victoires, et l’assume', ['Sensible', 'Loyal', 'Collectif']], ['Ne refuse jamais un autographe', ['Collectif', 'Loyal', 'Sensible', 'Ambitieux']],
   ['Évite les caméras', ['Discret', 'Sensible']], ['Prépare ses mots avant chaque interview', ['Exigeant', 'Ambitieux', 'Discret']],
  ],
 });
 const GENRES = Object.freeze(['manie', 'gout', 'rituel', 'maniere']);
 const PERSONNALITES = Object.freeze(['Ambitieux', 'Loyal', 'Exigeant', 'Discret', 'Protecteur', 'Competiteur', 'Sensible', 'Collectif']);
 const LIENS = Object.freeze(['Inséparable de ', 'Toujours avec ', 'Voisin de casier de ']);
 // Semaines passées au club avant que le 2e, puis le 3e trait se voient ; durée d'une saison pour compter plusieurs saisons.
 const SEUILS = Object.freeze([0, 10, 30]);
 const SAISON = 36, NOUVEAU = 4, LIEN_UN_SUR = 120;

 const brut = x => { let h = 2166136261; for (const c of String(x)) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return h >>> 0; };
 // Mélange final (les bits bas du hachage brut varient peu quand seuls les derniers caractères de l'identifiant changent).
 const hash = x => { let h = brut(x); h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); h ^= h >>> 16; return h >>> 0; };

 // Traits propres d'un joueur (2 ou 3 selon sa graine), sans le lien : [{id, genre, texte}], tous de genres différents.
 function propres(id) {
  const depart = hash(id + ':traits') % GENRES.length;
  const pas = 1 + hash(id + ':traits:pas') % 3;           // 1, 2 ou 3 : premier d'un cycle de 4 qui visite chaque genre
  const ordre = [0, 1, 2, 3].map(i => GENRES[(depart + i * pas) % GENRES.length]);
  const genres = new Set(ordre).size === 4 ? ordre : GENRES.slice(depart).concat(GENRES.slice(0, depart));
  const perso = PERSONNALITES[brut(id) % PERSONNALITES.length]; // même graine que CDLivingLockerRoom.personality
  const sortie = [];
  for (const genre of genres.slice(0, 3)) {
   const liste = CATALOGUE[genre].map((t, i) => [i, t]).filter(([, t]) => !t[1] || t[1].includes(perso));
   const [i] = liste[hash(id + ':' + genre) % liste.length];
   sortie.push({ id: genre[0] + String(i + 1).padStart(2, '0'), genre, texte: CATALOGUE[genre][i][0] });
  }
  return sortie.slice(0, 2 + hash(id + ':troisieme') % 2);
 }

 // Paire symétrique : deux coéquipiers inséparables si le hachage de la paire triée tombe sur la case.
 const liee = (a, b) => hash([a, b].sort().join('|') + ':lien') % LIEN_UN_SUR === 0;
 function meilleur(id, effectif) {
  let choix = null, force = 0;
  for (const autre of effectif) {
   if (!autre || autre.id === id || !liee(id, autre.id)) continue;
   const f = hash([id, autre.id].sort().join('|') + ':force');
   if (choix === null || f > force || (f === force && autre.id < choix.id)) { choix = autre; force = f; }
  }
  return choix;
 }
 // Inséparables seulement si chacun est le meilleur choix de l'autre (le lien se voit des deux côtés).
 function partenaire(id, effectif) {
  const autre = meilleur(id, effectif);
  return autre && meilleur(autre.id, effectif)?.id === id ? autre : null;
 }

 // Les trois emplacements d'un joueur dans l'ordre d'apparition : 2 propres, puis le lien s'il existe, sinon le 3e propre.
 function emplacements(id, effectif) {
  const base = propres(id), autre = partenaire(id, effectif);
  const sortie = base.slice(0, 2);
  if (autre && typeof autre.name === 'string' && autre.name) {
   sortie.push({ id: 'l' + String(hash(id + ':lien:texte') % LIENS.length + 1), genre: 'lien', texte: LIENS[hash(id + ':lien:texte') % LIENS.length] + autre.name, lien: autre.id });
  } else if (base[2]) sortie.push(base[2]);
  return sortie;
 }

 function semainesAuClub(s, id) {
  const m = s?.memoireJoueurs, semaine = Number.isFinite(s?.worldMode?.week) ? s.worldMode.week : Number.isFinite(s?.round) ? s.round : 0;
  const arrivee = Array.isArray(m?.mouvements) ? m.mouvements.findLast(x => Array.isArray(x) && x[1] === s.club && x[2] === 1 && x[3] === id) : null;
  const [saison, sem] = arrivee ? [arrivee[0], Number(arrivee[4]) || 0] : [Number.isInteger(m?.debut) ? m.debut : s.season, 0];
  return Math.max(0, (s.season - saison) * SAISON + semaine - sem);
 }

 // Traits visibles du joueur : fonction pure de (id, effectif, semaines passées au club).
 function visibles(id, effectif, semaines) {
  const tous = emplacements(id, effectif), vus = [];
  tous.forEach((t, i) => { if (semaines >= SEUILS[i]) vus.push(semaines - SEUILS[i] < NOUVEAU && i > 0 ? { ...t, nouveau: true } : t); });
  return { traits: vus, restants: tous.length - vus.length };
 }

 function lire(s) {
  const effectif = s?.clubs?.[s.club]?.players;
  if (!s || !Array.isArray(effectif) || !Number.isInteger(s.season)) return null;
  const joueurs = {};
  for (const p of effectif) if (p && typeof p.id === 'string') joueurs[p.id] = visibles(p.id, effectif, semainesAuClub(s, p.id));
  return { version: 1, joueurs };
 }


 return { project() { return typeof S === 'undefined' ? null : lire(S); }, validate() { return true; }, execute() { throw Error('Traits singuliers : aucune commande.'); }, installHooks() { return true; }, lire, visibles, emplacements, propres, semainesAuClub, CATALOGUE, SEUILS };
}
module.exports = { files, commands, factory };
