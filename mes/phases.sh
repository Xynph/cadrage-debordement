mkdir -p "$out/m"; git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD
export CD_VERIFIER_PROJECTION=1 CD_VERIFIER_MEMO=1
for e in s3-milieu s3-fin s1-fin; do n=40; [[ $e == *fin ]] && n=14; phase "verification $e" v-$e.log node mes/attente.cjs . etats/$e $n "$out/m/v-$e.json"; done
phase "main s3-fin" m-s3-fin.log node mes/attente.cjs /tmp/avant etats/s3-fin 14 "$out/m/m-s3-fin.json"
