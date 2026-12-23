'use strict';
// L'été ne disparaît plus d'un clic (22/12/2026). Pendant l'été vécu jour après jour (carrière créée par l'écran : S.reprise),
// « Effectuer la séance » (commande `train`) ouvrait le calendrier au 17 août : décisions de la préparation et amicaux
// confiés au staff, cinq semaines sautées. Désormais (marque de journal `seanceEte`, avant-saison.cjs seancesSuspendues) :
//   1. la séance est refusée avant l'ouverture, rien ne bouge, l'été continue jour après jour ; le modèle dit que la séance
//      n'est pas proposée (clubSupport.training.available faux, `ete.reprise` = jour de l'ouverture) et le programme de la
//      semaine ne montre plus de séance qui ne se joue pas ;
//   2. à l'ouverture, la séance redevient possible comme avant ;
//   3. ancienne partie : une ligne `train` de journal sans la marque se rejoue comme avant (calendrier ouvert au 17 août),
//      état et graine identiques après une coupure.
// La preuve contre un VRAI journal écrit par main est jouée à la main : voir la PR.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const CARRIERE = { mode: 'world-champ', club: 102, start: 'premiers-clubs' };
const dossier = dir => path.join(dir, 'PrototypeGodot');
const empreinte = jeu => ({ etat: jeu.call('export', { proof: true }).meta.exportRoundTripSha256, graine: jeu.bridge.vm.seed() });
const lire = (jeu, expression) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expression})`));
const racines = [];
after(() => { for (const r of racines) fs.rmSync(r, { recursive: true, force: true }); });

function jours(jeu, n) {
  let model = jeu.regler(jeu.call('snapshot'));
  for (let i = 0; i < n; i++) {
    const r = jeu.brut('advance_day', { fromDate: jeu.regler(model).meta.calendarToday });
    assert.equal(r.ok, true, r.error);
    model = r.model;
  }
  return model;
}

test('été vécu : la séance est refusée, rien ne bouge, l’été continue jour après jour', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = jeu.regler(jeu.call('new_career', CARRIERE));
    assert.equal(model.meta.calendarToday, '2026-07-13');
    const seance = model.clubLife.clubSupport.training;
    assert.equal(seance.available, false, 'séance et plans non proposés pendant l’été');
    assert.deepEqual(seance.ete, { reprise: '2026-08-17' }, 'jour de la première séance');
    assert.equal(model.clubLife.weekProgram.sessionDay, null, 'aucune séance montrée dans la semaine');
    assert.equal(model.clubLife.weekProgram.days.some(j => j.kind === 'seance'), false);
    assert.equal(model.clubLife.weekProgram.sessionLate, false);
    const avant = empreinte(jeu);
    const refus = jeu.brut('train', { mode: 'normal' });
    assert.equal(refus.ok, false, 'un clic sur « Effectuer la séance » ne fait plus sauter l’été');
    assert.match(refus.error, /séances reprennent/);
    assert.deepEqual(empreinte(jeu), avant, 'carrière intacte après le refus');
    model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, '2026-07-13');
    assert.equal(model.meta.trained, false);
    assert.equal(lire(jeu, 'S.preseason.today'), '2026-07-13', 'avant-saison toujours en cours');
    model = jours(jeu, 2);
    assert.equal(model.meta.calendarToday, '2026-07-15', 'jour après jour');
    assert.equal(jeu.brut('train', { mode: 'repos' }).ok, false);
    assert.equal(jeu.call('snapshot').meta.calendarToday, '2026-07-15');
  } finally { jeu.fermer(); }
});

test('à l’ouverture du calendrier, la séance redevient possible', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = jeu.regler(jeu.call('new_career', CARRIERE));
    model = jeu.regler(jeu.call('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' }));
    for (let i = 0; i < 4 && model.meta.preseason; i++) model = jeu.regler(jeu.call('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' }));
    assert.equal(model.meta.calendarToday, '2026-08-17');
    assert.equal(model.meta.preseason, undefined);
    assert.equal(model.clubLife.clubSupport.training.available, true);
    assert.equal(model.clubLife.clubSupport.training.ete, undefined);
    assert.equal(model.clubLife.weekProgram.days.some(j => j.kind === 'seance'), true);
    model = jeu.call('train', { mode: 'normal' });
    assert.equal(model.meta.trained, true);
    assert.equal(model.meta.calendarToday, '2026-08-17', 'la séance ne change pas le jour');
  } finally { jeu.fermer(); }
});

test('ancienne partie : la ligne « train » sans marque se rejoue comme avant (calendrier ouvert au 17 août)', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-seance-ete-'));
  racines.push(racine);
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  const ouvrir = dataDir => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, journal: true, deferredCommits: true, savePolicy: 'mois' });
  const jeu = ouvrir(partie);
  let avant;
  try {
    let ete = jeu.regler(jeu.call('new_career', CARRIERE));
    jeu.call('save');
    // Sauvegarde complète mensuelle : la séance est lancée en août, pour que sa ligne reste au journal après l'ouverture
    // du 17 août (même mois ; lancée en juillet, le changement de mois réécrit la sauvegarde et vide le journal).
    for (let i = 0; i < 3; i++) ete = jeu.regler(jeu.call('preseason_advance', { fromDate: ete.meta.calendarToday, until: 'semaine' }));
    assert.equal(ete.meta.calendarToday, '2026-08-03');
    // Moteur d'avant : la commande ouvre le calendrier (drapeau de l'ancienne règle posé le temps de la commande).
    jeu.bridge.vm.run('globalThis.nativeAncienSeanceEte=true');
    const model = jeu.call('train', { mode: 'normal' });
    jeu.bridge.vm.run('delete globalThis.nativeAncienSeanceEte');
    assert.equal(model.meta.calendarToday, '2026-08-17', 'ancienne règle : calendrier ouvert');
    assert.equal(model.meta.trained, true);
    jours(jeu, 2);
    fs.cpSync(partie, coupure, { recursive: true });
    fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
    avant = empreinte(jeu);
  } finally { jeu.bridge.close(); }
  // Journal d'avant la marque : la ligne « train » écrite par l'ancien moteur ne la porte pas.
  const fichier = path.join(dossier(coupure), J.FILE);
  const lignes = fs.readFileSync(fichier, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
  const seances = lignes.filter(l => l.c === 'train');
  assert.equal(seances.length, 1, 'la séance est au journal');
  assert.equal(seances[0].seanceEte, true, 'ligne neuve : marque écrite');
  assert.equal(lignes.filter(l => l.c !== 'train' && l.seanceEte !== undefined).length, 0, 'marque sur les lignes « train » seulement');
  delete seances[0].seanceEte;
  fs.writeFileSync(fichier, lignes.map(l => JSON.stringify(l)).join('\n') + '\n');
  const reprise = ouvrir(coupure);
  try {
    const model = reprise.call('snapshot');
    assert.ok(model.meta.autosave.notice?.replayed >= 3 && model.meta.autosave.notice.replayed === model.meta.autosave.notice.total, 'le journal est rejoué en entier');
    assert.equal(model.meta.autosave.notice.alert, false, 'chaque ligne rejouée retrouve la graine notée');
    assert.deepEqual(empreinte(reprise), avant, 'état et graine identiques');
    assert.equal(model.meta.calendarToday, '2026-08-19');
    assert.equal(model.meta.trained, true);
  } finally { reprise.bridge.close(); }
});
