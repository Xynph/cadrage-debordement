mkdir -p "$out/m"
git fetch -q --depth=1 origin main; git worktree add -q /tmp/avant FETCH_HEAD; sed -i "s/const response=handler(request);mark('reste');/&try{phases.memo=JSON.parse(run('JSON.stringify(nativeSystems.memoStats())'));}catch{}/" /tmp/avant/native/engine/worker.cjs
CD_VERIFIER_PROJECTION=1 phase "verification" verif.log node mes/attente.cjs . neuf 60 "$out/m/verif.json"
for k in 1 2; do
phase "avant $k" avant$k.log node mes/attente.cjs /tmp/avant neuf 40 "$out/m/avant$k.json"
phase "apres $k" apres$k.log node mes/attente.cjs . neuf 40 "$out/m/apres$k.json"
done
node mes/compare.cjs "$out"/m/avant[12].json -- "$out"/m/apres[12].json
