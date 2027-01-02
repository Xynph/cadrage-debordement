mkdir -p "$out/m"
git fetch -q --depth=1 origin claude/j02-continuer-mes2; git worktree add -q /tmp/avant FETCH_HEAD
CD_VERIFIER_PROJECTION=1 phase "verification sur main" verif-main.log node mes/attente.cjs /tmp/avant neuf 30 "$out/m/verif-main.json" &
v=$!
sed -i 's/	if RegleCourrier.active(): stops.courrier = true/	stops.courrier = true/; s/RegleCourrier.active() and RegleCourrier.compte(m) == 0 and RegleCourrier.decisions(m.model).is_empty()/true/' native/godot/main_moteur.gd
phase "ecran s1 neuf" ecran.log node mes/ecran.cjs . neuf 45 "$out/m/ecran.json"
wait $v
grep "^MES" "$out/ecran.log"; tail -30 "$out/verif-main.log"
