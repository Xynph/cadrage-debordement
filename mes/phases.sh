mkdir -p "$out/m"
phase "profil s3" prof.log node mes/attente.cjs . etats/s3-milieu 30 "$out/m/prof.json" --prof /tmp/prof
node mes/profil.cjs /tmp/prof "$out/m/lundis.txt" 4800 1e9 handleMeasured .004; node mes/profil.cjs /tmp/prof "$out/m/ordinaires.txt" 0 2600 handleMeasured .006; node mes/profil.cjs /tmp/prof "$out/m/seances.txt" 2600 4800 handleMeasured .006
phase "profil s3 fin" prof2.log node mes/attente.cjs . etats/s3-fin 3 "$out/m/prof2.json" --prof /tmp/prof2
node mes/profil.cjs /tmp/prof2 "$out/m/saison.txt" 9000 1e9 handleMeasured .004
