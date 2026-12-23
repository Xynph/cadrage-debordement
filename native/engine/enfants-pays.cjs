'use strict';
// Enfants du pays (lot 2 des origines, 22/12/2026) : ce que change le berceau d'un joueur (berceaux.cjs).
// « Enfant du pays » : joueur né dans la carrière dont le bassin est celui du club où il joue, dans tous les pays.
//  - Derby : au coup d'envoi d'un derby du manager, chaque enfant du pays sur la feuille (23) relève d'un point le moral de
//    son équipe, trois au plus, pour les deux clubs. C'est le moral ordinaire du club, celui que l'écran montre : aucun autre chiffre.
//  - Recrutement : le club du manager vise un bassin de son pays (commande `bassin_recrutement`, null = tout le pays). Le choix
//    vaut à partir de la prochaine génération : les jeunes déjà là gardent leur berceau. Parts : berceaux.cjs (tirage).
//    Viser un bassin, le sien compris, coûte chaque saison une somme annoncée avant le choix (`bassins[].cout`, barème du centre de
//    formation selon les moyens du club, en trois paliers d'éloignement : le bassin du club est le moins cher, un bassin lointain le plus cher) et gardée tant que le choix dure ; payée à l'arrivée de la génération (écriture de
//    trésorerie). Tout le pays : gratuit. Caisse trop courte, ou club quitté : le recrutement revient à tout le pays.
//  - Territoires d'outre-mer et du Pacifique : nom (noms-nationalite.cjs) et teinte du portrait (youthLookId) du territoire.
//  - Aussi lus par les défis du conseil (genre `pays`) et le courrier de la veille d'un derby.
// Aucun tirage du générateur de la carrière. Carrières créées après ce lot seulement (S.enfantsPays), marque `enfantsPays`.
// Sauvegarde : S.enfantsPays = {version:1, choix:[{club, saison (première génération concernée), bassin|null, cout}]} ; rien par joueur.
// Les choix passés restent : le berceau d'un jeune se recalcule selon sa saison d'entrée.
// Projection : clubLife.enfantsPays = {bassin (celui du club), vise, coutVise (du choix gardé), change (choix en attente de la prochaine génération), compte (vrai : le prix d'un choix pèse sur la fin de saison prévue ; faux : la saison a déjà payé son bassin, le prochain prix tombe sur la saison suivante),
//  bassins:[{id, nom, palier (club, pays, lointain), cout (prix d'une saison)}], parts:{pays, autre, club} ([bassin visé, bassin du club, reste du pays] en %, selon le choix), effectif:[id], centre:[id]} | null.
const files = Object.freeze([]), commands = Object.freeze(['bassin_recrutement']);
function factory() {
  // Prix d'une saison selon l'éloignement (barème du centre, avant mise aux moyens du club) : le bassin du club, un autre
  // bassin du pays, un bassin lointain (berceaux.json, « lointain »). Le plus cher reste sous 1 % de la trésorerie de départ.
  const MAX_MORAL = 3, PLAFOND = 98, MAX_CHOIX = 400, COUT = Object.freeze({ club: 10000, pays: 20000, lointain: 30000 });
  const check = (ok, msg) => { if (!ok) throw Error('Enfants du pays : ' + msg + '.'); };
  const int = (x, a, b) => Number.isSafeInteger(x) && x >= a && x <= b;
  const actif = s => typeof nativeBerceaux !== 'undefined' && nativeBerceaux.paysActif(s);
  const duPays = (s, c, p) => { const b = nativeBerceaux.duClub(c?.id); return !!b && nativeBerceaux.origineDe(s, p)?.bassin === b; };
  const parmi = (s, c, joueurs) => (actif(s) && c ? joueurs.filter(p => duPays(s, c, p)) : []);
  const own = s => s?.clubs?.[s.club];
  const effectif = s => parmi(s, own(s), own(s)?.players || []);
  const surLaFeuille = s => { const ids = new Set([...(s?.lineup || []), ...(s?.reserves || [])].filter(Boolean)); return effectif(s).filter(p => ids.has(p.id)); };

  // Coup d'envoi du match du manager (world-career.cjs, rugbyBegin) ; renvoie les points donnés à chaque côté.
  function coupDEnvoi(s, l) {
    if (!actif(s) || l?.derbyVersion !== 1) return [0, 0];
    return l.pair.map((ci, cote) => {
      const c = s.clubs[ci], f = l.sheets[cote], ids = new Set([...f.initial, ...f.bench].filter(Boolean));
      const plus = Math.min(MAX_MORAL, parmi(s, c, c.players.filter(p => ids.has(p.id))).length);
      if (!plus) return 0;
      const avant = clubMorale(ci), apres = Math.max(avant, Math.min(PLAFOND, avant + plus));
      if (ci === s.club) s.morale = apres; else c.morale = apres;
      return apres - avant;
    });
  }

  // Prix d'une saison de recherche dans un bassin, aux moyens du club (même barème que les dépenses du centre).
  const palier = (c, b) => b.id === nativeBerceaux.duClub(c?.id) ? 'club' : b.lointain ? 'lointain' : 'pays';
  const cout = (s, b) => Math.max(1000, Math.round(CDNativeAcademy.fee(s, COUT[palier(own(s), b)]) / 1000) * 1000);
  const choixDe = (s, clubId, saison) => s.enfantsPays.choix.filter(x => x.club === clubId && x.saison <= saison).sort((a, b) => b.saison - a.saison)[0] ?? null;
  const poser = (s, choix) => { s.enfantsPays.choix = s.enfantsPays.choix.filter(x => !(x.club === choix.club && x.saison === choix.saison)); s.enfantsPays.choix.push(choix); };
  // Arrivée d'une génération (academy-groups.cjs, avant le tirage des jeunes) : la saison du bassin visé est payée.
  function nouvelleGeneration(s) {
    if (!actif(s)) return 0;
    let paye = 0;
    for (const id of new Set(s.enfantsPays.choix.map(x => x.club))) {
      const choix = choixDe(s, id, s.season);
      if (!choix?.bassin) continue;
      const notre = id === own(s)?.id && s.national?.role?.club !== false, nom = nativeBerceaux.nomBassin(choix.bassin);
      if (notre && own(s).cash >= choix.cout) { ledgerEntry('Recruteurs des jeunes : ' + nom, -choix.cout); paye = choix.cout; continue; }
      poser(s, { club: id, saison: s.season, bassin: null, cout: 0 });
      if (notre) news('Trésorerie trop courte : les recruteurs des jeunes ne visent plus ' + nom + ' et cherchent dans tout le pays.');
    }
    return paye;
  }

  // Prévision de la saison (club-strategy.cjs, previsionSaison) : la première saison d'un bassin visé, la somme due à l'arrivée de
  // la prochaine génération est comptée d'avance ; les saisons suivantes, celle payée à l'ouverture est déjà dans la caisse.
  function engagement(s) {
    if (!actif(s) || s.national?.role?.club === false) return 0;
    const c = own(s);
    if (!c || nativeBerceaux.bassinVise(s, c.id, s.season) !== null) return 0;
    return nativeBerceaux.bassinVise(s, c.id, s.season + 1) ? choixDe(s, c.id, s.season + 1).cout : 0;
  }

  const bassinsDe = c => { const b = nativeBerceaux.duClub(c?.id); return b ? nativeBerceaux.bassinsDuPays(b.slice(0, 3)) : []; };
  function execute(command, p) {
    check(command === 'bassin_recrutement', 'commande inconnue');
    check(actif(S), 'recrutement par bassin indisponible dans cette carrière');
    check(p && typeof p === 'object' && Object.keys(p).length === 1 && Object.hasOwn(p, 'bassin'), 'choix invalide');
    check(S.national?.role?.club !== false, 'aucun club');
    const c = own(S), saison = S.season + 1;
    const b = p.bassin === null ? null : bassinsDe(c).find(x => x.id === p.bassin);
    check(p.bassin === null || b, 'bassin inconnu dans ce pays');
    S.enfantsPays.choix = S.enfantsPays.choix.filter(x => !(x.club === c.id && x.saison === saison));
    if (nativeBerceaux.bassinVise(S, c.id, saison) !== p.bassin) poser(S, { club: c.id, saison, bassin: p.bassin, cout: b ? cout(S, b) : 0 });
    return { changed: true };
  }

  function project() {
    if (typeof S === 'undefined' || !S || !actif(S)) return null;
    const c = own(S), liste = bassinsDe(c);
    const vise = nativeBerceaux.bassinVise(S, c?.id, S.season + 1);
    return { bassin: nativeBerceaux.duClub(c?.id), vise, coutVise: vise ? choixDe(S, c.id, S.season + 1).cout : 0, change: vise !== nativeBerceaux.bassinVise(S, c?.id, S.season), compte: nativeBerceaux.bassinVise(S, c?.id, S.season) === null,
      bassins: liste.map(b => ({ id: b.id, nom: b.nom, palier: palier(c, b), cout: cout(S, b) })), parts: nativeBerceaux.parts(),
      effectif: effectif(S).map(p => p.id), centre: parmi(S, c, S.development?.academy || []).map(p => p.id) };
  }

  function validate(s) {
    const e = s?.enfantsPays;
    if (e === undefined) return true;
    check(e && typeof e === 'object' && Object.keys(e).length === 2 && e.version === 1 && s.berceauxVersion === 1 && Array.isArray(e.choix) && e.choix.length <= MAX_CHOIX, 'état invalide');
    const vus = new Set(), connus = new Set(nativeBerceaux.bassins());
    for (const c of e.choix) {
      check(c && typeof c === 'object' && Object.keys(c).length === 4 && int(c.club, 0, 1e6) && int(c.saison, 2, s.season + 1), 'choix invalide');
      check(c.bassin === null ? c.cout === 0 : int(c.cout, 1000, 1e6), 'coût invalide');
      check(c.bassin === null || connus.has(c.bassin) && c.bassin.slice(0, 3) === nativeBerceaux.duClub(c.club)?.slice(0, 3), 'bassin invalide');
      const k = c.club + ':' + c.saison; check(!vus.has(k), 'choix en double'); vus.add(k);
    }
    return true;
  }

  // Portrait d'un jeune d'un territoire : teinte tirée dans la répartition du territoire (données), jamais une seule teinte.
  function installHooks() {
    if (typeof youthLookId !== 'function' || youthLookId.enfantsPays) return true;
    const base = youthLookId;
    youthLookId = function (id, nation) {
      const t = typeof S !== 'undefined' && S && typeof nativeBerceaux !== 'undefined' ? nativeBerceaux.territoireDe(S, { id }) : null;
      if (!t) return base(id, nation);
      let roll = youthHash(id + ':look') % 100, want = t.teintes.at(-1)[0];
      for (const [teinte, part] of t.teintes) { if (roll < part) { want = teinte; break; } roll -= part; }
      // Toujours un suffixe « :lookN » : portrait-looks.cjs garde alors cette teinte.
      for (let k = 1; k < 400; k++) { const cle = id + ':look' + k; if (PORTRAIT_TONES[youthHash(cle) % 160] === want) return cle; }
      return base(id, nation);
    };
    youthLookId.enfantsPays = true;
    return true;
  }
  return { project, execute, validate, installHooks, coupDEnvoi, nouvelleGeneration, engagement, effectif, surLaFeuille };
}
module.exports = { files, commands, factory };
