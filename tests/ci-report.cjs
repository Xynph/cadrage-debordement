'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
// Fins de ligne ramenées à LF : une copie Windows (core.autocrlf) lit le workflow en CRLF.
const yaml=fs.readFileSync(path.resolve(__dirname,'../.github/workflows/tests.yml'),'utf8').replace(/\r\n/g,'\n');
assert.match(yaml,/name: Validation CI/);
assert.match(yaml,/needs: \[classification, shards, godot\]/);
assert.match(yaml,/Publier le verdict natif/);
assert.match(yaml,/GITHUB_STEP_SUMMARY/);
assert.match(yaml,/HEAD_SHA: \$\{\{ github\.event\.pull_request\.head\.sha \|\| github\.sha \}\}/);
assert.match(yaml,/EVENT_NAME: \$\{\{ github\.event_name \}\}/);
assert.match(yaml,/CLASSIFICATION: \$\{\{ needs\.classification\.result \}\}/);
assert.match(yaml,/SHARDS: \$\{\{ needs\.shards\.result \}\}/);
assert.match(yaml,/COVERAGE: \$\{\{ needs\.classification\.outputs\.coverage \}\}/);
// Verdict toujours publié, sauf créneau horaire déjà vert sur ce commit (19/11/2026 : batterie complète horaire).
assert.match(yaml,/if: \$\{\{ always\(\) && needs\.classification\.outputs\.deja_vert != 'true' \}\}/);
assert.match(yaml,/schedule:full:success/);
// Mode rapide des PR prêtes (suites courtes et modifiées), forcé en batterie complète par l'étiquette ou une PR du train.
assert.match(yaml,/rapide: \$\{\{ steps\.draft\.outputs\.rapide == 'true' \}\}/);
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
const {SHARD_COUNT,SHARD_PARALLEL,GODOT_SHARD_COUNT,GODOT_GARDE_COUNT,OFFICIAL_JOBS,isInformativeJob,GODOT_JOB_SKIPPED}=require('../ci/ci-jobs.cjs');
const range=n=>Array.from({length:n},(_,i)=>i+1).join(', ');
assert.equal(SHARD_COUNT,17);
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
assert.ok(godot.includes('    name: Godot ${{ matrix.shard }}/'+GODOT_SHARD_COUNT+'\n'));
assert.ok(godot.includes('        shard: ['+range(GODOT_SHARD_COUNT)+']\n'));
assert.ok(godot.includes('node ci/shard-tests.cjs "$SHARD" godot '+GODOT_SHARD_COUNT+' '));
assert.ok(godot.includes('"Godot $SHARD/'+GODOT_SHARD_COUNT+'"'));
assert.doesNotMatch(godot,/godot-garde "|COVERAGE_GODOT|github\.event_name == 'push'/,'aucune garde sur push dans tests.yml');
// Le nom brut d'un job sauté reste reconnu comme informatif, comme « Godot i/3 », « Godot i/7 » et la forme brute des
// runs joués avec le tests.yml de #1451 (PR encore ouvertes).
assert.equal(GODOT_JOB_SKIPPED,godot.split('\n').find(l=>l.startsWith('    name: Godot')).slice('    name: '.length));
const brut1451="Godot ${{ matrix.shard }}/${{ github.event_name == 'push' && 3 || 7 }}";
for(const name of [GODOT_JOB_SKIPPED,brut1451,'Godot 1/3','Godot 7/7'])assert.equal(isInformativeJob({name}),true,name);
assert.equal(isInformativeJob({name:'Godot 1/x'}),false);
// Bloquants partout (créneau horaire compris depuis le 19/11/2026).
assert.doesNotMatch(godot,/continue-on-error/);
assert.match(godot,/CD_RAPIDE: /);
// PR prête dont le diff touche des fichiers Godot, workflow_dispatch et créneau régulier ; à chaque fusion, c'est le
// workflow « Garde Godot » qui tourne, pas ce job (accord de Léo via le directeur, 02/12/2026).
assert.match(godot,/github\.event_name == 'workflow_dispatch' \|\| github\.event_name == 'schedule' \|\| \(github\.event_name == 'pull_request' && needs\.classification\.outputs\.draft != 'true' && needs\.classification\.outputs\.godot == 'true'\)/);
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
assert.match(validation,/needs: \[classification, shards, godot\]/);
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
 for (const [event,coverage,shards,classification,expected,draft='false',godot='skipped',godotChanged='false'] of [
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
  ['pull_request','full','success','success',1,'true','success','true']
 ]) {
  verdicts++;
  fs.writeFileSync(summary,'');
  const result=spawnSync(process.env.CD_BASH_EXECUTABLE||'bash',['-c',script],{
   encoding:'utf8',env:{...process.env,DRAFT:draft,EVENT_NAME:event,COVERAGE:coverage,SHARDS:shards,GODOT:godot,GODOT_CHANGED:godotChanged,
    CLASSIFICATION:classification,HEAD_SHA:'pr-head',GITHUB_SHA:'merge-commit',
    GITHUB_REPOSITORY:'owner/repo',GITHUB_RUN_ID:'123',GITHUB_STEP_SUMMARY:summary.replaceAll('\\','/')}
  });
  assert.ifError(result.error);
  assert.equal(result.status,expected,result.stderr+' '+[event,coverage,shards,classification,godot,godotChanged]);
  assert.match(fs.readFileSync(summary,'utf8'),expected===0?/Verdict CI : SUCCÈS/:/Verdict CI : ÉCHEC/);
  if(draft==='true'&&coverage!=='documentation')assert.match(fs.readFileSync(summary,'utf8'),/Brouillon : batterie complète non lancée/);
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
console.log('ci-report : contrat des jobs, '+verdicts+' verdicts natifs et workflow Garde Godot vérifiés');
