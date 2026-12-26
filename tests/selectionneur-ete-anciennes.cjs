'use strict';
// Les carrières d'avant le calendrier d'été des sélections (marqueur `S.preseason.calendrierInternational`) se jouent et se
// rejouent comme avant ; les carrières de club neuves portent « ouverture » (lot B, 07/12/2026 : sélections au 17/08 comme
// avant, retirées au jour du jeu seulement si le manager prend une sélection seule pendant l'avant-saison).
//   1. Carrière de club neuve : marqueur « ouverture », sélections au 17/08 (mêmes tirages que `initial('2026-08-17', graine)`),
//      elles n'avancent pas pendant l'avant-saison.
//   2. Ancienne partie (avant-saison SANS marqueur, journal d'actions) : coupure brutale puis reprise, état et graine
//      identiques ; les sélections restent au 17/08 pendant l'avant-saison, l'ouverture se passe comme avant, le marqueur
//      n'apparaît jamais.
//   3. Marqueur inconnu : sauvegarde refusée (avant-saison invalide) ; « ouverture » est acceptée.
//   4. Club neuf (« ouverture ») : coupure brutale puis reprise identiques (journal rejoué, même graine).
// La preuve contre une VRAIE sauvegarde de main (journal compris) est jouée à la main : voir la PR.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');

const dossier = dir => path.join(dir, 'PrototypeGodot');
const ouvrir = (dataDir, extra = {}) => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, journal: true, deferredCommits: true, savePolicy: 'mois', ...extra });
const sha = text => crypto.createHash('sha256').update(text).digest('hex');
const empreinte = jeu => ({
  etat: jeu.call('export', { proof: true }).meta.exportRoundTripSha256,
  national: sha(jeu.bridge.vm.run('JSON.stringify(S.national)')),
  avantSaison: jeu.bridge.vm.run('JSON.stringify(S.preseason??null)'),
});
const dateNationale = jeu => jeu.bridge.vm.run('S.national.career.date');
let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

function jours(jeu, n) {
  let model = jeu.regler(jeu.call('snapshot'));
  for (let i = 0; i < n; i++) {
    const r = jeu.brut('advance_day', { fromDate: jeu.regler(model).meta.calendarToday });
    assert.equal(r.ok, true, r.error);
    model = r.model;
  }
  return model;
}

test('club neuf : marqueur « ouverture », sélections au 17/08 comme le tirage initial', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    const model = jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
    assert.equal(model.meta.calendarToday, '2026-07-13');
    assert.equal(jeu.bridge.vm.run('Object.keys(S.preseason).join()'), 'version,today,calendrierInternational', 'club neuf : marqueur posé');
    assert.equal(jeu.bridge.vm.run('S.preseason.calendrierInternational'), 'ouverture');
    assert.equal(dateNationale(jeu), '2026-08-17', 'les sélections restent à l’ouverture pendant l’avant-saison');
    const carriere = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national.career)'));
    const attendue = require('../native/engine/international-career.cjs').createInternationalCareer(competitions, callups, { players: {}, nations: {} })
      .initial('2026-08-17', carriere.seed);
    assert.deepEqual(carriere.results, attendue.results, 'même historique que initial(17/08, graine)');
    for (const cle of ['date', 'historyBefore', 'seed', 'rankings']) assert.deepEqual(carriere[cle], attendue[cle], cle + ' = initial(17/08, graine)');
    jours(jeu, 3);
    assert.equal(dateNationale(jeu), '2026-08-17', 'elles n’avancent pas pendant l’avant-saison d’un club');
  } finally { jeu.fermer(); }
});

test('ancienne partie sans marqueur : coupure puis reprise identiques, ancien calendrier', { timeout: 900000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ete-anciennes-'));
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  const jeu = ouvrir(partie);
  let avant;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
    // Partie d'avant le marqueur : la carrière créée par l'ancien moteur n'a que `version` et `today`.
    jeu.bridge.vm.run('delete S.preseason.calendrierInternational');
    jeu.call('save');
    jours(jeu, 4);
    assert.equal(jeu.bridge.vm.run('Object.keys(S.preseason).join()'), 'version,today');
    fs.cpSync(partie, coupure, { recursive: true });
    fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
    avant = empreinte(jeu);
  } finally { jeu.bridge.close(); }
  const reprise = ouvrir(coupure);
  try {
    const model = reprise.call('snapshot');
    assert.ok(model.meta.autosave.notice?.replayed >= 4 && model.meta.autosave.notice.replayed === model.meta.autosave.notice.total, 'le journal est rejoué en entier');
    assert.equal(model.meta.autosave.notice?.alert, false, 'chaque ligne rejouée retrouve la graine notée');
    assert.deepEqual(empreinte(reprise), avant, 'état et sélections identiques');
    assert.equal(dateNationale(reprise), '2026-08-17');
    assert.equal(model.meta.calendarToday, '2026-07-17');
    jours(reprise, 31);
    assert.equal(reprise.bridge.vm.run('S.preseason===undefined'), true, 'calendrier ouvert comme avant');
    assert.equal(reprise.bridge.vm.run('JSON.stringify(S.national).includes("calendrierInternational")'), false);
  } finally { reprise.bridge.close(); }
});

test('marqueur inconnu : avant-saison invalide', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
    jeu.bridge.vm.run('S.preseason.calendrierInternational="ouverture"');
    assert.equal(jeu.brut('save').ok, true, '« ouverture » acceptée');
    jeu.bridge.vm.run('S.preseason.calendrierInternational="autre"');
    const r = jeu.brut('save');
    assert.equal(r.ok, false, 'sauvegarde refusée');
    // Le joueur lit une phrase claire depuis #2058 ; le motif exact est dans le fichier de diagnostic du filet.
    assert.match(r.error, /Ta partie ne pourrait plus être enregistrée/);
    const fichier = fs.readdirSync(dossier(jeu.dataDir)).filter(f => f.startsWith('diagnostic-blocage-')).sort().at(-1);
    assert.ok(fichier, 'diagnostic écrit');
    assert.match(JSON.parse(fs.readFileSync(path.join(dossier(jeu.dataDir), fichier), 'utf8')).message, /Avant-saison/);
  } finally { jeu.fermer(); }
});
test('club neuf (« ouverture ») : coupure puis reprise identiques, journal rejoué', { timeout: 900000 }, () => {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ete-ouverture-'));
  const partie = path.join(base, 'partie'), coupure = path.join(base, 'coupure');
  try {
    const jeu = ouvrir(partie);
    let avant;
    try {
      jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
      jeu.call('save');
      jours(jeu, 4);
      assert.equal(jeu.bridge.vm.run('S.preseason.calendrierInternational'), 'ouverture');
      fs.cpSync(partie, coupure, { recursive: true });
      fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
      avant = empreinte(jeu);
    } finally { jeu.bridge.close(); }
    const reprise = ouvrir(coupure);
    try {
      const model = reprise.call('snapshot');
      assert.ok(model.meta.autosave.notice?.replayed >= 4 && model.meta.autosave.notice.replayed === model.meta.autosave.notice.total, 'le journal est rejoué en entier');
      assert.equal(model.meta.autosave.notice?.alert, false, 'chaque ligne rejouée retrouve la graine notée');
      assert.deepEqual(empreinte(reprise), avant, 'état et sélections identiques');
      assert.equal(dateNationale(reprise), '2026-08-17');
      assert.equal(model.meta.calendarToday, '2026-07-17');
    } finally { reprise.bridge.close(); }
  } finally { fs.rmSync(base, { recursive: true, force: true }); }
});
