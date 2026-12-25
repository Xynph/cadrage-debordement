'use strict';
// Filet anti-blocage : une journée que le contrôle de la sauvegarde refuse à chaque essai (même carrière, même graine, donc
// même refus) ne fige plus la carrière (native/engine/worker.cjs, filetAutreTirage, 25/12/2026).
//   1. « Jour suivant », puis « Continuer » : la journée refusée est rejouée avec un autre tirage au sort, contrôlée en entier,
//      notée au journal ; le joueur en est averti une fois ; la suite se joue, la relance rejoue la même carrière au bit près ;
//   2. faute qui ne vient pas du hasard : aucun tirage accepté, rien de faux n'est enregistré, et le message le dit
//      (tests/filet-sans-perte.cjs, « Continuer » avec une faute au troisième jour).
// Faute posée pour ce test : le jour FAUTIF, le tirage qui sort dans la carrière d'origine met la forme d'un joueur à 250
// (plage de la sauvegarde : 0-100) ; tout autre tirage est sans faute. Le reste est le moteur du jeu.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createHash } = require('node:crypto');
const { test, before, after } = require('node:test');
const dilemmes = require('../native/engine/dilemmes-carriere.cjs');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const OPTIONS = { journal: true, deferredCommits: true, lightErrors: true, testVm: true, dilemmes: true };
const FIN = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}';
const source = dilemmes.factory.toString();
assert.ok(source.includes(FIN), 'fin de commande retrouvée dans dilemmes-carriere.cjs');
const plus = (date, n) => new Date(Date.parse(date + 'T12:00:00Z') + n * 86400000).toISOString().slice(0, 10);
// `tirage` : valeur fautive déjà connue (relance), sinon la première qui sort.
function poserFaute(fautif, tirage = null) {
  const faute = `if(nativeCommand==='advance_day'&&(CDPreseason.pending(S)?.today??CDWorldCareer.calendarToday(S))===${JSON.stringify(fautif)}){
    const t=Math.random();globalThis.tirageFautif??=${JSON.stringify(tirage)}??t;if(t===globalThis.tirageFautif)S.clubs[S.club].players[0].condition=250;}`;
  dilemmes.factory = new Function('return (' + source.replace(FIN, () => FIN.slice(0, -1) + faute + '}') + ')')();
}

let racine, origine, depart;
const dossier = dir => path.join(dir, 'PrototypeGodot');
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-filet-tirage-'));
  origine = path.join(racine, 'origine');
  const jeu = M.ouvrir({ dataDir: origine, ...OPTIONS });
  try { depart = M.creer(jeu).meta.calendarToday; jeu.call('save'); } finally { jeu.bridge.close(); }
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

let copies = 0;
const copier = de => { const dir = path.join(racine, 'copie-' + (++copies)); fs.cpSync(de, dir, { recursive: true }); fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true }); return dir; };
const ouvrir = dir => M.ouvrir({ dataDir: dir, ...OPTIONS });
const jours = dir => fs.readFileSync(path.join(dossier(dir), J.FILE), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)).filter(l => l.c === 'advance_day');
const repos = jeu => jeu.bridge.handle.flush();
const accepte = r => { assert.equal(r.ok, true, r.error); return r.model; };
const empreinte = jeu => createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex') + ':' + jeu.bridge.vm.seed();

for (const [nom, commande, avance] of [['« Jour suivant »', 'advance_day', 1], ['« Continuer »', 'advance_until_event', 2]]) {
  test(nom + ' : la journée refusée est rejouée autrement, la carrière continue et se relit à l’identique', { timeout: 900000 }, () => {
    const fautif = plus(depart, avance);
    poserFaute(fautif);
    const dir = copier(origine), jeu = ouvrir(dir);
    let tirage, attendu, copie;
    try {
      let model = jeu.call('snapshot'), appuis = 0;
      while (model.meta.calendarToday < fautif && appuis++ < 6) model = accepte(jeu.brut(commande, { fromDate: model.meta.calendarToday }));
      assert.equal(jeu.bridge.vm.run('S.clubs[S.club].players[0].condition'), 250, 'la faute est bien là');
      const fautive = jours(dir).find(l => l.p.fromDate === plus(fautif, -1));
      repos(jeu);
      const refus = jeu.brut('snapshot');
      assert.equal(refus.ok, false, 'dit au joueur');
      assert.equal(refus.model.meta.calendarToday, fautif, 'la journée est passée, la carrière ne bute plus');
      assert.equal(refus.model.meta.annulation.titre, 'Journée rejouée');
      assert.match(refus.error, /^La journée du \d.+ n’a pas pu être enregistrée : elle vient d’être rejouée et certains résultats ont pu changer\./);
      assert.ok(jeu.bridge.vm.run('S.clubs[S.club].players[0].condition') <= 100, 'aucune valeur fausse');
      const notes = jours(dir);
      assert.equal(notes.length, avance, 'jours valides gardés, journée rejouée notée, suivantes retirées');
      const rejouee = notes.at(-1);
      assert.equal(rejouee.p.fromDate, fautive.p.fromDate);
      assert.notEqual(rejouee.s, fautive.s, 'autre tirage au sort');
      assert.deepEqual(Object.keys(rejouee).sort(), Object.keys(fautive).sort(), 'aucune marque nouvelle au journal');
      // La carrière continue : le refus n'est dit qu'une fois, la suite se joue.
      model = jeu.regler(accepte(jeu.brut('snapshot')));
      for (let n = 0; n < 2; n++) { model = jeu.regler(accepte(jeu.brut('advance_day', { fromDate: model.meta.calendarToday }))); repos(jeu); }
      assert.equal(model.meta.calendarToday, plus(fautif, 2));
      accepte(jeu.brut('snapshot'));
      // Coupure : le dossier tel qu'il est sur le disque, rouvert, donne la même carrière.
      attendu = empreinte(jeu); tirage = jeu.bridge.vm.run('tirageFautif'); copie = copier(dir);
      accepte(jeu.brut('save'));
    } finally { jeu.bridge.close(); }
    poserFaute(fautif, tirage);
    const suite = ouvrir(copie);
    try {
      const avis = suite.call('snapshot').meta.autosave.notice;
      assert.equal(avis?.alert ?? false, false, avis?.text);
      assert.equal(empreinte(suite), attendu, 'même carrière au bit près');
      accepte(suite.brut('save'));
    } finally { suite.bridge.close(); }
  });
}

test('Jeu quitté juste après la journée refusée : rejouée avant la fermeture, dite une fois à la relance', { timeout: 900000 }, () => {
  const fautif = plus(depart, 1), dir = copier(origine);
  poserFaute(fautif);
  let jeu = ouvrir(dir), attendu, tirage;
  try {
    accepte(jeu.brut('advance_day', { fromDate: depart }));
    assert.equal(jeu.bridge.vm.run('S.clubs[S.club].players[0].condition'), 250, 'la faute est bien là');
    tirage = jeu.bridge.vm.run('tirageFautif');
    assert.equal(jeu.brut('shutdown').ok, true);
    jeu.bridge.close();
    poserFaute(fautif, tirage);
    jeu = ouvrir(dir);
    const model = jeu.call('snapshot'), avis = model.meta.autosave.notice;
    assert.equal(model.meta.calendarToday, fautif, 'la journée est passée');
    assert.ok(jeu.bridge.vm.run('S.clubs[S.club].players[0].condition') <= 100, 'aucune valeur fausse enregistrée');
    assert.equal(avis?.alert, true);
    assert.match(avis.text, /^La journée du \d.+ n’avait pas pu être enregistrée : elle a été rejouée\.$/);
    accepte(jeu.brut('save'));
    attendu = empreinte(jeu);
    assert.equal(jeu.brut('shutdown').ok, true);
    jeu.bridge.close();
    jeu = ouvrir(dir);
    assert.equal(jeu.call('snapshot').meta.autosave.notice?.alert ?? false, false, 'dite une seule fois');
    assert.equal(empreinte(jeu), attendu);
  } finally { jeu.bridge.close(); }
});
