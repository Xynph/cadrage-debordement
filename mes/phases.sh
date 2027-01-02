mkdir -p "$out/m"
git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD
M='s/	if RegleCourrier.active(): stops.courrier = true/	stops.courrier = true/; s/RegleCourrier.active() and RegleCourrier.compte(m) == 0 and RegleCourrier.decisions(m.model).is_empty()/true/'
mkdir /tmp/apres; cp -r native/engine dist native/godot/main_moteur.gd /tmp/apres/; sed -i "$M" /tmp/apres/main_moteur.gd; cp /tmp/avant/native/godot/main_moteur.gd /tmp/main_avant.gd; sed -i "$M" /tmp/main_avant.gd
moteur() { rm -rf native/engine dist; if [[ $1 == avant ]]; then cp -r /tmp/avant/native/engine native/engine; cp -r /tmp/avant/dist dist; cp /tmp/main_avant.gd native/godot/main_moteur.gd; else cp -r /tmp/apres/engine native/engine; cp -r /tmp/apres/dist dist; cp /tmp/apres/main_moteur.gd native/godot/main_moteur.gd; fi; }
for e in s1-milieu s3-milieu s1-fin s3-fin; do n=20; [[ $e == *fin ]] && n=8
phase "export $e" exp-$e.log node mes/attente.cjs /tmp/avant etats/$e 0 "$out/m/x.json" --export /tmp/$e.json
for v in avant apres; do moteur $v; phase "ecran $e $v" ecran-$e-$v.log node mes/ecran.cjs . /tmp/$e.json $n "$out/m/ecran-$e-$v.json"; done; done
