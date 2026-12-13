'use strict';
// Conférence de presse rapide (consolidation du 14/11/2026, calendrier façon FM du 18/11/2026), carrière Monde
// (`world-champ`) démarrée le lundi 13 juillet 2026, presse obligatoire comme dans le jeu. Plus de conférence à la création
// ni chaque lundi : une rentrée s'ouvre le lundi de la semaine du 1er match, puis des conférences d'événement.
// Conférence obligatoire (décision de Léo, 30/11/2026 ; adaptation des contrôles de délégation : accord de Léo via le
// directeur, 30/11/2026) : la conférence arrive par son courrier de temps en temps et se tient toujours en personne.
//   1. Grand moment (arrivée, atteinte en avançant) : 4 questions, en personne ; l'adjoint est refusé.
//   2. Conférence suivante (convoquée après l'arrivée) : 2 à 4 questions, l'adjoint et l'ancien réglage sont refusés,
//      l'avance est refusée tant que les réponses ne sont pas publiées ; archive tenue en personne.
//   3. Plus de réglage « Conférences ordinaires » : sur quatre matchs, « Continuer » s'arrête sur chaque conférence
//      convoquée (jamais tenue par Gabi), et il n'y en a pas après chaque match.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const C = require('../native/engine/continuer.cjs');

const FACULTATIFS = Object.keys(C.STOPS).filter(k => !C.STOPS[k].mandatory);
let racine, origine;

before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-presse-rapide-'));
  origine = path.join(racine, 'origine');
  const jeu = M.ouvrir({ dataDir: origine });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
    jeu.call('save');
  } finally { jeu.bridge.close(); }
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

let copies = 0;
function ouvrir() {
  const dir = path.join(racine, 'copie-' + (++copies));
  fs.cpSync(origine, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  const jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true });
  return { jeu, fermer: () => { jeu.bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); } };
}
const conferenceOuverte = model => model.clubLife?.press?.conference?.available === true;
const scenePresse = model => model.clubLife?.clubMeetings?.scene?.kind === 'press';

const prudentes = conf => conf.questions.map(q => ({ questionId: q.id, answerId: q.answers.find(a => a.tone === 'cautious').id }));

// Avance avec « Continuer » (décisions de reprise et rendez-vous hors presse réglés) jusqu'à l'ouverture de la
// Jour d'amical (lot 4) : « Continuer » le refuse, « Jour suivant » le laisse au staff.
const passerAmical = (jeu, model) => model.next?.competitionId === 'amical' && model.meta.calendarCadence?.matchReady
  ? jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday })) : model;
// conférence d'arrivée : le lundi de la semaine du 1er match, jamais à la création de la carrière.
function jusquALArrivee(jeu, model, garde = 40) {
  assert.equal(conferenceOuverte(model), false, 'pas de conférence à la création de la carrière');
  for (let i = 0; i < garde; i++) {
    model = passerAmical(jeu, jeu.reglerSaufPresse(model));
    if (conferenceOuverte(model)) return model;
    model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: FACULTATIFS } });
  }
  assert.fail('la conférence d’arrivée ne s’ouvre pas');
}
// Arrivée tenue en personne (ton prudent), rendez-vous rangé.
function tenirLArrivee(jeu, model) {
  model = jusquALArrivee(jeu, model);
  const press = model.clubLife.press, conf = press.conference;
  model = jeu.call('press_conference', { context: press.context, invitationId: conf.invitationId, answers: prudentes(conf) });
  return jeu.regler(model);
}
// Conférence ouverte : tenue en personne, ton prudent.
function tenirEnPersonne(jeu, model) {
  const press = model.clubLife.press, conf = press.conference;
  model = jeu.call('press_conference', { context: press.context, invitationId: conf.invitationId, answers: prudentes(conf) });
  return jeu.regler(model);
}
// Joue le match du jour (déjà atteint) sans régler l'après-match.
function jouerSansRegler(jeu, model) {
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  if (model.live) model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
  return model;
}
// Joue le 1er match (ou le suivant) sans régler l'après-match : feuille, coup d'envoi, match délégué, résultat validé.
function jusquAuResultat(jeu, model) {
  return jouerSansRegler(jeu, M.jusquAuMatch(jeu, model));
}
// Avance (« Continuer », matchs joués) jusqu'à la prochaine conférence convoquée.
function jusquALaConference(jeu, model, garde = 40) {
  for (let i = 0; i < garde; i++) {
    if (conferenceOuverte(model)) return model;
    model = passerAmical(jeu, jeu.regler(model));
    if (conferenceOuverte(model)) return model;
    model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'importants', ignorer: FACULTATIFS } });
    if (model.meta.advanceUntilEvent?.stop?.kind === 'match') model = jouerSansRegler(jeu, model);
  }
  assert.fail('aucune conférence convoquée après l’arrivée');
}

test('Arrivée : grand moment, 4 questions, en personne', { timeout: 900000 }, () => {
  const { jeu, fermer } = ouvrir();
  try {
    let model = jeu.reglerSaufPresse(jeu.call('snapshot'));
    model = jusquALArrivee(jeu, model);
    const conf = model.clubLife.press.conference;
    assert.equal(conf.available, true, 'la conférence d’arrivée est ouverte');
    assert.equal(conf.moment?.kind, 'arrivee');
    assert.ok(scenePresse(model), 'le rendez-vous de presse est ouvert');
    assert.equal(conf.questions.length, 4, 'un grand moment garde 4 questions');
    assert.equal(conf.delegation.allowed, false);
    assert.match(conf.delegation.reason, /en personne/);
    const refus = jeu.brut('press_delegate', { context: model.clubLife.press.context, invitationId: conf.invitationId });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /en personne/);
    // Chaque réponse porte son ton et ses effets (moral, médias, relation), découverts après la réponse à l'écran.
    for (const q of conf.questions) for (const a of q.answers) {
      assert.ok(a.toneLabel && a.effects && Number.isFinite(a.effects.relation), 'ton et effets projetés');
    }
  } finally { fermer(); }
});

test('Conférence suivante : obligatoire, sans adjoint ni réglage, avance refusée avant les réponses', { timeout: 1500000 }, () => {
  const { jeu, fermer } = ouvrir();
  try {
    let model = tenirLArrivee(jeu, jeu.call('snapshot'));
    const arrivee = model.clubLife.press.lastOutcome.context;
    const arriveeId = `press-v1:${arrivee.season}:${arrivee.week}:${arrivee.club}`;
    model = jusquAuResultat(jeu, model);
    // Rentrée tenue la semaine du 1er match : pas d'après-match convoqué juste derrière.
    assert.equal(conferenceOuverte(model), false, 'pas de conférence d’après-match la semaine de la rentrée');
    model = jusquALaConference(jeu, model);
    const press = model.clubLife.press, conf = press.conference;
    console.log('conférence suivante le', model.meta.calendarToday, ':', conf.questions.length, 'questions, moment', JSON.stringify(conf.moment));
    assert.equal(conf.available, true);
    assert.equal(conf.required, true, 'conférence obligatoire');
    const { season, week, club, slot } = press.context;
    const suivanteId = `press-v1:${season}:${week}:${club}${slot === 'apres' ? ':apres' : ''}`;
    assert.equal(conf.invitationId, suivanteId);
    assert.deepEqual(press.invitations.map(i => [i.id, i.status]), [
      [suivanteId, 'pending'],
      [arriveeId, 'published'],
    ], 'le nouveau courrier reste en attente devant le reçu de rentrée publié');
    assert.ok(conf.questions.length >= 2 && conf.questions.length <= (conf.moment ? 4 : 3), '3 questions au plus hors grand moment');
    assert.ok(press.context.week - arrivee.week >= 3 || ['finale', 'bilan', 'derby'].includes(conf.moment?.kind), 'au moins 3 semaines après la rentrée');
    assert.equal(conf.delegation.allowed, false);
    const avant = press.metrics;
    for (const [commande, charge] of [['press_delegate', { context: press.context, invitationId: conf.invitationId }], ['press_policy', { ordinary: 'adjoint' }]]) {
      const refus = jeu.brut(commande, charge);
      assert.equal(refus.ok, false, commande + ' refusé');
      assert.match(refus.error, /en personne|conférence de presse t’attend/);
    }
    const bloque = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
    assert.equal(bloque.ok, false, 'avance refusée tant que la conférence n’est pas tenue');
    assert.match(bloque.error, /Réception/);
    model = jeu.call('press_conference', { context: press.context, invitationId: conf.invitationId, answers: prudentes(conf) });
    const issue = model.clubLife.press.lastOutcome;
    assert.notEqual(issue.delegated, true, 'tenue par le manager');
    assert.ok(Number.isFinite(issue.after.mediaTrust) && Number.isFinite(avant.mediaTrust));
    // Archive : les réponses du manager, jamais marquées comme tenues par l'adjoint.
    const archives = model.clubLife.press.history.filter(h => h.season === press.context.season && h.week === press.context.week && (h.slot || null) === (press.context.slot || null));
    assert.equal(archives.length, conf.questions.length);
    assert.ok(archives.every(h => h.delegated !== true && h.answerId === 'r3'));
    assert.equal(model.clubLife.press.conference.available, false, 'conférence close');
    const scene = model.clubLife.clubMeetings.scene;
    if (scene) {
      assert.equal(scene.kind, 'press');
      assert.equal(scene.completed, true);
      model = jeu.call('club_meeting_continue', { meetingId: scene.id });
    }
    assert.equal(model.clubLife.press.conference.available, false, 'conférence close');
  } finally { fermer(); }
});

test('Plus de réglage « envoyer l’adjoint » : Continuer s’arrête sur chaque conférence, pas après chaque match', { timeout: 2400000 }, () => {
  const { jeu, fermer } = ouvrir();
  try {
    let model = tenirLArrivee(jeu, jeu.call('snapshot'));
    assert.equal(model.clubLife.press.policy, undefined, 'plus de réglage « Conférences ordinaires »');
    let arretsPresse = 0, jours = 0, matchs = 0, apresMatchs = 0;
    for (let i = 0; i < 40 && matchs < 4; i++) {
      model = passerAmical(jeu, jeu.regler(model));
      model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'importants', ignorer: FACULTATIFS } });
      const a = model.meta.advanceUntilEvent;
      jours += a.days;
      assert.equal(a.pressDelegated, undefined, 'aucune conférence tenue par Gabi pendant l’avance');
      if (a.stop.kind === 'conference' || (a.stop.kind === 'rendez_vous' && a.stop.meeting === 'press')) {
        arretsPresse++;
        assert.equal(model.clubLife.press.conference.required, true, 'l’arrêt presse est une conférence obligatoire : ' + JSON.stringify(a.stop));
        model = tenirEnPersonne(jeu, model);
      }
      if (a.stop.kind === 'match') {
        model = jouerSansRegler(jeu, model);
        matchs++;
        if (model.clubLife.press.conference.available) {
          assert.equal(model.clubLife.press.context.slot, 'apres');
          assert.equal(model.clubLife.press.conference.required, true, 'après-match convoqué : obligatoire');
          apresMatchs++;
          const refus = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
          assert.equal(refus.ok, false, 'pas d’après-match tenu par Gabi quand le manager poursuit');
          model = tenirEnPersonne(jeu, model);
        }
      }
    }
    console.log('arrêts presse :', arretsPresse, '· après-matchs :', apresMatchs, '·', matchs, 'matchs ·', jours, 'jours');
    assert.ok(matchs >= 4, 'quatre matchs joués');
    assert.ok(apresMatchs < matchs, 'pas de conférence après chaque match');
    const tenues = model.clubLife.press.history.filter(h => h.delegated);
    assert.equal(tenues.length, 0, 'aucune archive tenue par l’adjoint');
    const export_ = jeu.call('export');
    assert.ok(!export_.meta.exportText.includes('Après-match : Gabi a répondu'), 'aucun compte rendu de Gabi en Réception');
  } finally { fermer(); }
});
