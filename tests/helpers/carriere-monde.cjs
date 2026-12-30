'use strict';
// Carrière Monde (`world-champ`, seul mode autorisé) pour les tests : mêmes options que le vrai jeu
// (calendrier journalier, presse obligatoire, carrière internationale), mêmes commandes publiques.
// Le calendrier du Monde avance JOUR PAR JOUR (`advance_day`) : le coup d'envoi n'est possible que
// le jour de la rencontre (`meta.calendarCadence.matchReady`), et un match délégué n'est clos
// qu'après la causerie d'après-match ; sans ces gestes le moteur répond « Aucun nouveau match
// disponible » (match encore en cours) ou « rencontre hors calendrier ».
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createBridge } = require('../../native/engine/worker.cjs');
const { settleClubMeetings } = require('./club-meetings.cjs');
const { skipMatchTalk } = require('./scene-match-talks.cjs');
const { graine } = require('./graines.cjs');

// `hebdomadaire: true` : cadence de la semaine (sans `dailyCalendar`, comme les autres tests Monde de main) :
// un match = `begin_match`, `delegate`, `finish_round`, la semaine suivante s'ouvre d'elle-même. Plus rapide ;
// le jeu, lui, tourne en cadence journalière (défaut).
function ouvrir(options = {}) {
  const { hebdomadaire, rapide, ...autres } = options;
  // rapide : simulation + modèle réduit (leanModel, worker.cjs) : ni frontière de connaissance (portraits, fourchettes)
  // sur le modèle rendu, ni copie d'annulation de la carrière avant chaque commande.
  // Même carrière au bit près (scripts/carriere-chrono.cjs --comparer), pour les sondes et mesures qui lisent l'état S,
  // pas le modèle de l'interface ; une commande refusée après avoir modifié la carrière arrête la simulation.
  const simulation = autres.simulation || rapide;
  delete autres.simulation;
  if (rapide) autres.leanModel = true;
  options = hebdomadaire ? { dailyCalendar: false, mandatoryPress: false, internationalCareer: false, ...autres } : autres;
  // simulation : mesures et sondes multi-saisons. Écritures différées, journal, sauvegarde mensuelle et aucune sauvegarde
  // du jeu à chaque commande (le texte complet de la carrière, ~25 Mo, était reconstruit et validé chaque semaine) :
  // même carrière au bit près (empreinte des clubs identique), un tiers de temps en moins (mesure du 20/11/2026).
  if (simulation) options = { deferredCommits: true, journal: true, savePolicy: 'mois', ...options };
  const dataDir = options.dataDir || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-notes-monde-'));
  const { dataDir: ignore, ...reste } = options;
  const bridge = createBridge({ dataDir, seed: 4242, now: 1794315600000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true, matchHighlights: 'dynamique', ...reste, ...(process.env.CD_GRAINE_ESSAI ? { seed: graine(4242) } : {}) });
  let id = 0;
  if (simulation) bridge.vm.run('save=()=>{}');
  const brut = (command, payload = {}) => bridge.handle({ id: ++id, command, payload });
  const call = (command, payload = {}) => { const r = brut(command, payload); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  // Rendez-vous du jour réglés, puis décisions de la préparation dues ce jour (reprise.cjs) confiées à Gabi
  // (choix prudent, sans effet) : « Continuer » refuse de repartir tant qu'elles attendent.
  // Mesure : manager arrivé dans un club dont le jour dû est déjà passé ; le jeu retiendrait le choix prudent (reprise.cjs settle).
  const passee = (model, k) => Object.values(model.clubLife.reprise).some(v => Array.isArray(v) && v.some(r => r?.key === k && r.editable === false));
  const confier = model => { for (const decision of model?.clubLife?.reprise?.due || []) if (passee(model, decision)) { bridge.vm.run(`S.reprise.${decision === 'stage' ? 'camp' : 'program'}??={id:'equilibre',staff:true};0`); console.error('décision passée : ' + decision); model = call('snapshot'); } else model = call('reprise_decide', { decision, option: 'staff' }); return model; };
  // Conférence d'après-match (créneau 'apres', 18/11/2026) : réponse la plus neutre, comme les rendez-vous de presse.
  const apresMatch = model => {
    const press = model?.clubLife?.press, c = press?.conference;
    if (!c?.available || press.context?.slot !== 'apres' || !c.questions?.length) return model;
    return call('press_conference', { context: press.context, answers: c.questions.map(q => ({ questionId: q.id, answerId: (q.answers.find(a => a.tone === 'cautious') || q.answers[0]).id })), ...(typeof c.invitationId === 'string' ? { invitationId: c.invitationId } : {}) });
  };
  const regler = model => confier(settleClubMeetings(apresMatch(model), call));
  // Comme `regler`, mais laisse intacte la conférence de presse (ouverte ou en rendez-vous) : pour les tests qui
  // doivent la tenir eux-mêmes. Règle les décisions de reprise et les rendez-vous direction / médical qui la précèdent.
  const reglerSaufPresse = model => {
    for (let n = 0; n < 40; n++) {
      model = confier(model);
      const scene = model?.clubLife?.clubMeetings?.scene;
      if (!scene || scene.kind === 'press') return model;
      if (!scene.completed) {
        if (scene.ackAllowed) model = call('club_meeting_ack', { meetingId: scene.id });
        else {
          const medical = model.clubLife.clubSupport?.medical, player = medical?.players.find(row => row.id === scene.playerId);
          assert.ok(medical?.available && player, 'rendez-vous médical : joueur blessé attendu');
          model = call('medical_protocol', { context: scene.context, id: player.id, protocol: player.protocol });
        }
      }
      const fait = model.clubLife?.clubMeetings?.scene;
      if (fait?.completed) model = call('club_meeting_continue', { meetingId: fait.id });
    }
    assert.fail('rendez-vous du club hors presse : file trop longue');
  };
  return {
    brut, call, regler, reglerSaufPresse, dataDir, bridge,
    fermer: () => { try { bridge.close(); } catch (e) { /* déjà fermé */ } if (!options.dataDir) fs.rmSync(dataDir, { recursive: true, force: true }); },
  };
}

// Nouvelle carrière Monde, rendez-vous du jour réglés.
function creer(jeu, club = 102) {
  return jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
}

// Avance jour par jour jusqu'au jour du prochain match du manager (`matchReady`).
// Garde : la saison Monde compte jusqu'à ~70 jours de préparation avant le premier match (club 102 : 68 jours).
// Saison close (club hors phase finale, ou phase finale terminée) : plus de match ni de journée à valider,
// on passe à la saison suivante comme le manager (« Saison suivante »), puis on continue à chercher le match.
function saisonSuivante(jeu, model) {
  if (model.meta.phase !== 'ended') return model;
  assert.equal(model.meta.canAdvanceSeason, true, 'saison close : passage à la saison suivante autorisé');
  return jeu.regler(jeu.call('next_season', { confirmed: true }));
}

function jusquAuMatch(jeu, model, garde = 150) {
  if (!model.meta.calendarCadence) { // cadence hebdomadaire : semaine sans match = on la clôt
    for (let w = 0; w < garde; w++) {
      model = saisonSuivante(jeu, jeu.regler(model));
      if (model.next) return model;
      model = jeu.call('finish_round');
    }
    assert.fail('aucun match en ' + garde + ' semaines');
  }
  for (let j = 0; j < garde; j++) {
    model = saisonSuivante(jeu, jeu.regler(model));
    if (model.meta.calendarCadence?.matchReady && model.next) return model;
    assert.equal(model.meta.calendarCadence?.canAdvance, true, 'journée autorisée (' + model.meta.calendarToday + ')');
    model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
  assert.fail('aucun jour de match en ' + garde + ' journées');
}

// Joue le match du jour : feuille, coup d'envoi, causeries ignorées, match délégué jusqu'au bout.
// `delegue: false` s'arrête après le coup d'envoi (direct).
function jouerLeMatch(jeu, model, { delegue = true } = {}) {
  // Rendez-vous du jour (point médical d'un blessé à l'entraînement, etc.) réglés avant le coup d'envoi.
  model = jeu.regler(model);
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  if (!model.selection.valid) model = jeu.call('promote_cover', { confirmed: true });
  // Blessure à la séance lancée par le coup d'envoi, poste vide que ni les pros ni le centre ne couvrent : le coup d'envoi
  // est refusé et annulé (séance comprise). Comme un manager : séance faite d'abord, point médical réglé, feuille
  // complétée, puis coup d'envoi.
  let depart = jeu.brut('begin_match');
  if (!depart.ok && /vacant|feuille/u.test(String(depart.error))) {
    if (!jeu.bridge.vm.run('S.trained')) jeu.call('train');
    model = jeu.regler(jeu.call('snapshot'));
    model = jeu.call('auto_lineup');
    if (!model.selection.valid) model = jeu.call('promote_cover', { confirmed: true });
    depart = jeu.brut('begin_match');
  }
  // Un rendez-vous du club (conseil : projection financière négative, etc.) né entre les commandes du jour : réglé, puis le coup d'envoi.
  if (!depart.ok && /Rendez-vous du club/u.test(String(depart.error))) {
    model = jeu.regler(jeu.call('snapshot'));
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    depart = jeu.brut('begin_match');
  }
  assert.equal(depart.ok, true, 'begin_match : ' + depart.error);
  model = skipMatchTalk(depart.model, jeu.call);
  if (!delegue) return model;
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  if (!model.meta.calendarCadence) return jeu.regler(jeu.call('finish_round'));
  if (model.live) model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
  return jeu.regler(model);
}

// Avance jusqu'à la semaine suivante (clôture de la journée).
function jusquALaSemaineSuivante(jeu, model, garde = 10) {
  if (!model.meta.calendarCadence) return model;
  const semaine = model.meta.week;
  for (let j = 0; j < garde && model.meta.week === semaine; j++) {
    model = jeu.regler(model);
    if (model.meta.week !== semaine) break;
    assert.equal(model.meta.calendarCadence?.canAdvance, true, 'clôture quotidienne autorisée');
    model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
  return jeu.regler(model);
}

// Joue `n` matchs du manager (délégués) ; renvoie le dernier modèle.
function jouer(jeu, model, n) {
  for (let k = 0; k < n; k++) {
    model = jusquAuMatch(jeu, model);
    model = jouerLeMatch(jeu, model);
    model = jusquALaSemaineSuivante(jeu, model);
  }
  return model;
}

module.exports = { ouvrir, creer, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante, jouer };
