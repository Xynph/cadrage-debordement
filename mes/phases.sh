mkdir -p "$out/m"
CD_DIFF_JOUR=1 phase "s1 neuf diff" diff.log node mes/attente.cjs . neuf 45 "$out/m/diff.json"
phase "s1 neuf profil" prof.log node mes/attente.cjs . neuf 45 "$out/m/prof.json" --prof /tmp/prof
node mes/profil.cjs /tmp/prof "$out/m/lents.txt" 4200; node mes/profil.cjs /tmp/prof "$out/m/ordinaires.txt" 0 4200
grep DIFF "$out/diff.log" | cut -c1-900; echo FIN-DIFF; head -400 "$out/m/lents.txt"
