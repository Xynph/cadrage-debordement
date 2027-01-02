git fetch -q --depth=1 origin claude/j02-continuer; git worktree add -q /tmp/avant FETCH_HEAD
export CD_REPRISES=0
n=$(basename "$PWD")
(for g in 7 4242; do for r in /tmp/avant "$PWD"; do node $r/scripts/carriere-chrono.cjs --graine $g --saisons 2 --sortie /tmp/$(basename $r)-$g.json > "$out/chrono-$(basename $r)-$g.log" 2>&1 & done; wait; done) &
c=$!
phase "ancien code : carrière bloquée" bloque.log node mes/bloque.cjs /tmp/avant jouer /tmp/etat
phase "ancien code : veille refusée (rouge attendu)" avant.log node mes/bloque.cjs /tmp/avant reprendre /tmp/etat
phase "nouveau code : reprise de la veille et du jour bloqué" apres.log node mes/bloque.cjs . reprendre /tmp/etat
wait $c
for g in 7 4242; do phase "identité graine $g" identite-$g.log node scripts/carriere-chrono.cjs --comparer /tmp/avant-$g.json /tmp/$n-$g.json; done
