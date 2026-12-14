'use strict';
// Alerte « Effectif au 1er juillet » (décision de Léo du 14/12/2026, maquette A', GDD calendrier-mutations § 3 quater) :
// effectif du club joué tel qu'il sera à la bascule, par poste, à la date de l'alerte. Lecture seule : rien n'est écrit
// dans la carrière, aucun tirage. Les seuils et les postes sont des données (effectif-juillet.json).
//   lire     : lecture dans la VM (fonction sans fermeture, injectée telle quelle dans SIGNAL_SOURCE de continuer.cjs) ;
//   projeter : calcul pur (Node) sur ce que `lire` rend ;
//   franchi  : le palier (6 puis 2 semaines avant) franchi entre deux jours, null sinon. L'arrêt tombe au passage du
//              palier : une fois par palier, « Plus tard » fait taire jusqu'au rappel, aucune mémoire à enregistrer
//              (une carrière rechargée s'ouvre à l'identique).
const REGLES = require('./effectif-juillet.json');

const JOUR = 86400000;
const jours = (de, a) => Math.round((Date.parse(a) - Date.parse(de)) / JOUR);
// 1er juillet qui suit (ou du jour même) : saison de septembre à juin, la bascule tombe l'année de la fin de saison.
const bascule = (iso, regles = REGLES) => {
  const annee = Number(iso.slice(0, 4)), d = annee + '-' + regles.dateBascule;
  return iso.slice(5) > regles.dateBascule ? (annee + 1) + '-' + regles.dateBascule : d;
};
const joursAvant = (iso, regles = REGLES) => jours(iso, bascule(iso, regles));

// Lecture dans la VM : { jours, bascule, saison, joueurs, arrivees, espoirs } ou null hors fenêtre (à plus de
// paliers[0] jours du 1er juillet, ou saison finie). `deps` : { mouvements(), niveaux(p), tous(id) }. Sans fermeture :
// ce texte est évalué dans la VM de la carrière (continuer.cjs, SIGNAL_SOURCE).
function lire(s, today, cfg, deps) {
  const annee = Number(today.slice(0, 4)), b = (today.slice(5) > cfg.dateBascule ? annee + 1 : annee) + '-' + cfg.dateBascule;
  const reste = Math.round((Date.parse(b) - Date.parse(today)) / 86400000);
  if (!(reste >= 0 && reste <= cfg.paliers[0]) || s.phase === 'ended') return null;
  const club = s.clubs && s.clubs[s.club];
  if (!club || !Array.isArray(club.players)) return null;
  const nums = p => { let n = []; try { n = deps.niveaux(p) || []; } catch (e) { n = []; } const r = []; n.forEach((v, i) => { if (v >= cfg.niveauMin) r.push(i + 1); }); return r; };
  const mouv = (() => { try { return deps.mouvements() || []; } catch (e) { return []; } })();
  const partent = new Set(mouv.filter(x => x.de === s.club).map(x => String(x.playerId)));
  const venus = mouv.filter(x => x.vers === s.club);
  const vue = p => ({ id: String(p.id), nom: String(p.name || ''), pos: String(p.pos || ''), age: Number.isFinite(p.age) ? p.age : null, nums: nums(p), note: Number.isFinite(p.rating) ? p.rating : null });
  const joueurs = club.players.map(p => {
    const nego = !!(p.renewal && p.renewal.negotiation && p.renewal.negotiation.status === 'counter');
    const fin = Number.isFinite(p.contractEnd) ? p.contractEnd : null;
    const retraite = !!(p.dev && Number.isFinite(p.dev.retireAge) && Number.isFinite(p.age) && p.age + 1 >= p.dev.retireAge);
    const vente = !!(p.sale && p.sale.pending) || partent.has(String(p.id));
    const finContrat = fin !== null && fin <= s.season && !nego;
    return { ...vue(p), fin, motif: retraite ? 'retraite' : vente ? 'vente' : finContrat ? 'fin' : null, nego: nego && fin !== null && fin <= s.season };
  });
  const arrivees = venus.map(x => { const p = deps.tous(x.playerId); return p ? { ...vue(p), source: 'transfert' } : null; }).filter(Boolean);
  const espoirs = ((s.development && s.development.academy) || [])
    .filter(p => Number.isFinite(p.age) && p.age + 1 >= cfg.ageEspoir)
    .map(p => ({ ...vue(p), age: p.age + 1 }));
  return { jours: reste, bascule: b, saison: s.season, joueurs, arrivees, espoirs };
}

// Projection par poste. `donnees` : ce que `lire` rend. Un joueur compte à chaque poste où il est Confirmé ou Naturel
// (comme le Planificateur : `profondeur`). Jeunes du centre : « espoir prêt » du Planificateur (19 ans à la saison
// suivante, Confirmé ou Naturel au poste, dans les 3 premiers rangs du poste par note), couvrent le poste mais ne sont
// pas comptés dans le total des professionnels.
function projeter(donnees, regles = REGLES) {
  const { joueurs, arrivees, espoirs } = donnees;
  const partants = joueurs.filter(j => j.motif);
  const restants = joueurs.filter(j => !j.motif);
  const sur = (liste, numeros) => liste.filter(x => x.nums.some(n => numeros.includes(n)));
  const postes = regles.postes.map(g => {
    const effectif = sur(joueurs, g.numeros), partent = effectif.filter(j => j.motif), restent = effectif.filter(j => !j.motif);
    const venus = sur(arrivees, g.numeros);
    const rang = [...restent, ...venus].sort((a, b) => (b.note ?? -1) - (a.note ?? -1) || (a.id < b.id ? -1 : 1));
    // Un jeune est prêt s'il passe devant les titulaires de rang trois fois le nombre de maillots (profondeur du poste).
    const profondeur = g.titulaires * 3;
    const jeunes = sur(espoirs, g.numeros).sort((a, b) => (b.note ?? -1) - (a.note ?? -1) || (a.id < b.id ? -1 : 1))
      .filter(e => rang.filter(x => (x.note ?? -1) > (e.note ?? -1)).length < profondeur);
    const couverture = restent.length + venus.length + jeunes.length;
    const repere = couverture < regles.trouSous * g.titulaires ? 'trou' : couverture < regles.couvertDes * g.titulaires ? 'juste' : 'couvert';
    return {
      id: g.id, nom: g.nom, sigle: g.sigle, numeros: g.numeros, titulaires: g.titulaires,
      aujourdhui: effectif.length, couverture, repere,
      // Places à trouver pour sortir du trou (jamais en dessous d'une).
      manque: repere === 'trou' ? Math.max(1, Math.ceil(regles.trouSous * g.titulaires) - couverture) : 0,
      partent: partent.map(j => ({ id: j.id, nom: j.nom, motif: j.motif })), restent: restent.map(j => j.id),
      arrivent: venus.map(j => j.id), jeunes: jeunes.map(j => j.id)
    };
  });
  const compte = r => postes.filter(p => p.repere === r).length;
  const ordre = { trou: 0, juste: 1, couvert: 2 };
  // Bandes montrées : trous d'abord, puis justes ; les autres postes ne sont pas montrés (l'arrêt ne s'ouvre que sur un trou).
  const bandes = postes.filter(p => p.repere !== 'couvert').sort((a, b) => ordre[a.repere] - ordre[b.repere] || a.id.localeCompare(b.id));
  const nomDe = new Map([...joueurs, ...arrivees, ...espoirs].map(x => [x.id, x]));
  return {
    bascule: donnees.bascule, jours: donnees.jours, saison: donnees.saison,
    total: { aujourdhui: joueurs.length, juillet: restants.length + arrivees.length },
    trous: compte('trou'), justes: compte('juste'),
    partants: partants.map(j => ({ id: j.id, nom: j.nom, pos: j.pos, motif: j.motif })),
    arrivants: [...arrivees.map(j => ({ id: j.id, nom: j.nom, pos: j.pos, source: 'transfert' })), ...espoirs.filter(e => postes.some(p => p.jeunes.includes(e.id))).map(j => ({ id: j.id, nom: j.nom, pos: j.pos, source: 'academie' }))],
    postes, bandes: bandes.slice(0, regles.maxBandes), autres: Math.max(0, bandes.length - regles.maxBandes),
    joueurs: Object.fromEntries([...nomDe].filter(([id]) => postes.some(p => p.partent.some(x => x.id === id) || p.restent.includes(id) || p.arrivent.includes(id) || p.jeunes.includes(id))).map(([id, x]) => [id, { nom: x.nom, pos: x.pos, age: x.age }]))
  };
}

// Palier (nombre de jours avant le 1er juillet) franchi entre `avant` et `apres` (dates ISO) : le plus proche franchi,
// ou null. Jamais deux fois le même palier : on ne le franchit qu'une fois.
function franchi(avant, apres, regles = REGLES) {
  if (!avant || !apres || avant >= apres) return null;
  const a = joursAvant(avant, regles), b = joursAvant(apres, regles);
  if (!(b >= 0) || b > a) return null;
  const franchis = regles.paliers.filter(p => a > p && b <= p);
  return franchis.length ? Math.min(...franchis) : null;
}

// Texte d'appel de `lire` dans la VM de la carrière (variables `s` et `today` du lecteur de signaux de continuer.cjs).
const appelVM = (s = 's', today = 'today') => `(${lire})(${s},${today},${JSON.stringify(REGLES)},{mouvements:()=>typeof calJoueMouvements==='function'?calJoueMouvements():[],niveaux:p=>CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p)),tous:id=>{for(const c of ${s}.clubs){const p=c.players.find(x=>x.id===id);if(p)return p;}return null;}})`;

module.exports = { REGLES, lire, projeter, franchi, joursAvant, bascule, appelVM };
