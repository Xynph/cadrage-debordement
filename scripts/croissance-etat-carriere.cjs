'use strict';
// Croissance de l'état d'une carrière Monde saison par saison, depuis les points de reprise d'une graine
// (tests/helpers/carriere-reprise.cjs) : taille de l'état S, de ses plus grosses sections et de leurs sous-parties.
// Usage : node scripts/croissance-etat-carriere.cjs <dossier-reprises> <graine> [nbSections=12] [sortie.json]
const fs = require('node:fs');
const path = require('node:path');
const [dossier, graine, nb = 12, sortie] = process.argv.slice(2);
if (!dossier || !graine) { console.error('Usage : <dossier-reprises> <graine> [nbSections] [sortie.json]'); process.exit(2); }
const sz = o => Buffer.byteLength(JSON.stringify(o ?? null));
const fichiers = fs.readdirSync(dossier).map(f => /^saison(\d+)-g(\d+)-.*\.json$/.exec(f)).filter(m => m && m[2] === String(graine)).sort((a, b) => a[1] - b[1]);
// Un même dossier peut garder des points d'anciennes versions du code : on garde le plus récent par saison.
const parSaison = new Map();
for (const m of fichiers) { const p = path.join(dossier, m[0]); if (!parSaison.has(m[1]) || fs.statSync(p).mtimeMs > fs.statSync(parSaison.get(m[1])).mtimeMs) parSaison.set(m[1], p); }
const res = [];
for (const [n, p] of [...parSaison].sort((a, b) => a[0] - b[0])) {
  const e = JSON.parse(fs.readFileSync(p, 'utf8')), S = JSON.parse(e.state);
  const sections = Object.fromEntries(Object.entries(S).map(([k, v]) => [k, sz(v)]));
  const fa = S.economy?.freeAgents;
  res.push({ saison: Number(n), profilMo: +(sz(S) / 1048576).toFixed(2), memosMo: +(Buffer.byteLength(e.memos || '') / 1048576).toFixed(2), sections, libres: Array.isArray(fa) ? fa.length : null, marche: Array.isArray(S.market) ? S.market.length : null });
}
const noms = [...new Set(res.flatMap(r => Object.entries(r.sections).sort((a, b) => b[1] - a[1]).slice(0, Number(nb)).map(([k]) => k)))];
console.log('saison  profilMo ' + noms.map(k => k.slice(0, 10).padStart(10)).join(' ') + '  libres marché');
for (const r of res) console.log(String(r.saison).padStart(6) + String(r.profilMo).padStart(10) + ' ' + noms.map(k => String(Math.round((r.sections[k] || 0) / 1024)).padStart(10)).join(' ') + String(r.libres).padStart(8) + String(r.marche).padStart(7));
if (sortie) fs.writeFileSync(sortie, JSON.stringify(res, null, 1));
