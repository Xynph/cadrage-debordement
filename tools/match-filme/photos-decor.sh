#!/usr/bin/env bash
# Décor du match 3D dans le vrai match, avant (main) puis après (branche) : mêmes vues, même match.
# Usage, sous un affichage (xvfb) et projet importé : bash tools/match-filme/photos-decor.sh <avant|apres|joueurs> <dossier> [référence git]
#   avant   : décor de la référence (défaut FETCH_HEAD = main sur le runner en ligne), vues et mesures
#   apres   : décor de la branche, vues et mesures
#   joueurs : un peu plus de deux minutes de match 3D, distances des joueurs aux objets du bord de terrain
set -euo pipefail
cas="${1:?cas}"; mkdir -p "${2:?dossier}"; out="$(cd "$2" && pwd)"; ref="${3:-FETCH_HEAD}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"; cd "$root"
travail="$(mktemp -d)"; mkdir -p "$travail/PrototypeGodot"
carriere="${TMPDIR:-/tmp}/photos-decor-carriere.json"
fichiers=()
remettre() { [[ ${#fichiers[@]} -eq 0 ]] || git checkout -q HEAD -- "${fichiers[@]}"; rm -r "$travail"; }
trap remettre EXIT
export CD_MATCH_3D=1 CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1
[[ -s "$carriere" ]] || node tools/match-filme/preparer-carriere.cjs "$carriere"
if [[ $cas == avant ]]; then
  while IFS= read -r f; do
    if git cat-file -e "$ref:$f" 2>/dev/null; then fichiers+=("$f"); git show "$ref:$f" > "$f"; fi
  done < <(git diff --name-only "$ref" -- 'native/godot/match_*.gd')
  echo "Décor de référence : ${fichiers[*]:-aucune différence}"
fi
delai=20; duree=400; [[ $cas == joueurs ]] && { delai=9999; duree=140; }
CD_PHOTOS_DECOR=$delai CD_GODOT_DATA_DIR="$travail/PrototypeGodot" CD_NODE_EXECUTABLE="$(command -v node)" \
  "$CD_GODOT_EXECUTABLE" --path native/godot --rendering-driver opengl3 --audio-driver Dummy --windowed --resolution 1280x720 \
  --fixed-fps 30 --disable-vsync --script "$root/tools/match-filme/match_filme.gd" -- --match-filme --sortie "$out" --export "$carriere" \
  --camera tv --cadence 60 --cadence-moments 60 --duree-max "$duree" --niveau integral --taille 1280x720 --attente figee --sans-planche --fixed-fps 30
grep -q '"decor"' "$out/report.json"
[[ $cas == joueurs ]] || [[ $(find "$out" -name 'decor-*.png' | wc -l) -ge 30 ]]
