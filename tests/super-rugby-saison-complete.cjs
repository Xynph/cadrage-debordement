'use strict';
// Une saison de Super Rugby va jusqu'au bout (relevé du 30/11/2026 : la carrière s'arrêtait en cours de saison sur
// « Super Rugby Pacific — score incompatible avec les actions », cause : un essai de pénalité accordé en Super Point).
// Carrière Monde complète (calendrier journalier, départ « premiers clubs », simulation rapide comme les sondes), matchs
// délégués ; deux clubs du Super Rugby (58, 62) et le club 55 de l'URC, dont la saison simule aussi les matchs du Super
// Rugby en arrière-plan, sur trois graines chacun. Le cas précis (essai de pénalité au Super Point, SRP et League One) est
// aussi couvert en quelques secondes par tests/japan-match.cjs.
// Test lourd (≈ 25 min par saison) : SRP_SAISON_COMPLETE=1 (créneau régulier, .github/workflows/career-resilience.yml) ;
// SRP_CLUBS=58,62 et SRP_GRAINES=4242,7 limitent la liste (un processus par club pour aller plus vite).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');

if (process.env.SRP_SAISON_COMPLETE !== '1') {
  console.log('Saison complète de Super Rugby : créneau lourd seulement (SRP_SAISON_COMPLETE=1).');
  process.exit(0);
}
const CLUBS = (process.env.SRP_CLUBS || '58,62,55').split(',').map(Number);
const GRAINES = (process.env.SRP_GRAINES || '4242,7,99').split(',').map(Number);
let rouges = 0;

for (const club of CLUBS) for (const graine of GRAINES) {
  const nom = `club ${club}, graine ${graine}`;
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'srp-saison-'));
  const jeu = M.ouvrir({ dataDir, simulation: true, testVm: true, seed: graine });
  let semaine = null, match = 0;
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' }));
    const phase = () => jeu.bridge.vm.run('S.phase');
    for (let g = 0; g < 400 && phase() !== 'ended'; g++) {
      m = jeu.regler(m);
      if (phase() === 'ended') break;
      m = M.jusquAuMatch(jeu, m, 400);
      match++; semaine = m.meta.week;
      m = M.jouerLeMatch(jeu, m);
      m = M.jusquALaSemaineSuivante(jeu, m);
    }
    assert.equal(phase(), 'ended', nom + ' : la saison doit se terminer');
    console.log(`OK    ${nom} (${match} matchs)`);
  } catch (e) {
    // Fin de saison atteinte par le jeu de test lui-même (« saison close ») : la saison est allée au bout.
    if (/saison close/.test(String(e.message)) && jeu.bridge.vm.run('S.phase') === 'ended') { console.log(`OK    ${nom} (${match} matchs)`); }
    else { rouges++; console.log(`ROUGE ${nom} | match ${match} semaine ${semaine} | ${String(e.message).slice(0, 400)}`); }
  } finally {
    try { jeu.fermer(); } catch (e) { /* déjà fermé */ }
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
}
if (rouges) process.exit(1);
