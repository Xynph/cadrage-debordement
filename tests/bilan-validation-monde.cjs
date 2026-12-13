'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-debrief-bilan-'));
const profil = path.join(racine, 'carriere');
const copie = (nom, source = profil) => {
  const dir = path.join(racine, nom);
  fs.cpSync(source, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  return dir;
};
const ouvrir = (dataDir, options = {}) => M.ouvrir({ dataDir, testVm: true, journal: true, deferredCommits: true, ...options });
const scene = m => m.clubLife.matchTalks.scene;
const quitterVestiaire = (jeu, m) => jeu.call('match_talk_continue', { key: scene(m).key, phase: scene(m).phase, skip: true });

function verifierBilan(m, score, fixture) {
  assert.ok(m.live?.finished, 'le direct terminé reste disponible au bilan après le débrief');
  assert.deepEqual(m.live.score, score);
  assert.equal(scene(m), null);
  assert.ok(!m.meta.calendarCadence.resultConfirmed);
  assert.equal(m.calendar.find(f => f.id === fixture).played, false);
}
function verifierValide(m, score, fixture) {
  assert.equal(m.live, null);
  assert.equal(m.meta.calendarCadence.resultConfirmed, true);
  assert.deepEqual(m.calendar.filter(f => f.id === fixture && f.played).map(f => f.score), [score]);
}
function verifierResultatUnique(jeu, score, fixture) {
  const id = JSON.stringify(fixture);
  const scores = jeu.bridge.vm.run(`JSON.stringify([
    ...S.history.filter(r => r.fixtureId === ${id}),
    ...(S.worldMode.resultConfirmed && S.live?.worldContext?.id === ${id} ? [S.live] : [])
  ].map(r => r.score))`);
  assert.deepEqual(JSON.parse(scores), [score], 'un seul résultat officiel pour la rencontre');
}
function valider(jeu, score, fixture) {
  const m = jeu.call('finish_round');
  verifierValide(m, score, fixture);
  assert.equal(m.meta.autosave.saved, true, 'validation publiée sur disque');
  const doublon = jeu.brut('finish_round');
  assert.equal(doublon.ok, false);
  assert.match(doublon.error, /déjà confirmé/u);
  verifierValide(jeu.call('snapshot'), score, fixture);
  verifierResultatUnique(jeu, score, fixture);
}

let jeu;
try {
  jeu = ouvrir(profil);
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  m = M.jusquAuMatch(jeu, m);
  if (!m.selection.valid) m = jeu.call('auto_lineup');
  const jour = m.meta.calendarToday;
  const fixture = m.figures.nextFixtureId;
  jeu.call('save');
  m = quitterVestiaire(jeu, jeu.call('begin_match'));
  let miTemps = false;
  for (let i = 0; i < 80 && !m.live.finished; i++) {
    if (scene(m)) {
      assert.equal(scene(m).phase, 'half');
      miTemps = true;
      m = quitterVestiaire(jeu, m);
    } else if (m.live.paused) m = jeu.call('pause', { paused: false });
    m = jeu.call('tick', { steps: 120 });
  }
  assert.ok(miTemps);
  assert.equal(scene(m)?.phase, 'post');
  const score = m.live.score;
  const debrief = scene(m);
  // Les anciens profils pouvaient conserver le match en cours sur disque.
  let ancienDebrief = jeu.bridge.vm.run('JSON.stringify(createSaveDocument())');
  assert.equal(jeu.brut('finish_round').ok, false, 'validation bloquée au vestiaire');
  m = quitterVestiaire(jeu, m);
  verifierBilan(m, score, fixture);
  const repete = jeu.brut('match_talk_continue', { key: debrief.key, phase: 'post', skip: true });
  assert.equal(repete.ok, false);
  assert.equal(m.clubLife.matchTalks.receipts.filter(r => r.key === debrief.key && r.phase === 'post').length, 1);
  jeu.call('save');
  const interruption = copie('interruption-au-bilan');
  const confierFin = copie('confier-la-fin', interruption);
  const fermetureNormale = copie('fermeture-normale', interruption);
  valider(jeu, score, fixture);
  jeu.fermer();
  jeu = ouvrir(profil);
  verifierValide(jeu.call('snapshot'), score, fixture);
  jeu.fermer();
  jeu = ouvrir(interruption);
  m = jeu.call('snapshot');
  assert.equal(m.meta.calendarToday, jour);
  assert.equal(m.live, null);
  assert.equal(m.meta.calendarCadence.matchReady, true);
  assert.equal(m.calendar.find(f => f.id === fixture).played, false);
  m = jeu.call('begin_match', { delegated: true });
  m = jeu.call('delegate');
  verifierBilan(m, m.live.score, fixture);
  valider(jeu, m.live.score, fixture);
  jeu.fermer();
  jeu = ouvrir(confierFin);
  m = quitterVestiaire(jeu, jeu.call('begin_match'));
  m = jeu.call('tick', { steps: 120 });
  assert.ok(m.live.minute > 0 && !m.live.finished);
  m = jeu.call('delegate');
  verifierBilan(m, m.live.score, fixture);
  valider(jeu, m.live.score, fixture);
  jeu.fermer();
  jeu = ouvrir(fermetureNormale);
  jeu.call('begin_match', { delegated: true });
  m = jeu.call('delegate');
  verifierBilan(m, m.live.score, fixture);
  jeu.fermer();
  jeu = ouvrir(fermetureNormale);
  m = jeu.call('snapshot');
  assert.equal(m.meta.calendarToday, jour);
  assert.equal(m.live, null);
  assert.equal(m.meta.calendarCadence.matchReady, true);
  assert.equal(m.calendar.find(f => f.id === fixture).played, false);
  jeu.fermer();
  const ancienProfil = path.join(racine, 'ancien-profil');
  jeu = ouvrir(ancienProfil, { matchResume: false });
  jeu.call('import', { text: ancienDebrief });
  ancienDebrief = null;
  jeu.fermer();
  jeu = ouvrir(ancienProfil);
  m = jeu.call('snapshot');
  assert.equal(m.meta.profileError, '');
  assert.equal(m.meta.matchResumeNotice.kind, 'en-match');
  assert.deepEqual(scene(m), debrief, 'ancien débrief rouvert avec ses choix');
  const parole = { key: debrief.key, phase: 'post', choiceId: debrief.options[0].id, audience: 'group', playerIds: [] };
  jeu.call('match_talk_decide', parole);
  m = jeu.call('match_talk_continue', { key: debrief.key, phase: 'post' });
  verifierBilan(m, score, fixture);
  const ancienJournal = copie('coupure-avant-mise-a-jour', ancienProfil);
  const journal = path.join(ancienJournal, 'PrototypeGodot', 'journal-actions.jsonl');
  const lignes = fs.readFileSync(journal, 'utf8').trimEnd().split('\n').map(l => JSON.parse(l));
  const fin = lignes.at(-1);
  assert.equal(fin.c, 'match_talk_continue');
  assert.equal(fin.p.phase, 'post');
  // Ancien journal juste après la validation implicite : mêmes graines et commande,
  // sans l'indicateur ajouté au journal lors de la séparation du bilan.
  delete fin.bilan;
  fs.writeFileSync(journal, lignes.map(l => JSON.stringify(l) + '\n').join(''));
  jeu.fermer();
  jeu = ouvrir(ancienProfil);
  m = jeu.call('snapshot');
  verifierBilan(m, score, fixture);
  assert.equal(m.clubLife.matchTalks.receipts.filter(r => r.key === debrief.key && r.phase === 'post' && r.status === 'decided').length, 1);
  valider(jeu, score, fixture);
  jeu.fermer();
  jeu = ouvrir(ancienProfil);
  verifierValide(jeu.call('snapshot'), score, fixture);
  jeu.fermer();
  jeu = ouvrir(ancienJournal);
  m = jeu.call('snapshot');
  assert.equal(m.meta.autosave.notice.alert, false);
  verifierValide(m, score, fixture);
  assert.equal(jeu.brut('finish_round').ok, false);
  console.log('Débrief parlé ou passé, bilan, validation unique, sauvegarde, interruption, délégation et anciens profils Monde PASS.');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
