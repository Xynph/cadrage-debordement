'use strict';
// Réduit le relevé de scripts/sonde-espoirs-potentiel.cjs : trajet (niveau, valeur, place) des jeunes du premier relevé, le club
// joué en entier, le reste du monde un joueur sur quatre ; suivis du centre et caisses des clubs à chaque début de saison.
//   node scripts/bilan-espoirs-potentiel.cjs <releve.json> <sortie.json>
const fs = require('node:fs');
const hash = t => { let h = 2166136261; for (const c of t) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return h >>> 0; };
function reduire(o) {
  const n = Object.keys(o.debuts).map(Number).sort((a, b) => a - b), cartes = n.map(k => new Map(o.debuts[k].joueurs.map(p => [p[0], p])));
  const trajets = [], vus = new Set();
  cartes.forEach((carte, i) => { for (const [id, p] of carte) {
    if (vus.has(id)) continue; vus.add(id);
    const moi = p[5] === o.club; if (p[1] > 24 || !moi && (i > 0 || p[4] < 72 || hash(id) % 4)) continue;
    // [saison d'entrée, âge, potentiel, club joué ?, [[niveau + expérience, valeur, place, club joué ?, potentiel] par saison]]
    trajets.push([n[i], p[1], p[4], moi ? 1 : 0, cartes.slice(i).map(m => { const q = m.get(id); return q ? [Math.round((q[2] + Math.min(.99, q[3])) * 10) / 10, q[7], q[6], q[5] === o.club ? 1 : 0, q[4]] : null; })]);
  } });
  return { graine: o.graine, club: o.club, lettres: o.lettres, trajets, saisons: n.map(k => { const d = o.debuts[k]; return { saison: k, caisses: d.clubs.map(c => c[1]), echelle: d.clubs.find(c => c[0] === o.club)?.[2], caisse: d.clubs.find(c => c[0] === o.club)?.[1], suivis: d.suivis, menaces: d.menaces }; }) };
}
module.exports = { reduire };
if (require.main === module) fs.writeFileSync(process.argv[3], JSON.stringify(reduire(JSON.parse(fs.readFileSync(process.argv[2], 'utf8')))));
