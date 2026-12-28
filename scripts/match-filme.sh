#!/usr/bin/env bash
# Match filmé sous Linux (runner en ligne : bash ci/en-ligne.sh --captures contacts) : même outil que
# scripts/match-filme.ps1, sous un écran virtuel, plusieurs graines en parallèle, sondes des contacts et planches
# de gestes. --attente figee : même graine, même film à chaque fois (avant/après comparables).
# Usage : CD_GODOT_EXECUTABLE=<godot> bash scripts/match-filme.sh <sortie> [graine...]
#   CD_FILM_DUREE (s de jeu, 1500) ; CD_FILM_CLUB (102) ; CD_FILM_NIVEAU (dynamique ; integral : tout le match en 3D) ;
#   CD_CONTACTS_PHASES (phases mesurées, toutes par défaut).
# Rend, par graine : contacts.json, godot.log, planches/*.png.
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="$(mkdir -p "${1:?Usage : match-filme.sh <sortie> [graine...]}" && cd "$1" && pwd)"; shift
graines=("$@"); [[ ${#graines[@]} -gt 0 ]] || graines=(11 7 2026 99)
godot="${CD_GODOT_EXECUTABLE:?CD_GODOT_EXECUTABLE requis}"
travail="$(mktemp -d)"; trap 'rm -r "$travail"' EXIT
un_film() {
  local g="$1" d="$travail/$1" out="$sortie/graine-$1"
  mkdir -p "$d/PrototypeGodot" "$d/film" "$out/planches"
  node "$root/tools/match-filme/preparer-carriere.cjs" "$d/carriere.json" --club "${CD_FILM_CLUB:-102}" --graine "$g" > "$out/godot.log" 2>&1 || return 1
  # CD_MATCH_3D=1 : la 3D est coupée dans le jeu livré (native/godot/match_3d.gd).
  # Un dossier utilisateur par film : quatre Godot qui créent ensemble le même cache de shaders rendaient des films noirs.
  mkdir -p "$d/donnees" "$d/cache"
  XDG_DATA_HOME="$d/donnees" XDG_CACHE_HOME="$d/cache" CD_MATCH_3D=1 CD_GODOT_DATA_DIR="$d/PrototypeGodot" CD_NODE_EXECUTABLE="$(command -v node)" CD_MESURE_CONTACTS=1 CD_FILM_PLANCHES="$out/planches" \
    "$godot" --path "$root/native/godot" --rendering-driver opengl3 --audio-driver Dummy --windowed --resolution 1280x720 \
    --fixed-fps 30 --disable-vsync --script "$root/tools/match-filme/match_filme.gd" -- --match-filme --sortie "$d/film" \
    --export "$d/carriere.json" --niveau "${CD_FILM_NIVEAU:-dynamique}" --cadence 60 --cadence-moments 30 --duree-max "${CD_FILM_DUREE:-1500}" --attente figee --rendu-rare --sans-planche \
    --fixed-fps 30 >> "$out/godot.log" 2>&1
  local code=$?
  cp "$d/film/contacts.json" "$out/" 2>/dev/null || code=1
  echo "graine $g : code $code"; grep -E "^MATCH_FILME_(CONTACTS|FIN)|SCRIPT ERROR|erreur" "$out/godot.log" | cut -c1-6000
  return $code
}
pids=(); for g in "${graines[@]}"; do un_film "$g" & pids+=($!); done
code=0; for p in "${pids[@]}"; do wait "$p" || code=1; done
exit $code
