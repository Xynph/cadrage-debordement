'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { CORE_FILES } = require('../native/engine/worker.cjs');

const racine = path.resolve(__dirname, '..');
const contextePack = String.raw`(?:(?:la|les|ma|ta|sa|cette|ces|notre|votre|leur|leurs)\s+)?(?:creation|carrieres?|identites?|sauvegardes?)`;
const mentionPack = String.raw`\bpacks?`
  + String.raw`(?:\s+(?:des?\s+|d[’'])${contextePack})?`
  + String.raw`(?:\s+(?:selectionnes?|choisis?|associes?|lies?|actifs?|installes?))*`
  + String.raw`(?:\s+(?:a|pour)\s+${contextePack})?`;
const formulations = [
  /\banonymis\w*|\brugby[\s\u2011]+reel\b/iu,
  /\b(?:vrais? noms?|noms? (?:reels?|veritables?|authentiques?)|veritables? noms?|real (?:names?|rosters?)|effectifs? (?:reels?|fictifs?)|donnees reelles|vraie base|base reelle)\b/iu,
  /\bretrouv\w* (?:ses|tes|vos|leurs|les) (?:images et (?:ses|tes|vos|leurs|les) )?noms\b|\bpacks? chang(?:e|ent) les noms\b/iu,
  /\bpack(?: (?:de |d[’'])(?:creation|carriere|identites?))? (?:manquant|absent|introuvable|indisponible|non installe)\b/iu,
  /\b(?:packs (?:manquants|absents|introuvables|indisponibles|non installes)|image du pack indisponible|missing (?:identity )?pack)\b/iu,
  new RegExp(String.raw`${mentionPack}\s+(?:(?:est|sont|reste|restent)\s+)?(?:(?:toujours|desormais)\s+)?(?:manquants?|absents?|introuvables?|indisponibles?|non\s+installes?)\b`, 'iu'),
  new RegExp(String.raw`${mentionPack}\s+(?:(?:n[’'](?:est|a|ont)|ne\s+sont)\s+)?(?:plus|pas)\s+(?:ete\s+)?(?:disponibles?|installes?|trouves?|retrouves?)\b`, 'iu'),
  /\b(?:impossible\s+de|ne\s+(?:peut|pouvons)\s+pas|n[’'](?:a|avons)\s+pas\s+pu)\s+(?:re)?trouver\s+(?:(?:le|les|ce|ces|un|des|ton|tes|votre|vos)\s+)?packs?\b/iu,
];
const phraseCredits = 'Les clubs, joueurs, staffs et compétitions du jeu de base sont fictifs. Capacités, salaires et finances relèvent de la simulation et ne sont pas officiels.';
const credits = 'native/godot/legal/credits.json';
const extensions = new Set(['.gd', '.tscn', '.tres', '.json', '.cjs', '.js', '.csv', '.po', '.pot', '.html', '.txt', '.md', '.cfg', '.godot', '.svg']);
const caches = new Set(['.godot', 'assets']);

function formulationInterdite(texte) {
  const normalise = texte.replace(/\\u([\da-f]{4})/giu, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
    .normalize('NFD').replace(/\p{M}/gu, '');
  const interdit = formulations.find(formulation => formulation.test(normalise));
  return interdit ? interdit.exec(normalise)[0] : null;
}

for (const texte of [
  'Pack de carrière absent',
  'bouton.tooltip_text = "Le pack sélectionné est introuvable."',
  'bouton.tooltip_text = "Ce pack n’est plus disponible."',
  'Les packs associés ne sont plus disponibles.',
  "Le pack de cette carrière n'est plus disponible.",
  'Le pack choisi reste indisponible.',
  'Le pack sélectionné n’a pas été retrouvé.',
  'Pack sélectionné non installé',
  'bouton.tooltip_text = "Le pack de cette sauvegarde est introuvable."',
  'Impossible de retrouver le pack associé à cette carrière.',
  'Le pack lié à votre sauvegarde n’est plus disponible.',
  'Les packs de ces sauvegardes restent introuvables.',
  'Impossible de trouver les packs liés à ces sauvegardes.',
  'Nous n’avons pas pu retrouver ce pack pour votre carrière.',
]) {
  assert.ok(formulationInterdite(texte), `le garde-fou doit refuser ${texte}`);
}
for (const texte of [
  'Choisir sa réalité', 'Identités actives', 'Jeu de base', 'Choisir le jeu de base',
  'Pack actif', 'Pack installé', 'Autres packs installés', 'Importer une autre réalité',
  'Le pack devient disponible pour tes prochaines carrières.',
  'Le pack associé à cette carrière est disponible.',
  'Retrouver le pack de cette sauvegarde',
]) {
  assert.equal(formulationInterdite(texte), null, `le garde-fou doit accepter ${texte}`);
}

function fichiers(dossier) {
  return fs.readdirSync(path.join(racine, dossier), { withFileTypes: true }).flatMap(entree => {
    const chemin = `${dossier}/${entree.name}`;
    if (entree.isDirectory()) {
      // Le répertoire assets à la racine Godot est un staging. Les ressources livrées du guide sont versionnées.
      if (dossier === 'native/godot' && caches.has(entree.name)) return [];
      return fichiers(chemin);
    }
    return entree.isFile() && extensions.has(path.extname(entree.name)) ? [chemin] : [];
  });
}

const sources = [
  ...fichiers('native/godot'),
  ...fichiers('native/engine'),
  ...CORE_FILES.map(fichier => `dist/${fichier}`),
  ...fichiers('dist/match3d/assets'),
  'scripts/build-godot-prototype.py', 'ci/build-macos.py', 'docs/scenario-visual-credits.md',
];
const ecarts = [];
for (const fichier of new Set(sources)) {
  const lignes = fs.readFileSync(path.join(racine, fichier), 'utf8').split(/\r?\n/u);
  for (const [index, ligne] of lignes.entries()) {
    const texte = ligne.trim();
    const extension = path.extname(fichier);
    if (['.gd', '.py'].includes(extension) && texte.startsWith('#')) continue;
    if (['.cjs', '.js'].includes(extension) && /^(?:\/\/|\/\*|\*)/u.test(texte)) continue;
    // Champs de provenance et journal de compilation, hors des chaînes présentées au joueur.
    if (fichier === 'native/godot/art/banque/banque-images.json' && texte.startsWith('"usage":')) continue;
    if (fichier === 'native/godot/art/immersive08/generated-manifest.json' && texte.startsWith('"prompt":')) continue;
    if (fichier === 'native/engine/eqp_eligibilite.json' && texte.startsWith('"_doc":')) continue;
    if (fichier === 'scripts/build-godot-prototype.py' && texte.startsWith('print(f"Staging vérifié :')) continue;
    const interdit = formulationInterdite(texte);
    if (interdit) ecarts.push(`${fichier}:${index + 1} (${interdit})`);
  }
}
assert.ok(fs.readFileSync(path.join(racine, credits), 'utf8').includes(JSON.stringify(phraseCredits)), 'les Crédits disent que le jeu de base est fictif');
assert.deepEqual(ecarts, [], 'formulations interdites dans les textes du jeu de base');
console.log(`Textes du jeu de base : ${new Set(sources).size} fichiers contrôlés PASS`);
