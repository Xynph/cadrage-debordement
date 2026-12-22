'use strict';
// Berceau et club formateur des jeunes (lot 1 des origines, 22/12/2026, captures/origines-joueurs/PROPOSITION.md).
// Installé tel quel dans la VM de la carrière (aucun require) : `nativeBerceaux`, avec la table berceaux.json et la nation
// affichée d'un joueur (player-facts.cjs).
// Règle : un jeune FRANÇAIS né dans la carrière, dans le centre d'un club français, reçoit un bassin (environ 55 % de
// chances : celui de son club, « du cru » ; sinon tiré dans la table de France selon les poids) et un premier club
// amateur inventé de ce bassin. Rien pour la base, les étrangers ou les clubs hors de France.
// Carrières créées après ce lot seulement (S.berceauxVersion === 1) ; au rejeu d'une ligne sans la marque `berceaux`,
// `nativeAncienBerceaux` coupe tout (journal-marques.cjs). Tirage : empreinte de l'identifiant du joueur, jamais le
// générateur aléatoire du moteur (les autres tirages ne bougent pas).
// origine = {bassin, club, premiersPas (saison de ses premiers pas, peut précéder la carrière), centre (club), entree (saison)}.
module.exports = function berceaux(table = {}, nation = null) {
  const VERSION = 1;
  const hache = texte => { let h = 0x811c9dc5; for (const c of String(texte)) { h ^= c.codePointAt(0); h = Math.imul(h, 0x01000193) >>> 0; } h ^= h >>> 15; h = Math.imul(h, 0x2c1b3c6d) >>> 0; h ^= h >>> 12; return h >>> 0; };
  const bassins = Array.isArray(table.bassins) ? table.bassins : [];
  const parId = new Map(bassins.map(b => [b.id, b]));
  const total = bassins.reduce((t, b) => t + b.poids, 0);
  const cru = Number.isFinite(table.cru) ? table.cru : 55;
  const tirer = h => { let r = h % Math.max(1, total); for (const b of bassins) { if (r < b.poids) return b.id; r -= b.poids; } return bassins[0]?.id ?? null; };
  const duClub = id => (table.clubs && Object.hasOwn(table.clubs, String(id)) ? table.clubs[String(id)] : null);
  const actif = s => s?.berceauxVersion === VERSION && globalThis.nativeAncienBerceaux !== true;
  // « Formé à l'Entente… », « Formé au Sporting… » ; les clubs du réseau Monde portent leur article.
  const article = club => table.reseau?.[club]?.article ?? (/^[AEIOUYÉÈÊÂÎÔH]/i.test(club) ? "à l'" : 'au ');

  function tirage(id, bassinDuClub, saison, age) {
    const bassin = bassinDuClub && hache(id + '|cru') % 100 < cru ? bassinDuClub : tirer(hache(id + '|table'));
    const b = parId.get(bassin);
    if (!b || !b.clubs?.length) return null;
    const club = b.clubs[hache(id + '|club') % b.clubs.length];
    // Premiers pas entre 5 et 10 ans.
    const debut = 5 + hache(id + '|premiers') % 6;
    return { bassin, club, premiersPas: saison - Math.max(1, (Number(age) || 17) - debut) };
  }

  // Jeune neuf (academyPlayer, dist/development.js) : pose p.origine si la règle s'applique.
  function poser(s, p, home, saison) {
    if (!actif(s) || !p || p.origine !== undefined || !home || !Number.isInteger(home.id)) return;
    const bassinClub = duClub(home.id);
    if (!bassinClub) return;
    if (typeof nation === 'function' && nation(p.id) !== 'FRA') return;
    const t = tirage(p.id, bassinClub, saison, p.age);
    if (t) p.origine = { ...t, centre: home.id, entree: saison };
  }

  // Recrue du réseau des clubs formateurs (dist/espoirs-strategy-v95-v100.js) : son club amateur est connu.
  function reseau(s, p, clubAmateur, centre, saison) {
    if (!actif(s) || !p || !Object.hasOwn(table.reseau ?? {}, clubAmateur)) return;
    const bassin = table.reseau[clubAmateur].bassin;
    if (!parId.has(bassin)) return;
    const debut = 5 + hache(p.id + '|premiers') % 6;
    p.origine = { bassin, club: clubAmateur, premiersPas: saison - Math.max(1, (Number(p.age) || 17) - debut), centre, entree: saison };
  }

  // Projection pour la fiche (player-facts.cjs) : {} sans origine.
  function projeter(p) {
    const o = p?.origine;
    if (!o || typeof o !== 'object' || !parId.has(o.bassin) || typeof o.club !== 'string') return {};
    return { berceau: parId.get(o.bassin).nom, clubFormateur: o.club, clubFormateurArticle: article(o.club),
      premiersPas: o.premiersPas, centreEntree: o.entree, centreClub: o.centre };
  }

  // Contrôle de forme d'une origine enregistrée (academy.cjs, sauvegardes).
  const valide = (o, saisonMax) => !!o && typeof o === 'object' && !Array.isArray(o)
    && Object.keys(o).every(k => ['bassin', 'club', 'premiersPas', 'centre', 'entree'].includes(k))
    && parId.has(o.bassin) && typeof o.club === 'string' && o.club.length > 0 && o.club.length <= 80
    && Number.isSafeInteger(o.premiersPas) && o.premiersPas > -40 && Number.isSafeInteger(o.centre) && o.centre >= 0
    && Number.isSafeInteger(o.entree) && o.entree >= o.premiersPas && (!Number.isSafeInteger(saisonMax) || o.entree <= saisonMax + 1);

  return { VERSION, actif, poser, reseau, projeter, valide, tirage, duClub, bassins: () => bassins.map(b => b.id) };
};
