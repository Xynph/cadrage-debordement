'use strict';
// Club créé par le joueur (« Créer mon club », cadrage du 07/12/2026, lots 3 et 5) : champ facultatif `clubCree` de
// new_career, contrôlé strictement, écrit dans S.clubCree. Le club créé prend la place du club géré : nom, sigle, ville,
// stade et couleurs remplacent ceux de ce club dans la sauvegarde et dans la présentation ; division, classement, budget,
// effectif, rival, capacité du stade et président sont conservés. Aucun tirage du hasard, aucun effet de jeu : sans la
// clé (toutes les carrières d'avant), rien ne change.
//
// S.clubCree = {version:1, clubId, nom, sigle, ville, surnom, annee, stade, color, color2,
//   blason:{forme, partition, c1, c2, c3, embleme, inscription, contour, etoiles, ruban, initiales, annee},
//   maillots:{domicile:K, exterieur:K, alternatif:K, nomDos, numero}}
//   K = {motif, c1, c2, c3, col, manches, short, chaussettes, blason}
//
// La fabrique est autonome : sa source est aussi évaluée dans la machine du moteur (worker.cjs, nativeClubCree).
function factory() {
  // Passé du club remplacé (question encore ouverte du cadrage) : recommandation appliquée, rien n'est hérité.
  // Seul réglage à changer si Léo décide l'inverse : `histoire` (histoire et palmarès d'avant la carrière) et `photos`
  // (photos de ville et de stade du club remplacé, y compris celles d'un fichier de personnalisation : non).
  const PASSE_REPRIS = Object.freeze({ histoire: false, photos: false });

  // Listes fermées du contrat de données (mêmes clés que la maquette).
  const TEINTES = Object.freeze(['#f4f1e8', '#e6d6ae', '#d9a52b', '#f4cd1e', '#ec7420', '#c8202f', '#741a2b', '#e0567f',
    '#6b3aa3', '#13264d', '#1f4fc0', '#5aa9e6', '#16a39c', '#1d7a3c', '#7cc243', '#5e6338', '#c4a06a', '#5a3522',
    '#9aa1a6', '#383e44', '#111315']);
  const BLASON = Object.freeze({
    forme: ['classique', 'pointe', 'arrondi', 'moderne', 'creneaux', 'ecusson', 'rond', 'ovale', 'hexagone', 'losange'],
    partition: ['plein', 'coupe', 'parti', 'tranche', 'ecartele', 'chef', 'fasce', 'pal', 'bande', 'chevron', 'sautoir',
      'croix', 'raye', 'cercle', 'damier', 'mont'],
    c1: TEINTES, c2: TEINTES, c3: TEINTES,
    embleme: ['aucun', 'ballon', 'poteaux', 'etoile', 'couronne', 'tour', 'sapin', 'montagne', 'vague', 'ancre', 'eclair',
      'soleil', 'epees', 'ailes', 'cornes', 'lettres'],
    inscription: ['aucune', 'initiales', 'annee', 'ruban', 'ruban_annee'],
    contour: ['aucun', 'fin', 'epais', 'double'],
    etoiles: [0, 1, 2, 3],
  });
  const JEU = Object.freeze({
    motif: ['uni', 'cerceaux', 'larges', 'poitrine', 'rayures', 'fines', 'demi', 'quartiers', 'echarpe', 'chevron',
      'empiecement', 'cotes', 'degrade', 'damier'],
    c1: TEINTES, c2: TEINTES, c3: TEINTES,
    col: ['polo', 'rond', 'v'],
    manches: ['corps', 'c2', 'c3'],
    short: ['c1', 'c2', 'c3', 'blanc', 'noir'],
    chaussettes: ['unies', 'cerclees', 'revers', 'bicolores'],
    blason: ['coeur', 'centre'],
  });
  const JEUX = Object.freeze(['domicile', 'exterieur', 'alternatif']);
  const CLES = Object.freeze(['clubId', 'nom', 'sigle', 'ville', 'surnom', 'annee', 'stade', 'color', 'color2', 'blason', 'maillots']);
  const ANNEE_MIN = 1823, ANNEE_MAX = 2026;

  const objet = v => !!v && typeof v === 'object' && !Array.isArray(v);
  const invalide = quoi => Error('Club créé invalide : ' + quoi + '.');
  const cles = (v, attendues, quoi) => {
    if (!objet(v)) throw invalide(quoi);
    for (const k of Object.keys(v)) if (!attendues.includes(k)) throw invalide(quoi + ', champ ' + k);
    for (const k of attendues) if (!Object.hasOwn(v, k)) throw invalide(quoi + ', champ ' + k + ' manquant');
  };
  const choix = (v, liste, quoi) => { if (!liste.includes(v)) throw invalide(quoi); return v; };
  // Nom sûr : lettres (accents compris), chiffres, espace simple, apostrophe, trait d'union et point ; commence par une
  // lettre ou un chiffre, sans espace au bord. `min` à 0 : la chaîne vide est permise.
  const SUR = /^[\p{L}\p{N}](?:[\p{L}\p{N}'’.-]| (?! ))*$/u;
  const texte = (v, min, max, quoi) => {
    if (typeof v !== 'string') throw invalide(quoi);
    const n = v.normalize('NFC');
    if (n === '' && min === 0) return n;
    if (n.length < Math.max(1, min) || n.length > max || !SUR.test(n) || n.endsWith(' ')) throw invalide(quoi);
    return n;
  };
  const annee = (v, quoi) => { if (!Number.isInteger(v) || v < ANNEE_MIN || v > ANNEE_MAX) throw invalide(quoi); return v; };
  // Majuscules : sigle (2 à 4 lettres) et initiales du blason (0 à 4 lettres ou chiffres).
  const sigle = (v, motif, quoi) => {
    const n = typeof v === 'string' ? v.normalize('NFC').toLocaleUpperCase('fr') : null;
    if (n === null || !motif.test(n)) throw invalide(quoi);
    return n;
  };

  function blason(b) {
    cles(b, [...Object.keys(BLASON), 'ruban', 'initiales', 'annee'], 'blason');
    const out = {};
    for (const [k, liste] of Object.entries(BLASON)) out[k] = choix(b[k], liste, 'blason, ' + k);
    out.ruban = texte(b.ruban, 0, 32, 'blason, ruban');
    out.initiales = sigle(b.initiales, /^[\p{L}\p{N}]{0,4}$/u, 'blason, initiales');
    out.annee = annee(b.annee, 'blason, année');
    return out;
  }
  function maillots(m) {
    cles(m, [...JEUX, 'nomDos', 'numero'], 'maillots');
    const out = {};
    for (const jeu of JEUX) {
      cles(m[jeu], Object.keys(JEU), 'maillot ' + jeu);
      out[jeu] = {};
      for (const [k, liste] of Object.entries(JEU)) out[jeu][k] = choix(m[jeu][k], liste, 'maillot ' + jeu + ', ' + k);
    }
    out.nomDos = texte(m.nomDos, 0, 16, 'nom au dos');
    if (!Number.isInteger(m.numero) || m.numero < 1 || m.numero > 23) throw invalide('numéro');
    out.numero = m.numero;
    return out;
  }
  // Contrôle strict de `clubCree` (hors version). Rend l'objet à écrire dans S.clubCree.
  function valider(c) {
    cles(c, CLES, 'format');
    if (!Number.isInteger(c.clubId) || c.clubId < 0) throw invalide('club remplacé');
    return {
      version: 1, clubId: c.clubId,
      nom: texte(c.nom, 3, 32, 'nom'),
      sigle: sigle(c.sigle, /^\p{L}{2,4}$/u, 'sigle'),
      ville: texte(c.ville, 2, 32, 'ville'),
      surnom: texte(c.surnom, 0, 32, 'surnom'),
      annee: annee(c.annee, 'année'),
      stade: texte(c.stade, 3, 40, 'stade'),
      color: choix(c.color, TEINTES, 'couleur'),
      color2: choix(c.color2, TEINTES, 'seconde couleur'),
      blason: blason(c.blason),
      maillots: maillots(c.maillots),
    };
  }
  // Création : le club remplacé est le club géré ; le nom et le stade ne reprennent pas ceux d'un autre club.
  const sansAccent = s => String(s).normalize('NFD').replace(/\p{M}/gu, '').toLocaleLowerCase('fr').replace(/[’']/g, "'");
  function nouveau(c, clubGere, clubs) {
    const out = valider(c);
    if (out.clubId !== clubGere) throw invalide('le club remplacé doit être le club géré');
    for (const autre of clubs) {
      if (autre.id === out.clubId) continue;
      if (sansAccent(autre.name) === sansAccent(out.nom)) throw invalide('nom déjà porté par un autre club');
      if (autre.stadium && sansAccent(autre.stadium) === sansAccent(out.stade)) throw invalide('stade déjà porté par un autre club');
    }
    return out;
  }
  // Sauvegarde relue : mêmes règles de forme (jamais les doublons, la base des clubs peut évoluer).
  function verifier(enregistre, clubCount) {
    if (!objet(enregistre) || enregistre.version !== 1) throw invalide('version');
    const { version, ...reste } = enregistre;
    const out = valider(reste);
    if (out.clubId >= clubCount) throw invalide('club remplacé');
    return out;
  }

  const copie = v => JSON.parse(JSON.stringify(v));
  const concerne = (cree, id) => !!cree && id === cree.clubId;
  // Création de la carrière : la fiche enregistrée du club géré prend l'identité du club créé.
  function appliquer(state, cree) {
    const club = state.clubs[cree.clubId];
    club.name = cree.nom; club.abbr = cree.sigle; club.color = cree.color; club.stadium = cree.stade;
    state.clubCree = copie(cree);
  }
  // Règles du jeu rattachées au sigle ou au nom (formation, abonnés, parcours d'un joueur) : celles du club remplacé
  // restent la référence, créer son club ne change aucune force. `CDWorldCareer` est lu dans la machine du moteur.
  const remplace = (state, id) => state?.clubCree && state.clubCree.clubId === id ? CDWorldCareer.edition(state).registry.clubs[id] : null;
  const cle = (state, club) => remplace(state, club?.id)?.abbr ?? club?.abbr;
  const designe = (state, nom) => state.clubs.find(c => c.name === nom || remplace(state, c.id)?.name === nom);
  // Identité attendue par la validation de la sauvegarde pour le club `origine` (fiche de l'édition).
  const attendu = (cree, origine) => concerne(cree, origine.id) ? { name: cree.nom, abbr: cree.sigle, color: cree.color } : origine;
  // Ce que la présentation du seul club créé porte en plus (écrans : blason, maillots, seconde couleur).
  const dessin = (cree, id) => concerne(cree, id) ? { color2: cree.color2, blason: copie(cree.blason), maillots: copie(cree.maillots) } : {};
  // Repère neutre : les écrans rangent des images par `slug` (écussons de championnat, photos d'archive).
  const slugDe = cree => 'cree-' + cree.clubId;
  function habillerFiche(cree, out) {
    Object.assign(out, dessin(cree, cree.clubId), { slug: slugDe(cree), city: cree.ville, surnom: cree.surnom });
    delete out.key; delete out.logoPath; delete out.licensedTerritoryArchive;
    if (!PASSE_REPRIS.photos) { delete out.cityImage; delete out.stadiumImage; delete out.photos; }
    return out;
  }
  // Fiche d'identité (registre ou `presentation`) ; un autre club est rendu tel quel (même objet).
  function fiche(cree, source) {
    if (!source || !concerne(cree, source.id)) return source;
    return habillerFiche(cree, { ...source, name: cree.nom, abbr: cree.sigle, stadium: cree.stade, color: cree.color });
  }
  // Histoire et palmarès d'avant la carrière (club-history.json) : vides pour le club créé, l'année de fondation à part.
  const histoire = (cree, id, historique) => !concerne(cree, id) || PASSE_REPRIS.histoire ? historique
    : { founded: cree.annee, bio: '', results: [] };
  // Ligne du club dans le catalogue de la partie en cours.
  const ligneCatalogue = (cree, ligne) => concerne(cree, ligne.id)
    ? { ...fiche(cree, ligne), history: histoire(cree, ligne.id, ligne.history) } : ligne;

  // Textes : ancien nom complet et ancien stade → nouveaux. La ville n'est jamais remplacée dans un texte (elle peut
  // désigner autre chose) : elle est traitée à la source (fiche). Les nouveaux noms sont protégés, pour qu'un nom qui
  // contient l'ancien (ou un nom de la base) ne soit pas réécrit à l'intérieur.
  function remplacements(cree, origine) {
    const out = [];
    for (const [de, vers] of [[origine.name, cree.nom], [origine.stadium, cree.stade]]) if (de && de !== vers) out.push([de, vers]);
    out.push([cree.nom, cree.nom], [cree.stade, cree.stade]);
    return out;
  }
  // Objet désignant le club dans la réponse (résumé ou fiche) : identité et dessin du club créé. `value` est l'objet
  // d'origine, `out` sa copie présentée.
  function habiller(cree, origine, value, out) {
    if (value.id !== cree.clubId) return out;
    const identite = typeof value.abbr === 'string', complete = typeof value.slug === 'string';
    if (!identite && !complete && value.name !== origine.name && value.name !== cree.nom) return out;
    for (const [k, v] of [['name', cree.nom], ['abbr', cree.sigle], ['color', cree.color], ['city', cree.ville], ['stadium', cree.stade]])
      if (Object.hasOwn(out, k)) out[k] = v;
    if (complete) return habillerFiche(cree, out);
    if (identite) Object.assign(out, dessin(cree, value.id));
    return out;
  }

  // Mêmes remplacements pour les données présentées hors du parcours des fichiers (media-packs.cjs) : catalogue de la
  // partie, coupes, arrêts de « Continuer ».
  function renommeur(cree, origine) {
    const table = new Map(remplacements(cree, origine));
    const motif = new RegExp([...table.keys()].sort((a, b) => b.length - a.length)
      .map(s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|'), 'gu');
    const parcours = value => {
      if (typeof value === 'string') return value.replace(motif, s => table.get(s));
      if (!value || typeof value !== 'object' || value[Symbol.for('cd.sectionSentinel')]) return value;
      if (Array.isArray(value)) return value.map(parcours);
      const out = {};
      for (const k of Object.keys(value)) out[k] = k === 'id' || k === 'slug' ? value[k] : parcours(value[k]);
      return habiller(cree, origine, value, out);
    };
    return parcours;
  }

  return {
    PASSE_REPRIS, TEINTES, BLASON, JEU, JEUX, CLES, valider, nouveau, verifier, appliquer, attendu, dessin, fiche,
    histoire, ligneCatalogue, remplacements, habiller, renommeur, cle, designe,
  };
}

module.exports = factory();
module.exports.factory = factory;
