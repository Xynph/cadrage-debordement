'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
// Fins de ligne ramenées à LF : une copie Windows (core.autocrlf) lit le workflow en CRLF.
const yaml=fs.readFileSync(path.resolve(__dirname,'../.github/workflows/tests.yml'),'utf8').replace(/\r\n/g,'\n');
assert.match(yaml,/name: Validation CI/);
assert.match(yaml,/needs: \[classification, shards, godot, controle-push\]/);
assert.match(yaml,/Publier le verdict natif/);
assert.match(yaml,/GITHUB_STEP_SUMMARY/);
assert.match(yaml,/HEAD_SHA: \$\{\{ github\.event\.pull_request\.head\.sha \|\| github\.sha \}\}/);
assert.match(yaml,/EVENT_NAME: \$\{\{ github\.event_name \}\}/);
assert.match(yaml,/CLASSIFICATION: \$\{\{ needs\.classification\.result \}\}/);
assert.match(yaml,/SHARDS: \$\{\{ needs\.shards\.result \}\}/);
assert.match(yaml,/COVERAGE: \$\{\{ needs\.classification\.outputs\.coverage \}\}/);
// Verdict toujours publié, sauf créneau de nuit déjà vert sur ce commit (19/11/2026 : batterie complète de nuit).
assert.match(yaml,/if: \$\{\{ always\(\) && needs\.classification\.outputs\.deja_vert != 'true' \}\}/);
assert.match(yaml,/schedule:full:success/);
// Batterie complète une fois par nuit (décision de Léo, 21/12/2026 ; chaque heure avant) : un seul créneau.
assert.match(yaml,/\n  schedule:\n    - cron: '41 23 \* \* \*'\n  workflow_dispatch:\n/);
// Mode rapide des PR prêtes (suites courtes et modifiées), forcé en batterie complète par l'étiquette ou une PR du train ;
// push de main en mode rapide aussi (20/12/2026), jamais workflow_dispatch ni le créneau de nuit.
assert.match(yaml,/rapide: \$\{\{ steps\.draft\.outputs\.rapide == 'true' \|\| github\.event_name == 'push' \}\}/);
assert.doesNotMatch(yaml,/rapide: [^\n]*(?:schedule|workflow_dispatch)/);
assert.match(yaml,/grep -qx 'batterie-complete'/);
assert.match(yaml,/"\$HEAD_REF" == train\/\*/);
// Débit : brouillons en CI légère, batterie complète au passage en prête, main jamais annulé en cours (le dernier commit fusionné reste le seul en attente).
assert.match(yaml,/types: \[opened, synchronize, reopened, ready_for_review\]/);
// État brouillon lu en direct (course push + passage en prête, #590).
assert.match(yaml,/draft: \$\{\{ steps\.draft\.outputs\.draft == 'true' \}\}/);
assert.match(yaml,/gh api "repos\/\$GITHUB_REPOSITORY\/pulls\/\$PR" --jq \.draft/);
assert.match(yaml,/pull-requests: read/);
assert.match(yaml,/DRAFT: \$\{\{ needs\.classification\.outputs\.draft \}\}/);
assert.match(yaml,/cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \|\| \(github\.event_name == 'push' && github\.ref != 'refs\/heads\/main'\) \}\}/);
const shardJob=yaml.split('\n  shards:\n')[1].split('\n  godot:\n')[0];
assert.match(shardJob,/needs\.classification\.outputs\.draft != 'true'/);
// Nombre de shards : une seule source (ci/ci-jobs.cjs) que la matrice doit refléter.
const {GODOT_SHARD_COUNT_COMPLET,GODOT_LOTS_EXPR,SHARD_COUNT,SHARD_PARALLEL,GODOT_SHARD_COUNT,GODOT_GARDE_COUNT,OFFICIAL_JOBS,isInformativeJob,GODOT_JOB_SKIPPED}=require('../ci/ci-jobs.cjs');
const range=n=>Array.from({length:n},(_,i)=>i+1).join(', ');
assert.equal(SHARD_COUNT,23);
assert.equal(SHARD_PARALLEL,3);
assert.equal(OFFICIAL_JOBS.length,SHARD_COUNT+2);
assert.ok(yaml.includes('    name: Suites ${{ matrix.shard }}/'+SHARD_COUNT+'\n'));
assert.ok(yaml.includes('        shard: ['+range(SHARD_COUNT)+']\n'));
assert.ok(yaml.includes('node ci/shard-tests.cjs "$SHARD" "$COVERAGE" '+SHARD_COUNT+' '));
assert.ok(yaml.includes('bash ci/run-shard-suites.sh "$RUNNER_TEMP/shard-suites.txt" "Shard $SHARD/'+SHARD_COUNT+' ($COVERAGE)" '+SHARD_PARALLEL+'\n'));
assert.ok(yaml.includes('### Shard $SHARD/'+SHARD_COUNT+' ($COVERAGE) : aucune suite attribuée'));
// Jobs Godot : SDK épinglé et vérifié, SDK obligatoire, bloquants via « Validation CI » (14/11).
const godot=yaml.split('\n  godot:\n')[1].split('\n  validation:\n')[0];
// Accord de Léo via le directeur, 02/12/2026 : la garde des push de main sort de tests.yml (workflow godot-garde.yml,
// contrôlé plus bas). Ici, retour au contrat d'avant #1451 pour push : les jobs Godot de ce workflow, jamais sur push.
assert.equal(GODOT_GARDE_COUNT,3);
assert.equal(GODOT_SHARD_COUNT,10);
// Batterie complète (nuit, workflow_dispatch) : 16 lots Godot ; PR : 10 (21/12/2026). Même expression partout.
assert.equal(GODOT_SHARD_COUNT_COMPLET,16);
assert.equal(GODOT_LOTS_EXPR,"${{ (github.event_name == 'schedule' || github.event_name == 'workflow_dispatch') && 16 || 10 }}");
assert.ok(godot.includes('    name: Godot ${{ matrix.shard }}/'+GODOT_LOTS_EXPR+'\n'));
assert.ok(godot.includes("        shard: ${{ fromJSON((github.event_name == 'schedule' || github.event_name == 'workflow_dispatch') && '["+range(GODOT_SHARD_COUNT_COMPLET)+"]' || '["+range(GODOT_SHARD_COUNT)+"]') }}\n"));
assert.ok(godot.includes('          LOTS: '+GODOT_LOTS_EXPR+'\n'));
assert.ok(godot.includes('node ci/shard-tests.cjs "$SHARD" godot "$LOTS" '));
assert.ok(godot.includes('"Godot $SHARD/$LOTS"'));
assert.doesNotMatch(godot,/Godot \$SHARD\/[0-9]|godot [0-9]+ >/,'aucun nombre de lots Godot écrit en dur dans le job');
assert.doesNotMatch(godot,/godot-garde "|COVERAGE_GODOT|github\.event_name == 'push'/,'aucune garde sur push dans tests.yml');
// Le nom brut d'un job sauté reste reconnu comme informatif, comme « Godot i/3 », « Godot i/7 » et la forme brute des
// runs joués avec le tests.yml de #1451 (PR encore ouvertes).
assert.equal(GODOT_JOB_SKIPPED,godot.split('\n').find(l=>l.startsWith('    name: Godot')).slice('    name: '.length));
const brut1451="Godot ${{ matrix.shard }}/${{ github.event_name == 'push' && 3 || 7 }}";
for(const name of [GODOT_JOB_SKIPPED,brut1451,'Godot 1/3','Godot 7/7'])assert.equal(isInformativeJob({name}),true,name);
assert.equal(isInformativeJob({name:'Godot 1/x'}),false);
// « Contrôle du run push » : listé sauté dans chaque run depuis #1938, son verdict passe par « Validation CI » (needs).
assert.ok(yaml.includes('    name: Contrôle du run push\n'),'nom du job de contrôle');
assert.equal(isInformativeJob({name:'Contrôle du run push'}),true);
assert.equal(isInformativeJob({name:'Validation CI'}),false);
// Bloquants partout (créneau de nuit compris depuis le 19/11/2026).
assert.doesNotMatch(godot,/continue-on-error/);
assert.match(godot,/CD_RAPIDE: /);
// PR prête dont le diff touche des fichiers Godot, workflow_dispatch et créneau régulier ; à chaque fusion, c'est le
// workflow « Garde Godot » qui tourne, pas ce job (accord de Léo via le directeur, 02/12/2026).
assert.match(godot,/github\.event_name == 'workflow_dispatch' \|\| github\.event_name == 'schedule' \|\| \(github\.event_name == 'pull_request' && needs\.classification\.outputs\.draft != 'true' && needs\.classification\.outputs\.godot == 'true'\)/);
// Une PR godot-ui garde ses jobs Godot obligatoires (décision de Léo, 21/12/2026).
assert.match(godot,/needs\.classification\.outputs\.coverage == 'full' \|\| needs\.classification\.outputs\.coverage == 'native-art' \|\| needs\.classification\.outputs\.coverage == 'godot-ui'\)/);
assert.match(yaml,/godot: \$\{\{ steps\.diff\.outputs\.godot \}\}/);
assert.match(shardJob,/needs\.classification\.outputs\.deja_vert != 'true'/);
assert.match(shardJob,/CD_RAPIDE_TESTS: \$\{\{ needs\.classification\.outputs\.tests_modifies \}\}/);
assert.match(godot,/GODOT_VERSION: 4\.7\.2-stable\n/);
assert.match(godot,/GODOT_SHA256: [0-9a-f]{64}\n/);
assert.match(godot,/sha256sum -c -/);
assert.match(godot,/https:\/\/github\.com\/godotengine\/godot-builds\/releases\/download\/\$GODOT_VERSION\/\$GODOT_ZIP/);
assert.match(godot,/actions\/cache@v4/);
assert.match(godot,/xvfb-run -a/);
assert.match(godot,/LIBGL_ALWAYS_SOFTWARE: '1'/);
assert.match(godot,/bash ci\/run-godot-suites\.sh/);
assert.match(godot,/CD_GODOT_EXECUTABLE=\$exe/);
assert.match(godot,/CD_GODOT_EXE=\$exe/);
// Les jobs Godot sont dans le verdict officiel : obligatoires (success) quand ils devaient tourner, un job sauté ne bloque pas.
const validation=yaml.split('\n  validation:\n')[1];
assert.match(validation,/needs: \[classification, shards, godot, controle-push\]/);
assert.match(validation,/GODOT: \$\{\{ needs\.godot\.result \}\}/);
assert.match(validation,/GODOT_CHANGED: \$\{\{ needs\.classification\.outputs\.godot \}\}/);
assert.match(validation,/\[\[ "\$GODOT" == "success" \]\] \|\| result='ÉCHEC'/);
assert.match(validation,/\[\[ "\$GODOT" == "success" \|\| "\$GODOT" == "skipped" \]\] \|\| result='ÉCHEC'/);
assert.doesNotMatch(yaml,/issues: write/);
assert.doesNotMatch(yaml,/github\.rest\.issues\.createComment/);
assert.doesNotMatch(yaml,/workflow_run:/);
const script=yaml.split('- name: Publier le verdict natif')[1].split('run: |')[1]
 .trimEnd().split(/\r?\n/).slice(1).map(line=>line.replace(/^          /,'')).join('\n');
let verdicts=0;
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'cd-ci-verdict-'));
try {
 const summary=path.join(dir,'summary.md');
 for (const [event,coverage,shards,classification,expected,draft='false',godot='skipped',godotChanged='false',jsParPush='false',controle='skipped',pushDejaTeste='false',runPr=''] of [
  ['pull_request','documentation','skipped','success',0],
  ['pull_request','web','success','success',0],
  ['pull_request','native-art','success','success',0],
  ['pull_request','full','success','success',0],
  ['push','full','success','success',0],
  ['workflow_dispatch','full','success','success',0,'false','success'],
  ['pull_request','documentation','success','success',1],
  ['pull_request','web','skipped','success',1],
  ['pull_request','full','failure','success',1],
  ['pull_request','full','cancelled','success',1],
  ['pull_request','full','success','failure',1],
  ['pull_request','','success','success',1],
  ['pull_request','unknown','success','success',1],
  ['push','documentation','skipped','success',1],
  ['workflow_dispatch','web','success','success',1],
  // Brouillon : jamais vert tant que la batterie complète n'a pas tourné.
  ['pull_request','full','skipped','success',1,'true'],
  ['pull_request','web','skipped','success',1,'true'],
  ['pull_request','full','success','success',1,'true'],
  ['pull_request','documentation','skipped','success',0,'true'],
  ['pull_request','full','success','success',0,''],
  // Suites Godot (14/11) : obligatoires (success) sur une PR qui touche des fichiers Godot et sur workflow_dispatch ;
  // job sauté sans fichier Godot : sans effet ; échec ou annulation : jamais vert.
  ['pull_request','full','success','success',0,'false','success','true'],
  ['pull_request','native-art','success','success',0,'false','success','true'],
  ['pull_request','full','success','success',1,'false','skipped','true'],
  ['pull_request','native-art','success','success',1,'false','skipped','true'],
  ['pull_request','full','success','success',1,'false','failure','true'],
  ['pull_request','full','success','success',1,'false','cancelled','true'],
  ['pull_request','full','success','success',0,'false','skipped','false'],
  ['pull_request','full','success','success',0,'false','success','false'],
  ['pull_request','full','success','success',1,'false','failure','false'],
  ['pull_request','full','success','success',1,'false','cancelled','false'],
  ['pull_request','documentation','skipped','success',0,'false','skipped','true'],
  ['pull_request','full','failure','success',1,'false','success','true'],
  // Push de main (accord de Léo via le directeur, 02/12/2026) : le job Godot y est sauté et ne bloque pas (la garde est
  // dans godot-garde.yml) ; un échec ou une annulation Godot ne serait toujours jamais vert.
  ['push','full','success','success',0,'false','skipped','true'],
  ['push','full','success','success',0,'false','skipped','false'],
  ['push','full','success','success',0,'false','success','false'],
  ['push','full','success','success',1,'false','failure','false'],
  ['push','full','success','success',1,'false','failure','true'],
  ['push','full','success','success',1,'false','cancelled','false'],
  ['push','full','failure','success',1,'false','skipped','false'],
  ['push','native-art','success','success',1,'false','skipped','false'],
  ['workflow_dispatch','full','success','success',1,'false','skipped'],
  ['workflow_dispatch','full','success','success',1,'false','failure'],
  ['workflow_dispatch','full','success','success',1,'false','cancelled'],
  ['pull_request','full','success','success',1,'true','success','true'],
  // Interface Godot seule (godot-ui, décision de Léo du 21/12/2026) : lots ciblés verts ET jobs Godot verts ; jamais sur un
  // autre événement.
  ['pull_request','godot-ui','success','success',0,'false','success','true'],
  ['pull_request','godot-ui','success','success',1,'false','skipped','true'],
  ['pull_request','godot-ui','success','success',1,'false','failure','true'],
  ['pull_request','godot-ui','skipped','success',1,'false','success','true'],
  ['pull_request','godot-ui','failure','success',1,'false','success','true'],
  ['pull_request','godot-ui','cancelled','success',1,'false','success','true'],
  ['pull_request','godot-ui','skipped','success',1,'true','skipped','true'],
  ['push','godot-ui','success','success',1,'false','skipped','false'],
  ['workflow_dispatch','godot-ui','success','success',1,'false','success'],
  ['schedule','godot-ui','success','success',1,'false','success'],
  // Créneau de nuit (20/12/2026) : lots JS sautés car le run push du même commit les couvre ; Godot complet obligatoire.
  // Vérifié seulement si le contrôle du run push est vert ; push rouge, annulé côté job ou contrôle absent : jamais vert.
  ['schedule','full','success','success',0,'false','success'],
  ['schedule','full','skipped','success',0,'false','success','false','true','success'],
  ['schedule','full','skipped','success',1,'false','success','false','true','failure'],
  ['schedule','full','skipped','success',1,'false','success','false','true','cancelled'],
  ['schedule','full','skipped','success',1,'false','success','false','true','skipped'],
  ['schedule','full','skipped','success',1,'false','failure','false','true','success'],
  ['schedule','full','skipped','success',1,'false','skipped','false','true','success'],
  ['schedule','full','skipped','success',1,'false','success','false','false','success'],
  ['schedule','full','skipped','failure',1,'false','success','false','true','success'],
  ['schedule','web','skipped','success',1,'false','success','false','true','success'],
  ['push','full','skipped','success',1,'false','skipped','false','true','success'],
  // Push de main déjà testé par la PR fusionnée (décision de Léo, 21/12/2026) : lots sautés acceptés seulement avec la
  // preuve (push_deja_teste) et l'identifiant du run de PR repris ; jamais sur un autre événement ou une autre couverture.
  ['push','full','skipped','success',0,'false','skipped','false','false','skipped','true','55'],
  ['push','full','skipped','success',1,'false','skipped','false','false','skipped','false','55'],
  ['push','full','skipped','success',1,'false','skipped','false','false','skipped','','55'],
  ['push','full','skipped','success',1,'false','skipped','false','false','skipped','true',''],
  ['push','full','skipped','success',1,'false','skipped','false','false','skipped','true','x;rm'],
  ['push','full','skipped','failure',1,'false','skipped','false','false','skipped','true','55'],
  ['push','full','failure','success',1,'false','skipped','false','false','skipped','true','55'],
  ['push','full','cancelled','success',1,'false','skipped','false','false','skipped','true','55'],
  ['push','full','skipped','success',1,'false','failure','false','false','skipped','true','55'],
  ['push','documentation','skipped','success',1,'false','skipped','false','false','skipped','true','55'],
  ['pull_request','full','skipped','success',1,'false','skipped','false','false','skipped','true','55'],
  ['schedule','full','skipped','success',1,'false','success','false','false','skipped','true','55'],
  ['workflow_dispatch','full','skipped','success',1,'false','success','false','false','skipped','true','55'],
  ['pull_request','full','skipped','success',1,'false','skipped','false','true','success']
 ]) {
  verdicts++;
  fs.writeFileSync(summary,'');
  const result=spawnSync(process.env.CD_BASH_EXECUTABLE||'bash',['-c',script],{
   encoding:'utf8',env:{...process.env,DRAFT:draft,EVENT_NAME:event,COVERAGE:coverage,SHARDS:shards,GODOT:godot,GODOT_CHANGED:godotChanged,JS_PAR_PUSH:jsParPush,CONTROLE_PUSH:controle,PUSH_DEJA_TESTE:pushDejaTeste,RUN_PR:runPr,
    CLASSIFICATION:classification,HEAD_SHA:'pr-head',GITHUB_SHA:'merge-commit',
    GITHUB_REPOSITORY:'owner/repo',GITHUB_RUN_ID:'123',GITHUB_STEP_SUMMARY:summary.replaceAll('\\','/')}
  });
  assert.ifError(result.error);
  assert.equal(result.status,expected,result.stderr+' '+[event,coverage,shards,classification,godot,godotChanged]);
  assert.match(fs.readFileSync(summary,'utf8'),expected===0?/Verdict CI : SUCCÈS/:/Verdict CI : ÉCHEC/);
  if(draft==='true'&&coverage!=='documentation')assert.match(fs.readFileSync(summary,'utf8'),/Brouillon : batterie complète non lancée/);
  // Le run de PR repris est affiché dans le résumé du push.
  if(event==='push'&&expected===0&&pushDejaTeste==='true')assert.match(fs.readFileSync(summary,'utf8'),/Arbre déjà testé par le run vert de la PR fusionnée : \[55\]\(https:\/\/github\.com\/owner\/repo\/actions\/runs\/55\)/);
 }
} finally {
 fs.rmSync(dir,{recursive:true,force:true});
}
// Workflow « Garde Godot » (accord de Léo via le directeur, 02/12/2026) : mêmes exigences que le job Godot qu'il
// remplace sur les push de main. Obligatoire à sa façon : aucun « if », « needs » ni « continue-on-error », donc le run
// n'est vert que si les trois jobs réussissent. L'identité des étapes avec tests.yml : tests/ci-godot-garde.cjs.
const garde=fs.readFileSync(path.resolve(__dirname,'../.github/workflows/godot-garde.yml'),'utf8').replace(/\r\n/g,'\n');
assert.match(garde,/^name: Garde Godot\n/);
// Déclencheurs exacts : push de main et lancement manuel, rien d'autre (aucun filtre de chemins).
assert.match(garde,/\non:\n  push:\n    branches: \[main\]\n  workflow_dispatch:\n\npermissions:\n  contents: read\n\n/);
// Son propre groupe, indépendant de la référence et du JS ; un run en cours n'est jamais annulé. La relance unique
// (run_attempt > 1) a un groupe à part : un push ne l'annule pas et elle n'évince pas le commit en attente.
assert.ok(garde.includes("\n  group: godot-garde-main${{ github.run_attempt > 1 && '-relance' || '' }}\n  cancel-in-progress: false\n\njobs:\n  godot:\n"),'groupe de la garde');
assert.match(garde,/\nconcurrency:\n(?:  #[^\n]*\n)*  group: godot-garde-main/);
assert.doesNotMatch(garde,/: write\b|workflow_run:|schedule:|paths(?:-ignore)?:|secrets\./);
assert.deepEqual(garde.split('\njobs:\n')[1].match(/^  [A-Za-z0-9_-]+:$/gm),['  godot:'],'un seul job, la matrice');
assert.doesNotMatch(garde,/continue-on-error/);
assert.doesNotMatch(garde,/^\s+(?:- )?(?:if|needs):/m,'job et étapes jamais sautés');
assert.ok(garde.includes('    name: Godot ${{ matrix.shard }}/'+GODOT_GARDE_COUNT+'\n'));
assert.ok(garde.includes('      fail-fast: false\n      matrix:\n        shard: ['+range(GODOT_GARDE_COUNT)+']\n'));
assert.match(garde,/\n    timeout-minutes: 100\n/);
assert.match(garde,/\n        timeout-minutes: 90\n/);
assert.match(garde,/GODOT_VERSION: 4\.7\.2-stable\n/);
assert.equal(garde.match(/GODOT_SHA256: [0-9a-f]{64}/)[0],godot.match(/GODOT_SHA256: [0-9a-f]{64}/)[0]);
assert.match(garde,/sha256sum -c -/);
assert.match(garde,/https:\/\/github\.com\/godotengine\/godot-builds\/releases\/download\/\$GODOT_VERSION\/\$GODOT_ZIP/);
assert.match(garde,/actions\/cache@v4/);
assert.match(garde,/persist-credentials: false/);
assert.match(garde,/xvfb-run -a/);
assert.match(garde,/LIBGL_ALWAYS_SOFTWARE: '1'/);
assert.match(garde,/GALLIUM_DRIVER: llvmpipe/);
assert.match(garde,/CD_GODOT_EXECUTABLE=\$exe/);
assert.match(garde,/CD_GODOT_EXE=\$exe/);
// Toujours la garde (jamais la batterie ni le mode rapide) ; un job sans suite est une erreur, pas un vert.
assert.ok(garde.includes('node ci/shard-tests.cjs "$SHARD" godot-garde '+GODOT_GARDE_COUNT+' > "$RUNNER_TEMP/godot-suites.txt"\n'));
assert.match(garde,/if \[\[ ! -s "\$RUNNER_TEMP\/godot-suites\.txt" \]\]; then echo "::error::[^"\n]*"; exit 1; fi\n/);
assert.doesNotMatch(garde,/CD_RAPIDE|exit 0/);
assert.ok(garde.includes('bash ci/run-godot-suites.sh "$RUNNER_TEMP/godot-suites.txt" "Godot $SHARD/'+GODOT_GARDE_COUNT+'"\n'));
// SDK obligatoire : posé par le lanceur commun, jamais une suite sautée comptée verte.
assert.match(fs.readFileSync(path.resolve(__dirname,'../ci/run-godot-suites.sh'),'utf8'),/^export CD_GODOT_REQUIRED=1$/m);
for(const i of range(GODOT_GARDE_COUNT).split(', '))assert.equal(isInformativeJob({name:'Godot '+i+'/'+GODOT_GARDE_COUNT}),true);
// Créneau de nuit : décision « que reste-t-il à lancer ? » (ci/batterie-deja-couverte.sh) avec un faux gh qui rend les runs
// du même commit, puis attente du verdict du run push (ci/attendre-run-push.sh). Avant : 2 batteries JS par fusion (push + créneau).
{
 const bin=fs.mkdtempSync(path.join(os.tmpdir(),'cd-ci-gh-'));
 try {
  const slash=value=>value.replaceAll('\\','/');
  fs.writeFileSync(path.join(bin,'gh'),'#!/usr/bin/env bash\nif [[ "$*" == *event=schedule* ]]; then [[ "${FAUX_ERREUR:-0}" == 0 ]] || exit 1; printf "%s" "${FAUX_SCHEDULE_VERT:-}"; exit "${FAUX_ERREUR:-0}"; fi\nif [[ "$*" == *head_sha=* ]]; then [[ "${FAUX_ERREUR:-0}" == 0 ]] || exit 1; printf "%b" "${FAUX_RUNS:-}"; exit "${FAUX_ERREUR:-0}"; fi\nf="$FAUX_ETATS_FICHIER"; l=$(head -n1 "$f"); tail -n +2 "$f" > "$f.n"; mv "$f.n" "$f"; printf "%s\\n" "$l"; exit 0\n',{mode:0o755});
  const bash=process.env.CD_BASH_EXECUTABLE||'bash';
  const decide=env=>{
   const sortie=path.join(bin,'sortie.txt');fs.writeFileSync(sortie,'');
   const r=spawnSync(bash,['ci/batterie-deja-couverte.sh'],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',
    env:{...process.env,PATH:slash(bin)+path.delimiter+process.env.PATH,GITHUB_REPOSITORY:'o/r',GITHUB_SHA:'abc',GITHUB_OUTPUT:slash(sortie),...env}});
   assert.ifError(r.error);assert.equal(r.status,0,r.stderr);
   return fs.readFileSync(sortie,'utf8').trim().split(/\r?\n/).filter(Boolean).sort().join(' ');
  };
  const ligne=(id,ev,etat,conclusion='')=>[id,ev,etat,conclusion].join('\t')+'\n';
  // Commit jamais testé en entier : tout tourne (batterie JS + Godot).
  assert.equal(decide({}),'');
  // Push en mode rapide (décision de Léo, 20/12/2026) : vert, en cours, en file, rouge ou relancé, il ne couvre jamais
  // la batterie JS : le créneau lance les 19 lots.
  assert.equal(decide({FAUX_RUNS:ligne(11,'push','completed','success')}),'');
  assert.equal(decide({FAUX_RUNS:ligne(12,'push','in_progress')}),'');
  assert.equal(decide({FAUX_RUNS:ligne(13,'push','queued')}),'');
  assert.equal(decide({FAUX_RUNS:ligne(14,'push','completed','failure')}),'');
  assert.equal(decide({FAUX_RUNS:ligne(15,'push','completed','cancelled')}),'');
  assert.equal(decide({FAUX_RUNS:ligne(16,'push','completed','failure')+ligne(17,'push','completed','success')}),'');
  // workflow_dispatch (batterie complète) en cours ou en file : lots JS sautés, le contrôle attend son verdict.
  assert.equal(decide({FAUX_RUNS:ligne(20,'workflow_dispatch','in_progress')}),'js_par_push=true push_run=20');
  assert.equal(decide({FAUX_RUNS:ligne(21,'push','completed','success')+ligne(22,'workflow_dispatch','queued')}),'js_par_push=true push_run=22');
  // Batterie complète déjà faite : créneau précédent ou workflow_dispatch vert (JS + Godot) : rien à lancer.
  assert.equal(decide({FAUX_SCHEDULE_VERT:'abc'}),'deja_vert=true');
  assert.equal(decide({FAUX_SCHEDULE_VERT:'autre'}),'');
  assert.equal(decide({FAUX_RUNS:ligne(18,'workflow_dispatch','completed','success')}),'deja_vert=true');
  assert.equal(decide({FAUX_RUNS:ligne(19,'workflow_dispatch','completed','failure')}),'');
  // API en erreur : jamais sauter par défaut.
  assert.equal(decide({FAUX_ERREUR:'1',FAUX_RUNS:ligne(11,'push','completed','success')}),'');
  // Attente du verdict du push.
  const attendre=etats=>{fs.writeFileSync(path.join(bin,'etats.txt'),etats.split(',').join('\n')+'\n');return spawnSync(bash,['ci/attendre-run-push.sh','11'],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',
   env:{...process.env,PATH:slash(bin)+path.delimiter+process.env.PATH,GITHUB_REPOSITORY:'o/r',ATTENTE_PAUSE:'0',ATTENTE_MAX:'5',FAUX_ETATS_FICHIER:slash(path.join(bin,'etats.txt'))}}).status;};
  assert.equal(attendre('in_progress -,in_progress -,completed success'),0);
  assert.equal(attendre('queued -,completed failure'),1);
  assert.equal(attendre('completed timed_out'),1);
  assert.equal(attendre('in_progress -,completed cancelled'),0);
  assert.equal(attendre('in_progress -,in_progress -,in_progress -,in_progress -,in_progress -,in_progress -'),1);
 } finally { fs.rmSync(bin,{recursive:true,force:true}); }
}
// Le créneau saute les 19 lots JS seulement avec un run workflow_dispatch du même commit ; Godot complet et le contrôle restent.
assert.match(yaml,/bash ci\/batterie-deja-couverte\.sh/);
assert.match(yaml,/needs\.classification\.outputs\.js_par_push != 'true' \}\}\n    strategy:/);
assert.match(yaml,/controle-push:[\s\S]*?bash ci\/attendre-run-push\.sh/);
console.log('ci-report : contrat des jobs, '+verdicts+' verdicts natifs et workflow Garde Godot vérifiés');
