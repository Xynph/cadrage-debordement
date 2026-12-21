#!/usr/bin/env bash
# Créneau de nuit (schedule, une fois par nuit depuis le 21/12/2026, décision de Léo ; horaire avant) de tests.yml : que reste-t-il à lancer sur ce commit de main ? (20/12/2026)
# Depuis le 20/12/2026 (décision de Léo), le run `push` de chaque fusion tourne en mode rapide (suites courtes et
# modifiées) : il ne couvre plus la batterie JS, et le créneau la refait en entier. Seul un run workflow_dispatch
# (batterie complète, jamais en mode rapide) du même commit peut encore l'en dispenser.
# Sorties (GITHUB_OUTPUT) :
#   deja_vert=true  : batterie complète (JS + Godot) déjà verte sur ce commit (créneau précédent ou workflow_dispatch) : rien à lancer.
#   js_par_push=true + push_run=<id> : un run workflow_dispatch du même commit est en cours ou en file :
#                      les 19 lots JS sont sautés, le job « Contrôle du run push » en attend le verdict ; Godot tourne.
#   (rien)          : commit jamais testé en entier : tout tourne comme avant.
# Variables : GITHUB_REPOSITORY, GITHUB_SHA, GITHUB_OUTPUT ; gh authentifié. Toute erreur d'API = tout lancer (jamais sauter par défaut).
set -uo pipefail
sortie="${GITHUB_OUTPUT:-/dev/stdout}"
vert=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/tests.yml/runs?event=schedule&branch=main&status=success&per_page=1" --jq '.workflow_runs[0].head_sha // ""' 2>/dev/null || echo "")
if [[ -n "$vert" && "$vert" == "$GITHUB_SHA" ]]; then
  echo "deja_vert=true" >> "$sortie"; echo "main $GITHUB_SHA déjà vert (créneau horaire) : rien à relancer"; exit 0
fi
# id, événement, état, conclusion : runs workflow_dispatch du même commit (ni le créneau, ni le push en mode rapide).
lignes=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/tests.yml/runs?branch=main&head_sha=$GITHUB_SHA&per_page=50" \
  --jq '.workflow_runs[] | select(.event=="workflow_dispatch") | [.id,.event,.status,(.conclusion // "")] | @tsv' 2>/dev/null || echo "")
actif=""
while IFS=$'\t' read -r id evenement etat conclusion; do
  # Un run push ne compte jamais, même vert : il n'a fait que les suites courtes et modifiées.
  [[ -n "${id:-}" && "$evenement" == workflow_dispatch ]] || continue
  if [[ "$etat" == completed && "$conclusion" == success ]]; then
    echo "deja_vert=true" >> "$sortie"; echo "workflow_dispatch $id déjà vert sur $GITHUB_SHA (JS + Godot) : rien à relancer"; exit 0
  elif [[ "$etat" != completed ]]; then
    actif="$id"
  fi
done <<< "$lignes"
if [[ -n "$actif" ]]; then
  echo "js_par_push=true" >> "$sortie"; echo "push_run=$actif" >> "$sortie"
  echo "Run workflow_dispatch $actif du même commit en cours : lots JS sautés, Godot complet lancé."
else
  echo "Aucun run complet exploitable sur $GITHUB_SHA : batterie complète (19 lots JS + Godot)."
fi
