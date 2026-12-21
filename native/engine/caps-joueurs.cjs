'use strict';
// Caps des joueurs de notre club (chantier « progrès visibles », 19/12/2026) : un cap est le franchissement d'un palier
// de LETTRE de la seule note du joueur (la lettre que montre l'écran : notation_staff.gd), jamais un nouveau nombre.
//
// Module en lecture seule : n'écrit rien dans S, ne tire aucun hasard, ne lit pas l'horloge. Il relit le relevé
// hebdomadaire des qualités (p.rh, 5 semaines glissantes : releve-qualites.cjs), recalcule le Niveau de chaque semaine
// (niveau-calcule.cjs) puis le met en lettre avec l'échelle ACTUELLE du staff, comme `lettre_passee` côté écran : la
// lettre d'il y a quatre semaines et celle d'aujourd'hui se comparent sur la même règle, donc un cap ne vient jamais
// d'un changement de référence du club. Même formule que notation_staff.gd (indice, erreur fixe du staff par joueur,
// référence = moyenne estimée de nos 15 meilleurs) : tests/caps-joueurs.cjs garde les constantes alignées.
//
// Seuls nos joueurs ont un cap : un joueur d'un autre club n'est jamais jugé ici, et un joueur jamais observé n'a
// aucune note (règle de recrutement de Léo), donc aucun cap.
// Fonctions de la VM : CDCapsJoueurs.{pourClub, lettre}.
const files = Object.freeze([]), commands = Object.freeze([]);
function factory() {
  const NB_LETTRES = 18, REFERENCE = 10, PAS = 2, TOP = 15, SEMAINES_MAX = 5;
  const LETTRES = ['E-', 'E', 'E+', 'D-', 'D', 'D+', 'C-', 'C', 'C+', 'B-', 'B', 'B+', 'A-', 'A', 'A+', 'S-', 'S', 'S+'];
  const nombre = v => typeof v === 'number' && Number.isFinite(v);
  const borne = (v, a, b) => Math.max(a, Math.min(b, v));
  // Arrondi de GDScript (roundi) : demi loin de zéro.
  const arrondi = v => Math.sign(v) * Math.round(Math.abs(v));
  // FNV-1a 32 bits → [-1, 1] (notation_staff.gd, _empreinte).
  function empreinte(texte) {
    let h = 2166136261;
    for (let i = 0; i < texte.length; i++) h = Math.imul(h ^ texte.charCodeAt(i), 16777619) >>> 0;
    return (h % 20001) / 10000 - 1;
  }
  // Jugement du staff (45-85) : moyenne des membres de notre staff ; 60 sans staff (notation_staff.gd, jugement).
  function jugement(s) {
    const st = s?.staffCareer;
    if (st?.version !== 1 || !Array.isArray(st.people)) return 60;
    let total = 0, n = 0;
    for (const bloc of st.people) for (const m of bloc || []) {
      if (!m || m.clubId !== s.club) continue;
      const v = m.rating ?? m.level;
      if (nombre(v)) { total += v; n++; }
    }
    return n ? borne(total / n, 45, 85) : 60;
  }
  const erreur = s => 6 + (1.5 - 6) * borne((jugement(s) - 45) / 40, 0, 1);
  const indice = (v, ref) => borne(REFERENCE + arrondi((v - ref) / PAS), 0, NB_LETTRES - 1);
  const outil = () => (typeof CDNiveauCalcule !== 'undefined' ? CDNiveauCalcule : typeof niveauCalculeModule !== 'undefined' ? niveauCalculeModule : null);
  const releve = () => (typeof CDReleveQualites !== 'undefined' ? CDReleveQualites : null);
  // Le joueur tel que l'écran le calcule : les traits cachés (régularité, grands matchs) ne sont pas montrés au manager,
  // le Niveau de l'Effectif les prend à leur valeur par défaut (player-knowledge.cjs). Même Niveau ici, donc même lettre.
  const vu = p => ({ ...p, hiddenTraitsV2: undefined });
  // Niveau calculé d'un joueur avec des qualités données (dixièmes) ; null si le calcul n'est pas possible.
  function niveauAvec(p, dix) {
    const nc = outil(), r = releve();
    if (!nc || !r || !Array.isArray(dix) || dix.length !== r.CLES.length) return null;
    const attributesV2 = Object.fromEntries(r.CLES.map((k, i) => [k, dix[i] / 10]));
    const n = nc.niveauJoueur({ ...vu(p), attributesV2 });
    return n && nombre(n.niveau) ? n.niveau : null;
  }
  function qualitesActuelles(p) {
    const nc = outil();
    return nc ? nc.qualites(p) : null;
  }
  // Graine de l'erreur du staff : celle de l'écran (notation_staff.gd, _empreinte(str(club.id) + "|" + id + "|n")). Godot relit
  // le numéro du club en nombre à virgule (str(102) donne « 102.0 ») : la graine de l'écran est donc « 102.0|… », que le moteur
  // reproduit pour qu'une lettre de cap soit exactement la lettre montrée à l'Effectif (tests/godot-caps-reference.cjs).
  const graineClub = club => (Number.isInteger(club) ? club + '.0' : String(club));
  const decalage = (s, p) => erreur(s) * empreinte(graineClub(s.club) + '|' + p.id + '|n');
  // Effectif de référence : nos joueurs (S.clubs[club].players), niveau calculé du jour + erreur fixe du staff.
  function referenceClub(s, joueurs) {
    const vals = [];
    for (const p of joueurs) {
      const q = qualitesActuelles(p), nc = outil();
      const n = q && nc ? nc.niveauJoueur(vu(p)) : null;
      if (n && nombre(n.niveau)) vals.push(n.niveau + decalage(s, p));
    }
    vals.sort((a, b) => b - a);
    const top = vals.slice(0, TOP);
    const moi = top.length ? top.reduce((a, b) => a + b, 0) / top.length : 65;
    // Repère relatif (notation_staff.gd, reference_effectif) : 70 % notre effectif, 30 % la division (meta.niveauDivision, model.cjs).
    const div = niveauDivision(s);
    return top.length && div !== null ? 0.7 * moi + 0.3 * div : moi;
  }
  // Même calcul que meta.niveauDivision du modèle : moyenne, sur les clubs de notre division, de la moyenne de leurs 15 meilleures notes.
  function niveauDivision(s) {
    try {
      if (!s?.worldMode?.leagues) return null;
      const ligue = Object.values(s.worldMode.leagues).find(l => Array.isArray(l?.members) && l.members.includes(s.club));
      const moyennes = (ligue?.members || []).map(id => {
        const r = (s.clubs?.[id]?.players || []).map(p => p.rating).filter(Number.isFinite).sort((a, b) => b - a).slice(0, 15);
        return r.length ? r.reduce((a, b) => a + b, 0) / r.length : null;
      }).filter(v => v !== null);
      return moyennes.length ? Math.round(moyennes.reduce((a, b) => a + b, 0) / moyennes.length * 10) / 10 : null;
    } catch { return null; }
  }
  // Cap récent d'un joueur : {id, sens: 1|-1, crans, de, vers, depuis (lundi du relevé où la lettre a changé pour la dernière fois)}
  // ou null. La comparaison va de la plus ancienne semaine relevée (4 semaines au plus) à la plus récente.
  function capDe(s, p, ref) {
    const r = releve();
    if (!r || typeof r.semaines !== 'function') return null;
    const sem = r.semaines(p);
    if (sem.length < 2) return null;
    const lettres = sem.map(w => { const n = niveauAvec(p, w.dix); return n === null ? null : indice(n + decalage(s, p), ref); });
    if (lettres.some(l => l === null)) return null;
    const de = lettres[0], vers = lettres[lettres.length - 1];
    if (de === vers) return null;
    // « depuis » : première semaine où la lettre actuelle est atteinte (et gardée).
    const depuis = sem[lettres.findIndex((l, k) => k > 0 && lettres.slice(k).every(x => x === vers))].lundi;
    return { id: p.id, sens: vers > de ? 1 : -1, crans: Math.abs(vers - de), de: LETTRES[de], vers: LETTRES[vers], indice: vers, depuis };
  }
  // Caps récents de nos joueurs : {[id]: cap}. Joueur sans relevé ou sans qualités : aucun cap.
  // `frais` : recalcul sans mémoire (décisions du moteur, courrier). Sans lui : mémorisé pour le même jour et la même
  // semaine de relevé, le temps que le modèle de l'écran soit construit (une lecture par joueur) ; jamais lu par une règle.
  let memo = null;
  function pourClub(s, frais = false) {
    const club = s?.clubs?.[s.club];
    if (!club || !Array.isArray(club.players) || !s.releveQualites?.s) return {};
    let jour = '';
    try { jour = CDWorldCareer.calendarToday(s); } catch { jour = ''; }
    const cle = [s.club, s.season, s.releveQualites.s, jour, club.players.length].join('|');
    if (!frais && memo && memo.s === s && memo.cle === cle) return memo.out;
    const ref = referenceClub(s, club.players), out = {};
    for (const p of club.players) { const c = p && capDe(s, p, ref); if (c) out[p.id] = c; }
    memo = { s, cle, out };
    return out;
  }
  const api = Object.freeze({ pourClub, lettre: i => LETTRES[i] ?? null, _tests: { empreinte, indice, jugement, erreur, referenceClub, capDe, graineClub, vu } });
  function installHooks() { globalThis.CDCapsJoueurs = api; return true; }
  return { project() { return null; }, validate() { return true; }, execute() { throw Error('Caps des joueurs : aucune commande.'); }, installHooks, ...api };
}
module.exports = { files, commands, factory };
