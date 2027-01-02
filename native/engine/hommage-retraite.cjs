'use strict';
// Retraite d'un joueur marquant (demande de Léo, 02/01/2027) : la haie d'honneur, le maillot accroché, deux ou trois souvenirs
// communs et un mot du joueur, ajoutés à sa scène d'adieux (legendes-club.cjs, `scenes[].hommage`). Fonction pure : aucune
// écriture, aucun tirage ; tout vient de ce que la carrière garde déjà. Un souvenir qui n'est pas enregistré n'est pas écrit.
//
// Qui : un cadre qui prend sa retraite et qui a compté AVEC TOI (hommage-retraite.json, `seuil`) : au moins `saisons` saisons
// jouées sous tes ordres et un poids (matchs avec toi + brassard, titres, débuts) d'au moins `poids` ; les `parSaison` plus forts.
// Souvenirs (genre) : debut (première titularisation donnée à un jeune du club), titre, montee, capitaine, record, selection,
// blessure (longue absence puis retour), recrue (arrivé sous tes ordres), prolongation (resté avec toi), essais, points, fidelite (matchs ensemble).
// Le mot : une voix par scène, jamais la même deux fois de suite (`tour`), et vingt phrases de fin avant d'en revoir une.
const TEXTES = require('./hommage-retraite.json');

const VOIX = Object.freeze(['pudique', 'chambreur', 'ancien', 'sensible', 'competiteur']);
// Ce qu'on garde d'abord (trois au plus), et ce dont il parle.
const FORCE = Object.freeze(['titre', 'debut', 'montee', 'capitaine', 'record', 'selection', 'blessure', 'points', 'essais', 'prolongation', 'recrue', 'fidelite']);
const PAROLE = Object.freeze(['debut', 'titre', 'capitaine', 'montee', 'blessure', 'record', 'selection', 'points', 'essais', 'prolongation', 'recrue', 'fidelite']);
const array = x => Array.isArray(x) ? x : [];
const nombre = n => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f');
const mots = (texte, vars) => texte.replace(/\{(\w+)\}/g, (m, k) => vars[k] ?? m);

/** Poids de l'histoire commune ; 0 : pas assez de saisons ensemble. */
function poids(joueur, { titres = 0, debut = false } = {}) {
  const T = TEXTES.seuil, toi = joueur?.avecToi;
  if (!toi || !(toi.matchs > 0) || (toi.saisons ?? 0) < T.saisons) return 0;
  return toi.matchs + T.brassard * (joueur.capitaine || 0) + T.titre * titres + (debut ? T.debut : 0);
}

/** Tous les souvenirs communs vérifiables d'un joueur, sans ordre. `lignes` : ses saisons avec toi [[saison, matchs, essais, points]]. */
function souvenirs({ joueur, lignes, releve, memoire, libelle, nomClub }) {
  const T = TEXTES.seuil, id = joueur.id, out = [];
  const jouees = new Map(array(lignes).filter(l => l[1] > 0).map(l => [l[0], l]));
  const matchsClub = new Map(array(releve.saisons).map(l => [l[0], l[1]]));
  const rencontre = (pour, contre, adv) => adv === null || adv === undefined || pour === null || contre === null ? null
    : { pour, contre, adversaire: { id: adv, nom: nomClub(adv) ?? null } };
  const poser = (genre, saison, titre, detail, plus = {}) => out.push({ genre, saison: saison === null ? null : libelle(saison), rang: saison ?? 0, titre, detail, ...plus });

  // Première titularisation : journal des débuts, tenu seulement quand l'histoire d'avant est connue (jeunes du club).
  const debut = array(releve.debuts).find(d => d[0] === id && d[1] === 2);
  if (debut) poser('debut', debut[2], 'Sa première titularisation', '', { match: rencontre(debut[5], debut[6], debut[7]) });

  // Titres et montées : seulement une saison où il a vraiment compté sur le terrain (part des matchs du club).
  const present = s => jouees.has(s) && jouees.get(s)[1] >= Math.max(1, (matchsClub.get(s) ?? 0) * T.part);
  for (const m of array(memoire?.moments)) {
    if ((m.genre === 'titre' || m.genre === 'montee') && present(m.saison)) {
      const n = jouees.get(m.saison)[1];
      poser(m.genre, m.saison, m.genre === 'titre' ? 'Champions ensemble' : 'La montée', String(m.libelle || '').split(' · ')[1] || '',
        { matchs: n, match: m.genre === 'titre' ? rencontre(m.pour, m.contre, m.adversaire?.id) : null });
    } else if (m.joueur?.id === id && m.genre === 'record') poser('record', m.saison, 'Un record du club', String(m.libelle || '').split(' · ')[1] || '');
    else if (m.joueur?.id === id && m.genre === 'selection') poser('selection', m.saison, 'Sa première sélection', String(m.libelle || '').split(' · ')[1] || '');
  }

  // Brassard : capitaine de la saison (mémoire du club).
  const brassard = array(memoire?.saisons).filter(s => s?.capitaine?.id === id).map(s => s.saison);
  if (brassard.length) poser('capitaine', brassard[0], 'Capitaine', brassard.length > 1 ? brassard.length + ' saisons' : '', { nombre: brassard.length });

  // Longue blessure, suivie d'un retour sur le terrain.
  const faits = array(releve.faits).filter(f => f[0] === id);
  const retour = faits.filter((f, i) => f[1] === 2 && Number.isSafeInteger(f[4]) && f[4] >= T.blessureSemaines
    && (array(lignes).some(l => l[0] > f[2] && l[1] > 0))).sort((a, b) => b[4] - a[4])[0];
  if (retour) poser('blessure', retour[2], 'Son retour', retour[4] + ' semaines d’absence', { semaines: retour[4] });

  // Année civile d'une semaine de la saison (juillet à juin) ; autour du nouvel an, on ne tranche pas.
  const annee = (s, w) => w <= 15 ? libelle(s).slice(0, 4) : w >= 28 ? String(Number(libelle(s).slice(0, 4)) + 1) : null;
  // Arrivé sous tes ordres (jamais un jeune du centre ni un joueur déjà là).
  const arrivee = array(releve.mouvements).find(m => m[1] === 1 && m[2] === id && (m[6] === 'transfert' || m[6] === 'libre'));
  if (arrivee) poser('recrue', arrivee[0], 'Son arrivée au club', '', { annee: annee(arrivee[0], arrivee[3]) });

  // Il a signé pour rester : sa première prolongation sous tes ordres.
  const reste = faits.find(f => f[1] === 3);
  if (reste) poser('prolongation', reste[2], 'Il reste avec nous', 'Contrat prolongé');

  // Totaux sous tes ordres, en dernier : essais ou points, puis matchs ; sa meilleure saison si une seule se détache.
  const toi = joueur.avecToi || {}, total = (genre, k, n, mot) => {
    const l = [...jouees.values()].filter(x => Number.isSafeInteger(x[k])).sort((a, b) => b[k] - a[k]);
    const seule = l.length > 1 && l[0][k] > l[1][k] ? l[0] : null;
    out.push({ genre, saison: null, rang: releve.saison + 1, titre: nombre(n) + ' ' + mot, detail: seule ? 'dont ' + nombre(seule[k]) + ' en ' + libelle(seule[0]) : 'en ' + jouees.size + ' saisons', nombre: n });
  };
  if ((toi.points ?? 0) >= T.points) total('points', 3, toi.points, 'points');
  else if ((toi.essais ?? 0) >= T.essais) total('essais', 2, toi.essais, 'essais');
  if (toi.matchs > 0) total('fidelite', 1, toi.matchs, 'matchs ensemble');
  return out;
}

/** Les trois plus forts, un par genre, du plus ancien au plus récent. */
function choisir(liste) {
  const vus = new Set();
  return liste.slice().sort((a, b) => FORCE.indexOf(a.genre) - FORCE.indexOf(b.genre) || (b.match ? 1 : 0) - (a.match ? 1 : 0) || a.rang - b.rang)
    .filter(s => !vus.has(s.genre) && vus.add(s.genre)).slice(0, 3)
    .sort((a, b) => a.rang - b.rang || FORCE.indexOf(a.genre) - FORCE.indexOf(b.genre));
}

/** Le mot du joueur : [phrase sur votre histoire, phrase de fin]. `tour` avance d'un à chaque scène. */
function mot(choisis, joueur, tour) {
  const voix = VOIX[((tour % VOIX.length) + VOIX.length) % VOIX.length], T = TEXTES.voix[voix];
  const sujet = PAROLE.map(g => choisis.find(s => s.genre === g)).find(s => s && (s.genre !== 'debut' || s.match?.adversaire?.nom) && (s.genre !== 'recrue' || s.annee));
  const vars = { adv: sujet?.match?.adversaire?.nom, score: sujet?.match ? sujet.match.pour + '-' + sujet.match.contre : undefined,
    an: sujet?.annee, s: sujet?.semaines, n: nombre(sujet?.nombre ?? joueur.avecToi.matchs) };
  return { voix, sujet: sujet?.genre ?? 'fidelite', phrases: [mots(T[sujet?.genre ?? 'fidelite'], vars), T.fin[Math.floor(Math.max(0, tour) / VOIX.length) % T.fin.length]] };
}

/**
 * Hommages de la saison : Map(id → hommage). `partants` : cadres sur le départ (legendes-club.cjs, `adieux`).
 * @returns {Map<string,{tour:number,numero:number|null,souvenirs:object[],mot:{voix:string,phrases:string[]}}>}
 */
function hommages({ partants, releve, memoire, libelle, nomClub, numero = () => null }) {
  const T = TEXTES.seuil, carrieres = new Map(array(releve.carrieres).map(c => [c[0], c[1]]));
  const retenus = [];
  for (const joueur of array(partants)) {
    if (joueur.motif !== 'retraite' || !joueur.id) continue;
    const liste = souvenirs({ joueur, lignes: carrieres.get(joueur.id), releve, memoire, libelle, nomClub });
    const p = poids(joueur, { titres: liste.filter(s => s.genre === 'titre').length, debut: liste.some(s => s.genre === 'debut') });
    const choisis = choisir(liste);
    if (p >= T.poids && choisis.length >= T.souvenirs) retenus.push({ joueur, p, choisis });
  }
  retenus.sort((a, b) => b.p - a.p || (a.joueur.id < b.joueur.id ? -1 : 1));
  return new Map(retenus.slice(0, T.parSaison).map(({ joueur, choisis }, i) => {
    const tour = T.parSaison * releve.saison + i + releve.club;
    return [joueur.id, { tour, numero: numero(joueur), souvenirs: choisis.map(({ rang, ...s }) => s), mot: mot(choisis, joueur, tour) }];
  }));
}

module.exports = { hommages, souvenirs, choisir, mot, poids, TEXTES, VOIX, FORCE, PAROLE };
