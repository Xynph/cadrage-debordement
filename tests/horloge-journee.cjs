'use strict';
// Heure de la journée façon FM (décision de Léo, 04/12/2026 ; native/engine/horloge.cjs, lot L1 du chantier
// « le temps qui défile ») : couche de présentation, jamais dans la carrière.
//   1. Règle pure : heures stables, dans la plage du type, arrêt de match une heure avant le coup d'envoi, suite
//      d'arrêts d'un même jour jamais en arrière.
//   2. Carrière Monde : le modèle porte l'heure courante et l'heure de chaque courrier du club (meta.horloge.courriers,
//      les courriers eux-mêmes restent tels quels) ; chaque arrêt de
//      « Continuer » porte son heure, l'horloge la prend, et ne recule jamais dans une même journée.
//   3. Rien dans la carrière (S) ni dans le profil écrit ; une partie rechargée reprend avec une heure au moins
//      égale à celle du dernier courrier reçu ce jour-là.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const H = require('../native/engine/horloge.cjs');
const DATA = require('../native/engine/horloge.json');
const C = require('../native/engine/continuer.cjs');
const M = require('./helpers/carriere-monde.cjs');

const min = h => Number(h.slice(0, 2)) * 60 + Number(h.slice(3));
const FACULTATIFS = Object.keys(C.STOPS).filter(k => !C.STOPS[k].mandatory);

// Contrôle « tous les courriers du jour sont arrivés » ; seule exception, courrier par courrier : un jour de match
// non joué (calendrier), l'heure du jour est plafonnée à l'avant-match (05/12).
function controleCourriersArrives(duJour, heure, jourDeMatchNonJoue, avantMatch) {
  assert.ok(duJour.every(h => h <= heure || (jourDeMatchNonJoue && heure === avantMatch)), 'tous les courriers du jour sont déjà arrivés (sauf plafond d’avant-match un jour de match non joué)');
}

test('Contrôle des courriers du jour : rouge un jour sans match, passe sous le plafond d’avant-match', () => {
  const c = h => min(h);
  assert.throws(() => controleCourriersArrives([c('15:00')], c('10:00'), false, null), 'jour sans match : courrier de 15:00 non arrivé à 10:00');
  assert.throws(() => controleCourriersArrives([c('15:00')], c('10:00'), false, c('10:00')), 'jour sans match, même avec une heure d’avant-match fournie');
  assert.throws(() => controleCourriersArrives([c('15:00')], c('10:00'), true, c('20:00')), 'jour de match mais heure différente de l’avant-match');
  controleCourriersArrives([c('15:00')], c('10:00'), true, c('10:00'));
  controleCourriersArrives([c('09:30')], c('10:00'), false, null);
});

test('Règle pure : heures stables, dans leur plage, jamais en arrière', () => {
  for (const [nom, groupe] of [['courrier', DATA.courrier], ['arrets', DATA.arrets], ['infos', DATA.infos]])
    for (const [cle, [a, b]] of Object.entries(groupe)) assert.ok(H.valide(a) && H.valide(b) && min(a) <= min(b), nom + '.' + cle);
  for (const kind of Object.keys(C.STOPS).filter(k => k !== 'match' && k !== 'info')) assert.ok(DATA.arrets[kind], 'plage pour l’arrêt ' + kind);
  for (const type of Object.keys(C.ARRETS.types).filter(t => t !== 'courrier')) assert.ok(DATA.infos[type], 'plage pour l’info ' + type);

  const mail = { id: 'mail-42', date: '2026-09-05', categorie: 'infirmerie' };
  const h = H.heureCourrier(mail);
  assert.equal(h, H.heureCourrier({ ...mail }), 'même courrier, même heure');
  assert.ok(min(h) >= min(DATA.courrier.infirmerie[0]) && min(h) <= min(DATA.courrier.infirmerie[1]), h);
  assert.equal(min(h) % DATA.pasMinutes, 0);
  const heures = new Set(Array.from({ length: 40 }, (_, i) => H.heureCourrier({ ...mail, id: 'mail-' + i, categorie: 'transferts' })));
  assert.ok(heures.size > 5, 'les courriers d’un jour s’échelonnent');

  assert.equal(H.heureArret({ kind: 'match' }, '2026-09-06', { coupDEnvoi: '21:05' }), '20:05');
  assert.equal(H.heureArret({ kind: 'match' }, '2026-09-06', {}), '14:00', 'coup d’envoi inconnu : 15:00');
  assert.equal(H.heureArret({ kind: 'info', type: 'courrier', mail: 'mail-42' }, '2026-09-05', { heureMail: id => id === 'mail-42' ? h : null }), h,
    'un arrêt sur un courrier prend l’heure du courrier');
  const veille = H.heureArret({ kind: 'info', type: 'veille', detail: 'x' }, '2026-09-05');
  assert.ok(min(veille) >= min(DATA.infos.veille[0]) && min(veille) <= min(DATA.infos.veille[1]));

  assert.deepEqual(H.enchainer(['20:05', '18:00', '18:30']), ['20:05', '20:10', '20:15']);
  assert.deepEqual(H.enchainer(['10:00', '12:00'], '11:00'), ['11:05', '12:00']);
  assert.equal(H.heureDuJour('2026-09-05', []), DATA.debutJournee);
  assert.equal(H.heureDuJour('2026-09-05', ['08:30', '15:10', 'x']), '15:10');
});

let racine, origine;
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-horloge-'));
  origine = path.join(racine, 'origine');
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

test('Carrière Monde : heure courante, heure des courriers et des arrêts, rien dans la carrière', { timeout: 1800000 }, () => {
  let jeu = M.ouvrir({ dataDir: origine, deferredCommits: true, testVm: true, mandatoryPress: false });
  let model;
  try {
    model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    assert.deepEqual({ ...model.meta.horloge, courriers: undefined }, { date: model.meta.calendarToday, heure: DATA.debutJournee, version: DATA.version, courriers: undefined }, 'début de journée');
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });

    // Arrêts par défaut : chaque arrêt a une heure, l'horloge la prend, jamais en arrière le même jour.
    let vus = 0, jour = null, derniere = -1;
    for (let i = 0; i < 25 && vus < 8; i++) {
      model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
      const a = model.meta.advanceUntilEvent, hz = model.meta.horloge;
      assert.ok(H.valide(a.stop.heure), 'heure de l’arrêt : ' + JSON.stringify(a.stop));
      assert.equal(hz.date, model.meta.calendarToday);
      assert.equal(hz.heure, a.stop.heure, 'l’horloge est à l’heure de l’arrêt');
      if (hz.date === jour) assert.ok(min(hz.heure) > derniere, 'le temps ne recule pas : ' + hz.heure);
      jour = hz.date; derniere = min(hz.heure); vus++;
      for (const m of model.clubLife?.clubMail?.mails || []) {
        assert.ok(H.valide(hz.courriers[m.id]), 'courrier sans heure : ' + m.id);
        assert.ok(!('heure' in m), 'le courrier projeté reste tel quel (empreintes inchangées)');
      }
      if (a.stop.kind === 'match') break;
      if (a.stop.kind === 'rendez_vous' || a.stop.kind === 'conversation' || a.stop.kind === 'decision') break;
    }
    assert.ok(vus >= 2, 'plusieurs arrêts observés');

    // Jusqu'au match : arrêt une heure avant le coup d'envoi.
    if (model.meta.advanceUntilEvent.stop.kind !== 'match') {
      jeu.bridge.vm.run("{const d=nativeSystems.domain('clubMeetings');d.observe=()=>{};delete S.clubMeetings;}");
      model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    }
    const stop = model.meta.advanceUntilEvent.stop;
    if (stop.kind === 'match') {
      const ko = jeu.bridge.vm.run(`(()=>{const f=CDWorldCareer.userFixture(S);return f?nativeWorldSchedule(f,CDWorldCareer.edition(S).registry).kickoffLocal:null})()`);
      console.log('arrêt de match :', stop.heure, '· coup d’envoi', ko);
      if (H.valide(ko)) assert.equal(min(stop.heure), Math.max(min(DATA.debutJournee), min(ko) - DATA.avantCoupDEnvoi));
    }

    // Rien dans la carrière : aucun champ d'heure ni d'horloge.
    const etat = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S)'));
    assert.ok((etat.clubMail?.mails || []).every(m => !('heure' in m)), 'aucune heure écrite dans le courrier de la carrière');
    assert.equal(etat.horloge, undefined);
    jeu.call('save');
  } finally { jeu.bridge.close(); }

  // Rechargée : heure au moins égale au dernier courrier reçu ce jour-là (rien n'est perdu ni caché).
  fs.rmSync(path.join(origine, 'PrototypeGodot', 'profil.lock'), { force: true });
  jeu = M.ouvrir({ dataDir: origine, deferredCommits: true, testVm: true, mandatoryPress: false });
  try {
    const recharge = jeu.call('snapshot');
    assert.equal(recharge.meta.calendarToday, model.meta.calendarToday, 'même jour après rechargement');
    const duJour = (recharge.clubLife?.clubMail?.mails || []).filter(m => m.date === recharge.meta.calendarToday).map(m => min(recharge.meta.horloge.courriers[m.id]));
    assert.ok(H.valide(recharge.meta.horloge.heure));
    const jourDeMatchNonJoue = !!recharge.meta.calendarCadence?.matchReady;
    const avantMatch = jourDeMatchNonJoue ? min(H.heureArret({ kind: 'match' }, recharge.meta.calendarToday, { coupDEnvoi: jeu.bridge.vm.run(`(()=>{const f=CDWorldCareer.userFixture(S);return f?nativeWorldSchedule(f,CDWorldCareer.edition(S).registry).kickoffLocal:null})()`) })) : null;
    controleCourriersArrives(duJour, min(recharge.meta.horloge.heure), jourDeMatchNonJoue, avantMatch);
  } finally { jeu.bridge.close(); }
});

// Arrivée d'une avance arrêtée par le joueur ({stop:true}, arrêt « arret ») : l'heure ne doit pas retomber à 09:00 sous
// des courriers du jour déjà reçus (04/12 : bouton « MESSAGES 2 », fenêtre Traitement vide).
test('Avance arrêtée par le joueur : heure à l’arrivée au moins celle du dernier courrier du jour, identique après rechargement', { timeout: 1800000 }, () => {
  const installerHorloge = require('./helpers/horloge-continuer.cjs');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-horloge-arrivee-'));
  const visibles = model => {
    const hz = model.meta.horloge;
    return (model.clubLife?.clubMail?.mails || []).filter(m => m.date === model.meta.calendarToday && min(hz.courriers[m.id]) <= min(hz.heure)).map(m => m.id).sort();
  };
  let jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });
  let arrivee = null;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    for (let essai = 0; essai < 12 && !arrivee; essai++) {
      model = jeu.regler(model);
      for (const decision of model.clubLife?.reprise?.due || []) model = jeu.regler(jeu.call('reprise_decide', { decision, option: 'equilibre' }));
      if (model.meta.calendarCadence?.matchReady && model.next) { model = M.jouerLeMatch(jeu, model); continue; }
      const retablir = installerHorloge(1);
      let r;
      try {
        r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday, budgetMs: 1, partial: true });
        for (let k = 0; k < 200 && r.ok && r.model === null; k++) {
          const tardif = (r.progress.messages || []).some(c => c.date === r.progress.today && min(c.heure) > min(DATA.debutJournee));
          if (tardif && r.progress.days > 0) {
            r = jeu.brut('advance_until_event', { fromDate: r.progress.today, stop: true });
            break;
          }
          r = jeu.brut('advance_until_event', { fromDate: r.progress.today, budgetMs: 1, partial: true });
        }
      } finally { retablir(); }
      assert.equal(r.ok, true, r.error);
      model = r.model;
      const stop = model.meta.advanceUntilEvent?.stop;
      const dates = (model.clubLife?.clubMail?.mails || []).filter(m => m.date === model.meta.calendarToday).map(m => min(model.meta.horloge.courriers[m.id]));
      if (stop?.kind === 'arret' && dates.length && Math.max(...dates) > min(DATA.debutJournee)) arrivee = model;
      const scene = jeu.bridge.vm.run('S.sceneInvitations?.activeId||null');
      if (scene) model = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
    }
    assert.ok(arrivee, 'une arrivée arrêtée par le joueur avec un courrier du jour plus tardif que le début de journée');
    const hz = arrivee.meta.horloge, tard = Math.max(...(arrivee.clubLife.clubMail.mails || []).filter(m => m.date === arrivee.meta.calendarToday).map(m => min(hz.courriers[m.id])));
    assert.ok(min(hz.heure) >= tard, `heure à l’arrivée ${hz.heure} < dernier courrier du jour ${tard}`);
    assert.equal(arrivee.meta.advanceUntilEvent.stop.heure, hz.heure, 'l’arrêt et l’horloge disent la même heure');
    const avant = { heure: hz.heure, visibles: visibles(arrivee), jour: arrivee.meta.calendarToday };
    assert.equal(avant.visibles.length, (arrivee.clubLife.clubMail.mails || []).filter(m => m.date === avant.jour).length, 'tous les courriers du jour sont visibles à l’arrivée');
    jeu.call('save');
    jeu.bridge.close();
    fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });
    const recharge = jeu.call('snapshot');
    assert.equal(recharge.meta.calendarToday, avant.jour);
    assert.equal(recharge.meta.horloge.heure, avant.heure, 'même heure après rechargement');
    assert.deepEqual(visibles(recharge), avant.visibles, 'mêmes courriers visibles après rechargement');
  } finally { try { jeu.bridge.close(); } catch {} fs.rmSync(dir, { recursive: true, force: true }); }
});

// Jour de match du club, match pas encore joué : jamais une heure après l'arrêt d'avant-match de « Continuer »
// (une heure avant le coup d'envoi), ni en « Jour suivant », ni en « Continuer », ni après rechargement (05/12).
test('Jour de match : heure plafonnée à l’avant-match (Jour suivant, Continuer, rechargement)', { timeout: 1800000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-horloge-match-'));
  const coupDEnvoi = jeu => jeu.bridge.vm.run(`(()=>{const f=CDWorldCareer.userFixture(S);return f?nativeWorldSchedule(f,CDWorldCareer.edition(S).registry).kickoffLocal:null})()`);
  const plafond = ko => H.heureArret({ kind: 'match' }, '2026-09-19', { coupDEnvoi: ko });
  const ouvrir = () => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });
  let jeu = ouvrir(), ko, cap, jour;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    // (3) Continuer jusqu'au match : arrêt d'avant-match, heure = plafond.
    model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    for (let i = 0; i < 40 && model.meta.advanceUntilEvent?.stop?.kind !== 'match'; i++) {
      model = jeu.regler(model);
      if (model.meta.calendarCadence?.matchReady) break;
      model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    }
    assert.ok(model.meta.calendarCadence?.matchReady, 'jour de match atteint');
    jour = model.meta.calendarToday; ko = coupDEnvoi(jeu); cap = H.heureArret({ kind: 'match' }, jour, { coupDEnvoi: ko });
    assert.ok(H.valide(ko), 'coup d’envoi connu : ' + ko);
    if (model.meta.advanceUntilEvent?.stop?.kind === 'match') assert.ok(min(model.meta.horloge.heure) <= min(cap), `Continuer : ${model.meta.horloge.heure} > avant-match ${cap}`);
    jeu.call('save');
    jeu.bridge.close();

    // (1) Jour suivant jusqu'à la veille puis le jour de match : heure ≤ avant-match tant que le match n'est pas joué.
    fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu = ouvrir();
    model = jeu.call('snapshot');
    assert.ok(min(model.meta.horloge.heure) <= min(cap), `rechargement : ${model.meta.horloge.heure} > avant-match ${cap}`);
  } finally { try { jeu.bridge.close(); } catch {} }

  // Chemin « Jour suivant » (hors Continuer), carrière neuve : on avance jour par jour jusqu'au jour de match.
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  jeu = ouvrir();
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    let atteint = false;
    for (let i = 0; i < 80 && !atteint; i++) {
      model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
      if (model.meta.calendarCadence?.matchReady && model.meta.calendarToday === jour) {
        atteint = true;
        assert.ok(min(model.meta.horloge.heure) <= min(cap), `Jour suivant : ${model.meta.horloge.heure} > avant-match ${cap}`);
        jeu.call('save');
      }
    }
    assert.ok(atteint, 'jour de match atteint par « Jour suivant » : ' + jour);
    jeu.bridge.close();
    fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu = ouvrir();
    const recharge = jeu.call('snapshot');
    assert.equal(recharge.meta.calendarToday, jour);
    assert.ok(min(recharge.meta.horloge.heure) <= min(cap), `Jour suivant rechargé : ${recharge.meta.horloge.heure} > avant-match ${cap}`);
  } finally { try { jeu.bridge.close(); } catch {} fs.rmSync(dir, { recursive: true, force: true }); }
});
