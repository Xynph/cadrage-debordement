'use strict';
// Durée de la CI des PR face à l'objectif (docs/fusion-rapide.md, « Objectif de vitesse ») :
//   node scripts/mesure-ci-pr.cjs [nombre de runs, 100 par défaut]
// Lit par l'API GitHub (gh, REST) les derniers runs verts « Tests JavaScript » de PR ; code de sortie toujours 0 : une
// mesure, pas un contrôle bloquant.
const { execFileSync } = require('node:child_process');

const OBJECTIF_MIN = 20; // neuf PR sur dix
const DEPOT = process.env.GITHUB_REPOSITORY || 'Xynph/cadrage-debordement';

/** Rang au plus proche : le plus petit x tel qu'au moins q % des valeurs soient ≤ x. */
function centile(valeurs, q) {
  if (!valeurs.length) return null;
  const v = [...valeurs].sort((a, b) => a - b);
  return v[Math.max(0, Math.ceil(q / 100 * v.length) - 1)];
}

/** Minutes des runs, hors relances (leur durée ne mesure que la relance) et hors brouillons (CI légère, moins de 3 min). */
function minutes(runs) {
  return runs.filter(r => r.run_attempt === 1).map(r => (Date.parse(r.updated_at) - Date.parse(r.run_started_at)) / 60000).filter(m => m >= 3);
}

function lire(nombre) {
  const runs = [];
  for (let page = 1; runs.length < nombre && page <= 10; page++) {
    const lot = JSON.parse(execFileSync('gh', ['api', `repos/${DEPOT}/actions/workflows/tests.yml/runs?event=pull_request&status=success&per_page=100&page=${page}`],
      { encoding: 'utf8', maxBuffer: 64 * 1048576 })).workflow_runs;
    if (!lot.length) break;
    runs.push(...lot);
  }
  return runs.slice(0, nombre);
}

if (require.main === module) {
  const runs = lire(Number(process.argv[2]) || 100), m = minutes(runs), p90 = centile(m, 90);
  if (p90 === null) console.log('Aucun run de PR mesurable.');
  else {
    console.log(`CI des PR, ${m.length} runs verts du ${runs.at(-1).created_at.slice(0, 10)} au ${runs[0].created_at.slice(0, 10)} : médiane ${centile(m, 50).toFixed(0)} min, neuf sur dix sous ${p90.toFixed(0)} min.`);
    console.log(p90 <= OBJECTIF_MIN ? `Objectif tenu (${OBJECTIF_MIN} min).` : `Objectif manqué : ${OBJECTIF_MIN} min visées pour neuf PR sur dix.`);
  }
}

module.exports = { OBJECTIF_MIN, centile, minutes };
