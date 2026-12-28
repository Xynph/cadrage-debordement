#!/usr/bin/env bash
# Banc des contacts du match 3D (tools/match-filme/banc_contacts.gd), sans affichage : huit lots en parallèle.
# Usage : CD_GODOT_EXECUTABLE=<godot> bash scripts/banc-contacts.sh <sortie>      (en ligne : --captures banc-contacts)
# Rend <lot>.json (bilan de la sonde) et <lot>.log par lot.
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="$(mkdir -p "${1:?Usage : banc-contacts.sh <sortie>}" && cd "$1" && pwd)"
godot="${CD_GODOT_EXECUTABLE:?CD_GODOT_EXECUTABLE requis}"
lot() {
  "$godot" --headless --audio-driver Dummy --path "$root/native/godot" --script "$root/tools/match-filme/banc_contacts.gd" -- \
    --cas "$1" --graines "$2" --ips "${4:-30}" --sortie "$sortie/$3.json" > "$sortie/$3.log" 2>&1
}
pids=()
lot melee 1,2,3 melee-a & pids+=($!)
lot melee 4,5,6 melee-b & pids+=($!)
lot maul 0,1,2 maul-a & pids+=($!)
lot maul 3,4,5 maul-b & pids+=($!)
lot maul 6,7,8 maul-c & pids+=($!)
lot maul 9,10,11 maul-d & pids+=($!)
# Machine lente et écran rapide : la continuité des bras dépend du temps écoulé.
lot melee,maul 2 lent-15ips 15 & pids+=($!)
lot melee,maul 2 rapide-60ips 60 & pids+=($!)
code=0; for p in "${pids[@]}"; do wait "$p" || code=1; done
for f in "$sortie"/*.log; do echo "== $(basename "$f")"; grep -E '^BANC_CONTACTS|ERROR' "$f" | head -20; grep -q 'BANC_CONTACTS_FIN images=[1-9]' "$f" || code=1; ! grep -q 'SCRIPT ERROR' "$f" || code=1; done
exit $code
