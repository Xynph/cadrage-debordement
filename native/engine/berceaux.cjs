'use strict';
// Berceau et club formateur des jeunes (lot 1 des origines, 22/12/2026).
// Installé tel quel dans la VM de la carrière (aucun require) : `nativeBerceaux`, avec la table berceaux.json, la nation
// d'un joueur (code du jeu, player-facts.cjs) et le nom affiché d'une nation.
// Règle : tout jeune né dans la carrière, quelle que soit sa nationalité, reçoit un bassin de son pays et un premier club
// amateur inventé de ce bassin. S'il est formé dans un club de son pays, environ 55 % de chances (« du cru ») de venir du
// bassin de ce club ; sinon tirage dans la table de son pays selon les poids. Une nation sans table reçoit un bassin de
// repli au nom du pays (jamais de jeune sans berceau). Rien pour les joueurs de la base.
// Carrières créées après ce lot seulement (S.berceauxVersion === 1) ; au rejeu d'une ligne sans la marque `berceaux`,
// `nativeAncienBerceaux` coupe tout (journal-marques.cjs). Tirage : empreinte de l'identifiant du joueur, jamais le
// générateur aléatoire du moteur (les autres tirages ne bougent pas).
// origine = {bassin (« NATION:id »), club, premiersPas (saison de ses premiers pas, peut précéder la carrière),
// centre (club), entree (saison)}. Rien n'est enregistré pour un jeune du centre (sauvegarde inchangée) : son origine se
// recalcule de son identifiant `youth-<club>-<saison>-<rang>` (club du centre, saison d'entrée ; âge d'entrée 17 + empreinte % 3,
// comme academyPlayer). Seule une recrue du réseau des clubs formateurs garde `p.origine` (son club amateur est connu).
// Lot 2 (« enfants du pays », enfants-pays.cjs, S.enfantsPays) : bassin visé par les recruteurs d'un club (S.enfantsPays.choix,
// lu selon la saison d'entrée du jeune) et territoire d'un jeune d'outre-mer ou du Pacifique (territoireDe : nom, portrait).
module.exports = function berceaux(table = {}, nation = null, nomNation = null) {
  const VERSION = 1;
  const hache = texte => { let h = 0x811c9dc5; for (const c of String(texte)) { h ^= c.codePointAt(0); h = Math.imul(h, 0x01000193) >>> 0; } h ^= h >>> 15; h = Math.imul(h, 0x2c1b3c6d) >>> 0; h ^= h >>> 12; return h >>> 0; };
  const pays = table.pays && typeof table.pays === 'object' ? table.pays : {};
  const parId = new Map();
  for (const [code, p] of Object.entries(pays)) for (const b of p.bassins ?? []) parId.set(code + ':' + b.id, b);
  const repliClubs = Array.isArray(table.repli?.clubs) && table.repli.clubs.length ? table.repli.clubs : ['Union des Collines'];
  const cru = Number.isFinite(table.cru) ? table.cru : 55;
  const tirer = (code, h) => {
    const liste = pays[code]?.bassins ?? [];
    const total = liste.reduce((t, b) => t + b.poids, 0);
    let r = h % Math.max(1, total);
    for (const b of liste) { if (r < b.poids) return code + ':' + b.id; r -= b.poids; }
    return null;
  };
  const duClub = id => (table.clubs && Object.hasOwn(table.clubs, String(id)) ? table.clubs[String(id)] : null);
  const actif = s => s?.berceauxVersion === VERSION && globalThis.nativeAncienBerceaux !== true;
  const codeValide = code => typeof code === 'string' && /^[A-Z]{3}$/.test(code);
  const clubsDe = cle => parId.get(cle)?.clubs ?? (/^[A-Z]{3}:repli$/.test(cle) ? repliClubs : null);
  // « Formé à l'Entente… », « Formé au Sporting… » ; les clubs du réseau Monde portent leur article.
  const article = club => table.reseau?.[club]?.article ?? (/^[AEIOUYÉÈÊÂÎÔH]/i.test(club) ? "à l'" : 'au ');

  // Bassin et club d'un jeune de nation `code`, formé dans un club dont le bassin est `bassinDuClub` (« NATION:id » ou null).
  // `vise` (lot 2) : bassin du même pays visé par les recruteurs du club cette saison-là : 45 % des jeunes du pays en viennent et
  // la part « du cru » tombe à 25 % ; viser son propre bassin la porte à 75 %.
  const VISE = 45, CRU_AILLEURS = 25, CRU_VISE = 75;
  function tirage(id, code, bassinDuClub, saison, age, vise = null) {
    if (!codeValide(code)) return null;
    const chezLui = typeof bassinDuClub === 'string' && bassinDuClub.startsWith(code + ':') && parId.has(bassinDuClub);
    const de = hache(id + '|cru') % 100, cible = typeof vise === 'string' && vise.startsWith(code + ':') && parId.has(vise) ? vise : null;
    const table_ = () => tirer(code, hache(id + '|table')) ?? code + ':repli';
    const bassin = !cible ? (chezLui && de < cru ? bassinDuClub : table_())
      : cible === bassinDuClub ? (de < CRU_VISE ? cible : table_())
      : de < VISE ? cible : chezLui && de < VISE + CRU_AILLEURS ? bassinDuClub : table_();
    const clubs = clubsDe(bassin);
    if (!clubs?.length) return null;
    const club = clubs[hache(id + '|club') % clubs.length];
    // Premiers pas entre 5 et 10 ans.
    const debut = 5 + hache(id + '|premiers') % 6;
    return { bassin, club, premiersPas: saison - Math.max(1, (Number(age) || 17) - debut) };
  }

  // Empreinte des identifiants de academyPlayer (seedHash, dist/rugby.js).
  const empreinte = texte => { let h = 2166136261; for (const c of String(texte)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };
  // Lot 2 : règle des enfants du pays (repère posé à la création, enfants-pays.cjs).
  const paysActif = s => s?.enfantsPays?.version === 1 && Array.isArray(s.enfantsPays.choix) && globalThis.nativeAncienEnfantsPays !== true;
  // Bassin visé par un club pour les jeunes entrés à la saison `saison` : dernier choix pris pour cette saison ou une d'avant.
  function bassinVise(s, clubId, saison) {
    if (!paysActif(s)) return null;
    let choix = null;
    for (const c of s.enfantsPays.choix) if (c.club === clubId && c.saison <= saison && (!choix || c.saison > choix.saison)) choix = c;
    return choix?.bassin ?? null;
  }

  // Origine d'un joueur dans la carrière `s` : celle enregistrée (réseau), sinon recalculée pour un jeune né dans la carrière.
  function origineDe(s, p) {
    if (!p || typeof p !== 'object') return null;
    if (p.origine && typeof p.origine === 'object') return p.origine;
    if (!actif(s) || typeof nation !== 'function') return null;
    const m = /^youth-(\d+)-(\d+)-\d+$/.exec(String(p.id));
    const home = m ? s.clubs?.[Number(m[1])] : null;
    if (!home || !Number.isInteger(home.id)) return null;
    const saison = Number(m[2]);
    const t = tirage(p.id, nation(p.id), duClub(home.id), saison, 17 + empreinte(p.id) % 3, bassinVise(s, home.id, saison));
    return t ? { ...t, centre: home.id, entree: saison } : null;
  }

  // Territoire d'un jeune (lot 2) : parmi ceux de son bassin où son premier club amateur a sa place ; null ailleurs.
  function territoireDe(s, p) {
    if (!paysActif(s)) return null;
    const o = origineDe(s, p), liste = o ? table.territoires?.[o.bassin] : null;
    const possibles = Array.isArray(liste) ? liste.filter(t => t.clubs.includes(o.club)) : [];
    let r = hache(p.id + '|territoire') % Math.max(1, possibles.reduce((n, t) => n + t.poids, 0));
    for (const t of possibles) { if (r < t.poids) return t; r -= t.poids; }
    return null;
  }
  const groupesNoms = new Map();
  // Prénoms et noms d'un territoire, au format des listes de noms-nationalite.cjs.
  const nomsTerritoire = t => {
    if (!groupesNoms.has(t.id)) groupesNoms.set(t.id, t.noms.map(([part, prenoms, noms]) => [part, prenoms.split('|'), noms.split('|')]));
    return groupesNoms.get(t.id);
  };

  // Combinaisons prénom + nom d'un territoire que le tirage ne donne jamais (personnes réelles relevées à la relecture).
  const exclusNoms = new Map();
  const exclusTerritoire = t => {
    if (!exclusNoms.has(t.id)) exclusNoms.set(t.id, new Set(Array.isArray(t.exclus) ? t.exclus : []));
    return exclusNoms.get(t.id);
  };

  // Recrue du réseau des clubs formateurs (dist/espoirs-strategy-v95-v100.js) : son club amateur est connu.
  function reseau(s, p, clubAmateur, centre, saison) {
    if (!actif(s) || !p || !Object.hasOwn(table.reseau ?? {}, clubAmateur)) return;
    const bassin = table.reseau[clubAmateur].bassin;
    if (!parId.has(bassin)) return;
    const debut = 5 + hache(p.id + '|premiers') % 6;
    p.origine = { bassin, club: clubAmateur, premiersPas: saison - Math.max(1, (Number(p.age) || 17) - debut), centre, entree: saison };
  }

  const nomBassin = cle => parId.get(cle)?.nom ?? (/^[A-Z]{3}:repli$/.test(cle) && typeof nomNation === 'function' ? nomNation(cle.slice(0, 3)) ?? null : null);

  // Projection pour la fiche (player-facts.cjs) : {} sans origine.
  function projeter(p, s = null) {
    const o = origineDe(s, p);
    const nom = o && typeof o === 'object' ? nomBassin(o.bassin) : null;
    if (typeof nom !== 'string' || !nom || typeof o.club !== 'string') return {};
    const territoire = territoireDe(s, p);
    return { berceau: nom, ...(territoire ? { territoire: territoire.nom } : {}), clubFormateur: o.club, clubFormateurArticle: article(o.club),
      premiersPas: o.premiersPas, centreEntree: o.entree, centreClub: o.centre };
  }

  // Contrôle de forme d'une origine enregistrée (academy.cjs, sauvegardes).
  const valide = (o, saisonMax) => !!o && typeof o === 'object' && !Array.isArray(o)
    && Object.keys(o).every(k => ['bassin', 'club', 'premiersPas', 'centre', 'entree'].includes(k))
    && typeof o.bassin === 'string' && (parId.has(o.bassin) || /^[A-Z]{3}:repli$/.test(o.bassin))
    && typeof o.club === 'string' && o.club.length > 0 && o.club.length <= 80
    && Number.isSafeInteger(o.premiersPas) && o.premiersPas > -40 && Number.isSafeInteger(o.centre) && o.centre >= 0
    && Number.isSafeInteger(o.entree) && o.entree >= o.premiersPas && (!Number.isSafeInteger(saisonMax) || o.entree <= saisonMax + 1);

  return { VERSION, actif, origineDe, reseau, projeter, valide, tirage, duClub, clubsDe, nomBassin,
    paysActif, bassinVise, territoireDe, nomsTerritoire, exclusTerritoire, bassinsDuPays: code => (pays[code]?.bassins ?? []).map(b => ({ id: code + ':' + b.id, nom: b.nom, poids: b.poids, lointain: b.lointain === true })),
    bassins: () => [...parId.keys()], pays: () => Object.keys(pays),
    // Parts des jeunes du pays selon le choix des recruteurs : [bassin visé, bassin du club, reste du pays] (lecture pour l'écran).
    parts: () => ({ pays: [0, cru, 100 - cru], autre: [VISE, CRU_AILLEURS, 100 - VISE - CRU_AILLEURS], club: [CRU_VISE, 0, 100 - CRU_VISE] }) };
};
