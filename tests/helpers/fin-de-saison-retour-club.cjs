'use strict';
// Sauvegardes de fin de saison des essais « retour en club du sélectionneur seul » (selection-retour-club*.cjs) :
//   club      : carrière Monde (club 102, graine 4242) à la fin de la saison du club, mobilité éteinte ;
//   selection : sélectionneur créé seul (USA, graine 4242) à la fin de sa première saison.
// Les jouer coûte 10 à 15 min chacune (plus que la limite d'une suite) : elles sont générées une fois par
// scripts/generer-sauvegardes-retour-club.cjs (les deux en parallèle), puis mises en cache sous une empreinte du moteur
// Clé du cache : le générateur et VERSION seulement, PAS le moteur : une sauvegarde plus ancienne reste une sauvegarde valide
// que le moteur courant doit importer (c'est ce que ces essais exercent) ; changer le moteur ne coûte donc pas une régénération
// (~25 min en CI). Si le format des sauvegardes devient illisible pour l'import, ce sont les essais qui le disent : monter VERSION.
//   CD_RETOUR_CLUB_DIR : dossier du cache (défaut : <tmp>/rl27-retour-club) ; en CI, cache GitHub sur ce dossier.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { createHash } = require('node:crypto');
const ROOT = path.join(__dirname, '..', '..');
const VERSION = 1;
const SOURCES = ['scripts/generer-sauvegardes-retour-club.cjs'];
const GENRES = ['club', 'selection'];

function fichiers(dir, out = []) {
  const abs = path.join(ROOT, dir);
  if (!fs.existsSync(abs)) return out;
  if (fs.statSync(abs).isFile()) { out.push(dir); return out; }
  for (const e of fs.readdirSync(abs, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
    if (e.isDirectory()) fichiers(path.join(dir, e.name), out); else out.push(path.join(dir, e.name));
  }
  return out;
}
function empreinteMoteur() {
  const h = createHash('sha256');
  h.update('v' + VERSION);
  for (const s of SOURCES) for (const f of fichiers(s)) { h.update(f); h.update(fs.readFileSync(path.join(ROOT, f))); }
  return h.digest('hex').slice(0, 16);
}
const dossier = () => process.env.CD_RETOUR_CLUB_DIR || path.join(os.tmpdir(), 'rl27-retour-club');
const chemin = genre => path.join(dossier(), 'retour-club-' + genre + '-' + empreinteMoteur() + '.json.gz');
function lire(genre) {
  const f = chemin(genre);
  if (!fs.existsSync(f)) throw new Error('Sauvegarde de fin de saison absente (' + f + ') : lancer « node scripts/generer-sauvegardes-retour-club.cjs » (~15 min, 2 Go par sauvegarde).');
  return zlib.gunzipSync(fs.readFileSync(f)).toString('utf8');
}
module.exports = { empreinteMoteur, chemin, dossier, lire, GENRES };
