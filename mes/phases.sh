mkdir -p "$out/m"
git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD
M="s/const response=handler(request);mark('reste');/&try{phases.memo=JSON.parse(run('JSON.stringify(nativeSystems.memoStats())'));}catch{}/"; sed -i "$M" /tmp/avant/native/engine/worker.cjs
for k in 1 2; do
phase "avant $k" avant$k.log node mes/attente.cjs /tmp/avant neuf 46 "$out/m/avant$k.json"
phase "apres $k" apres$k.log node mes/attente.cjs . neuf 46 "$out/m/apres$k.json"
done
node mes/compare.cjs "$out"/m/avant[12].json -- "$out"/m/apres[12].json > "$out/compare.txt"
sed -i 's/	if RegleCourrier.active(): stops.courrier = true/	stops.courrier = true/; s/RegleCourrier.active() and RegleCourrier.compte(m) == 0 and RegleCourrier.decisions(m.model).is_empty()/true/' native/godot/main_moteur.gd
mkdir /tmp/apres; cp -r native/engine dist /tmp/apres/
moteur() { rm -rf native/engine dist; if [[ $1 == avant ]]; then cp -r /tmp/avant/native/engine native/engine; cp -r /tmp/avant/dist dist; else cp -r /tmp/apres/engine native/engine; cp -r /tmp/apres/dist dist; fi; }
for k in 1 2; do for v in avant apres; do moteur $v; phase "ecran $v $k" ecran-$v$k.log node mes/ecran.cjs . neuf 46 "$out/m/ecran-$v$k.json"; done; done
