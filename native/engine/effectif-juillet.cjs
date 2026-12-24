'use strict';
// Alerte « Effectif au 1er juillet » (décision de Léo du 14/12/2026, maquette A', GDD calendrier-mutations § 3 quater) :
// effectif du club joué tel qu'il sera à la bascule, par poste, à la date de l'alerte. Lecture seule : rien n'est écrit
// dans la carrière (sauf la marque « alerte vue », voir `marquerVM`), aucun tirage. Les seuils et les postes sont des données (effectif-juillet.json).
//   lire     : lecture dans la VM (fonction sans fermeture, injectée telle quelle dans SIGNAL_SOURCE de continuer.cjs) ; avec
//              `cfg.horsFenetre` (Planificateur › « Après le 1er juillet », commande `effectif_juillet`), la même lecture à
//              toute date de la saison : mêmes règles, mêmes chiffres que l'alerte, seule la fenêtre de 6 semaines tombe ;
//   projeter : calcul pur (Node) sur ce que `lire` rend ;
//   paliers  : 6 puis 2 semaines avant. Une alerte est DUE tant qu'un palier échu n'a pas été vu (marque `S.alerteEffectif`
//              écrite par le worker quand l'interface confirme l'avoir MONTRÉE (stops.alerteVue), enregistrée avec la carrière) : un autre
//              motif le même jour, une partie fermée puis rouverte ou un « +1 j » ne la perdent pas ; une fois montrée
//              elle ne revient pas (« Plus tard » fait taire jusqu'au rappel). Sans marque (carrière d'avant), rien n'a
//              été vu : la carrière s'ouvre à l'identique et l'alerte vient à son heure.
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
  if (!cfg.horsFenetre && (!(reste >= 0 && reste <= cfg.paliers[0]) || s.phase === 'ended')) return null;
  // Mouvements du 1er juillet déjà exécutés (calJuilletObserver) : plus rien à projeter, l'effectif est celui de la bascule.
  if (!cfg.horsFenetre && s.calendrierMutations && s.calendrierMutations.juillet && s.calendrierMutations.juillet.saison === s.season) return null;
  const club = s.clubs && s.clubs[s.club];
  if (!club || !Array.isArray(club.players)) return null;
  const nums = p => { let n = []; try { n = deps.niveaux(p) || []; } catch (e) { n = []; } const r = []; n.forEach((v, i) => { if (v >= cfg.niveauMin) r.push(i + 1); }); return r; };
  const mouv = (() => { try { return deps.mouvements() || []; } catch (e) { return []; } })();
  const partent = new Map(mouv.filter(x => x.de === s.club).map(x => [String(x.playerId), x.type === 'precontrat' ? 'libre' : 'vente']));
  const venus = mouv.filter(x => x.vers === s.club);
  const vue = p => ({ id: String(p.id), nom: String(p.name || ''), pos: String(p.pos || ''), age: Number.isFinite(p.age) ? p.age : null, nums: nums(p), note: Number.isFinite(p.rating) ? p.rating : null });
  // Directeur sportif (prolongations déléguées) : les fins de contrat qu'il n'a pas encore tranchées (mars à juin, puis filet de la bascule)
  // ne sont ni acquises ni perdues ; la lecture ne dit rien de sa décision, elle les signale seulement (`ds`).
  const directeur = (() => { try { return new Set((deps.directeur ? deps.directeur() || [] : []).map(String)); } catch (e) { return new Set(); } })();
  // Prêts du centre de formation (academy_loan) : ceux du club reviennent à la bascule, ceux qu'il accueille repartent.
  const centre = (() => { try { return deps.pretsCentre ? deps.pretsCentre() || [] : []; } catch (e) { return []; } })();
  // Récap de fin de saison : un « Prolonger » choisi par le manager est négocié au passage de saison avec les règles ordinaires
  // (recapContratsAppliquer) ; rien n'est acquis (une contre-demande n'est suivie que de 10 % au plus), le joueur peut donc encore partir.
  const voulus = (() => { try { return new Set((deps.voulus ? deps.voulus() || [] : []).map(String)); } catch (e) { return new Set(); } })();
  const accueillis = new Set(centre.filter(l => l.to === s.club && l.from !== s.club).map(l => String(l.id)));
  // Empruntés (prets-entrants.cjs) : ils repartent au plus tard le 1er juillet, comme les prêtés du centre qu'il accueille.
  for (const l of (s.pretsEntrants && s.pretsEntrants.prets) || []) if (l.vers === s.club && l.statut === 'en-cours') accueillis.add(String(l.joueur));
  const joueurs = club.players.map(p => {
    // Prolongation en discussion (contre-offre de l'agent) : lue sur la négociation de la carrière (deps.nego) ; `renewal` n'existe que
    // sur le modèle de l'interface, jamais sur le joueur de la VM. Tant que rien n'est signé il part (le directeur sportif ne reprend pas
    // une discussion en cours) : elle est signalée (`nego`), jamais comptée comme un maintien.
    const nego = deps.nego ? !!deps.nego(p) : !!(p.renewal && p.renewal.negotiation && p.renewal.negotiation.status === 'counter');
    const fin = Number.isFinite(p.contractEnd) ? p.contractEnd : null;
    const retraite = !!(p.dev && Number.isFinite(p.dev.retireAge) && Number.isFinite(p.age) && p.age + 1 >= p.dev.retireAge);
    // Départ conclu : vendu (accord de vente) ou parti libre (pré-contrat signé avec un autre club : aucune vente).
    const conclu = partent.get(String(p.id)) || ((p.sale && p.sale.pending) ? 'vente' : null);
    const finContrat = fin !== null && fin <= s.season;
    const motif = retraite ? 'retraite' : conclu ? conclu : accueillis.has(String(p.id)) ? 'pret' : finContrat ? 'fin' : null;
    const voulu = motif === 'fin' && voulus.has(String(p.id));
    return { ...vue(p), fin, motif, nego: nego && fin !== null && fin <= s.season, voulu, ds: motif === 'fin' && !nego && !voulu && directeur.has(String(p.id)) };
  });
  // Joueurs prêtés à un autre club (prets-pros.cjs, puis prêts du centre) : ils ne sont plus dans l'effectif, ils reviennent à la bascule.
  const prets = ((s.pretsPros && s.pretsPros.prets) || []).filter(x => x.de === s.club && x.saison === s.season && (x.statut === 'en-cours' || x.statut === 'rappele'));
  const enPret = p => {
    const fin = Number.isFinite(p.contractEnd) ? p.contractEnd : null;
    const retraite = !!(p.dev && Number.isFinite(p.dev.retireAge) && Number.isFinite(p.age) && p.age + 1 >= p.dev.retireAge);
    return { ...vue(p), fin, pret: true, motif: retraite ? 'retraite' : fin !== null && fin <= s.season ? 'fin' : null, nego: false, voulu: false, ds: false };
  };
  const loues = prets.map(x => { const p = deps.tous(x.joueur); return p && !club.players.includes(p) ? p : null; }).filter(Boolean).map(enPret);
  const vus = new Set(loues.map(p => p.id));
  for (const l of centre) {
    if (l.from !== s.club || l.to === s.club || vus.has(String(l.id))) continue;
    const p = deps.tous(l.id);
    if (p && !club.players.includes(p)) { vus.add(String(l.id)); loues.push(enPret(p)); }
  }
  const arrivees = venus.map(x => { const p = deps.tous(x.playerId); return p ? { ...vue(p), source: 'transfert', precontrat: x.type === 'precontrat' } : null; }).filter(Boolean);
  const espoirs = ((s.development && s.development.academy) || [])
    .filter(p => Number.isFinite(p.age) && p.age + 1 >= cfg.ageEspoir)
    .map(p => ({ ...vue(p), age: p.age + 1 }));
  const vusAlerte = s.alerteEffectif && s.alerteEffectif.saison === s.season && Array.isArray(s.alerteEffectif.vus) ? s.alerteEffectif.vus.slice() : [];
  return { jours: reste, bascule: b, saison: s.season, vus: vusAlerte, joueurs: joueurs.concat(loues), arrivees, espoirs };
}

// Projection par poste. `donnees` : ce que `lire` rend. Un joueur compte à chaque poste où il est Confirmé ou Naturel
// (comme le Planificateur : `profondeur`). Jeunes du centre : « espoir prêt » du Planificateur (19 ans à la saison
// suivante, Confirmé ou Naturel au poste, dans les 3 premiers rangs du poste par note), couvrent le poste mais ne sont
// pas comptés dans le total des professionnels.
function projeter(donnees, regles = REGLES) {
  const { joueurs, arrivees, espoirs } = donnees;
  // Prêtés : pas dans l'effectif d'aujourd'hui, de retour à la bascule (sauf fin de contrat ou retraite).
  const presents = joueurs.filter(j => !j.pret);
  // Un prêté dont le contrat finit ne quitte pas l'effectif d'aujourd'hui (il n'y est pas) : ni départ listé, ni retour.
  const partants = joueurs.filter(j => j.motif && !j.pret);
  const restants = joueurs.filter(j => !j.motif);
  const sur = (liste, numeros) => liste.filter(x => x.nums.some(n => numeros.includes(n)));
  const postes = regles.postes.map(g => {
    const effectif = sur(joueurs, g.numeros), partent = effectif.filter(j => j.motif && !j.pret), restent = effectif.filter(j => !j.motif && !j.pret);
    const venus = sur(arrivees, g.numeros).concat(effectif.filter(j => !j.motif && j.pret));
    const rang = [...restent, ...venus].sort((a, b) => (b.note ?? -1) - (a.note ?? -1) || (a.id < b.id ? -1 : 1));
    // Un jeune est prêt s'il passe devant les titulaires de rang trois fois le nombre de maillots (profondeur du poste).
    const profondeur = g.titulaires * 3;
    const jeunes = sur(espoirs, g.numeros).sort((a, b) => (b.note ?? -1) - (a.note ?? -1) || (a.id < b.id ? -1 : 1))
      .filter(e => rang.filter(x => (x.note ?? -1) > (e.note ?? -1)).length < profondeur);
    const couverture = restent.length + venus.length + jeunes.length;
    const repere = couverture < regles.trouSous * g.titulaires ? 'trou' : couverture < regles.couvertDes * g.titulaires ? 'juste' : 'couvert';
    return {
      id: g.id, nom: g.nom, sigle: g.sigle, numeros: g.numeros, titulaires: g.titulaires,
      aujourdhui: effectif.filter(j => !j.pret).length, couverture, repere,
      // Places à trouver pour sortir du trou (jamais en dessous d'une).
      manque: repere === 'trou' ? Math.max(1, Math.ceil(regles.trouSous * g.titulaires) - couverture) : 0,
      partent: partent.map(j => ({ id: j.id, nom: j.nom, motif: j.motif, ...(j.voulu ? { voulu: true } : {}), ...(j.ds ? { ds: true } : {}) })), restent: restent.map(j => j.id),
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
    total: { aujourdhui: presents.length, juillet: restants.length + arrivees.length },
    trous: compte('trou'), justes: compte('juste'),
    // `nego` : prolongation en discussion (il part tant que rien n'est signé). `ds` : fin de contrat que le directeur sportif n'a pas encore
    // tranchée ; `voulu` : « Prolonger » choisi au récap de fin de saison, négocié au passage (rien n'est acquis). Dans les deux cas il peut
    // rester : le total « juillet » est un plancher, voir `ouverts`.
    partants: partants.map(j => ({ id: j.id, nom: j.nom, pos: j.pos, age: j.age, motif: j.motif, ...(j.nego ? { nego: true } : {}), ...(j.voulu ? { voulu: true } : {}), ...(j.ds ? { ds: true } : {}) })),
    ouverts: partants.filter(j => j.ds || j.voulu).length,
    // Ceux qui restent sous contrat (hors retours de prêt, comptés avec les arrivants) : le tableau « Après le 1er juillet »
    // du Planificateur. total.juillet = restent + arrivants.
    restent: joueurs.filter(j => !j.motif && !j.pret).map(j => ({ id: j.id, nom: j.nom, pos: j.pos, age: j.age })),
    // Arrivants comptés dans le total : arrivées conclues et retours de prêt. Les jeunes du centre qui couvrent un poste sont
    // dans `jeunes` de chaque poste, jamais dans le total.
    arrivants: [...arrivees.map(j => ({ id: j.id, nom: j.nom, pos: j.pos, age: j.age, source: 'transfert', precontrat: !!j.precontrat })), ...restants.filter(j => j.pret).map(j => ({ id: j.id, nom: j.nom, pos: j.pos, age: j.age, source: 'pret' }))],
    postes, bandes: bandes.slice(0, regles.maxBandes), autres: Math.max(0, bandes.length - regles.maxBandes),
    joueurs: Object.fromEntries([...nomDe].filter(([id]) => postes.some(p => p.partent.some(x => x.id === id) || p.restent.includes(id) || p.arrivent.includes(id) || p.jeunes.includes(id))).map(([id, x]) => [id, { nom: x.nom, pos: x.pos, age: x.age }]))
  };
}

// Paliers échus (nombre de jours avant le 1er juillet encore à courir ≤ palier) dont l'alerte n'a pas été vue : l'alerte est due
// tant qu'il y en a un (et seulement avec un trou, voir continuer.cjs). Rend le palier le plus proche, ou null.
function du(donnees, regles = REGLES) {
  if (!donnees || !Number.isFinite(donnees.jours)) return null;
  const vus = Array.isArray(donnees.vus) ? donnees.vus : [];
  const echus = regles.paliers.filter(p => donnees.jours <= p);
  return echus.some(p => !vus.includes(p)) ? Math.min(...echus) : null;
}

// Texte évalué dans la VM par le worker quand l'interface confirme avoir montré l'alerte : tous les paliers échus (jusqu'à celui
// montré) sont vus. Écrit dans `S.alerteEffectif`, enregistré avec la carrière ; une nouvelle saison repart de zéro.
const marquerVM = (palier, regles = REGLES) => `(function(){const e=S.alerteEffectif&&S.alerteEffectif.saison===S.season&&Array.isArray(S.alerteEffectif.vus)?S.alerteEffectif:(S.alerteEffectif={saison:S.season,vus:[]});for(const p of ${JSON.stringify(regles.paliers)})if(p>=${Number(palier)}&&!e.vus.includes(p))e.vus.push(p);return true;})()`;

// Texte d'appel de `lire` dans la VM de la carrière (variables `s` et `today` du lecteur de signaux de continuer.cjs).
const appelVM = (s = 's', today = 'today', cfg = REGLES) => `(${lire})(${s},${today},${JSON.stringify(cfg)},{mouvements:()=>typeof calJoueMouvements==='function'?calJoueMouvements():[],nego:p=>{try{const t=${s}.economy&&${s}.economy.talks&&${s}.economy.talks[talkKey(p.id,'renew')];return !!t&&t.status==='counter';}catch(e){return false;}},directeur:()=>{try{if(typeof dsContratsActif!=='function'||typeof dsContratsCandidats!=='function'||!dsContratsActif())return [];const m=${s}.manager,b=m&&m.contractDesk&&m.contractDesk.season===${s}.season?m.contractDesk:{decisions:[]};return dsContratsCandidats(b).map(p=>String(p.id));}catch(e){return [];}},voulus:()=>{try{if(typeof recapContratsChoix!=='function'||typeof dsContratsMonde!=='function'||!dsContratsMonde())return [];const c=recapContratsChoix(),k=${s}.clubs[${s}.club];return k.players.filter(p=>c[p.id]==='prolonger'&&p.contractEnd<=${s}.season&&!(typeof recapContratBlocage==='function'&&recapContratBlocage(p))).map(p=>String(p.id));}catch(e){return [];}},pretsCentre:()=>{try{return typeof CDNativeAcademy!=='undefined'&&typeof CDNativeAcademy.dueLoans==='function'?CDNativeAcademy.dueLoans(${s}).map(l=>({id:String(l.id),from:l.from,to:l.to})):[];}catch(e){return [];}},niveaux:p=>CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p)),tous:id=>{for(const c of ${s}.clubs){const p=c.players.find(x=>x.id===id);if(p)return p;}return null;}})`;

// Planificateur › « Après le 1er juillet » : lecture à toute date (hors de la fenêtre de l'alerte), puis la même projection.
const appelVMHorsFenetre = (s = 's', today = 'today') => appelVM(s, today, { ...REGLES, horsFenetre: true });

module.exports = { REGLES, lire, projeter, du, marquerVM, joursAvant, bascule, appelVM, appelVMHorsFenetre };
