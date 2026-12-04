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
const vocabulaireImport = /\b(?:packs?|realites?|identites\s+(?:actives?|de joueurs)|choisis les identites|atelier des identites)\b|^identites(?:\s*\/)?$/iu;
const mentionFichierPersonnalise = /\bfichiers? personnalises?\b/iu;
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
const textesFichiersNeutres = new Set([
  'Cette carrière ne prend pas en charge les fichiers personnalisés.',
  'Le fichier personnalisé devient disponible pour tes prochaines carrières.',
]);
const phraseCredits = 'Les clubs, joueurs, staffs et compétitions du jeu de base sont des créations du jeu. Capacités, salaires et finances relèvent de la simulation et ne sont pas officiels.';
const phraseCreditsImport = 'Les fichiers importés par le joueur restent séparés du jeu de base et sous sa responsabilité.';
const credits = 'native/godot/legal/credits.json';
const extensions = new Set(['.gd', '.tscn', '.tres', '.json', '.cjs', '.js', '.csv', '.po', '.pot', '.html', '.css', '.txt', '.md', '.cfg', '.godot', '.svg']);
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
  return identitesInterdites(normalise) ?? (packInterdit(texte, normalise) ? texte : null)
    ?? vocabulaireInterdit(texte, normalise);
}

function vocabulaireInterdit(texte, normalise) {
  // Noms techniques cités tels quels dans les notices d'installation.
  const sansChemins = normalise.replace(/\b(?:Packs\/|pack\.json|cd-identity-pack-v[1-4])(?=$|[\s"'».,:;])/gu, '');
  if (vocabulaireImport.test(sansChemins.trim())) return texte;
  if (!mentionFichierPersonnalise.test(normalise) || textesFichiersNeutres.has(texte.trim())) return null;
  // Le changement de vocabulaire laisse en place le silence sur un contenu
  // attendu et l'absence de lien annoncé entre un fichier et une sauvegarde.
  return absenceOuEchec.some(marqueur => marqueur.test(normalise))
    || contextePartie.test(normalise) ? texte : null;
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

function identifiantTechnique(texte, source, position, fichier) {
  // Schémas d'archive, IDs de joueurs, noms de ressources et chemins de modules.
  if (/^(?:rugby-real-unified-pack-v2|cd-identity-pack-v[1-4]|identity-pack(?:-[\w-]+)?-creation|pack:[\w-]+|packs-(?:caractere|0[12])|maquette-reality-pack)$/u.test(texte)
    || /^(?:(?:res|user):\/\/|(?:\.\.?\/)?)[\w/.-]+\.(?:gd|cjs|js|json|png|wav|zip)$/u.test(texte)) return true;
  const debut = source.lastIndexOf('\n', position - 1) + 1;
  const fin = source.indexOf('\n', position);
  const ligne = source.slice(debut, fin < 0 ? undefined : fin);
  const avant = source.slice(debut, position);
  const apres = source.slice(position + texte.length + 2, fin < 0 ? undefined : fin);
  if (fichier === 'native/godot/ui/pack_views.gd' && /^const MOTS_(?:TITRE|NOM_FICHIER) := r$/u.test(avant)) return true;
  if (fichier === 'native/godot/art/immersive08/manifest.json' && /^\s*"usage"\s*:\s*$/u.test(avant)) return true;
  if (fichier === 'native/godot/engine_bridge.gd' && texte === 'Import de pack : ' && /^\s*print\($/u.test(avant)) return true;
  if (fichier === 'native/engine/projection-sections.cjs' && texte === 'Sections à recalculer (pack).'
    && ligne.includes('error.code = RETRY')) return true;
  if (/^native\/godot\/qa_(?:champ|japan|nationale|runner)\.gd$/u.test(fichier)) {
    // Verdicts de QA et noms des captures, réservés au lanceur de recette.
    return /\b(?:_check|_capture)\(/u.test(avant) || (texte === 'pack' && /^\s*:/u.test(apres));
  }
  if (!/^packs?$/iu.test(texte)) return false;
  if (texte === 'Packs') {
    if (fichier === 'native/godot/ui/screen_refresh.json') return true;
    if (fichier === 'native/godot/guide/dialogues.json' && /^\s*"route"\s*:\s*$/u.test(avant)) return true;
    if (fichier === 'native/godot/guide/guide_content.gd' && /^\s*"packs": \[$/u.test(avant)) return true;
    if (fichier === 'scripts/build-godot-prototype.py' && /^\s*modding\s*=\s*app\s*\/\s*$/u.test(avant)) return true;
    if (/\b(?:route|destination)\s+(?:(?:==|!=)\s*|(?:not )?in\s*\[[^\]]*)$/u.test(avant)) return true;
    if (/\broute != \("Création" if creation else $|\._navigate\($|\._command\("pause",\s*\{"paused":true\},\s*$/u.test(avant)) return true;
    if (fichier === 'native/godot/guide/coach_guide.gd' && /accueil_packs_visible\(\): return $/u.test(avant)) return true;
  }
  if (texte === 'packs') {
    if (fichier === 'native/godot/guide/dialogues.json' && /^\s*"id"\s*:\s*$/u.test(avant)) return true;
    if (fichier === 'native/godot/guide/assets/voice/manifest.json' && /^\s*"pageId"\s*:\s*$/u.test(avant)) return true;
    if (fichier === 'native/godot/guide/guide_content.gd' && /^\s*(?:const (?:TOUR|CONTEXT_PAGES) := |$)/u.test(avant)) return true;
    if (/\.get\($/u.test(avant) || /\bpath\.join\(physical,\s*$/u.test(avant)) return true;
    if (fichier === 'native/engine/worker.cjs' && /\bsub\($/u.test(avant)) return true;
  }
  if (texte !== 'pack') return false;
  if (fichier === 'native/engine/club-support.cjs' && /keys\(b\.strength,\[$/u.test(avant)) return true;
  if (/^native\/godot\/match_(?:formations|gestes(?:_essai)?|view|vue_visee)\.gd$/u.test(fichier)) {
    return /\b(?:role|roles)\b|\bretenus\s*=|^\s*var roles:/u.test(ligne);
  }
  if (/^dist\/(?:opposition|briefing-strategique-v69)\.js$/u.test(fichier)) {
    return /\bgroupes:|\bb\.plan===/u.test(avant);
  }
  return [
    'native/godot/ui/club_views.gd', 'native/godot/ui/game_skin.gd',
    'native/godot/ui/immersive08/club_histoire.gd', 'native/godot/ui/immersive08/club_socle.gd',
    'native/godot/ui/immersive08/office.gd',
  ].includes(fichier) && /\bsource ==|\bphoto_kind\b|^\s*["']pack["'],/u.test(ligne);
}

function* litterauxInterdits(source, fichier = '') {
  for (const { texte, position } of litterauxRecolles(source)) {
    const normalise = normaliser(texte);
    const ancienInterdit = identitesInterdites(normalise) ?? (packInterdit(texte, normalise) ? texte : null);
    const interdit = ancienInterdit ?? vocabulaireInterdit(texte, normalise);
    if (interdit && (ancienInterdit || !identifiantTechnique(texte, source, position, fichier))) {
      yield { interdit, position };
    }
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
  'Identités et packs',
  'Packs',
  'PACK',
  'Pack actif',
  'Pack installé',
  'Autres packs installés',
  'Choisir sa réalité',
  'Importer une autre réalité',
  '01  Réalité',
  'Identités actives',
  'Identités',
  'Choisis les identités puis ton club.',
  'Plusieurs identités de joueurs',
  ...textesPacksNeutres,
  'Le fichier personnalisé associé à cette carrière est introuvable.',
  'Le fichier personnalisé de cette sauvegarde n’a pas été retrouvé.',
  'Impossible de charger le fichier personnalisé.',
];
assert.deepEqual(regressions.filter(texte => !formulationInterdite(texte)), [], 'alertes et liens de packs à refuser');

const regressionsConcatenees = [
  'bouton.tooltip_text = "Le pack " + "est introuvable."',
  "bouton.tooltip_text = ('Ce pa' +\n\t'ck est ' + 'manquant.')",
  'bouton.tooltip_text = "Sauvegarde : " + "pack actif."',
  'bouton.tooltip_text = "Le pack devient disponible pour tes prochaines carrières." + " Il est introuvable."',
  'label.text = "Identités et " + "packs"',
  'label.text = "Choisir sa réa" + "lité"',
  'label.text = "PA\\u0043K"',
];
assert.deepEqual(regressionsConcatenees.filter(source => [...litterauxInterdits(source)].length === 0), [], 'littéraux recollés à refuser');

for (const texte of [
  'Personnalisation', 'Jeu de base', 'Choisir le jeu de base', 'Importer un fichier',
  'Fichier personnalisé', 'Fichier refusé : archive illisible.', '01  Fichier',
  'Le fichier devient disponible pour tes prochaines carrières.',
  'Identité du club', 'Le réalisme de la simulation', 'Packs/',
  'Placer pack.json à la racine du ZIP. Format cd-identity-pack-v2.',
  phraseCreditsImport, ...textesFichiersNeutres,
]) {
  assert.equal(formulationInterdite(texte), null, `le garde-fou doit accepter ${texte}`);
}
assert.deepEqual([...litterauxInterdits('afficher("Fichier personnalisé", "Sauvegarde introuvable.")')], [], 'deux textes distincts restent indépendants');
assert.deepEqual([...litterauxInterdits('"Le fichier personnalisé devient disponible " + "pour tes prochaines carrières."')], [], 'un texte recollé suit la même règle');
for (const [source, fichier] of [
  ['app._navigate("Packs")', 'native/godot/pack_manager.gd'],
  ['model.get("packs")', 'native/godot/pack_manager.gd'],
  ['"route": "Packs"', 'native/godot/guide/dialogues.json'],
  ['\t"packs": ["Packs","À chacun son carnet"]', 'native/godot/guide/guide_content.gd'],
  ['"id": "packs"', 'native/godot/guide/dialogues.json'],
  ['"title": "Personnalisation"', 'native/godot/guide/dialogues.json'],
  ['"schema": "cd-identity-pack-v4"', 'native/engine/media-packs.cjs'],
  ['require("./media-packs.cjs")', 'native/engine/worker.cjs'],
  ['app.send("pack_inspect")', 'native/godot/pack_manager.gd'],
  ['modding = app / "Packs"', 'scripts/build-godot-prototype.py'],
]) {
  assert.deepEqual([...litterauxInterdits(source, fichier)], [], `l'identifiant technique est accepté dans ${source}`);
}
for (const [source, fichier] of [
  ['button.text = "Packs"', 'native/godot/pack_manager.gd'],
  ['if app.route == "Bureau": button.text = "Packs"', 'native/godot/pack_manager.gd'],
  ['"title": "Packs"', 'native/godot/guide/dialogues.json'],
  ['mesh.tooltip_text = "pack"', 'native/godot/match_view.gd'],
]) {
  assert.ok([...litterauxInterdits(source, fichier)].length, `le libellé visible est refusé dans ${source}`);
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
  ...fichiers('dist'),
  'scripts/build-godot-prototype.py', 'ci/build-macos.py', 'offline/LIRE-MOI.txt', 'docs/scenario-visual-credits.md',
];
const provenance = new Set([
  'native/godot/art/immersive08/PROVENANCE.txt',
  'native/godot/art/pacific/badges/CREDITS.md',
  'native/godot/ui/contextual/rooms/CREDITS.md',
  'native/godot/ui/contextual/rooms/assets/athlete/QUATERNIUS-CC0.md',
  'native/godot/ui/contextual/rooms/assets/furniture/LICENSE.txt',
  'dist/match3d/assets/QUATERNIUS-CC0-v22.md',
  'dist/match3d/assets/joueurs/ATTRIBUTION-JOUEURS.md',
]);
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
    const normalise = normaliser(texte);
    let interdit = identitesInterdites(normalise);
    if (!parLitteral && !interdit) {
      if (packInterdit(texte, normalise)) interdit = texte;
      else if (!provenance.has(fichier)) interdit = vocabulaireInterdit(texte, normalise);
    }
    if (interdit) ecarts.add(`${fichier}:${index + 1} (${interdit})`);
    return ligne;
  });
  if (parLitteral) {
    const source = lignesIncluses.join('\n');
    for (const { interdit, position } of litterauxInterdits(source, fichier)) {
      const ligne = (source.slice(0, position).match(/\n/gu) ?? []).length + 1;
      ecarts.add(`${fichier}:${ligne} (${interdit.trim()})`);
    }
  }
}
assert.ok(fs.readFileSync(path.join(racine, credits), 'utf8').includes(JSON.stringify(phraseCredits)), 'les Crédits disent que le jeu de base est une création');
assert.ok(fs.readFileSync(path.join(racine, credits), 'utf8').includes(JSON.stringify(phraseCreditsImport)), 'les Crédits précisent la responsabilité du joueur pour les fichiers importés');
assert.deepEqual([...ecarts], [], 'formulations interdites dans les textes du jeu de base');
console.log(`Textes du jeu de base : ${new Set(sources).size} fichiers contrôlés PASS`);
