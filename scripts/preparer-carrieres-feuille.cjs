'use strict';
// Prépare une fois, avant les suites d'un lot de la CI (ci/run-shard-suites.sh), les carrières coûteuses des suites de
// la composition « comme FM » présentes dans ce lot (tests/helpers/carrieres-preparees.cjs). Hors du délai des suites ;
// une préparation en échec n'arrête rien : la suite la refait elle-même et son propre délai le dira.
// Usage : node scripts/preparer-carrieres-feuille.cjs <fichier listant les suites du lot> | --une <nom>
const fs = require('node:fs');
const { spawn } = require('node:child_process');
const P = require('../tests/helpers/carrieres-preparees.cjs');

if (process.argv[2] === '--une') {
  const t0 = Date.now();
  P.preparer(process.argv[3]);
  console.log(`Carrière préparée : ${process.argv[3]} (${Math.round((Date.now() - t0) / 1000)} s)`);
} else {
  const liste = process.argv[2];
  if (!liste) { console.error('Usage : node scripts/preparer-carrieres-feuille.cjs <liste des suites>'); process.exit(2); }
  const suites = new Set(fs.readFileSync(liste, 'utf8').split(/\r?\n/).map(s => s.trim()).filter(Boolean));
  const noms = Object.entries(P.SUITES).filter(([, s]) => s.some(f => suites.has(f))).map(([nom]) => nom);
  if (!noms.length) process.exit(0);
  console.log('Carrières à préparer pour ce lot :', noms.join(', '), '→', process.env.CD_FEUILLE_PREP || '(dossier temporaire)');
  // En parallèle : chacune est mono-cœur ; les suites du lot n'ont pas encore démarré.
  let restantes = noms.length;
  for (const nom of noms) {
    const enfant = spawn(process.execPath, [__filename, '--une', nom], { stdio: 'inherit' });
    enfant.on('exit', code => {
      if (code !== 0) console.log(`::warning::Préparation « ${nom} » en échec (code ${code}) : les suites la referont elles-mêmes.`);
      if (--restantes === 0) process.exit(0);
    });
  }
}
