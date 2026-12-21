#!/usr/bin/env bash
# Batterie complète (une fois par nuit depuis le 21/12/2026, chaque heure avant) rouge sur main (voir .github/workflows/main-rouge.yml).
# Variables : GH_TOKEN, GITHUB_REPOSITORY, RUN_ID, ATTEMPT, SHA, EVENT (schedule par défaut, ou push), ESSAI (true = rien n'est écrit).
set -uo pipefail
REPO="${GITHUB_REPOSITORY:?}"
ESSAI="${ESSAI:-false}"
TABLEAU=591
RUN_URL="https://github.com/$REPO/actions/runs/$RUN_ID"
log() { echo "[main-rouge] $*"; }

# EVENT=push : run rouge du workflow « Garde Godot » (godot-garde.yml ; accord de Léo via le directeur, 02/12/2026), le
# seul push que main-rouge.yml transmet. Seuls ses jobs « Godot i/3 » sont traités ; un autre job rouge n'est pas la garde.
# Première tentative : relance UNE fois les jobs en échec ; encore rouge : « GODOT ROUGE » sur #591. Jamais de retour arrière.
if [[ "${EVENT:-schedule}" == "push" ]]; then
  # Échec, annulation (coupure du job, runner perdu) et délai comptent.
  mapfile -t echecs < <(gh api "repos/$REPO/actions/runs/$RUN_ID/jobs?per_page=50" --jq '.jobs[] | select(.conclusion=="failure" or .conclusion=="cancelled" or .conclusion=="timed_out") | .name')
  godot=()
  for nom in "${echecs[@]}"; do
    if [[ "$nom" =~ ^Godot\ [1-9][0-9]*/[1-9][0-9]*$ ]]; then godot+=("$nom")
    else log "échec hors garde Godot ($nom) : rien à faire ici ($RUN_URL)"; exit 0
    fi
  done
  (( ${#godot[@]} > 0 )) || { log "aucun job Godot en échec : rien à faire ($RUN_URL)"; exit 0; }
  if (( ATTEMPT < 2 )); then
    log "garde Godot rouge : relance unique des jobs en échec (${godot[*]}) ($RUN_URL)"
    [[ "$ESSAI" == "true" ]] || gh run rerun "$RUN_ID" --repo "$REPO" --failed || gh run rerun "$RUN_ID" --repo "$REPO" || log "relance impossible"
    exit 0
  fi
  liste=$(printf '%s, ' "${godot[@]}"); liste="${liste%, }"
  # Pas de doublon : tant qu'un « GODOT ROUGE » de moins de 3 h est déjà posté sur #591, une rafale de fusions ne reposte pas.
  depuis=$(date -u -d '3 hours ago' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v-3H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || echo "")
  if [[ -n "$depuis" ]] && gh api "repos/$REPO/issues/$TABLEAU/comments?since=$depuis&per_page=100" --jq '.[].body' 2>/dev/null | grep -q '^GODOT ROUGE'; then
    log "GODOT ROUGE déjà signalé sur #$TABLEAU depuis moins de 3 h : pas de doublon ($RUN_URL)"
    exit 0
  fi
  sujet=$(gh api "repos/$REPO/commits/$SHA" --jq '.commit.message | split("\n")[0]' 2>/dev/null || echo "?")
  texte="GODOT ROUGE : $liste, run $RUN_URL
Commit \`${SHA:0:8}\` : $sujet. Garde Godot après relance (essai de deux semaines, jusqu'au 15/12) : pas de retour arrière automatique."
  log "$texte"
  [[ "$ESSAI" == "true" ]] || gh api "repos/$REPO/issues/$TABLEAU/comments" -f body="$texte" >/dev/null
  exit 0
fi

if (( ATTEMPT < 2 )); then
  log "première tentative rouge : relance des seuls jobs en échec ($RUN_URL)"
  [[ "$ESSAI" == "true" ]] || gh run rerun "$RUN_ID" --repo "$REPO" --failed || log "relance impossible"
  exit 0
fi

# Main avancé depuis : la batterie de la nuit suivante (ou un workflow_dispatch) tranchera (évite un retour arrière sur un état dépassé).
tete=$(gh api "repos/$REPO/git/ref/heads/main" --jq .object.sha)
# Dernière batterie de nuit verte sur main : point de départ des suspects.
vert=$(gh api "repos/$REPO/actions/workflows/tests.yml/runs?event=schedule&branch=main&status=success&per_page=1" \
  --jq '.workflow_runs[0].head_sha // ""')
noms=$(gh api "repos/$REPO/actions/runs/$RUN_ID/jobs?per_page=50" --jq '[.jobs[] | select(.conclusion=="failure") | .name] | join(", ")')
if gh run view "$RUN_ID" --repo "$REPO" --log-failed 2>/dev/null | grep -qE 'ETIMEDOUT|ECHEC \(124\)|exit code 124|timed out|dépass'; then
  cause="délai dépassé"
else
  cause="assertion rouge"
fi
prs=()
if [[ -n "$vert" ]]; then
  mapfile -t prs < <(gh api "repos/$REPO/compare/$vert...$SHA" --jq '.commits[].commit.message | split("\n")[0]' \
    | grep -oE '\(#[0-9]+\)$' | tr -d '()#' | sort -un)
fi
liste=$(printf '#%s, ' "${prs[@]}"); liste="${liste%, }"
texte="MAIN ROUGE après relance ($cause) : batterie de nuit $RUN_URL sur \`${SHA:0:8}\` (jobs : ${noms:-?}).
PR fusionnées depuis la dernière batterie de nuit verte (\`${vert:0:8}\`) : ${liste:-inconnues}.
Règle : corriger main avant toute autre fusion."

revert=""
if (( ${#prs[@]} == 1 )) && [[ "$tete" == "$SHA" ]]; then
  n="${prs[0]}"
  commit=$(gh api "repos/$REPO/compare/$vert...$SHA" --jq '.commits[] | select(.commit.message | split("\n")[0] | endswith("(#'"$n"')")) | .sha' | tail -1)
  if [[ -n "$commit" && "$ESSAI" != "true" ]]; then
    git config user.name "github-actions[bot]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
    branche="revert/pr-$n-${SHA:0:8}"
    git checkout -q -B "$branche" "$SHA"
    if git revert --no-edit "$commit" >/dev/null 2>&1 && git push -q -f origin "$branche"; then
      revert=$(gh api "repos/$REPO/pulls" -f title="Retour arrière de #$n (batterie de nuit rouge)" -f head="$branche" -f base=main \
        -f body="Batterie de nuit rouge après relance ($cause) : $RUN_URL. Seule PR fusionnée depuis la dernière batterie de nuit verte : #$n. Retour arrière automatique ; corriger #$n puis la reproposer." --jq .number) || revert=""
      [[ -n "$revert" ]] && { gh pr merge "$revert" --repo "$REPO" --auto --squash || log "fusion automatique non activée sur #$revert"; }
    else
      log "retour arrière de $commit impossible (conflit ?)"
    fi
  fi
fi
[[ -n "$revert" ]] && texte="$texte
Retour arrière automatique de #${prs[0]} : #$revert (fusion automatique dès que sa CI est verte)."
log "$texte"
[[ "$ESSAI" == "true" ]] || gh api "repos/$REPO/issues/$TABLEAU/comments" -f body="$texte" >/dev/null
exit 0
