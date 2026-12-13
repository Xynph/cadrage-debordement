'use strict';
// Responsabilités confiées au staff (native/engine/responsabilites.cjs), part 3/3 : journal (arrêt imprévu) : les décisions du staff se rejouent à l'identique.
// Mêmes contrôles que l'ancienne suite unique, répartis en trois fichiers (tests/responsabilites.cjs, -courrier.cjs, -journal.cjs) ;
// mise en place commune : tests/helpers/responsabilites-banc.cjs. Carrière Monde journalière, vrai worker.
const { assert, fs, path, ctx, dossier, dossiers, lire, confier, semaineSuivante, nettoyer, ouvrir, NOUVELLES } = require('./helpers/responsabilites-banc.cjs').banc();
let jeu, m;

try {
  const source = dossier('cd-responsabilites-journal-'), copie = source + '-copie';
  dossiers.push(copie);
  const differe = dossier => ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true });
  jeu = ctx.jeu = differe(source);
  m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  for (const key of NOUVELLES) confier(key);
  jeu.call('set_delegation', { key: 'training', enabled: true });
  const candidats = jeu.call('snapshot').clubLife.responsabilites.candidats;
  for (const tache of Object.keys(candidats)) confier('qui:' + tache, candidats[tache].at(-1));
  for (let i = 0; i < 3; i++) m = semaineSuivante();
  const empreinte = () => ({ graine: jeu.bridge.vm.seed(), suite: lire('[S.manager.delegation,S.calendarPlanning,S.clubs[29].players.map(p=>[p.id,p.physicalLoad,p.dev?.specialization?.focus]),S.clubMail.mails.map(x=>[x.id,x.status,x.choice||null]),S.economy.listings,S.economy.offers,S.pretsPros?.prets??null]') });
  const attendu = empreinte();
  fs.cpSync(source, copie, { recursive: true, filter: f => !/lock/i.test(path.basename(f)) });
  jeu.bridge.close();
  jeu = ctx.jeu = differe(copie);
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.ok(notice && !notice.alert && notice.replayed > 0 && notice.replayed === notice.total, 'journal rejoué : ' + notice?.text);
  assert.deepEqual(empreinte(), attendu, 'même carrière après rejeu');
  console.log('Responsabilités confiées au staff : PASS (' + notice.replayed + ' actions rejouées)');
} finally {
  jeu?.bridge.close();
  nettoyer();
}
