'use strict';
// Visages sans doublon dans un même club (option A, 17/12/2026).
// Le visage affiché d'un joueur vient de son identifiant d'apparence (portrait-looks.cjs : banque de 160 visages, rabotée
// par carrure et teinte). Ici, un joueur d'un club qui n'a pas encore d'`appearanceId` en reçoit un, choisi pour que son
// visage affiché ne soit pas déjà pris dans l'effectif ; il est écrit dans la carrière, donc il ne bouge plus (arrivée dans
// un autre club, prêt, rachat : le visage suit le joueur, personne d'autre n'est réattribué).
// Sans aléa ni horloge : même carrière, même résultat. Actif seulement avec `S.visagesClub===1`, posé à la création d'une
// carrière (et par la marque `visagesClub` du journal) : les carrières d'avant gardent exactement leurs visages.
const portraits = require('./portraits.cjs');
const visagesJeunes = require('./visages-jeunes.cjs');
const VERSION = 1;
const ESSAIS = 120; // identifiants essayés par joueur (la banque compte 160 visages, certains écartés par carrure et teinte)
// Identifiant d'apparence court (la carrière en écrit un par joueur : ~7 octets au lieu de l'identifiant complet du joueur).
const jeton = (id, lettre, k) => lettre + portraits.hash(id + ':' + lettre + k).toString(36) + (lettre === 'u' ? ':u' + k : '');
const actif = s => !!s && s.visagesClub === VERSION;
const sansPhoto = (looks, p) => p && typeof p === 'object' && typeof p.id === 'string' && !looks.hasRealPhoto(p);
const visage = (looks, p) => looks.resolve(p, true).cell;

// Attribue les visages manquants de tous les clubs ; renvoie le nombre de joueurs touchés.
// `epargner` (visages-personnes.cjs, effectif de départ) : les portraits jeunes sont d'abord laissés au centre de formation.
function assurer(s, looks, epargner = false) {
  if (!actif(s) || !Array.isArray(s.clubs)) return 0;
  // Visages jeunes (visages-jeunes.cjs) : les portraits portés au centre du club comptent comme pris, un pro n'a pas le visage d'un jeune.
  const jeunes = visagesJeunes.actif(s) ? visagesJeunes.groupes(s) : null;
  let touches = 0;
  for (const [rang, club] of s.clubs.entries()) {
    const joueurs = club && Array.isArray(club.players) ? club.players : null;
    if (!joueurs) continue;
    const libres = joueurs.filter(p => sansPhoto(looks, p) && !(typeof p.appearanceId === 'string' && p.appearanceId.length > 0));
    if (libres.length === 0) continue;
    const pris = new Map();
    for (const p of [...joueurs, ...(jeunes ? jeunes[rang][0] : [])]) if (sansPhoto(looks, p) && typeof p.appearanceId === 'string' && p.appearanceId.length > 0) { const c = visage(looks, p); pris.set(c, (pris.get(c) || 0) + 1); }
    for (const p of libres) {
      let choix = null, cellule = -1, rare = Infinity;
      // Deux passes : visages de la teinte attendue (identifiants « :vN »), puis, si tous sont pris, toutes teintes (« :uN »).
      for (const [lettre, reserve] of epargner ? [['v', true], ['v', false], ['u', true], ['u', false]] : [['v', false], ['u', false]]) {
        for (let k = 0; k < ESSAIS && rare > 0; k++) {
          const essai = jeton(p.id, lettre, k);
          // Identifiant définitif (le moteur de portrait peut le décliner en ':cN' selon carrure et teinte), puis visage qu'il donne.
          const id = looks.resolve({ ...p, appearanceId: essai }, true).appearanceId;
          const c = visage(looks, { ...p, appearanceId: id }), n = reserve && looks.AGES[c] !== 'A' ? Infinity : pris.get(c) || 0;
          if (n < rare) { rare = n; choix = id; cellule = c; }
        }
        if (rare === 0) break;
      } // aucun visage libre : on garde le doublon le plus rare (effectif de plus de 160 joueurs)
      p.appearanceId = choix;
      pris.set(cellule, (pris.get(cellule) || 0) + 1);
      touches++;
    }
  }
  return touches;
}

// Doublons visibles par club : { clubId: joueurs en trop } (mesure et tests).
function doublons(s, looks, effectif = club => club.players) {
  const out = {};
  for (let i = 0; i < s.clubs.length; i++) {
    const vus = new Set(); let n = 0;
    for (const p of effectif(s.clubs[i]) || []) {
      if (!sansPhoto(looks, p)) continue;
      const c = visage(looks, p);
      if (vus.has(c)) n++; else vus.add(c);
    }
    out[i] = n;
  }
  return out;
}

module.exports = { VERSION, actif, assurer, doublons };
