'use strict';
// Push sur main : l'arbre fusionné vient-il d'être testé par la PR ? (décision de Léo, 21/12/2026)
// Le run `push` d'une fusion (mode rapide) refait souvent exactement l'arbre que le dernier run vert de la PR a testé,
// quand main n'a pas bougé entre ce run et la fusion. Les lots JS du push sont alors sautés ; « Validation CI » reprend
// le verdict du run de PR (affiché dans le résumé). Le créneau de nuit, la garde Godot et main-rouge sont inchangés.
//
// Saut seulement si TOUTES les preuves concordent :
//  1. le commit poussé a un seul parent P, égal à `before` (un seul commit poussé), et c'est le commit de fusion
//     (merge_commit_sha) d'une seule PR fusionnée ;
//  2. le dernier run « Tests JavaScript » pull_request de la tête finale H de la PR est conclu `success`, avec
//     « Validation CI » vert, en couverture complète (full : mêmes suites que le push, ou plus) ;
//  3. ce run a testé la fusion de test de base B et de tête H (annotation « Arbre testé » posée par sa classification,
//     ou, pour les runs plus anciens, la ligne « Merge H into B » d'actions/checkout) ; B == P ;
//  4. `git merge-tree --write-tree B H` == arbre du commit poussé (et == l'arbre noté par le run, s'il l'a noté).
// Toute erreur (API, git, H introuvable), PR introuvable, run non vert, base différente, arbre différent : run push
// normal, comme avant. Jamais sauter par défaut.
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');

const SHA = /^[0-9a-f]{40}$/;
const NOTE = 'Arbre testé';

// Annotation posée par la classification d'un run de PR (tests.yml) : base, tête, arbre de la fusion de test, couverture.
function lireNote(message) {
  const champs = Object.fromEntries(String(message || '').trim().split(/\s+/).map(c => c.split('=')).filter(c => c.length === 2));
  if (!SHA.test(champs.base || '') || !SHA.test(champs.tete || '') || !SHA.test(champs.arbre || '') || !champs.couverture) return null;
  return { base: champs.base, tete: champs.tete, arbre: champs.arbre, couverture: champs.couverture };
}
// Runs antérieurs à l'annotation : journal du job classification (actions/checkout, puis ci/test-coverage.cjs).
function lireJournal(texte) {
  const fusion = /HEAD is now at [0-9a-f]+ Merge ([0-9a-f]{40}) into ([0-9a-f]{40})\s*$/m.exec(texte);
  const couverture = /Couverture : ([a-z-]+) ·/.exec(texte);
  if (!fusion || !couverture) return null;
  return { base: fusion[2], tete: fusion[1], arbre: null, couverture: couverture[1] };
}

// gh(chemin, { texte }) : réponse JSON de l'API (texte brut si texte) ; git(...args) : sortie de git. Les deux lèvent en cas d'erreur.
function decider({ repo, sha, before, gh, git }) {
  const refus = raison => ({ sauter: false, raison });
  try {
    if (!SHA.test(sha || '') || !SHA.test(before || '')) return refus('commit ou before invalide');
    const parents = git('rev-list', '--parents', '-n', '1', sha).trim().split(' ');
    if (parents[0] !== sha || parents.length !== 2) return refus('le commit poussé n’a pas exactement un parent');
    const parent = parents[1];
    if (parent !== before) return refus('plusieurs commits poussés (before ' + before.slice(0, 8) + ' ≠ parent ' + parent.slice(0, 8) + ')');
    const prs = (gh('repos/' + repo + '/commits/' + sha + '/pulls') || [])
      .filter(pr => pr && pr.merged_at && pr.merge_commit_sha === sha);
    if (prs.length !== 1) return refus(prs.length ? 'plusieurs PR pour ce commit' : 'aucune PR fusionnée par ce commit');
    const pr = prs[0];
    const tete = pr.head?.sha;
    if (!SHA.test(tete || '')) return refus('tête de la PR #' + pr.number + ' illisible');
    const runs = (gh('repos/' + repo + '/actions/workflows/tests.yml/runs?event=pull_request&head_sha=' + tete + '&per_page=50')?.workflow_runs || [])
      .filter(run => run.event === 'pull_request' && run.head_sha === tete && run.status === 'completed' && run.conclusion === 'success')
      .sort((a, b) => b.id - a.id);
    if (!runs.length) return refus('aucun run de PR vert sur la tête ' + tete.slice(0, 8) + ' de #' + pr.number);
    const run = runs[0];
    const jobs = gh('repos/' + repo + '/actions/runs/' + run.id + '/jobs?per_page=100')?.jobs || [];
    const validation = jobs.filter(job => job.name === 'Validation CI');
    if (validation.length !== 1 || validation[0].conclusion !== 'success') return refus('« Validation CI » non vert dans le run ' + run.id);
    const classification = jobs.filter(job => job.name === 'classification');
    if (classification.length !== 1) return refus('job classification introuvable dans le run ' + run.id);
    const notes = (gh('repos/' + repo + '/check-runs/' + classification[0].id + '/annotations') || [])
      .filter(a => a.title === NOTE).map(a => lireNote(a.message));
    let teste;
    if (notes.length) {
      if (notes.length !== 1 || !notes[0]) return refus('annotation « ' + NOTE + ' » illisible dans le run ' + run.id);
      teste = notes[0];
    } else {
      teste = lireJournal(gh('repos/' + repo + '/actions/jobs/' + classification[0].id + '/logs', { texte: true }));
      if (!teste) return refus('base testée introuvable dans le run ' + run.id);
    }
    if (teste.tete !== tete) return refus('le run ' + run.id + ' n’a pas testé la tête finale de #' + pr.number);
    if (teste.couverture !== 'full') return refus('le run ' + run.id + ' était en couverture ' + teste.couverture + ' (pas full)');
    if (teste.base !== parent) return refus('main a bougé entre le run ' + run.id + ' (base ' + teste.base.slice(0, 8) + ') et la fusion (parent ' + parent.slice(0, 8) + ')');
    const arbre = git('rev-parse', sha + '^{tree}').trim();
    if (teste.arbre && teste.arbre !== arbre) return refus('arbre noté par le run ' + run.id + ' différent de l’arbre poussé');
    git('fetch', '--no-tags', '--quiet', 'origin', 'refs/pull/' + pr.number + '/head');
    if (git('rev-parse', 'FETCH_HEAD').trim() !== tete) return refus('tête de #' + pr.number + ' introuvable par git fetch');
    const fusion = git('merge-tree', '--write-tree', parent, tete).trim().split('\n')[0];
    if (!SHA.test(fusion) || fusion !== arbre) return refus('arbre de la fusion de test différent de l’arbre poussé');
    return { sauter: true, raison: 'arbre identique au run ' + run.id + ' de #' + pr.number, runPr: run.id, pr: pr.number };
  } catch (error) {
    return refus('erreur : ' + String(error.message || error).split('\n')[0]);
  }
}

if (require.main === module) {
  const { GITHUB_REPOSITORY, GITHUB_SHA, BEFORE, GITHUB_OUTPUT } = process.env;
  const gh = (chemin, { texte = false } = {}) => {
    // Journaux : gh refuse d'écrire les séquences d'échappement (couleurs) sans ce drapeau ; gh trop ancien = erreur = run normal.
    const sortie = execFileSync('gh', ['api', ...(texte ? ['--allow-escape-sequences'] : []), chemin], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 64 * 1024 * 1024 });
    return texte ? sortie : JSON.parse(sortie);
  };
  const git = (...args) => execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  // Jamais d'échec de l'étape : au pire, run push normal.
  try {
    const decision = decider({ repo: GITHUB_REPOSITORY, sha: GITHUB_SHA, before: BEFORE, gh, git });
    if (decision.sauter) {
      fs.appendFileSync(GITHUB_OUTPUT, 'push_deja_teste=true\nrun_pr=' + decision.runPr + '\npr=' + decision.pr + '\n');
      console.log('Push déjà testé : ' + decision.raison + ' ; lots JS sautés.');
    } else {
      console.log('Run push normal : ' + decision.raison + '.');
    }
  } catch (error) {
    console.log('Run push normal : ' + String(error.message || error).split('\n')[0] + '.');
  }
}

module.exports = { decider, lireNote, lireJournal, NOTE };
