git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD; export CD_REPRISES=0; n=$(basename "$PWD")
for g in 7 4242; do for r in /tmp/avant "$PWD"; do node $r/scripts/carriere-chrono.cjs --graine $g --saisons 2 --sortie /tmp/$(basename $r)-$g.json > "$out/chrono-$(basename $r)-$g.log" 2>&1 & done; done; wait
for g in 7 4242; do phase "identité graine $g" identite-$g.log node scripts/carriere-chrono.cjs --comparer /tmp/avant-$g.json /tmp/$n-$g.json; cat "$out/identite-$g.log"; done
