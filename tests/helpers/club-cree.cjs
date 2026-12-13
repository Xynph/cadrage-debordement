'use strict';
// Club créé (club-cree.cjs) pour les tests : fiche inventée complète, et recherche de l'ancienne identité du club
// remplacé dans tout ce que le moteur rend à l'écran.
const maillot = motif => ({ motif, c1: '#13264d', c2: '#c8202f', c3: '#f4f1e8', col: 'polo', manches: 'corps', short: 'c3', chaussettes: 'cerclees', blason: 'coeur' });
const fiche = (clubId, plus = {}) => ({
  clubId, nom: 'Morvelle Corsaires XV', sigle: 'MCX', ville: 'Morvelle', surnom: 'Les Corsaires', annee: 1907,
  stade: 'Stade des Ormeaux', color: '#13264d', color2: '#c8202f',
  blason: { forme: 'moderne', partition: 'chevron', c1: '#13264d', c2: '#c8202f', c3: '#f4f1e8', embleme: 'ballon', inscription: 'ruban_annee', contour: 'double', etoiles: 2, ruban: 'Morvelle', initiales: 'MCX', annee: 1907 },
  maillots: { domicile: maillot('cerceaux'), exterieur: maillot('chevron'), alternatif: maillot('echarpe'), nomDos: 'Arrabet', numero: 10 },
  ...plus,
});

// Catalogues de la création d'une autre carrière : ils gardent volontairement les clubs d'origine.
const CREATION = ['legacyCatalogue', 'worldCatalogue', 'pacificCatalogue', 'japanCatalogue', 'nationaleCatalogue', 'champCatalogue'];
// Identifiants et chemins : jamais montrés tels quels.
const TECHNIQUES = new Set(['slug', 'id', 'dataDir', 'exportText', 'portraitPath', 'key', 'sourceRef', 'sources']);
const echapper = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// `origine` : {name, abbr, stadium, city} du club remplacé. Rend la liste des « chemin : texte » qui citent encore
// l'un d'eux (mot entier pour le sigle et la ville). `permis(chemin, texte)` écarte les emplois légitimes.
function fuites(valeur, origine, permis = () => false) {
  const motifs = [origine.name, origine.stadium].filter(Boolean).map(s => new RegExp(echapper(s), 'u'));
  for (const mot of [origine.abbr, origine.city].filter(Boolean)) motifs.push(new RegExp('(?<![\\p{L}\\p{N}])' + echapper(mot) + '(?![\\p{L}\\p{N}])', 'u'));
  const out = [];
  const parcours = (v, chemin) => {
    if (typeof v === 'string') {
      if (motifs.some(m => m.test(v)) && !permis(chemin, v)) out.push(chemin + ' : ' + v.slice(0, 160));
      return;
    }
    if (!v || typeof v !== 'object') return;
    for (const k of Object.keys(v)) {
      if (TECHNIQUES.has(k) || chemin === 'meta' && CREATION.includes(k)) continue;
      parcours(v[k], chemin ? chemin + '.' + k : k);
    }
  };
  parcours(valeur, '');
  return out;
}

module.exports = { fiche, fuites };
