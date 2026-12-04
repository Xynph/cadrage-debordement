'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const repo = path.resolve(__dirname, '..');
const M = require(path.join(repo, 'tests/helpers/carriere-monde.cjs'));
const J = require(path.join(repo, 'native/engine/action-journal.cjs'));
const { skipMatchTalk } = require(path.join(repo, 'tests/helpers/scene-match-talks.cjs'));

const temp = fs.realpathSync(os.tmpdir());
const root = fs.mkdtempSync(path.join(temp, 'rl27-ruptures-monde-'));
const dossier = dir => path.join(dir, 'PrototypeGodot');
const fichierProfil = dir => path.join(dossier(dir), 'donnees.json');
const profil = dir => fs.readFileSync(fichierProfil(dir));
const etat = dir => JSON.parse(JSON.parse(profil(dir)).store['bdt-v1']);
const ouvrir = (dir, autre = {}) => M.ouvrir({
  dataDir: dir, journal: true, deferredCommits: true, lightErrors: true, ...autre,
});
const empreinte = dir => J.sha256(profil(dir));
const ligneDuJournal = (dir, commande) => {
  const lu = J.createJournal(dossier(dir)).read(empreinte(dir));
  assert.equal(lu.status, 'rejouer');
  assert.equal(lu.actions.at(-1).c, commande);
  return lu.actions.at(-1);
};

function copieDisque(dir, nom) {
  const copie = path.join(root, nom);
  fs.mkdirSync(dossier(copie), { recursive: true });
  for (const f of ['donnees.json', J.FILE]) {
    fs.copyFileSync(path.join(dossier(dir), f), path.join(dossier(copie), f));
  }
  return copie;
}

// Les fichiers sont copiés juste après la réponse, avant toute fermeture ou vidange du moteur.
function session(dir, agir, options) {
  const jeu = ouvrir(dir, options);
  try {
    return agir(jeu);
  } finally {
    jeu.fermer();
  }
}

function reprise(jeu, base) {
  assert.equal(empreinte(jeu.dataDir), base, 'profil initial inchangé, aucune migration enregistrée');
  const model = jeu.call('snapshot');
  assert.equal(model.meta.profileError, '');
  assert.equal(model.meta.matchResumeNotice?.kind, 'en-match');
  const notice = model.meta.autosave.notice;
  assert.ok(notice, 'avis de reprise du journal attendu');
  assert.equal(notice.alert, false, notice.text);
  assert.equal(notice.replayed, notice.total, 'toutes les décisions journalisées reprises');
  return model;
}

function changerPenalite(jeu, model) {
  const choix = model.tactics.penalties.find(option => option.id !== model.tactics.penalty).id;
  const change = jeu.call('set_penalty_policy', { policy: choix });
  assert.equal(change.tactics.penalty, choix, 'la consigne choisie a changé');
  assert.equal(ligneDuJournal(jeu.dataDir, 'set_penalty_policy').p.policy, choix);
  return choix;
}

function bilan(jeu, base) {
  const model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  assert.equal(model.live?.finished, true, 'bilan disponible');
  assert.notEqual(model.meta.calendarCadence.resultConfirmed, true, 'bilan avant validation');
  assert.equal(empreinte(jeu.dataDir), base, 'aucune sauvegarde complète du bilan');
  assert.ok(['delegate', 'match_talk_continue'].includes(
    J.createJournal(dossier(jeu.dataDir)).read(base).actions.at(-1).c), 'bilan écrit au journal');
  return { score: model.live.score, minute: model.live.minute, stats: model.live.stats, penalty: model.tactics.penalty };
}

function confirmerEtCompter(dir, base, bilanAttendu, fixture, nombre) {
  const attendu = bilanAttendu.score;
  session(dir, jeu => {
    const repris = reprise(jeu, base);
    assert.equal(repris.live?.finished, true, 'bilan retrouvé après la dernière coupure');
    assert.deepEqual(repris.live.score, attendu, 'score exact du bilan');
    assert.equal(repris.tactics.penalty, bilanAttendu.penalty, 'consigne finale identique après rejeu');
    assert.equal(repris.live.minute, bilanAttendu.minute, 'minute finale identique après rejeu');
    assert.deepEqual(repris.live.stats, bilanAttendu.stats, 'statistiques identiques après rejeu');
    assert.notEqual(repris.meta.calendarCadence.resultConfirmed, true, 'validation encore possible');
    assert.equal(etat(dir).history.filter(f => f.fixtureId === fixture).length, 0,
      'résultat absent de l’historique avant validation');
    const confirme = jeu.call('finish_round');
    assert.equal(confirme.meta.calendarCadence.resultConfirmed, true);
    assert.equal(jeu.brut('finish_round').ok, false, 'une seconde confirmation est refusée');
    const e = etat(dir);
    assert.equal(e.worldMode.resultConfirmed, true);
    assert.deepEqual(e.live.score, attendu, 'bilan validé publié dans la sauvegarde');
  });

  session(dir, jeu => {
    const relu = jeu.call('snapshot');
    assert.equal(relu.meta.calendarCadence.resultConfirmed, true, 'validation relue sur disque');
    assert.ok(!relu.live, 'bilan déjà validé, aucun nouveau bilan à valider');
    M.jusquALaSemaineSuivante(jeu, relu);
    jeu.call('save');
  });

  const matchs = etat(dir).history.filter(f => f.fixtureId === fixture);
  assert.equal(matchs.length, 1, 'un seul résultat de ce match dans l’historique après la clôture');
  assert.deepEqual(matchs[0].score, attendu, 'score exact dans l’historique');
  console.log(`${nombre} coupures · PASS · bilan ${attendu.join('–')}, une seule validation et une seule inscription`);
}

function executer(ancien, base, fixture, nombre) {
  const dir = copieDisque(ancien, `${nombre}-initial`);
  let coupe = session(dir, jeu => {
    const m = jeu.call('snapshot');
    assert.equal(m.meta.matchResumeNotice?.kind, 'en-match');
    assert.equal(m.live.paused, true);
    assert.equal(empreinte(dir), base);
    assert.equal(jeu.call('pause', { paused: false }).live.paused, false);
    assert.equal(empreinte(dir), base, '« Reprendre » seulement au journal');
    assert.deepEqual(ligneDuJournal(dir, 'pause').p, { paused: false });
    return copieDisque(dir, `${nombre}-coupure-1`);
  });

  if (nombre === 3) {
    coupe = session(coupe, jeu => {
      const m = reprise(jeu, base);
      assert.equal(m.live.paused, true);
      const tick = jeu.call('tick', { steps: 1, minute: true });
      assert.equal(tick.live.minute, m.live.minute, 'aucune avance pendant la pause imposée');
      assert.equal(tick.live.paused, true);
      assert.equal(jeu.call('pause', { paused: false }).live.paused, false);
      assert.equal(empreinte(jeu.dataDir), base, 'deuxième reprise au journal');
      assert.deepEqual(ligneDuJournal(jeu.dataDir, 'pause').p, { paused: false });
      return copieDisque(jeu.dataDir, '3-coupure-2');
    });
  }

  let attendu;
  coupe = session(coupe, jeu => {
    const m = reprise(jeu, base);
    assert.equal(m.live.paused, true, '« Relancer » rend la main au manager en pause');
    changerPenalite(jeu, m);
    attendu = bilan(jeu, base);
    return copieDisque(jeu.dataDir, `${nombre}-coupure-${nombre}`);
  });
  confirmerEtCompter(coupe, base, attendu, fixture, nombre);
}

try {
  const ancien = path.join(root, 'ancienne-sauvegarde');
  session(ancien, jeu => {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    m = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, m), { delegue: false });
    m = jeu.call('pause', { paused: true });
    assert.equal(m.live.paused, true);
    jeu.call('save');
  }, { matchResume: false });

  const initial = etat(ancien);
  const base = empreinte(ancien);
  assert.equal(initial.live.paused, true, 'profil ancien enregistré en pause');
  assert.equal(J.createJournal(dossier(ancien)).read(base).status, 'vide');
  const fixture = initial.live.worldContext.id;
  for (const nombre of [2, 3]) {
    try {
      executer(ancien, base, fixture, nombre);
    } catch (error) {
      console.error(`${nombre} coupures · ÉCHEC · ${error.message}\n${error.stack}`);
      process.exitCode = 1;
    }
  }
} finally {
  assert.equal(path.dirname(fs.realpathSync(root)), temp);
  fs.rmSync(root, { recursive: true, force: true });
}
