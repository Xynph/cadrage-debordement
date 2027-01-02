mkdir -p "$out/m"
phase "s1 neuf" neuf.log node mes/attente.cjs . neuf 22 "$out/m/neuf.json"
phase "s1 neuf profil" neuf-prof.log node mes/attente.cjs . neuf 22 "$out/m/neuf-prof.json" --prof /tmp/prof
node mes/profil.cjs /tmp/prof "$out/m/neuf-profil.txt"
