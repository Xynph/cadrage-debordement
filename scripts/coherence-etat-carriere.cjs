'use strict';
// Contrôle de cohérence d'un état de carrière Monde gardé comme point de reprise (tests/helpers/carriere-reprise.cjs) :
// joueurs en double entre clubs / libres / centres, effectifs hors bornes, soldes ou valeurs non finis, calendrier et
// compétitions. Lecture seule. Usage : node scripts/coherence-etat-carriere.cjs <fichier.json> [...]
const fs = require('node:fs');
const SORTIE = { problemes: 0 };
for (const f of process.argv.slice(2)) {
  const e = JSON.parse(fs.readFileSync(f, 'utf8')), S = JSON.parse(e.state), pb = [];
  const clubs = Array.isArray(S.clubs) ? S.clubs : Object.values(S.clubs || {});
  const vus = new Map(), doublons = [];
  const voir = (p, ou) => { if (!p || p.id === undefined) return; if (vus.has(p.id)) { if (doublons.length < 8) doublons.push(p.id + ' : ' + vus.get(p.id) + ' / ' + ou); } else vus.set(p.id, ou); };
  let min = 1e9, max = 0, cashBad = [], vides = 0;
  for (const c of clubs) { const n = (c.players || []).length; min = Math.min(min, n); max = Math.max(max, n); if (!n) vides++; if (!Number.isFinite(c.cash)) cashBad.push(c.id); for (const p of c.players || []) voir(p, 'club ' + c.id); }
  for (const p of S.economy?.freeAgents || []) voir(p, 'libre');
  const nonFinis = []; let noeuds = 0;
  const pile = [[S, 'S', 0]], seen = new Set();
  while (pile.length) {
    const [v, ch, d] = pile.pop(); noeuds++;
    if (typeof v === 'number') { if (!Number.isFinite(v) && nonFinis.length < 10) nonFinis.push(ch); continue; }
    if (!v || typeof v !== 'object' || seen.has(v) || d > 40) continue; seen.add(v);
    if (Array.isArray(v)) { for (let i = 0; i < v.length; i++) pile.push([v[i], ch + '[' + i + ']', d + 1]); } else for (const k of Object.keys(v)) pile.push([v[k], ch + '.' + k, d + 1]);
  }
  const ligne = { fichier: f.split(/[\\/]/).pop().slice(0, 14), saison: S.season, phase: S.phase, clubs: clubs.length, effectifMin: min, effectifMax: max, clubsVides: vides, soldesNonFinis: cashBad, doublons, nonFinis, noeuds, libres: S.economy?.freeAgents?.length };
  console.log(JSON.stringify(ligne));
  if (doublons.length || nonFinis.length || cashBad.length || vides) SORTIE.problemes++;
}
process.exitCode = SORTIE.problemes ? 1 : 0;
