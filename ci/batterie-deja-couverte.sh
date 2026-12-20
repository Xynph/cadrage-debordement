#!/usr/bin/env bash
# Créneau horaire (schedule) de tests.yml : que reste-t-il à lancer sur ce commit de main ? (20/12/2026)
# Chaque fusion lance déjà un run `push` (19 lots JS) sur le même commit ; le créneau horaire refaisait les 19 lots JS
# en double (~1 h 15 de runners, 17 des 22 créneaux de la semaine du 13/12). Le créneau garde ce que le push ne
# fait PAS : les 10 jobs Godot complets (le push n'a que la garde « Godot i/3 », workflow à part).
# Sorties (GITHUB_OUTPUT) :
#   deja_vert=true  : batterie complète (JS + Godot) déjà verte sur ce commit (créneau précédent ou workflow_dispatch) : rien à lancer.
#   js_par_push=true + push_run=<id> : un run push/workflow_dispatch complet du même commit est vert ou en cours/en file :
#                      les 19 lots JS sont sautés, le job « Contrôle du run push » en attend le verdict ; Godot tourne.
#   (rien)          : commit jamais testé en entier : tout tourne comme avant.
# Variables : GITHUB_REPOSITORY, GITHUB_SHA, GITHUB_OUTPUT ; gh authentifié. Toute erreur d'API = tout lancer (jamais sauter par défaut).
set -uo pipefail
sortie="${GITHUB_OUTPUT:-/dev/stdout}"
vert=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/tests.yml/runs?event=schedule&branch=main&status=success&per_page=1" --jq '.workflow_runs[0].head_sha // ""' 2>/dev/null || echo "")
if [[ -n "$vert" && "$vert" == "$GITHUB_SHA" ]]; then
  echo "deja_vert=true" >> "$sortie"; echo "main $GITHUB_SHA déjà vert (créneau horaire) : rien à relancer"; exit 0
fi
# id, événement, état, conclusion : runs push et workflow_dispatch du même commit (le créneau lui-même est exclu).
lignes=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/tests.yml/runs?branch=main&head_sha=$GITHUB_SHA&per_page=50" \
  --jq '.workflow_runs[] | select(.event=="push" or .event=="workflow_dispatch") | [.id,.event,.status,(.conclusion // "")] | @tsv' 2>/dev/null || echo "")
push_vert=""; push_actif=""
while IFS=$'\t' read -r id evenement etat conclusion; do
  [[ -n "${id:-}" ]] || continue
  if [[ "$etat" == completed && "$conclusion" == success ]]; then
    if [[ "$evenement" == workflow_dispatch ]]; then
      echo "deja_vert=true" >> "$sortie"; echo "workflow_dispatch $id déjà vert sur $GITHUB_SHA (JS + Godot) : rien à relancer"; exit 0
    fi
    push_vert="$id"
  elif [[ "$etat" != completed ]]; then
    push_actif="$id"
  fi
done <<< "$lignes"
choix="${push_vert:-$push_actif}"
if [[ -n "$choix" ]]; then
  echo "js_par_push=true" >> "$sortie"; echo "push_run=$choix" >> "$sortie"
  echo "Run push $choix du même commit ${push_vert:+vert}${push_vert:-en cours} : lots JS sautés, Godot complet lancé."
else
  echo "Aucun run push exploitable sur $GITHUB_SHA : batterie complète."
fi
