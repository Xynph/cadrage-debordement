'use strict';
// Un pack d'identités (inventé, aucun nom réel : tests/helpers/pack-complet.cjs) renomme et illustre tout. Une carrière Monde est
// créée, avancée d'un match, ses fiches à la demande sont ouvertes, puis tout le modèle rendu à l'écran est balayé :
// aucun nom du jeu de base remplacé par le pack n'y reste (nom complet ; nom de famille dans les phrases qui n'écrivent que lui),
// l'effectif porte les photos, et la sauvegarde ne reçoit aucun nom du pack.
const assert = require('node:assert/strict');
const { ouvrir, jouer } = require('./helpers/carriere-monde.cjs'), { packComplet } = require('./helpers/pack-complet.cjs');

const mode = 'world-champ', CLUB = 102, MATCHS = 1;
// Catalogues de création des anciens modes (aucun pack choisi pour eux), texte de la sauvegarde, liste des packs, chemins.
const HORS = new Set(['legacyCatalogue', 'worldCatalogue', 'pacificCatalogue', 'japanCatalogue', 'nationaleCatalogue', 'exportText', 'packs', 'dataDir', 'slug', 'database']);
const DU_PACK = /Zorul|Wiral|Staffix|Plumix|Presidix|Directix|Legendix|Vixclub|Vixarena|Vixville|Vixcoupe|Vixgazette|Vixenceinte/;

const jeu = ouvrir({ testVm: true });
const fuites = new Map(), vus = new Set();
try {
  const pack = packComplet(jeu.dataDir);
  jeu.call('snapshot');
  const apercu = jeu.call('pack_inspect', { path: pack.file, mode }).packs.preview;
  jeu.call('pack_install', { path: pack.file, mode, digest: apercu.digest });
  jeu.call('pack_select', { scope: 'creation', mode, id: apercu.id });
  let m = jeu.regler(jeu.call('new_career', { mode, club: CLUB, start: 'veille' }));
  const etat = () => JSON.parse(jeu.call('export').meta.exportText).state;
  const depart = etat();

  // Noms attendus absents : ceux du jeu de base, et ceux que la carrière a enregistrés pour les mêmes identifiants.
  const noms = new Set(pack.remplaces), ids = new Set([...pack.manifest.players, ...pack.manifest.staff].map(p => p.id));
  (function lire(v) { if (!v || typeof v !== 'object') return; if (typeof v.id === 'string' && ids.has(v.id) && typeof v.name === 'string') noms.add(v.name); for (const x of Object.values(v)) lire(x); })(depart);
  for (const c of depart.clubs) { noms.add(c.name); if (c.stadium) noms.add(c.stadium); }
  // Recherche par premier mot, sinon l'expression de milliers de noms rend le balayage trop lent.
  const parMot = new Map(), premier = /[\p{L}\p{N}]+/gu;
  for (const nom of noms) {
    if (!nom || nom.length < 5 || DU_PACK.test(nom)) continue;
    const mot = nom.match(premier)?.[0];
    if (!mot) continue;
    const debut = nom.indexOf(mot);
    (parMot.get(mot) ?? parMot.set(mot, []).get(mot)).push({ nom, debut });
  }
  const lettre = /\p{L}/u;
  const chercher = texte => {
    for (const x of texte.matchAll(premier)) for (const { nom, debut } of parMot.get(x[0]) ?? []) {
      const i = x.index - debut;
      if (i >= 0 && texte.startsWith(nom, i) && !lettre.test(texte[i - 1] ?? '') && !lettre.test(texte[i + nom.length] ?? '')) return nom;
    }
    return null;
  };
  // Noms de famille de l'effectif : seulement dans les rubriques qui n'écrivent qu'eux.
  const PHRASES = new Set(['raisonsMots', 'bilan', 'seasonRecap']);
  const familles = () => depart.clubs[depart.club].players.map(p => p.name.trim().split(/\s+/).slice(1).join(' ')).filter(n => n.length > 2);
  const famille = new RegExp('(?<![\\p{L}-])(?:' + familles().map(n => n.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|') + ')(?![\\p{L}-])', 'u');
  const noter = (chemin, nom, texte, quand) => { if (!fuites.has(chemin)) fuites.set(chemin, `${quand} ${chemin} : « ${nom} » dans « ${texte.slice(0, 140)} »`); };
  const balayer = (modele, quand) => {
    (function lire(v, chemin, phrase) {
      if (typeof v === 'string') {
        const cle = (phrase ? '!' : '') + v;
        if (vus.has(cle)) return;
        const nom = chercher(v) ?? (phrase ? famille.exec(v)?.[0] : null);
        if (nom) noter(chemin, nom, v, quand); else vus.add(cle);
        return;
      }
      if (!v || typeof v !== 'object') return;
      for (const [k, x] of Object.entries(v)) if (!HORS.has(k)) lire(x, chemin + '.' + (Array.isArray(v) || /^\d+$|:/.test(k) ? '*' : k), phrase || PHRASES.has(k) || x?.type === 'point_crise');
    })(modele, '', false);
  };
  const fiches = (modele, quand) => {
    balayer(modele, quand);
    // Effectif : chaque joueur que le pack illustre porte sa photo.
    for (const p of modele.squad ?? []) if (ids.has(p.id)) assert.ok(p.portraitPath?.endsWith('.png'), quand + ' : photo du pack pour ' + p.id);
    const demandes = [['club_sheet', { club: 0 }], ['club_sheet', { club: CLUB }], ['succes_carriere'], ['prets_sheet'], ['prets_entrants_sheet'], ['base_joueurs'],
      ['effectif_juillet'], ['competition_stats', { league: modele.meta.leagueId }], ['national_xv', { nation: 'FRA' }], ['start_challenges']];
    const rencontre = modele.next?.fixtureId ?? modele.calendar?.[0]?.fixtureId;
    if (rencontre) demandes.push(['match_sheet', { fixture: rencontre }]);
    for (const [commande, charge] of demandes) { const r = jeu.brut(commande, charge); if (r.ok) balayer(r.model, quand + ' ' + commande); }
  };
  fiches(m, 'création');
  const avance = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday });
  assert.equal(avance.ok, true, avance.error);
  balayer(avance.model, 'continuer');
  m = jeu.regler(avance.model);
  for (let k = 0; k < MATCHS; k++) { m = jouer(jeu, m, 1); balayer(m, 'match ' + (k + 1)); }
  fiches(m, 'après les matchs');
  assert.equal(fuites.size, 0, 'noms du jeu de base restés à l’écran :\n' + [...fuites.values()].join('\n'));
  assert.doesNotMatch(JSON.stringify(etat()), DU_PACK, 'la sauvegarde ne contient aucun nom du pack');
} finally { jeu.fermer(); }
console.log('pack partout : aucun nom de base à l’écran, photos à l’effectif, sauvegarde sans nom du pack');
