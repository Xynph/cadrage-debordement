#!/usr/bin/env bash
# Télécharge les journaux des lots « Suites i/N » et « Godot i/10 » des dernières batteries complètes de main
# (workflow « Tests JavaScript », événements schedule et workflow_dispatch, runs terminés), pour ci/poids-planification.cjs.
# Usage : bash ci/poids-journaux.sh <dossier> [nombre-de-batteries, défaut 8]
# Fichiers écrits : js-<run>-<job>.log et godot-<run>-<job>.log, réduits aux lignes CD_CPU_PROFILE et PASS.
# Une batterie rouge compte aussi : seules les suites passées (ligne PASS) y sont mesurées.
# Requiert gh (GH_TOKEN) et GITHUB_REPOSITORY (sinon Xynph/cadrage-debordement).
set -euo pipefail
dir="${1:?Usage : bash ci/poids-journaux.sh <dossier> [nombre]}"
count="${2:-8}"
repo="${GITHUB_REPOSITORY:-Xynph/cadrage-debordement}"
mkdir -p "$dir"
mapfile -t runs < <(gh api "repos/$repo/actions/workflows/tests.yml/runs?branch=main&status=completed&per_page=100" \
  --jq '.workflow_runs[] | select(.event == "schedule" or .event == "workflow_dispatch") | select(.conclusion == "success" or .conclusion == "failure") | .id' |
  head -n "$count")
[[ ${#runs[@]} -gt 0 ]] || { echo "Aucune batterie complète terminée sur main." >&2; exit 1; }
for run in "${runs[@]}"; do
  gh api "repos/$repo/actions/runs/$run/jobs?per_page=100&filter=latest" \
    --jq '.jobs[] | select(.name | test("^(Suites|Godot) [0-9]+/")) | [.id, (if (.name | startswith("Godot")) then "godot" else "js" end)] | @tsv' |
  while IFS=$'\t' read -r job kind; do
    out="$dir/$kind-$run-$job.log"
    [[ -s "$out" ]] && continue
    # curl plutôt que gh api : gh refuse les journaux qui contiennent des séquences d'échappement (couleurs).
    curl -fsSL -H "Authorization: Bearer $GH_TOKEN" -H 'Accept: application/vnd.github+json' \
      "https://api.github.com/repos/$repo/actions/jobs/$job/logs" 2> /dev/null | sed 's/\x1b\[[0-9;]*m//g' |
      grep -E 'CD_CPU_PROFILE|PASS tests/' > "$out" || : # journal expiré ou sans mesure : fichier vide, ignoré
  done
  echo "Batterie $run : journaux téléchargés"
done
