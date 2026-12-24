'use strict';
// Responsabilités confiées au staff (native/engine/responsabilites.cjs), part 2/3 : courrier courant confié à l'adjoint (cinq semaines jouées).
// Mêmes contrôles que l'ancienne suite unique, répartis en trois fichiers (tests/responsabilites.cjs, -courrier.cjs, -journal.cjs) ;
// mise en place commune : tests/helpers/responsabilites-banc.cjs. Carrière Monde journalière, vrai worker.
const { assert, ctx, dossier, lire, confier, semaineSuivante, nettoyer, ouvrir } = require('./helpers/responsabilites-banc.cjs').banc();
const dataDir = dossier('cd-responsabilites-courrier-');
let jeu = ctx.jeu = ouvrir({ dataDir, journal: true, testVm: true });

try {
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  // Première semaine de championnat passée, comme dans la part 1/3.
  m = semaineSuivante();
  confier('courrier');
  for (let i = 0; i < 5; i++) m = semaineSuivante();
  const mails = lire('S.clubMail.mails');
  const parGabi = mails.filter(x => x.delegue);
  assert.ok(parGabi.length > 0, 'au moins un courrier traité par Gabi');
  const interdits = ['temps_de_jeu', 'relance_temps_de_jeu', 'promesse_rompue', 'cadre_rdv', 'ds_prolongation', 'ds_depart', 'ds_staff', 'agent', 'prolongation', 'transferts_dernier_jour', 'discipline', 'sponsor', 'investissements'];
  assert.deepEqual(parGabi.filter(x => interdits.includes(x.type)).map(x => x.type), [], 'rien d’engageant');
  assert.deepEqual(parGabi.filter(x => ['article', 'rumeur', 'critique', 'une_derby'].includes(x.type)).map(x => x.type), [], 'jamais la presse');
  const vestiaire = parGabi.filter(x => x.type === 'moral_groupe');
  assert.ok(vestiaire.length > 0, 'un mot du capitaine traité');
  assert.deepEqual(vestiaire.filter(x => x.choice === 'sortie'), [], 'jamais une dépense');
  console.log('OK responsabilites-courrier (2/3)');
} finally {
  jeu?.bridge.close();
  nettoyer();
}
