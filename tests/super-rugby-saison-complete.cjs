'use strict';
// Une saison de Super Rugby Pacific va jusqu'au bout : carrière Monde avec un club du Super Rugby (58 à 67),
// saison jouée à vitesse maximale (matchs délégués) ; aucune erreur de cohérence ne doit l'arrêter.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrirSaison } = require('./helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const CLUBS = (process.env.SRP_CLUBS || '58,62,66').split(',').map(Number);
const GRAINES = (process.env.SRP_GRAINES || '4242,7,99').split(',').map(Number);
let rouge = 0;

for (const club of CLUBS) for (const graine of GRAINES) {
  const nom = `club ${club}, graine ${graine}`;
  // Dossier de données propre à ce test (hors du motif rl27-*, que les ménages d'autres conversations balaient).
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'srp-saison-'));
  const { jeu, model } = ouvrirSaison({ graine, saison: 1, carriere: { club }, options: { dataDir } });
  const run = src => jeu.bridge.vm.run(src);
  assert.ok(run('S.worldMode.leagues.srp.members').includes(club), nom + ' : le club doit jouer le Super Rugby');
  let m = model, semaine = null, match = null;
  try {
    for (let g = 0; g < 200 && run('S.phase') !== 'ended'; g++) {
      m = jeu.regler(m);
      if (run('S.phase') === 'ended') break;
      semaine = run('S.round'); match = JSON.stringify(m.next ?? null).slice(0, 120);
      m = m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round'));
    }
    assert.equal(run('S.phase'), 'ended', nom + ' : la saison doit se terminer');
    console.log('OK    ' + nom);
  } catch (e) {
    rouge++;
    console.log(`ROUGE ${nom} | semaine ${semaine} | match ${match} | ${String(e.message).slice(0, 400)}`);
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
}
if (rouge) process.exit(1);
