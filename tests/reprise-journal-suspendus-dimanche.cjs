'use strict';
// Reprise d'un ancien journal de sauvegarde (lignes sans le repère `suspendusDimanche`, écrites avant #1515) dont une
// ligne avance un dimanche sans séance du club, avec des rencontres ce jour-là. Depuis #1515, ce dimanche joue la séance
// avant d'avancer les sélections : les convocations du lundi lisent l'effectif d'après la séance (blessés guéris, notes
// changées). Un ancien journal doit pourtant se rejouer dans l'ordre d'alors, sinon la carrière reprise après un arrêt
// brutal diffère de celle d'avant la coupure, sans alerte (la graine notée ne bouge pas).
// Carrière Monde `world-champ`, sélectionneur seul (France), calendrier journalier, journal d'actions, sauvegarde
// mensuelle : le journal de la coupure commence au 1er novembre 2026 (dimanche), veille des convocations de novembre.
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

const dossier = dir => path.join(dir, 'PrototypeGodot');
const lignes = dir => fs.readFileSync(path.join(dossier(dir), J.FILE), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
const ouvrir = (dataDir, extra = {}) => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, journal: true, deferredCommits: true, savePolicy: 'mois', ...extra });
// Empreinte SHA-256 du texte de l'état exporté (preuve du moteur) et sélections telles que la carrière les voit.
const exporter = jeu => { const p = jeu.call('export', { proof: true }).meta.exportRoundTripSha256; assert.match(p, /^[a-f0-9]{64}$/); return p; };
const selections = jeu => require('node:crypto').createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S.national)')).digest('hex');
const FIN = '2026-11-03';

let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Chaque carrière est ouverte dans sa propre fonction : rien ne la retient une fois fermée (tas plafonné à 2 Go).
function ecrire(partie, coupure) {
  // Partie écrite par l'ancien moteur (ancienOrdreDimanche : ordre d'avant #1515, lignes sans repère).
  const jeu = ouvrir(partie, { ancienOrdreDimanche: true });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'FRA', detailedLeagues: [] });
    jeu.call('save');
    model = jeu.regler(jeu.call('snapshot'));
    for (let j = 0; j < 200 && model.meta.calendarToday < FIN; j++) {
      model = jeu.regler(model);
      // La sélection joue ses matchs : le jour de la rencontre, on la joue (calendrier d'été des sélections).
      const match = model.international?.currentManagedFixture;
      const r = match && match.date === model.meta.calendarToday
        ? jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id })
        : jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, 'advance_day ' + model.meta.calendarToday + ' : ' + r.error);
      model = r.model;
    }
    assert.equal(model.meta.calendarToday, FIN);
    // Coupure brutale : disque tel quel (verrou du processus disparu retiré), puis état en mémoire.
    fs.cpSync(partie, coupure, { recursive: true });
    fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
    return { etat: exporter(jeu), national: selections(jeu) };
  } finally { jeu.bridge.close(); }
}
function relire(dir) {
  const jeu = ouvrir(dir);
  try { return { notice: jeu.call('snapshot').meta.autosave.notice, national: selections(jeu), etat: exporter(jeu) }; }
  finally { jeu.bridge.close(); }
}

test('Ancien journal : le dimanche sans séance est rejoué dans l’ordre d’alors, carrière identique', { timeout: 1200000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-suspendus-dimanche-'));
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  const avant = ecrire(partie, coupure);
  const notees = lignes(coupure).slice(1);
  const dimanche = notees.find(l => l.c === 'advance_day' && new Date(Date.parse(l.p.fromDate)).getUTCDay() === 0);
  assert.ok(dimanche, 'le journal de la coupure avance un dimanche : ' + notees.map(l => l.c + ' ' + (l.p.fromDate ?? '')).join(', '));
  assert.ok(notees.every(l => !Object.hasOwn(l, 'suspendusDimanche')), 'ancien format : aucune ligne marquée');

  // Reprise par le moteur actuel : toutes les actions, sans alerte, carrière identique à celle d'avant la coupure.
  const reprise = path.join(racine, 'reprise');
  fs.cpSync(coupure, reprise, { recursive: true });
  const relu = relire(reprise);
  assert.equal(relu.notice.alert, false, 'reprise du journal sans alerte : ' + relu.notice.text);
  assert.equal(relu.notice.replayed, notees.length, 'toutes les actions reprises : ' + relu.notice.text);
  assert.equal(relu.national, avant.national, 'convocations reprises identiques');
  assert.equal(relu.etat, avant.etat, 'carrière reprise identique à celle d’avant la coupure');

  // Témoin : les mêmes lignes marquées (nouvel ordre) donnent d'autres convocations. Le scénario exerce donc bien
  // l'ordre du dimanche ; une ligne écrite par le jeu actuel porte le repère et garde le nouvel ordre.
  const marquee = path.join(racine, 'marquee');
  fs.cpSync(coupure, marquee, { recursive: true });
  const brut = lignes(marquee);
  fs.writeFileSync(path.join(dossier(marquee), J.FILE), brut.map((l, i) => JSON.stringify(i ? { ...l, suspendusDimanche: true } : l) + '\n').join(''));
  const nouveau = relire(marquee);
  assert.equal(nouveau.notice.alert, false, 'lignes marquées reprises sans alerte : ' + nouveau.notice.text);
  assert.notEqual(nouveau.national, avant.national, 'nouvel ordre : convocations lues après la séance du dimanche');
});
