'use strict';
// Retraite d'un joueur marquant (demande de Léo, 02/01/2027) : le stade vide, le maillot qu'on accroche, deux ou trois souvenirs
// communs et un mot du joueur, ajoutés à sa scène d'adieux (legendes-club.cjs, `scenes[].hommage`). Fonction pure : aucune
// écriture, aucun tirage ; tout vient de ce que la carrière garde déjà. Un souvenir qui n'est pas enregistré n'est pas écrit.
//
// Quand : plus aucun match possible pour le club cette saison (`releve.finClub`, barrages et phases finales compris) et retraite
// annoncée, donc définitive (`releve.definitives`). Avant : la scène d'adieux habituelle.
// Qui : un cadre qui a compté AVEC TOI (hommage-retraite.json, `seuil`) : au moins `saisons` saisons jouées sous tes ordres et un
// poids (matchs avec toi + brassard, titres, débuts) d'au moins `poids` ; les `parSaison` plus forts.
// Souvenirs (genre) : debut (première titularisation donnée à un jeune du club), titre, montee, capitaine (désigné par toi cette
// saison), record (encore à lui), selection, blessure (longue absence puis retour), recrue (première arrivée, sous tes ordres),
// prolongation (resté avec toi), essais, points, fidelite (matchs ensemble).
// Le mot : la voix tourne d'une scène à l'autre (`tour` = anciens partis à la retraite avant lui), la même à chaque réouverture.
const TEXTES = require('./hommage-retraite.json');

const VOIX = Object.freeze(['pudique', 'chambreur', 'ancien', 'sensible', 'competiteur']);
// Ce qu'on garde d'abord (trois au plus), et ce dont il parle.
const FORCE = Object.freeze(['titre', 'debut', 'montee', 'capitaine', 'record', 'selection', 'blessure', 'points', 'essais', 'prolongation', 'recrue', 'fidelite']);
const PAROLE = Object.freeze(['debut', 'titre', 'capitaine', 'montee', 'blessure', 'record', 'selection', 'points', 'essais', 'prolongation', 'recrue', 'fidelite']);
const array = x => Array.isArray(x) ? x : [];
const nombre = n => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f');
const mots = (texte, vars) => texte.replace(/\{(\w+)\}/g, (m, k) => vars[k] ?? m);

// Année civile d'une semaine de la saison (juillet à juin) ; autour du nouvel an, on ne tranche pas.
const annee = (libelle, s, w) => w <= 15 ? libelle(s).slice(0, 4) : w >= 28 ? String(Number(libelle(s).slice(0, 4)) + 1) : null;

/** Poids de l'histoire commune ; 0 : pas assez de saisons ensemble. */
function poids(joueur, { titres = 0, debut = false, brassard = false } = {}) {
  const T = TEXTES.seuil, toi = joueur?.avecToi;
  if (!toi || !(toi.matchs > 0) || (toi.saisons ?? 0) < T.saisons) return 0;
  return toi.matchs + (brassard ? T.brassard : 0) + T.titre * titres + (debut ? T.debut : 0);
}

/** Tous les souvenirs communs vérifiables d'un joueur, sans ordre. `lignes` : ses saisons avec toi [[saison, matchs, essais, points]]. */
function souvenirs({ joueur, lignes, releve, memoire, libelle, nomClub, avant = () => null, records = () => ({}) }) {
  const T = TEXTES.seuil, id = joueur.id, out = [];
  const jouees = new Map(array(lignes).filter(l => l[1] > 0).map(l => [l[0], l]));
  const matchsClub = new Map(array(releve.saisons).map(l => [l[0], l[1]]));
  const rencontre = (pour, contre, adv) => adv === null || adv === undefined || pour === null || contre === null ? null
    : { pour, contre, adversaire: { id: adv, nom: nomClub(adv) ?? null } };
  const poser = (genre, saison, titre, detail, plus = {}) => out.push({ genre, saison: saison === null ? null : libelle(saison), rang: saison ?? 0, titre, detail, ...plus });

  // Première titularisation : journal des débuts, tenu seulement quand l'histoire d'avant est connue (jeunes du club).
  const debut = array(releve.debuts).find(d => d[0] === id && d[1] === 2);
  if (debut) poser('debut', debut[2], 'Sa première titularisation', '', { match: rencontre(debut[5], debut[6], debut[7]) });

  const detailDe = m => String(m.libelle || '').split(' · ')[1] || '';
  // Titres et montées : seulement une saison où il a vraiment compté sur le terrain (part des matchs du club).
  const present = s => jouees.has(s) && jouees.get(s)[1] >= Math.max(1, (matchsClub.get(s) ?? 0) * T.part);
  for (const m of array(memoire?.moments)) {
    if ((m.genre === 'titre' || m.genre === 'montee') && present(m.saison)) {
      const n = jouees.get(m.saison)[1];
      poser(m.genre, m.saison, m.genre === 'titre' ? 'Champions ensemble' : 'La montée', detailDe(m),
        { matchs: n, match: m.genre === 'titre' ? rencontre(m.pour, m.contre, m.adversaire?.id) : null });
    } else if (m.joueur?.id === id && m.genre === 'record') {
      // Encore à lui le jour où il part, avec son total d'aujourd'hui ; battu depuis : rien.
      const k = ['matchs', 'essais', 'points'].find(x => detailDe(m).endsWith(x)), total = k ? records(id)[k] : null;
      if (total) poser('record', m.saison, 'Le record du club', nombre(total) + ' ' + k, { nombre: total });
    } else if (m.joueur?.id === id && m.genre === 'selection') poser('selection', m.saison, 'Sa première sélection', detailDe(m));
  }

  // Brassard : le capitaine que TU as désigné, cette saison (le jeu ne garde pas les désignations des saisons passées ; le
  // « capitaine » de la mémoire du club peut être déduit du courrier ou du mental : jamais repris ici).
  if (releve.brassard === id && present(releve.saison)) poser('capitaine', releve.saison, 'Ton capitaine', '');

  // Longue blessure, suivie d'un retour sur le terrain.
  const faits = array(releve.faits).filter(f => f[0] === id);
  const retour = faits.filter((f, i) => f[1] === 2 && Number.isSafeInteger(f[4]) && f[4] >= T.blessureSemaines
    && (array(lignes).some(l => l[0] > f[2] && l[1] > 0))).sort((a, b) => b[4] - a[4])[0];
  if (retour) poser('blessure', retour[2], 'Son retour', retour[4] + ' semaines d’absence', { semaines: retour[4] });

  // Première arrivée au club, sous tes ordres : ni jeune du club, ni joueur déjà là, ni revenu après un départ.
  const mouvements = array(releve.mouvements).filter(m => m[2] === id), premier = mouvements[0];
  const dejaLa = debut || avant(id) !== null || array(releve.debuts).some(d => d[0] === id) || premier && (premier[1] !== 1
    || [...array(lignes).map(l => l[0]), ...array(releve.saisons).filter(l => array(l[2]).some(j => j[0] === id)).map(l => l[0])].some(s => s < premier[0]));
  const arrivee = !dejaLa && premier && (premier[6] === 'transfert' || premier[6] === 'libre') ? premier : null;
  if (arrivee) poser('recrue', arrivee[0], 'Son arrivée au club', '', { annee: annee(libelle, arrivee[0], arrivee[3]) });

  // Il a signé pour rester : sa première prolongation sous tes ordres.
  const reste = faits.find(f => f[1] === 3);
  if (reste) poser('prolongation', reste[2], 'Il reste avec nous', 'Contrat prolongé');

  // Totaux sous tes ordres, en dernier : essais ou points, puis matchs ; sa meilleure saison si une seule se détache.
  const toi = joueur.avecToi || {}, total = (genre, k, n, mot) => {
    const l = [...jouees.values()].filter(x => Number.isSafeInteger(x[k])).sort((a, b) => b[k] - a[k]);
    const seule = l.length > 1 && l[0][k] > l[1][k] ? l[0] : null;
    out.push({ genre, saison: null, rang: releve.saison + 1, titre: nombre(n) + ' ' + mot, detail: seule ? 'dont ' + nombre(seule[k]) + ' en ' + libelle(seule[0]) : 'en ' + jouees.size + ' saisons', nombre: n });
  };
  // Manager parti de ce club puis revenu : ses totaux d'avant peuvent manquer, aucun chiffre commun n'est avancé.
  if (releve.managerRevenu) return out;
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

/** Le mot du joueur : [phrase sur votre histoire, phrase de fin]. `joue` : il a joué le dernier match à domicile. */
function mot(choisis, joueur, tour, joue = false) {
  const voix = VOIX[((tour % VOIX.length) + VOIX.length) % VOIX.length], T = TEXTES.voix[voix];
  const sujet = PAROLE.map(g => choisis.find(s => s.genre === g)).find(s => s && (s.genre !== 'debut' || s.match?.adversaire?.nom) && (s.genre !== 'recrue' || s.annee));
  const genre = sujet?.genre ?? null;
  const vars = { adv: sujet?.match?.adversaire?.nom, score: sujet?.match ? sujet.match.pour + '-' + sujet.match.contre : undefined,
    an: sujet?.annee, s: sujet?.semaines, n: nombre(sujet?.nombre ?? joueur.avecToi.matchs) };
  const permise = f => typeof f === 'string' || (f.si !== 'joue' || joue) && !array(f.sauf).includes(genre);
  const depart = Math.floor(Math.max(0, tour) / VOIX.length), fins = T.fin.map((_, i) => T.fin[(depart + i) % T.fin.length]);
  const fin = fins.find(permise);
  return { voix, sujet: genre, phrases: [...(genre ? [mots(T[genre], vars)] : []), fin.t ?? fin] };
}

/** Ses vraies années au club, sinon celles passées avec toi ; null si on ne peut pas l'affirmer (parti puis revenu). */
function plaque(joueur, lignes, releve, libelle, avant) {
  const siens = array(releve.mouvements).filter(m => m[2] === joueur.id), a = Number(libelle(releve.saison).slice(0, 4)) + 1;
  if (releve.managerRevenu || siens.some(m => m[1] === -1)) return null;
  const de = avant(joueur.id) ?? (siens[0] ? Number(annee(libelle, siens[0][0], siens[0][3])) || null : null);
  if (de) return { de, a, avecToi: false };
  const premiere = array(lignes).filter(l => l[1] > 0).map(l => l[0]).sort((x, y) => x - y)[0];
  return premiere === undefined ? null : { de: Number(libelle(premiere).slice(0, 4)), a, avecToi: true };
}

/** Retraités d'avant (au moins deux saisons jouées) : la scène de chacun a fait tourner voix et images d'un cran. */
function dejaPartis(releve) {
  const jouees = new Map();
  for (const [, , joueurs] of array(releve.saisons)) for (const [id, minutes] of array(joueurs)) if (minutes > 0) jouees.set(id, (jouees.get(id) || 0) + 1);
  return new Set(array(releve.mouvements).filter(m => m[1] === -1 && m[6] === 'retraite' && m[0] < releve.saison && (jouees.get(m[2]) || 0) >= TEXTES.seuil.saisons).map(m => m[2])).size;
}

/**
 * Hommages de la saison : Map(id → hommage). `partants` : cadres sur le départ (legendes-club.cjs, `adieux`).
 * @param {function} [p.avant] identifiant → année d'arrivée connue d'avant la carrière, sinon null
 * @param {function} [p.records] identifiant → {matchs|essais|points: total} des records du club encore à lui
 */
function hommages({ partants, releve, memoire, libelle, nomClub, avant = () => null, records = () => ({}), joue = () => false }) {
  if (releve.finClub !== true) return new Map();
  const T = TEXTES.seuil, carrieres = new Map(array(releve.carrieres).map(c => [c[0], c[1]])), definitives = new Set(array(releve.definitives));
  const retenus = [];
  for (const joueur of array(partants)) {
    if (joueur.motif !== 'retraite' || !joueur.id || !definitives.has(joueur.id)) continue;
    const lignes = carrieres.get(joueur.id), liste = souvenirs({ joueur, lignes, releve, memoire, libelle, nomClub, avant, records });
    const p = poids(joueur, { titres: liste.filter(s => s.genre === 'titre').length, debut: liste.some(s => s.genre === 'debut'), brassard: liste.some(s => s.genre === 'capitaine') });
    const choisis = choisir(liste);
    if (p >= T.poids && choisis.length >= T.souvenirs) retenus.push({ joueur, p, choisis, lignes });
  }
  // Les plus forts, puis un ordre qui ne dépend que d'eux : la voix ne change pas d'une ouverture à l'autre.
  const parId = (a, b) => (a.joueur.id < b.joueur.id ? -1 : 1), base = dejaPartis(releve) + releve.club;
  const gardes = retenus.sort((a, b) => b.p - a.p || parId(a, b)).slice(0, T.parSaison).sort(parId);
  return new Map(gardes.map(({ joueur, choisis, lignes }, i) => {
    const tour = base + i;
    return [joueur.id, { tour, ouverture: TEXTES.ouverture[tour % TEXTES.ouverture.length], plaque: plaque(joueur, lignes, releve, libelle, avant),
      souvenirs: choisis.map(({ rang, ...s }) => s), mot: mot(choisis, joueur, tour, joue(joueur.id)) }];
  }));
}

module.exports = { hommages, souvenirs, choisir, mot, poids, plaque, TEXTES, VOIX, FORCE, PAROLE };
