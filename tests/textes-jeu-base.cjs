'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { CORE_FILES } = require('../native/engine/worker.cjs');

const racine = path.resolve(__dirname, '..');
const formulationsIdentites = [
  /\banonymis\w*|\brugby[\s\u2011]+reel\b/iu,
  /\b(?:vrais? noms?|noms? (?:reels?|veritables?|authentiques?)|veritables? noms?|real (?:names?|rosters?)|effectifs? (?:reels?|fictifs?)|donnees reelles|vraie base|base reelle)\b/iu,
  /\bretrouv\w* (?:ses|tes|vos|leurs|les) (?:images et (?:ses|tes|vos|leurs|les) )?noms\b|\bpacks? chang(?:e|ent) les noms\b/iu,
];
const mentionPack = /\bpacks?\b/iu;
const contextePartie = /\b(?:parties?|carrieres?|sauvegardes?)\b/iu;
// Une ABSENCE ou une recherche manquée : c'est elle qui trahit un pack attendu. Le refus d'un import
// voulu par le joueur (« Pack refusé : … ») n'en est pas une.
const absenceOuEchec = [
  /\b(?:absen\w*|manqu\w*|introuvabl\w*|indisponibl\w*|inexistan\w*|disparu\w*|missing)\b/iu,
  /\b(?:retrouv\w*|reimport\w*|(?:re)?charg(?:er|ez|eons|ent|ement\w*|era\w*))\b/iu,
  /\b(?:non|pas|plus)[\s-]+(?:ete\s+)?(?:disponibl|install|trouv|retrouv)\w*\b|\bpas\s+pu\s+(?:etre\s+)?(?:re)?trouv\w*\b/iu,
  /\bimpossibl\w*\s+(?:de\s+|d['’]\s*)(?:re)?trouv\w*\b/iu,
];
const textesPacksNeutres = new Set([
  // Ancien type de carrière : dit ce que la page permet, sans parler d'un pack attendu.
  'Cette carrière ne prend pas en charge les packs.',
  // Dernière étape du guide d'importation : disponibilité future, sans lien avec une partie existante.
  'Le pack devient disponible pour tes prochaines carrières.',
  // Notices livrées avec les versions de bureau : elles indiquent où importer une archive.
  'En carrière : Menu → Paramètres → Importez un pack personnalisé.',
  'Les packs ZIP s’importent à la création ou dans les paramètres de carrière.',
]);
const phraseCredits = 'Les clubs, joueurs, staffs et compétitions du jeu de base sont fictifs. Capacités, salaires et finances relèvent de la simulation et ne sont pas officiels.';
const credits = 'native/godot/legal/credits.json';
const extensions = new Set(['.gd', '.tscn', '.tres', '.json', '.cjs', '.js', '.csv', '.po', '.pot', '.html', '.txt', '.md', '.cfg', '.godot', '.svg']);
const caches = new Set(['.godot', 'assets']);
const extensionsLitteraux = new Set(['.gd', '.tscn', '.tres', '.json', '.cjs', '.js', '.cfg', '.godot', '.py']);

function normaliser(texte) {
  return texte.replace(/\\u([\da-f]{4})/giu, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
    .normalize('NFD').replace(/\p{M}/gu, '');
}

function identitesInterdites(normalise) {
  for (const formulation of formulationsIdentites) {
    const interdit = formulation.exec(normalise);
    if (interdit) return interdit[0];
  }
  return null;
}

function packInterdit(texte, normalise) {
  if (!mentionPack.test(normalise)) return false;
  if (absenceOuEchec.some(marqueur => marqueur.test(normalise))) return true;
  return contextePartie.test(normalise) && !textesPacksNeutres.has(texte.trim());
}

function formulationInterdite(texte) {
  const normalise = normaliser(texte);
  return identitesInterdites(normalise) ?? (packInterdit(texte, normalise) ? texte : null);
}

function* litterauxRecolles(source) {
  // Seul le signe + entre littéraux les rattache au même texte, même sur plusieurs lignes.
  const litteraux = /(?<triple>"""|''')[\s\S]*?\k<triple>|(?<simple>["'])(?:\\[^\r\n]|(?!\k<simple>)[^\\\r\n])*\k<simple>|`(?:\\[\s\S]|[^`\\])*`/gu;
  const addition = /^(?:\s|\\\r?\n)*\+(?:\s|\\\r?\n)*$/u;
  let groupe;
  for (const litteral of source.matchAll(litteraux)) {
    const delimiteur = litteral.groups.triple?.length ?? 1;
    const texte = litteral[0].slice(delimiteur, -delimiteur)
      .replace(/\\(["'`\\nrt])/gu, (_, caractere) => ({ n: '\n', r: '\r', t: '\t' })[caractere] ?? caractere);
    const position = litteral.index;
    const fin = position + litteral[0].length;
    if (groupe && addition.test(source.slice(groupe.fin, position))) {
      groupe.texte += texte;
      groupe.fin = fin;
    } else {
      if (groupe) yield groupe;
      groupe = { texte, position, fin };
    }
  }
  if (groupe) yield groupe;
}

function* litterauxInterdits(source) {
  for (const { texte, position } of litterauxRecolles(source)) {
    const interdit = formulationInterdite(texte);
    if (interdit) yield { interdit, position };
  }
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
const regressions = [
  'Le pack associé à votre partie est introuvable',
  'Impossible de charger le pack de cette sauvegarde',
  'Le pack choisi pour cette partie est actif.',
  'On utilisera le même pack au prochain chargement de la sauvegarde.',
  'Ce pack est absent du catalogue.',
  'Réimporter ce pack.',
  'Impossible de charger le pack.',
  'Le pack associé à cette carrière est disponible.',
  'Retrouver le pack de cette sauvegarde',
  'Le pack devient disponible pour tes prochaines carrières. Il est introuvable.',
  'missing identity pack',
  'image du pack indisponible',
  'Nous ne pouvons pas trouver ce pack.',
  'Impossible de trouver le pack.',
  'Le pack n’a pas pu être trouvé.',
];
assert.deepEqual(regressions.filter(texte => !formulationInterdite(texte)), [], 'alertes et liens de packs à refuser');

const regressionsConcatenees = [
  'bouton.tooltip_text = "Le pack " + "est introuvable."',
  "bouton.tooltip_text = ('Ce pa' +\n\t'ck est ' + 'manquant.')",
  'bouton.tooltip_text = "Sauvegarde : " + "pack actif."',
  'bouton.tooltip_text = "Le pack devient disponible pour tes prochaines carrières." + " Il est introuvable."',
];
assert.deepEqual(regressionsConcatenees.filter(source => [...litterauxInterdits(source)].length === 0), [], 'littéraux recollés à refuser');

for (const texte of [
  'Choisir sa réalité', 'Identités actives', 'Jeu de base', 'Choisir le jeu de base',
  'Pack actif', 'Pack installé', 'Autres packs installés', 'Importer une autre réalité',
  ...textesPacksNeutres,
]) {
  assert.equal(formulationInterdite(texte), null, `le garde-fou doit accepter ${texte}`);
}
assert.deepEqual([...litterauxInterdits('afficher("Pack actif", "Sauvegarde introuvable.")')], [], 'deux textes distincts restent indépendants');
assert.deepEqual([...litterauxInterdits('"Le pack devient disponible " + "pour tes prochaines carrières."')], [], 'un texte recollé suit la même règle');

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
const ecarts = new Set();
for (const fichier of new Set(sources)) {
  const lignes = fs.readFileSync(path.join(racine, fichier), 'utf8').split(/\r?\n/u);
  const extension = path.extname(fichier);
  const parLitteral = extensionsLitteraux.has(extension);
  const lignesIncluses = lignes.map((ligne, index) => {
    const texte = ligne.trim();
    if (['.gd', '.py'].includes(extension) && texte.startsWith('#')) return '';
    if (['.cjs', '.js'].includes(extension) && /^(?:\/\/|\/\*|\*)/u.test(texte)) return '';
    // Champs de provenance et journal de compilation, hors des chaînes présentées au joueur.
    if (fichier === 'native/godot/art/banque/banque-images.json' && texte.startsWith('"usage":')) return '';
    if (fichier === 'native/godot/art/immersive08/generated-manifest.json' && texte.startsWith('"prompt":')) return '';
    if (fichier === 'native/engine/eqp_eligibilite.json' && texte.startsWith('"_doc":')) return '';
    if (fichier === 'scripts/build-godot-prototype.py' && texte.startsWith('print(f"Staging vérifié :')) return '';
    const interdit = parLitteral ? identitesInterdites(normaliser(texte)) : formulationInterdite(texte);
    if (interdit) ecarts.add(`${fichier}:${index + 1} (${interdit})`);
    return ligne;
  });
  if (parLitteral) {
    const source = lignesIncluses.join('\n');
    for (const { interdit, position } of litterauxInterdits(source)) {
      const ligne = (source.slice(0, position).match(/\n/gu) ?? []).length + 1;
      ecarts.add(`${fichier}:${ligne} (${interdit.trim()})`);
    }
  }
}
assert.ok(fs.readFileSync(path.join(racine, credits), 'utf8').includes(JSON.stringify(phraseCredits)), 'les Crédits disent que le jeu de base est fictif');
assert.deepEqual([...ecarts], [], 'formulations interdites dans les textes du jeu de base');
console.log(`Textes du jeu de base : ${new Set(sources).size} fichiers contrôlés PASS`);
