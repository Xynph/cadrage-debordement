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
assert.equal(SHARD_COUNT,10);
assert.equal(SHARD_PARALLEL,3);
assert.equal(OFFICIAL_JOBS.length,SHARD_COUNT+2);
assert.ok(yaml.includes('    name: Suites ${{ matrix.shard }}/'+SHARD_COUNT+'\n'));
assert.ok(yaml.includes('        shard: ['+range(SHARD_COUNT)+']\n'));
assert.ok(yaml.includes('node ci/shard-tests.cjs "$SHARD" "$COVERAGE" '+SHARD_COUNT+' '));
assert.ok(yaml.includes('bash ci/run-shard-suites.sh "$RUNNER_TEMP/shard-suites.txt" "Shard $SHARD/'+SHARD_COUNT+' ($COVERAGE)" '+SHARD_PARALLEL+'\n'));
assert.ok(yaml.includes('### Shard $SHARD/'+SHARD_COUNT+' ($COVERAGE) : aucune suite attribuée'));
// Jobs Godot : SDK épinglé et vérifié, SDK obligatoire, bloquants via « Validation CI » (14/11).
const godot=yaml.split('\n  godot:\n')[1].split('\n  validation:\n')[0];
// Garde Godot (accord de Léo via le directeur, 01/12/2026) : trois jobs sur push de main, sept sinon (matrice selon l'événement).
assert.equal(GODOT_GARDE_COUNT,3);
assert.equal(GODOT_SHARD_COUNT,7);
assert.ok(godot.includes("    name: Godot ${{ matrix.shard }}/${{ github.event_name == 'push' && "+GODOT_GARDE_COUNT+" || "+GODOT_SHARD_COUNT+" }}\n"));
assert.ok(godot.includes("        shard: ${{ fromJSON(github.event_name == 'push' && '["+range(GODOT_GARDE_COUNT).replace(/, /g,', ')+"]' || '["+range(GODOT_SHARD_COUNT)+"]') }}\n"));
// La garde (3 jobs) va avec le push, la batterie complète (7 jobs) avec tout le reste : jamais l'inverse.
assert.match(godot,/if \[\[ "\$EVENT_NAME" == push \]\]; then\n(?:\s*#[^\n]*\n)?\s*COVERAGE_GODOT=godot-garde; TOTAL=3\n\s*else\n\s*COVERAGE_GODOT=godot; TOTAL=7\n\s*fi\n/,'garde sur push, batterie complète ailleurs');
assert.ok(godot.includes('COVERAGE_GODOT=godot-garde; TOTAL='+GODOT_GARDE_COUNT+'\n'));
assert.ok(godot.includes('COVERAGE_GODOT=godot; TOTAL='+GODOT_SHARD_COUNT+'\n'));
assert.ok(godot.includes('node ci/shard-tests.cjs "$SHARD" "$COVERAGE_GODOT" "$TOTAL" '));
assert.ok(godot.includes('"Godot $SHARD/$TOTAL"'));
// Le nom brut d'un job sauté reste reconnu comme informatif, comme « Godot i/3 » et « Godot i/7 ».
assert.equal(GODOT_JOB_SKIPPED,godot.split('\n').find(l=>l.startsWith('    name: Godot')).slice('    name: '.length));
for(const name of [GODOT_JOB_SKIPPED,'Godot 1/3','Godot 7/7'])assert.equal(isInformativeJob({name}),true,name);
assert.equal(isInformativeJob({name:'Godot 1/x'}),false);
// Bloquants partout (créneau horaire compris depuis le 19/11/2026).
assert.doesNotMatch(godot,/continue-on-error/);
assert.match(godot,/CD_RAPIDE: /);
// PR prête dont le diff touche des fichiers Godot, workflow_dispatch, créneau régulier ET push de main (garde, 18 suites,
// trois jobs) : accord de Léo via le directeur, 01/12/2026, qui renverse la décision écrite « jamais à chaque fusion »
// (essai de deux semaines ; alerte « GODOT ROUGE » dans main-rouge.yml, sans retour arrière automatique).
// Sur push le job ne dépend PAS du diff Godot (un run ne lit que before..sha, rafales de fusions, moteur natif).
assert.match(godot,/github\.event_name == 'workflow_dispatch' \|\| github\.event_name == 'schedule' \|\| github\.event_name == 'push' \|\| \(github\.event_name == 'pull_request' && needs\.classification\.outputs\.draft != 'true' && needs\.classification\.outputs\.godot == 'true'\)/);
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
  ['push','full','success','success',0,'false','success'],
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
  // Push de main (garde Godot, accord de Léo via le directeur, 01/12/2026) : obligatoire même sans fichier Godot dans le diff.
  ['push','full','success','success',1,'false','skipped','true'],
  ['push','full','success','success',1,'false','skipped','false'],
  ['push','full','success','success',1],
  ['push','full','success','success',1,'false','failure','false'],
  ['push','full','success','success',1,'false','failure','true'],
  ['push','full','success','success',1,'false','cancelled','false'],
  ['push','full','success','success',0,'false','success','true'],
  ['push','full','failure','success',1,'false','success','false'],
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
console.log('ci-report : contrat des jobs et '+verdicts+' verdicts natifs vérifiés');
