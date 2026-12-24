'use strict';
// Rubrique facultative `berceaux` d'un fichier d'identités (données externes remplaçables) : présente à sa façon les
// bassins de formation et les premiers clubs amateurs des jeunes (berceaux.json). La sauvegarde garde les noms du jeu de
// base ; la rubrique les remplace à l'affichage, comme les rubriques `records` et `venues`. Sans elle, rien ne change.
//
// Schéma (exemple fictif) :
//   "berceaux": {
//     "noms": [
//       { "de": "<nom d'un bassin ou d'un club amateur de berceaux.json>", "vers": "Val des Brumes" },
//       { "de": "<…>", "vers": "Cercle des Trois Ponts" }
//     ]
//   }
// - de : un nom de bassin (`pays.<NATION>.bassins[].nom`), de territoire (`territoires.<bassin>[].nom`) ou de club amateur (`bassins[].clubs[]`, `repli.clubs[]`) du jeu
//   de base, une seule fois ; vers : le nom présenté (1 à 80 caractères, sans balise ni adresse web).
// - Un nom absent de la rubrique garde sa présentation de base.
const MAX_ENTRIES = 4000;
const MAX_NAME = 80;
const object = v => v !== null && typeof v === 'object' && !Array.isArray(v);
function ensure(ok, message) { if (!ok) throw Error('Fichier refusé : ' + message); }

let known = null;
// Noms du jeu de base : bassins et clubs amateurs de toutes les nations, clubs de repli.
function baseNames(table = require('./berceaux.json')) {
  if (known && table === require('./berceaux.json')) return known;
  const set = new Set();
  for (const p of Object.values(table.pays || {})) for (const b of p.bassins || []) { set.add(b.nom); for (const c of b.clubs || []) set.add(c); }
  for (const l of Object.values(table.territoires || {})) for (const t of l) set.add(t.nom);
  for (const c of table.repli?.clubs || []) set.add(c);
  if (table === require('./berceaux.json')) known = set;
  return set;
}
function label(value) {
  ensure(typeof value === 'string' && value === value.trim() && value.length > 0 && value.length <= MAX_NAME
    && !/[<>[\]{}\\\x00-\x1f\x7f]/u.test(value) && !/[a-z][a-z0-9+.-]*:\/\/|www\./iu.test(value), 'berceaux : nom invalide.');
  return value.normalize('NFC');
}
function entries(list) {
  ensure(object(list) && Object.keys(list).length === 1 && Array.isArray(list.noms), 'berceaux : rubrique invalide.');
  const rows = list.noms, names = baseNames(), seen = new Set(), out = [];
  ensure(rows.length > 0 && rows.length <= MAX_ENTRIES, 'berceaux : liste invalide.');
  for (const row of rows) {
    ensure(object(row) && Object.keys(row).length === 2 && Object.hasOwn(row, 'de') && Object.hasOwn(row, 'vers'), 'berceaux : entrée invalide.');
    ensure(typeof row.de === 'string' && names.has(row.de), 'berceaux : nom de départ inconnu.');
    ensure(!seen.has(row.de), 'berceaux : nom dupliqué.');
    seen.add(row.de);
    out.push({ de: row.de, vers: label(row.vers) });
  }
  return out;
}
function ingest(raw) {
  const noms = entries(raw);
  return { berceaux: { noms }, counts: { berceaux: noms.length } };
}
function validateInstalled(berceaux) {
  const noms = entries(berceaux);
  ensure(noms.every((n, i) => n.vers === berceaux.noms[i].vers), 'berceaux installés invalides.');
  return berceaux;
}
// Paires (nom de base, nom présenté).
function replacements(berceaux) {
  if (!berceaux) return [];
  return berceaux.noms.filter(n => n.de !== n.vers).map(n => [n.de, n.vers]);
}
// Projection d'affichage : seulement les champs du berceau des fiches (playerFacts.berceau, clubFormateur), à l'égalité
// exacte ; jamais un remplacement dans les autres textes (un nom de région court y apparaîtrait ailleurs).
const CHAMPS = ['berceau', 'territoire', 'clubFormateur'];
function presenter(model, berceaux) {
  const table = new Map(replacements(berceaux));
  if (!table.size) return model;
  const article = club => (/^[AEIOUYÉÈÊÂÎÔH]/i.test(club) ? "à l'" : 'au ');
  const vus = new Set();
  const visiter = v => {
    if (!v || typeof v !== 'object' || vus.has(v)) return;
    vus.add(v);
    if (Array.isArray(v)) { for (const x of v) visiter(x); return; }
    if (typeof v.berceau === 'string' && typeof v.clubFormateur === 'string') {
      for (const k of CHAMPS) if (table.has(v[k])) v[k] = table.get(v[k]);
      if (typeof v.clubFormateurArticle === 'string') v.clubFormateurArticle = article(v.clubFormateur);
    }
    for (const x of Object.values(v)) visiter(x);
  };
  visiter(model);
  return model;
}
module.exports = { ingest, validateInstalled, replacements, presenter, baseNames, MAX_ENTRIES, MAX_NAME };
