'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');

// Vérifie le câblage de la navigation quand le SDK Godot ne peut pas être lancé.
function fonction(fichier, nom) {
  const source = fs.readFileSync(path.join(__dirname, '../native/godot', fichier), 'utf8');
  const bloc = new RegExp(`^(?:static )?func ${nom}\\([^\\r\\n]+\\r?\\n(?:\\t[^\\r\\n]*\\r?\\n)+`, 'm').exec(source)?.[0];
  assert.ok(bloc, `${fichier} : fonction ${nom} présente`);
  return bloc.replace(/\r\n/g, '\n');
}

test('Gabi peut ramener à l’Accueil quand une sous-page masque le menu', () => {
  const guide = 'guide/coach_guide.gd';
  const afficher = fonction(guide, '_show_page');
  const ouvrir = fonction(guide, '_go');
  assert.match(afficher, /destination == route and not \(destination == "Accueil" and _accueil_sous_page\(\)\)/,
    'Le bouton compare sa destination à la page affichée, même quand la route reste Accueil');
  assert.match(afficher, /_navigate\.disabled = deja_affiche or \(destination not in \["Accueil", "Création", "Packs"\] and not app\._has_career\(\)\)/);
  assert.match(ouvrir, /if destination == "Accueil" and _accueil_sous_page\(\):\s+AccueilPages\.fermer\(app\)\s+else:\s+app\._navigate\(destination\)/,
    'Le bouton ferme la sous-page grâce au même retour que « ← Accueil »');
  assert.match(fonction(guide, '_accueil_sous_page'), /app\.route == "Accueil" and not AccueilPages\.courante\(app\)\.is_empty\(\)/);
});

test('Le menu Échap ouvre les paramètres de l’Accueil sur le premier onglet', () => {
  assert.match(fonction('main.gd', '_unhandled_key_input'), /elif _has_career\(\): pause_menu\(\)/);
  assert.match(fonction('main_dialogues.gd', 'pause_menu'), /"settings": m\.settings\(\)/);
  assert.match(fonction('main.gd', 'settings'), /\tif route == "Accueil":\s+.*accueil_pages\.gd"\)\.ouvrir\(self, "parametres"\)\s+elif _has_career\(\) and route not in \["Création", "Packs"\]: _navigate\("Réglages"\)\s+else: preferences_window\(\)/,
    'L’Accueil ouvre la sous-page commune et les autres écrans conservent leurs réglages');
  const ouvrir = fonction('ui/immersive08/accueil_pages.gd', 'ouvrir');
  assert.match(ouvrir, /identites: bool = false/);
  assert.match(ouvrir, /Preferences\.ONGLET_IDENTITES if identites else ""/,
    'L’ouverture de Paramètres efface le choix d’onglet précédent');
  assert.match(fonction('ui/preferences_dialog.gd', '_fill'), /var tabs := _tabs\(content\)\n\tvar comfort := _page\(tabs,\s*"Confort"\)/,
    'Confort est le premier onglet de la page commune');
});
