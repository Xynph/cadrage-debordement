mkdir -p "$out/m"
phase "profil" prof.log node mes/attente.cjs . neuf 46 "$out/m/prof.json" --prof /tmp/prof
node mes/profil.cjs /tmp/prof "$out/m/lundis.txt" 4000 1e9 advanceDay .004; node mes/profil.cjs /tmp/prof "$out/m/lundis-tout.txt" 4000; node mes/profil.cjs /tmp/prof "$out/m/ordinaires.txt" 0 2000
