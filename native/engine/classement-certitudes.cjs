'use strict';
// Certitudes de classement (14/12/2026) : à partir du classement actuel et des matchs restants d'un championnat,
// ce qui est MATHÉMATIQUEMENT acquis ou perdu pour chaque club, jamais « probablement ».
//
// CONTRAT D'ENTRÉE : `restants` doit contenir TOUT match de classement non terminé : un match EN COURS (pas encore
// joué jusqu'au bout) et un match à forfait non encore enregistré y restent ; sinon les points maximums des clubs
// sont sous-estimés et une certitude fausse peut être annoncée. `classement` ne compte que des matchs terminés.
//
// Module pur : il ne lit ni n'écrit aucun état de carrière, ne change aucune règle de classement et n'ajoute aucun
// champ de sauvegarde. L'appelant lui donne le classement (clubId, points), les matchs restants (homeId, awayId) et
// les zones à surveiller ; l'affichage n'est pas branché (maquettes : docs/maquettes/classement-certitudes/).
//
// Méthode (volontairement prudente) :
//  1. Chaque club peut gagner, par match restant, au plus `max` points et au moins `min` points (barème de la
//     compétition, bonus compris : une victoire avec bonus offensif en vaut 5 au Top 14). Bornes de points
//     [ptsMin, ptsMax] = points actuels + restants × [min, max], indépendantes d'un club à l'autre (on suppose
//     le pire pour chaque comparaison, même quand deux rivaux se rencontrent).
//  2. Un rival Y est « sûrement devant » X si ptsMin(Y) > ptsMax(X), et « sûrement derrière » si ptsMax(Y) < ptsMin(X).
//     Une égalité de points n'est JAMAIS tranchée (départage : confrontations, différence, essais, tirage, etc.) :
//     elle compte contre le club dont on veut la certitude. D'où l'intervalle de rang prouvé :
//        meilleur rang  = 1 + (nombre de rivaux sûrement devant)
//        pire rang      = effectif − (nombre de rivaux sûrement derrière)
//  3. Une zone « les k premiers » est ACQUISE si pire rang ≤ k, PERDUE si meilleur rang > k, sinon OUVERTE
//     (ici : « incertain », on n'affiche rien).
// La méthode ne dit jamais faux ; elle peut taire une certitude réelle (c'est mesuré dans le test de force brute).

function factory() {
  // Barème d'un match, vu d'un seul club : [min, max] de points gagnés. Les bonus s'ajoutent à toute issue où ils sont
  // possibles (un nul peut valoir un bonus offensif ; une défaite peut valoir les deux bonus).
  function bornesMatch(bareme) {
    const { victoire, nul, defaite = 0, bonusOffensif = false, bonusDefensif = false } = bareme || {};
    for (const v of [victoire, nul, defaite]) if (!Number.isSafeInteger(v) || v < 0) throw new Error('barème de points invalide');
    const bo = bonusOffensif ? 1 : 0, bd = bonusDefensif ? 1 : 0;
    const issues = [victoire + bo, nul + bo, defaite + bo + bd, victoire, nul, defaite];
    return { min: Math.min(victoire, nul, defaite), max: Math.max(...issues) };
  }

  // Barème lu sur les règles du moteur (CDWorldCompetitions.rules) : rien n'est recopié ici.
  function baremeDe(C, competitionId) {
    const r = C.rules(competitionId);
    return { victoire: r.win, nul: r.draw, defaite: r.loss, bonusOffensif: !!r.bonus, bonusDefensif: !!r.bonus };
  }

  // Zones par défaut des championnats du mode Monde (docs/rugby-rules-reference.md, « Classement, phases finales,
  // accession et relégation — saison 2026/27 »). `entree` : rang le plus bas qui garantit la zone ; `sortie` : dernier
  // rang qui la permet encore. Les deux diffèrent quand une règle extérieure au classement peut déplacer la limite :
  //  - Europe (8 places par championnat) : la zone dépend de règles extérieures au classement que ce module ne connaît
  //    pas (les tenants de la Champions Cup et du Challenge, et au URC le champion, passent en priorité, même classés hors
  //    du top 8 : world-competitions.qualifyEurope). Prouvé par énumération de tous les choix de tenants avec la vraie
  //    fonction : sont toujours qualifiés les rangs 1 à 6 au Top 14 et à la PREM, 1 à 5 à l'URC (jusqu'à trois
  //    prioritaires hors du top 8 : champion URC 7e/8e, tenants Champions et Challenge) ; en revanche un club peut se
  //    qualifier à n'importe quel rang (jusqu'au 14e au Top 14, 10e à la PREM, 16e à l'URC) s'il tient un titre européen.
  //    Donc : « acquis » seulement aux rangs sûrs, JAMAIS « perdu » (sortie = dernier rang du championnat) ;
  //  - Top 14 / Pro D2 : le 13e / le 15e jouent un barrage (ni maintenus ni relégués d'office) : maintenu jusqu'au 12e /
  //    14e rang, relégué d'office seulement 14e / 16e.
  // Ordre de la liste = priorité d'affichage (la meilleure zone d'abord). Ce tableau est une donnée, pas une règle de
  // classement : l'appelant peut passer ses propres zones (Super Rugby, Japon, Nationale, Champ : non couverts ici).
  function zonesDe(competitionId) {
    const Z = (id, nature, entree, sortie = entree, principale = false) => ({ id, nature, entree, sortie, principale });
    switch (competitionId) {
      case 'elite': return [Z('demi-directe', 'qualification', 2), Z('phase-finale', 'qualification', 6, 6, true), Z('europe', 'qualification', 6, 14), Z('maintien', 'maintien', 12, 13)];
      case 'accession': return [Z('demi-directe', 'qualification', 2), Z('phase-finale', 'qualification', 6, 6, true), Z('maintien', 'maintien', 14, 15)];
      case 'prem': return [Z('demi-directe', 'qualification', 2), Z('phase-finale', 'qualification', 4, 4, true), Z('europe', 'qualification', 6, 10)];
      case 'urc': return [Z('phase-finale', 'qualification', 8, 8, true), Z('europe', 'qualification', 5, 16)];
      default: throw new Error('zones inconnues pour ' + competitionId);
    }
  }

  function entierPositif(v, msg) { if (!Number.isSafeInteger(v) || v < 0) throw new Error(msg); return v; }

  // evaluer({ classement:[{clubId, points}], restants:[{homeId, awayId}], bareme, zones, retraitsPossibles })
  //  - classement : une ligne par club du championnat (points déjà nets des retraits connus) ;
  //  - restants   : uniquement les matchs de classement pas encore joués (un match joué ou en cours n'y figure pas :
  //                 le fournir comme restant reste correct, il est alors simplement traité comme encore ouvert) ;
  //  - retraitsPossibles : { clubId: points } retrait de points encore possible avant la fin (défaut : aucun).
  // Rend un tableau (ordre du classement fourni) : { clubId, points, restants, ptsMin, ptsMax, rangMin, rangMax,
  //   zones:{ [id]:'acquis'|'perdu'|'ouvert' }, statut, cible } ; statut ∈ 'relegue' | 'qualifie' | 'maintenu' |
  //   'elimine' | 'plus-de-course' | null (incertain).
  function evaluer({ classement, restants = [], bareme, zones = [], retraitsPossibles = {} }) {
    if (!Array.isArray(classement) || !classement.length) throw new Error('classement requis');
    if (!Array.isArray(restants)) throw new Error('matchs restants : tableau requis');
    const { min, max } = bornesMatch(bareme);
    const ids = new Set(), restantsDe = new Map();
    for (const l of classement) {
      entierPositif(l.clubId, 'identifiant de club invalide'); entierPositif(l.points, 'points invalides');
      if (ids.has(l.clubId)) throw new Error('club en double'); ids.add(l.clubId); restantsDe.set(l.clubId, 0);
    }
    for (const m of restants) {
      if (!ids.has(m.homeId) || !ids.has(m.awayId) || m.homeId === m.awayId) throw new Error('match restant hors championnat');
      restantsDe.set(m.homeId, restantsDe.get(m.homeId) + 1); restantsDe.set(m.awayId, restantsDe.get(m.awayId) + 1);
    }
    const n = classement.length;
    for (const z of zones) if (!['qualification', 'maintien'].includes(z.nature) || !(z.entree >= 0 && z.entree <= z.sortie && z.sortie <= n)) throw new Error('zone invalide : ' + z.id);
    const bornes = classement.map(l => ({ clubId: l.clubId, points: l.points, restants: restantsDe.get(l.clubId), ptsMin: l.points + restantsDe.get(l.clubId) * min - (retraitsPossibles[l.clubId] || 0), ptsMax: l.points + restantsDe.get(l.clubId) * max }));
    return bornes.map(b => {
      let devant = 0, derriere = 0;
      for (const o of bornes) {
        if (o === b) continue;
        if (o.ptsMin > b.ptsMax) devant++;
        else if (o.ptsMax < b.ptsMin) derriere++;
      }
      const rangMin = 1 + devant, rangMax = n - derriere;
      const etat = {};
      for (const z of zones) etat[z.id] = rangMax <= z.entree ? 'acquis' : rangMin > z.sortie ? 'perdu' : 'ouvert';
      const parZone = z => zones.filter(x => x.nature === z);
      const maintien = parZone('maintien')[0], quals = parZone('qualification');
      const toutDecide = zones.length > 0 && zones.every(z => etat[z.id] !== 'ouvert');
      let statut = null, cible = null;
      if (maintien && etat[maintien.id] === 'perdu') { statut = 'relegue'; cible = maintien.id; }
      else {
        const acquise = quals.find(z => etat[z.id] === 'acquis');
        if (acquise) { statut = 'qualifie'; cible = acquise.id; }
        else if (maintien && etat[maintien.id] === 'acquis') { statut = 'maintenu'; cible = maintien.id; }
        else { const p = quals.find(z => z.principale); if (p && etat[p.id] === 'perdu') { statut = 'elimine'; cible = p.id; } }
        if (toutDecide && (statut === 'maintenu' || statut === 'elimine')) statut = 'plus-de-course';
        if (toutDecide && statut === null) statut = 'plus-de-course';
      }
      return { clubId: b.clubId, points: b.points, restants: b.restants, ptsMin: b.ptsMin, ptsMax: b.ptsMax, rangMin, rangMax, zones: etat, statut, cible };
    });
  }


  // --- Branchement à l'écran Classements (14/12/2026) -------------------------------------------------------------
  // Barème commun des championnats et poules du mode Monde : 4 / 2 / 0 + bonus offensif et défensif (max 5 par match,
  // min 0) ; lu sur rules() pour Top 14, Pro D2, PREM, URC et les poules d'Europe, sur pointsFor() pour la Nationale et
  // le Champ (mêmes valeurs). Un maximum trop haut ou un minimum trop bas ne font que taire des certitudes.
  const BAREME_COMMUN = { victoire: 4, nul: 2, defaite: 0, bonusOffensif: true, bonusDefensif: true };

  // Zones du moteur (world-standings-zones.json, déjà affichées en légende) → zones du calcul. Seule la phase finale
  // (rangs 1 à N de qualification) et le maintien (jusqu'avant le barrage de relégation) comptent : l'Europe, la montée
  // et les repêchages dépendent de règles hors classement et ne sont jamais annoncés. Rend [] si la carte est inconnue.
  function zonesDepuisCarte(zonesCarte, n) {
    const qual = zonesCarte.filter(z => ['bye', 'playoff'].includes(z.kind)), zs = [];
    if (qual.length) {
      const fin = Math.max(...qual.map(z => z.to));
      const contigu = [...qual].sort((a, b) => a.from - b.from).every((z, i, l) => z.from === (i ? l[i - 1].to + 1 : 1));
      if (!contigu) throw new Error('zones de qualification non contiguës');
      zs.push({ id: 'phase-finale', nature: 'qualification', entree: fin, sortie: fin, principale: true });
    }
    const barrage = zonesCarte.find(z => z.kind === 'relegation-playoff'), direct = zonesCarte.find(z => z.kind === 'relegation');
    if (barrage || direct) {
      const premier = Math.min(...[barrage, direct].filter(Boolean).map(z => z.from));
      zs.push({ id: 'maintien', nature: 'maintien', entree: premier - 1, sortie: direct ? direct.from - 1 : n });
    }
    return zs;
  }

  // Mot affiché pour un club selon l'état de ses zones : « Relégué », « Qualifié », « Maintenu », « Non qualifié » ou
  // null (rien d'acquis). « Éliminé » n'existe pas ; « Maintenu » passe avant « Non qualifié » (club sauvé mais hors
  // phase finale : le maintien est ce qui compte).
  function etiquette(etat) {
    if (etat.maintien === 'perdu') return 'Relégué';
    if (etat['phase-finale'] === 'acquis') return 'Qualifié';
    if (etat.maintien === 'acquis') return 'Maintenu';
    if (etat['phase-finale'] === 'perdu') return 'Non qualifié';
    return null;
  }

  // pourClassement({ lignes:[{clubId, points, rang, egaliteOuverte}], restants:[{homeId, awayId}], zones, bareme })
  // → Map clubId → mot. Classement terminé (aucun match restant) et sans égalité à départager : le rang publié est le
  // rang final, on le lit. Sinon, bornes de points (evaluer). Jamais d'exception : en cas de doute, aucun mot.
  function pourClassement({ lignes, restants, zones, bareme = BAREME_COMMUN }) {
    const sortie = new Map();
    if (!zones.length || !lignes.length) return sortie;
    try {
      const fini = !restants.length && lignes.every(l => !l.egaliteOuverte && Number.isInteger(l.rang) && l.rang >= 1);
      if (fini && new Set(lignes.map(l => l.rang)).size === lignes.length) {
        for (const l of lignes) {
          const etat = {};
          for (const z of zones) etat[z.id] = l.rang <= z.entree ? 'acquis' : l.rang > z.sortie ? 'perdu' : 'ouvert';
          const mot = etiquette(etat);
          if (mot) sortie.set(l.clubId, mot);
        }
        return sortie;
      }
      const evalue = evaluer({ classement: lignes.map(l => ({ clubId: l.clubId, points: l.points })), restants, bareme, zones });
      for (const e of evalue) { const mot = etiquette(e.zones); if (mot) sortie.set(e.clubId, mot); }
    } catch (erreur) { sortie.clear(); }
    return sortie;
  }

  return { bornesMatch, baremeDe, zonesDe, evaluer, zonesDepuisCarte, etiquette, pourClassement, BAREME_COMMUN };
}

const pur = factory();
module.exports = { ...pur, factory };
