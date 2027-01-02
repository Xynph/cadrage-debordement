mkdir -p "$out/m"
CD_DIFF_JOUR=1 phase "s1 jours" jours.log node mes/attente.cjs . neuf 20 "$out/m/diff.json"
CD_VERIFIER_PROJECTION=1 phase "s1 verification" verif.log node mes/attente.cjs . neuf 60 "$out/m/verif.json"
grep JOURS "$out/jours.log" | cut -c1-60000
