'use strict';
// Écarts écrits en dur dans les écrans Godot (séparations de conteneurs, marges intérieures, constantes GAP, ECART, MARGE…), comparés à l'échelle de
// native/godot/ui/espacements.gd. Usage : node scripts/espacements.cjs [fichier.gd…]   (liste les valeurs hors échelle)
// Lu aussi par tests/espacements-echelle.cjs. Les positions dessinées à la main (Rect2, D.text) ne sont pas lisibles ainsi.
const fs = require('node:fs'), path = require('node:path');
const racine = path.resolve(__dirname, '..');
const jeu = path.join(racine, 'native/godot');

// Un : épaisseur d'un filet entre deux lignes. Au-delà de 32, une marge place un bloc dans la page : ce n'est plus un écart de l'échelle. Zéro et moins : lignes collées.
function echelle() {
  const texte = fs.readFileSync(path.join(jeu, 'ui/espacements.gd'), 'utf8');
  return [...texte.matchAll(/^const [A-Z]+ := ([\d.]+)/gm)].map(m => Number(m[1])).sort((a, b) => a - b);
}
const CIBLE = /add_theme_constant_override\(\s*(?:"(?:[hv]_)?separation"|"margin_[a-z]*"(?:\s*\+\s*\w+)?)\s*,\s*|content_margin_(?:left|right|top|bottom)\s*=\s*|set_content_margin_all\(\s*|\b[CG]\.margin\(\s*|^const (?:\w+_)?(?:GAP|ECART|GOUTTIERE|MARGE|PAD|PADDING)(?:_[XY]|_LIGNES|_COLONNES|_AISE)?\s*(?::\s*\w+\s*)?:?=\s*/g;
// Création de carrière : ses écrans comptent en rem de 16 unités (creation_identite.gd `_ri`, `_r`).
const REM = 16;
// Une valeur : 8, 8.0, C.px(8), px(8.0), roundi(8.0 * k)…
const VALEUR = /^((?:[\w.]+\()*)(\d*\.?\d+)(?=\s*(?:\*\s*\w+\s*)?[)\s;,]|$)/;

function ecarts(texte) {
  const sortie = [];
  texte.split('\n').forEach((ligne, i) => {
    if (/^\s*#/.test(ligne)) return;
    for (const m of ligne.matchAll(CIBLE)) {
      const debut = m.index + m[0].length;
      const v = VALEUR.exec(ligne.slice(debut));
      if (!v) continue;
      const ajouter = (depart, enveloppe, brut) => sortie.push({ ligne: i + 1, colonne: depart + enveloppe.length, brut,
        valeur: Number(brut) * (/_ri?\($/.test(enveloppe) ? REM : 1), enveloppe, cible: m[0].trim() });
      ajouter(debut, v[1], v[2]);
      // « 8 if serre else 18 » : les deux valeurs comptent.
      const autre = /^[^;#]*?\bif\b[^;#]*?\belse\s+/.exec(ligne.slice(debut));
      const w = autre && VALEUR.exec(ligne.slice(debut + autre[0].length));
      if (w) ajouter(debut + autre[0].length, w[1], w[2]);
    }
  });
  return sortie;
}
function horsEchelle(texte, valeurs = echelle()) {
  const max = valeurs[valeurs.length - 1];
  return ecarts(texte).filter(e => e.valeur > 1 && e.valeur <= max && !valeurs.includes(e.valeur));
}
// Écrans et coque ; le match en 3D (match_*.gd à la racine) compte en mètres.
function fichiers(dossier = jeu) {
  return fs.readdirSync(dossier, { withFileTypes: true }).flatMap(e => {
    const f = path.join(dossier, e.name);
    if (e.isDirectory()) return e.name.startsWith('.') ? [] : fichiers(f);
    return e.name.endsWith('.gd') && !(dossier === jeu && e.name.startsWith('match_') && e.name !== 'match_action_review.gd') ? [path.relative(jeu, f).split(path.sep).join('/')] : [];
  }).sort();
}
module.exports = { echelle, ecarts, horsEchelle, fichiers, jeu };

if (require.main === module) {
  const choix = process.argv.slice(2).map(f => path.relative(jeu, path.resolve(f)).split(path.sep).join('/'));
  let total = 0;
  for (const f of choix.length ? choix : fichiers()) {
    const texte = fs.readFileSync(path.join(jeu, f), 'utf8');
    for (const e of horsEchelle(texte)) { total++; console.log(`${f}:${e.ligne} : ${e.brut} (${e.cible}${e.enveloppe})`); }
  }
  console.log(`${total} écart(s) hors échelle`);
}
