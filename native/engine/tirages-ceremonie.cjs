'use strict';
// Tirages au sort en cérémonie (coupes continentales et Mondial), boule par boule.
// Module pur, NON BRANCHÉ : aucun écran ni aucune carrière ne l'appelle encore.
// - tirer(spec, graine)            : tirage complet reproductible, sans impasse possible.
// - derouler(poules, spec, graine) : met en scène des poules DÉJÀ calculées par le moteur
//   (drawPools, worldCupGroups) ; les carrières existantes gardent donc leur résultat au bit près.
// Règle du « sans impasse » : chaque boule va dans la première poule (A, B, C…) où elle est
// permise ET où le reste du tirage peut encore se compléter (méthode des tirages assistés).

const POLITIQUE = 'tirages-ceremonie-v1';

function erreur(cond, message) { if (!cond) throw new Error('tirages: ' + message); }

// Graine texte ou nombre -> générateur déterministe (FNV-1a puis mulberry32).
function hacher(graine) {
  let h = 0x811c9dc5;
  for (const ch of String(graine)) { h ^= ch.codePointAt(0); h = Math.imul(h, 0x01000193) >>> 0; }
  return h >>> 0;
}
function generateur(graine) {
  let a = hacher(graine);
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// spec = { poules, taille, chapeaux:[[id…]…], equipes:{id:{ligue?,bouclier?}},
//          maxParLigue?: nombre | {ligue:nombre}, bouclierUnique?: bool,
//          unParChapeau?: bool | [indices de chapeaux], fixes?: {id: indexPoule} }
function preparer(spec) {
  erreur(spec && Number.isInteger(spec.poules) && spec.poules > 0, 'nombre de poules invalide');
  erreur(Number.isInteger(spec.taille) && spec.taille > 0, 'taille de poule invalide');
  erreur(Array.isArray(spec.chapeaux) && spec.chapeaux.length > 0, 'chapeaux absents');
  const chapeauDe = new Map();
  spec.chapeaux.forEach((chapeau, c) => {
    erreur(Array.isArray(chapeau), 'chapeau invalide');
    for (const id of chapeau) { erreur(!chapeauDe.has(String(id)), 'équipe en double : ' + id); chapeauDe.set(String(id), c); }
  });
  erreur(chapeauDe.size === spec.poules * spec.taille, 'le nombre d’équipes ne remplit pas exactement les poules');
  const equipes = spec.equipes || {};
  const fixes = new Map(Object.entries(spec.fixes || {}).map(([id, p]) => {
    erreur(chapeauDe.has(String(id)) && Number.isInteger(p) && p >= 0 && p < spec.poules, 'placement fixe invalide : ' + id);
    return [String(id), p];
  }));
  const info = id => equipes[id] || {};
  const max = ligue => {
    const m = spec.maxParLigue;
    if (m === undefined || m === null || ligue === undefined || ligue === null) return Infinity;
    if (typeof m === 'number') return m;
    return m[ligue] === undefined ? Infinity : m[ligue];
  };
  function permise(id, p, poules) {
    const poule = poules[p], e = info(id);
    if (poule.length >= spec.taille) return false;
    const c = chapeauDe.get(String(id));
    const separe = spec.unParChapeau === true || (Array.isArray(spec.unParChapeau) && spec.unParChapeau.includes(c));
    if (separe && poule.some(x => chapeauDe.get(String(x)) === c)) return false;
    if (e.ligue !== undefined && e.ligue !== null && poule.filter(x => info(x).ligue === e.ligue).length >= max(e.ligue)) return false;
    if (spec.bouclierUnique && e.bouclier && poule.some(x => info(x).bouclier === e.bouclier)) return false;
    const fixe = fixes.get(String(id));
    if (fixe !== undefined && fixe !== p) return false;
    return true;
  }
  // Le reste peut-il se compléter ? Recherche en profondeur, équipe la plus contrainte d'abord.
  function completable(poules, restants) {
    if (restants.length === 0) return true;
    let meilleur = -1, options = null;
    for (let i = 0; i < restants.length; i++) {
      const o = [];
      for (let p = 0; p < poules.length; p++) if (permise(restants[i], p, poules)) o.push(p);
      if (o.length === 0) return false;
      if (options === null || o.length < options.length) { meilleur = i; options = o; }
      if (o.length === 1) break;
    }
    const id = restants[meilleur], suite = restants.filter((_, i) => i !== meilleur);
    const vues = new Set();
    for (const p of options) {
      // Deux poules vides sont interchangeables : n'en essayer qu'une.
      if (poules[p].length === 0) { if (vues.has('vide')) continue; vues.add('vide'); }
      poules[p].push(id);
      const ok = completable(poules, suite);
      poules[p].pop();
      if (ok) return true;
    }
    return false;
  }
  return { chapeauDe, fixes, permise, completable };
}

function tirer(spec, graine) {
  const P = preparer(spec), hasard = generateur(graine);
  const poules = Array.from({ length: spec.poules }, () => []);
  const boules = [];
  const tous = spec.chapeaux.flat();
  const restantsGlobal = new Set(tous.map(String));
  const idDe = new Map(tous.map(id => [String(id), id]));
  // Placements fixes (pays hôte) annoncés d'abord.
  for (const [cle, p] of P.fixes) {
    const id = idDe.get(cle);
    erreur(P.permise(id, p, poules), 'placement fixe impossible : ' + id);
    poules[p].push(id); restantsGlobal.delete(cle);
    boules.push({ rang: boules.length + 1, chapeau: P.chapeauDe.get(cle), equipe: id, poule: p, fixe: true, ecartees: [] });
  }
  erreur(P.completable(poules, [...restantsGlobal].map(k => idDe.get(k))), 'contraintes impossibles à satisfaire');
  spec.chapeaux.forEach((chapeau, c) => {
    const urne = chapeau.filter(id => restantsGlobal.has(String(id)));
    while (urne.length) {
      const id = urne.splice(Math.floor(hasard() * urne.length), 1)[0];
      restantsGlobal.delete(String(id));
      const reste = [...restantsGlobal].map(k => idDe.get(k));
      const ecartees = [];
      let choisie = -1;
      for (let p = 0; p < poules.length; p++) {
        if (!P.permise(id, p, poules)) { if (poules[p].length < spec.taille) ecartees.push({ poule: p, motif: 'regle' }); continue; }
        poules[p].push(id);
        const ok = P.completable(poules, reste);
        poules[p].pop();
        if (ok) { choisie = p; break; }
        ecartees.push({ poule: p, motif: 'impasse' });
      }
      erreur(choisie >= 0, 'impasse inattendue pour ' + id);
      poules[choisie].push(id);
      boules.push({ rang: boules.length + 1, chapeau: c, equipe: id, poule: choisie, fixe: false, ecartees });
    }
  });
  return { politique: POLITIQUE, graine: String(graine), poules, boules };
}

// Met en scène un résultat déjà calculé : chapeau par chapeau, boules dans un ordre tiré au hasard.
// Vérifie que chaque boule est permise au moment où elle tombe (sinon le résultat viole la spec).
function derouler(poulesFinales, spec, graine) {
  const P = preparer(spec), hasard = generateur(graine);
  erreur(Array.isArray(poulesFinales) && poulesFinales.length === spec.poules, 'poules finales invalides');
  const pouleDe = new Map();
  poulesFinales.forEach((poule, p) => poule.forEach(id => { erreur(!pouleDe.has(String(id)), 'équipe en double : ' + id); pouleDe.set(String(id), p); }));
  erreur(pouleDe.size === P.chapeauDe.size && [...pouleDe.keys()].every(k => P.chapeauDe.has(k)), 'les poules ne contiennent pas les équipes des chapeaux');
  const poules = Array.from({ length: spec.poules }, () => []), boules = [];
  const poser = (id, c, fixe) => {
    const p = pouleDe.get(String(id));
    erreur(P.permise(id, p, poules), 'résultat contraire aux règles du tirage : ' + id);
    poules[p].push(id);
    boules.push({ rang: boules.length + 1, chapeau: c, equipe: id, poule: p, fixe, ecartees: [] });
  };
  const fixes = new Set(P.fixes.keys());
  spec.chapeaux.forEach((chapeau, c) => chapeau.filter(id => fixes.has(String(id))).forEach(id => poser(id, c, true)));
  spec.chapeaux.forEach((chapeau, c) => {
    const urne = chapeau.filter(id => !fixes.has(String(id)));
    while (urne.length) poser(urne.splice(Math.floor(hasard() * urne.length), 1)[0], c, false);
  });
  return { politique: POLITIQUE, graine: String(graine), poules: poulesFinales.map(p => p.slice()), boules };
}

// --- Spécifications prêtes à brancher (modèle du jeu, voir le cadrage pour les sources) ---

// Coupe continentale Élite : 24 clubs, 4 poules de 6 ; chapeau 1 = tenant + 3 champions
// (séparés), puis un chapeau par championnat ; 2 clubs par championnat et par poule ;
// deux clubs d'un même bouclier jamais ensemble.
function specElite({ clubs, participants, protegees = [] }) {
  const parId = id => (Array.isArray(clubs) ? clubs.find(c => c.id === id) : clubs[id]) || {};
  const prot = participants.filter(id => protegees.includes(id));
  const equipes = Object.fromEntries(participants.map(id => { const c = parId(id); return [id, { ligue: c.leagueId, bouclier: c.leagueId === 'urc' ? c.shield : undefined }]; }));
  const ligues = ['elite', 'prem', 'urc'];
  const chapeaux = [prot, ...ligues.map(l => participants.filter(id => !prot.includes(id) && equipes[id].ligue === l))].filter(c => c.length);
  return { poules: 4, taille: 6, chapeaux, equipes, maxParLigue: 2, bouclierUnique: true, unParChapeau: prot.length ? [0] : false, fixes: {} };
}

// Coupe continentale Accession : 18 clubs, 3 poules de 6, quotas du modèle « balanced-challenge-v1 ».
function specAccession({ clubs, participants }) {
  const parId = id => (Array.isArray(clubs) ? clubs.find(c => c.id === id) : clubs[id]) || {};
  const equipes = Object.fromEntries(participants.map(id => [id, { ligue: parId(id).leagueId }]));
  const ligues = ['urc', 'elite', 'prem', 'guest'];
  const chapeaux = ligues.map(l => participants.filter(id => equipes[id].ligue === l)).filter(c => c.length);
  return { poules: 3, taille: 6, chapeaux, equipes, maxParLigue: { urc: 3, elite: 2, prem: 1, guest: 1 }, bouclierUnique: false, fixes: {} };
}

// Mondial : 24 nations classées, 4 bandes de 6, une par bande dans chaque poule, hôte en poule A.
function specMondial({ classement, hote = null }) {
  erreur(Array.isArray(classement) && classement.length === 24, 'le Mondial demande 24 nations classées');
  const chapeaux = [0, 6, 12, 18].map(i => classement.slice(i, i + 6));
  return { poules: 6, taille: 4, chapeaux, equipes: {}, unParChapeau: true, fixes: hote ? { [hote]: 0 } : {} };
}

module.exports = { POLITIQUE, generateur, tirer, derouler, specElite, specAccession, specMondial };
