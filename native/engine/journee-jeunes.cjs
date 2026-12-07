'use strict';
// « Journée des jeunes » et « enfant du club » : lectures pures, NON BRANCHÉES (aucun écran, aucune
// commande, rien d'écrit dans la carrière : les parties existantes se rejouent à l'identique).
//
// - La promotion existe déjà (academy-groups.cjs, `S.academyIntake`) ; le choix des jeunes gardés
//   reste la commande `academy_intake_confirm`. Ce module ne fait que la présenter.
// - Il ne lit jamais `rating` ni `potential` : seulement les fourchettes du staff
//   (player-knowledge.cjs, `potentialRange`). Le staff peut donc se tromper.
// - « Enfant du club » n'est PAS un statut officiel (rien à voir avec le JIFF, jiff.cjs) : c'est un
//   jeune sorti du centre du club. Il se lit dans son identifiant, `youth-<club>-<saison>-<numéro>`.
//   Numéros du centre : 0 à 14 (promotion annuelle `intakeYouth`, dist/development.js, dont la
//   première d'une carrière neuve), 9000 à 19999 (remplaçant d'un jeune passé pro,
//   dist/espoirs-pro-v77.js), 60000 et plus (groupes du centre 60000+, nouvelles générations 70000+,
//   academy-groups.cjs). Écartés : 100+ et 500+ (renforts d'urgence), 300+ et 600+ (invités des
//   compétitions Espoirs), 900+ (petits clubs), 20000+ (compléments des centres, academy.cjs).
//   Limite : 300+ sert aussi à l'ancien accueil annuel des centres des autres clubs
//   (ai-roster-cycle.js) ; ces jeunes-là ne sont pas reconnus.
//
// Autonome (aucune référence extérieure) : `(journeeJeunes.toString())()` marche dans le moteur.
module.exports = function journeeJeunes() {
  const duCentre = n => n <= 14 || (n >= 9000 && n < 20000) || n >= 60000;
  const A_LA_UNE = 3;
  const REFERENCE = 5;
  // Écart (points de milieu de fourchette) entre les meilleurs de la promotion et les meilleurs
  // Juniors déjà là. Mêmes quatre mots que le pronostic d'avril (academy-intake.cjs).
  const VERDICTS = [[4, 'très prometteuse'], [1, 'prometteuse'], [-3, 'dans la moyenne'], [-Infinity, 'modeste']];

  function formation(id) {
    const m = /^youth-(\d+)-(\d+)-(\d+)$/.exec(String(id));
    if (!m || !duCentre(Number(m[3]))) return null;
    return { clubId: Number(m[1]), saison: Number(m[2]) };
  }
  const estEnfantDuClub = (player, clubId) => formation(player?.id)?.clubId === clubId;

  // effectif : joueurs pro du club ; centre : jeunes du centre ; ailleurs : joueurs des autres clubs.
  function enfantsDuClub(clubId, { effectif = [], centre = [], ailleurs = [] } = {}) {
    const vus = new Set();
    const prendre = liste => liste.filter(p => {
      if (!estEnfantDuClub(p, clubId) || vus.has(p.id)) return false;
      vus.add(p.id);
      return true;
    }).map(p => ({ id: p.id, promotion: formation(p.id).saison }))
      .sort((a, b) => a.promotion - b.promotion || (a.id < b.id ? -1 : 1));
    return { effectif: prendre(effectif), centre: prendre(centre), ailleurs: prendre(ailleurs),
      partEffectif: { enfants: effectif.filter(p => estEnfantDuClub(p, clubId)).length, total: effectif.length } };
  }

  const milieu = range => range && Number.isFinite(range.min) && Number.isFinite(range.max) ? (range.min + range.max) / 2 : null;

  // candidats : `S.academyIntake.players` ; juniors : jeunes déjà au centre ; connaissance : id -> fiche
  // projetée par le staff (au moins `potentialRange`) ; postes : les 15 postes du jeu (`POS`).
  function journee({ saison, candidats, juniors = [], connaissance = {}, postes }) {
    if (!Array.isArray(candidats) || !candidats.length) return null;
    const note = p => milieu(connaissance[p.id]?.potentialRange);
    const classes = candidats.slice().sort((a, b) => (note(b) ?? -1) - (note(a) ?? -1) || (a.id < b.id ? -1 : 1));
    const presents = juniors.filter(p => p.age <= 17);
    const manque = {};
    for (const pos of postes) manque[pos] = (manque[pos] || 0) + 2;
    for (const p of presents) if (manque[p.pos] > 0) manque[p.pos]--;
    const meilleurs = liste => {
      const notes = liste.map(note).filter(n => n !== null).sort((a, b) => b - a).slice(0, REFERENCE);
      return notes.length ? notes.reduce((a, b) => a + b, 0) / notes.length : null;
    };
    const promo = meilleurs(candidats), anciens = meilleurs(presents);
    return {
      saison,
      effectif: candidats.length,
      verdict: promo === null || anciens === null ? null : VERDICTS.find(([ecart]) => promo - anciens >= ecart)[1],
      aLaUne: classes.slice(0, A_LA_UNE).map(p => p.id),
      jeunes: classes.map((p, i) => ({
        id: p.id, name: p.name, pos: p.pos, age: p.age,
        rang: i + 1,
        prodige: !!p.prodigy,
        potentialRange: connaissance[p.id]?.potentialRange ?? null,
        posteEnManque: manque[p.pos] > 0,
      })),
      postesEnManque: Object.keys(manque).filter(pos => manque[pos] > 0).map(pos => ({
        pos, places: manque[pos], candidats: candidats.filter(p => p.pos === pos).length,
      })),
    };
  }

  return { formation, estEnfantDuClub, enfantsDuClub, journee };
};
