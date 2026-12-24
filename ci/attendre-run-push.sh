#!/usr/bin/env bash
# Attend le verdict d'un run « Tests JavaScript » (push) de main pour le créneau de nuit qui n'a pas refait les lots JS.
# Vert : 0. Annulé (remplacé par un run plus récent qui teste ce commit avec les suivants) : 0 avec avis. Autre fin : 1.
set -uo pipefail
run="$1"
for _ in $(seq 1 "${ATTENTE_MAX:-180}"); do
  etat=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run" --jq '.status + " " + (.conclusion // "-")' 2>/dev/null || echo "reseau -")
  case "$etat" in
    "completed success") echo "Run push $run vert : lots JS du commit vérifiés."; exit 0 ;;
    "completed cancelled") echo "::notice::Run push $run annulé (remplacé par un run plus récent de main) : commit testé avec les suivants."; exit 0 ;;
    completed*) echo "::error::Run push $run : ${etat#completed }. Les lots JS de ce commit ne sont pas verts."; exit 1 ;;
  esac
  sleep "${ATTENTE_PAUSE:-60}"
done
echo "::error::Run push $run toujours en cours après l'attente maximale : verdict inconnu."; exit 1
