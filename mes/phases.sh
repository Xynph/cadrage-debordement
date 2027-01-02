mkdir -p "$out/m"
git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD
for e in s1-milieu s3-milieu; do for mode in calme presse; do o=""; n=16; [[ $mode == presse ]] && { o="--presse 300"; n=16; }
for k in 1 2 3; do
phase "avant $e $mode $k" av-$e-$mode$k.log node mes/attente.cjs /tmp/avant etats/$e $n "$out/m/avant-$e-$mode$k.json" $o
phase "apres $e $mode $k" ap-$e-$mode$k.log node mes/attente.cjs . etats/$e $n "$out/m/apres-$e-$mode$k.json" $o
done
node mes/compare.cjs "$out"/m/avant-$e-$mode[123].json -- "$out"/m/apres-$e-$mode[123].json > "$out/compare-$e-$mode.txt" 2>&1
done; done
