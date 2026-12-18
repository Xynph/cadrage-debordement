#!/usr/bin/env bash
# Jetable : capture de vrais écrans via tools/ecrans-filmes/visite.gd.
# Usage : capture.sh <export.json> <dossier-sortie> <ecrans> [variantes] [fichier-certitudes]
W=.
GODOT="${GODOT:?chemin du SDK Godot 4.7.2}"
export_json="$1"; sortie="$2"; ecrans="$3"; variantes="${4:-}"; cert="${5:-}"
mkdir -p "$sortie" "$sortie/profil"
cd .
CD_GODOT_DATA_DIR="$sortie/profil" CD_NODE_EXECUTABLE="$(which node)" CD_MAQUETTE="$variantes" CD_MAQUETTE_CERT="$cert" \
  timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path native/godot --rendering-driver opengl3 --audio-driver Dummy --windowed --resolution 1280x720 \
  --log-file "$sortie/godot.log" --script ./tools/ecrans-filmes/visite.gd -- --ecrans-filmes --sortie "$sortie" --export "$export_json" \
  --tailles 1280x720 --ecrans "$ecrans" --sans-planche --sans-direct > "$sortie/run.log" 2>&1
echo "fin code $?"
tail -5 "$sortie/run.log" | cut -c1-300
ls "$sortie"
