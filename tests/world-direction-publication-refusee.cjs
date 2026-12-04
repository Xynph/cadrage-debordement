'use strict';

// Carrière promue enregistrée par le moteur de main (55384296c, fixture de world-direction-journal-montee.cjs) : jalon
// du président resté sur le « Top 4 » du catalogue. La reprise le corrige (Top 12) et publie le profil corrigé ; si
// cette écriture est refusée à l'ouverture, « Continuer » doit la réussir avant de noter une journée. Sinon, après une
// coupure, les journées se rejouaient sur l'ancien profil : courrier du président du lundi « Top 4 · en retard », Bureau
// « Top 12 ». Écriture encore impossible au moment de « Continuer » : refus visible, rien n'est noté.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const { brotliDecompressSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { refuseSavePublication } = require('./helpers/save-publication-refusal.cjs');
const J = require('../native/engine/action-journal.cjs');

const DIMANCHE = '2027-10-10', LUNDI = '2027-10-11';
const options = dataDir => ({ testVm: true, leanModel: true, mandatoryPress: false, internationalCareer: false, dataDir, seed: 3 });
const journalise = dataDir => ({ ...options(dataDir), journal: true, deferredCommits: true, savePolicy: 'mois' });
const fichier = dir => path.join(dir, 'PrototypeGodot', 'donnees.json');
const lignes = dir => { const f = path.join(dir, 'PrototypeGodot', J.FILE); return fs.existsSync(f) ? fs.readFileSync(f, 'utf8').split('\n').filter(Boolean) : []; };
const jalonDisque = dir => JSON.parse(JSON.parse(fs.readFileSync(fichier(dir), 'utf8')).store['bdt-v1'])
  .nativeBoardCalendar.objectives.find(o => o.type === 'rank');
const etat = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify({
  bureau: S.nativeBoardCalendar.objectives.find(o => o.type === 'rank').target,
  courrier: (S.clubMail?.mails || []).filter(m => m.type === 'president').map(m => [m.date, m.vars.message]) })`));
const cibleCourrier = message => Number(/Objectif du conseil : Top (\d+)/.exec(message)?.[1]);

let racine, base, n = 0;
function copie() {
  const dir = path.join(racine, 'copie-' + (++n));
  fs.cpSync(base, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  return dir;
}

// Profil de main (samedi 11/09/2027, club 21 monté en Top 14), mené sans journal jusqu'au dimanche 10/10 (semaine sans
// match du club : aucun direct ouvert, la reprise corrige le jalon à l'ouverture) ; courrier du président rendu éligible
// le lundi 11/10. Aucune ouverture n'a corrigé le jalon : le profil enregistré garde le « Top 4 » de main.
// Sauvegarde figée produite par scripts/fixture-direction-publication-refusee.cjs (vrai moteur, depuis la fixture
// journal-direction-montee.br écrite par main) : régénérer avec ce script et reporter l'empreinte ci-dessous.
const FIXTURE = 'fixtures/direction-publication-refusee.br';
const EMPREINTE = '6e2974b268c8cf4ce021fc1251cbbe98808131e9081c4fede04afcb02684e6bf';
before(() => {
  racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-dirpub-'));
  base = path.join(racine, 'base');
  const compresse = fs.readFileSync(path.join(__dirname, FIXTURE));
  assert.equal(J.sha256(compresse), EMPREINTE, 'fixture intacte');
  const octets = brotliDecompressSync(compresse);
  const fin = 4 + octets.readUInt32LE(0);
  const { calendarToday, fichiers } = JSON.parse(octets.toString('utf8', 4, fin));
  assert.equal(calendarToday, DIMANCHE);
  assert.ok(fichiers.some(([nom]) => nom === 'donnees.json'));
  fs.mkdirSync(path.join(base, 'PrototypeGodot'), { recursive: true });
  let debut = fin;
  for (const [nom, taille, empreinte] of fichiers) {
    const contenu = octets.subarray(debut, debut += taille);
    assert.equal(J.sha256(contenu), empreinte, nom);
    fs.writeFileSync(path.join(base, 'PrototypeGodot', nom), contenu);
  }
  assert.equal(debut, octets.length, 'fixture lue en entier');
  const jalon = jalonDisque(base);
  assert.deepEqual([jalon.target, jalon.division, jalon.status], [4, undefined, 'pending'], 'jalon de main dans le profil');
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Ouverture avec la publication du profil corrigé refusée (le journal, lui, reste accessible).
function ouvrirRefuse(dir) {
  const jeu = refuseSavePublication(fichier(dir), () => ouvrir(journalise(dir)));
  assert.equal(jalonDisque(dir).target, 4, 'profil sur le disque : ancien jalon');
  assert.equal(etat(jeu).bureau, 12, 'jalon corrigé en mémoire');
  assert.equal(jeu.call('snapshot').meta.calendarToday, DIMANCHE);
  return jeu;
}
// « Continuer » du dimanche au lundi (courrier du président), puis coupure et relance.
function continuerCouperRelancer(dir, jeu) {
  const r = jeu.brut('advance_until_event', { fromDate: DIMANCHE, maxDays: 1, stops: { messages: 'aucun' } });
  assert.equal(r.ok, true, r.error);
  assert.equal(r.model.meta.saveError, false);
  assert.equal(r.model.meta.calendarToday, LUNDI);
  const avant = etat(jeu);
  assert.ok(lignes(dir).length > 1, 'journée notée, sans sauvegarde complète depuis');
  const crash = dir + '-coupure';
  fs.cpSync(dir, crash, { recursive: true });
  fs.rmSync(path.join(crash, 'PrototypeGodot', 'profil.lock'), { force: true });
  jeu.fermer();
  const relance = ouvrir(journalise(crash));
  try {
    const notice = relance.call('snapshot').meta.autosave.notice;
    assert.notEqual(notice?.alert, true, notice?.text);
    const apres = etat(relance);
    const lundi = apres.courrier.find(([date]) => date === LUNDI);
    console.log('avant coupure', JSON.stringify(avant.courrier.at(-1)), avant.bureau, '\naprès relance', JSON.stringify(lundi), apres.bureau);
    assert.ok(lundi, 'courrier du président du lundi rejoué');
    assert.equal(apres.bureau, 12);
    assert.equal(cibleCourrier(lundi[1]), apres.bureau, 'objectif du courrier = objectif du Bureau');
    assert.deepEqual(apres, avant, 'même courrier et même jalon qu’avant la coupure');
  } finally { relance.fermer(); }
}

test('Monde : publication refusée à l’ouverture, Continuer, coupure : le courrier garde l’objectif du Bureau', () => {
  const dir = copie();
  continuerCouperRelancer(dir, ouvrirRefuse(dir));
});

test('Monde : écriture encore refusée au premier Continuer : refus visible, rien noté, l’appui suivant publie', () => {
  const dir = copie();
  const jeu = ouvrirRefuse(dir);
  assert.equal(jeu.call('snapshot').meta.saveError, true, 'écriture refusée visible dès l’ouverture');
  const journal = lignes(dir);
  const r = refuseSavePublication(fichier(dir), () => jeu.brut('advance_until_event', { fromDate: DIMANCHE, maxDays: 1, stops: { messages: 'aucun' } }));
  assert.equal(r.ok, false);
  assert.match(r.error, /^Écriture de sauvegarde impossible : /);
  assert.equal(r.model.meta.saveError, true, 'indicateur « sauvegarde impossible »');
  assert.equal(r.model.meta.calendarToday, DIMANCHE, 'aucune journée passée');
  const decisions = l => l.filter(x => 'c' in JSON.parse(x));
  assert.deepEqual(decisions(lignes(dir)), decisions(journal), 'aucune journée notée sur l’ancien profil');
  assert.equal(jalonDisque(dir).target, 4);
  continuerCouperRelancer(dir, jeu);
  assert.equal(jalonDisque(dir).target, 12, 'profil corrigé publié par Continuer');
});
