mkdir -p "$out/m"
git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD
for e in s1-milieu s1-fin s3-milieu s3-fin; do n=22; [[ $e == *fin ]] && n=12
for k in 1 2; do
phase "avant $e $k" av-$e$k.log node mes/attente.cjs /tmp/avant etats/$e $n "$out/m/avant-$e$k.json" --export /tmp/$e.json
phase "apres $e $k" ap-$e$k.log node mes/attente.cjs . etats/$e $n "$out/m/apres-$e$k.json"
done
node mes/compare.cjs "$out"/m/avant-$e[12].json -- "$out"/m/apres-$e[12].json > "$out/compare-$e.txt" 2>&1
done
grep -h "BILAN\|empreintes\|DIFF" "$out"/compare-*.txt
