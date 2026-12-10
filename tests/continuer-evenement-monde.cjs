'use strict';
// « Continuer » jusqu'au prochain événement (advance_until_event, native/engine/continuer.cjs), carrière Monde
// (`world-champ`) démarrée le lundi 13 juillet 2026 (« Reprise des premiers clubs »), comme dans le jeu.
//   1. Règle d'arrêt (pure) : liste des arrêts, obligatoires jamais ignorables, réglages messages et blessures.
//   2. Une seule commande avance du 13/07 au jour du premier match quand aucun événement n'arrête la carrière
//      (rendez-vous du club coupés ici, comme dans tests/monde-harness.cjs, pour isoler le calendrier).
//   3. Arrêt sur un rendez-vous obligatoire : la commande suivante est refusée tant qu'il n'est pas réglé, sans
//      rien changer ; une fois réglé, Continuer repart.
//   4. Même graine : l'état de carrière, la graine et le profil écrit sont identiques à N « Jour suivant »
//      successifs, y compris en tranches partielles (réponses sans modèle, puis arrêt demandé par le joueur).
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const C = require('../native/engine/continuer.cjs');
const installerHorloge = require('./helpers/horloge-continuer.cjs');

const sha = text => crypto.createHash('sha256').update(text, 'utf8').digest('hex');
const fichier = dir => path.join(dir, 'PrototypeGodot', 'donnees.json');
const enregistre = dir => JSON.parse(fs.readFileSync(fichier(dir), 'utf8')).store['bdt-v1'];
const FACULTATIFS = Object.keys(C.STOPS).filter(k => !C.STOPS[k].mandatory);

test('Règle d’arrêt : obligatoires jamais ignorés, réglages des messages et des blessures', () => {
  const base = { today: '2026-09-01', matchReady: false, canAdvance: true, ended: false, live: false, meeting: null, press: false, pressIds: [],
    sceneActive: null, sceneIds: [], serial: 3, inbox: [], national: [], nationalTitles: {}, fixtures: 'f', next: { date: '2026-09-05', opponent: 'Rivaux' },
    starters: ['t1'], injured: [], names: { t1: 'Titulaire', r1: 'Remplaçant' }, tired: [], squad: 't1,r1', window: null, preseason: false };
  const o = C.validate({ fromDate: '2026-09-01' });
  assert.equal(C.detect(base, { ...base, today: '2026-09-02' }, o), null, 'jour sans événement');
  assert.equal(C.detect(base, { ...base, matchReady: true }, C.validate({ fromDate: '2026-09-01', stops: { ignorer: FACULTATIFS } })).kind, 'match');
  assert.equal(C.detect(base, { ...base, meeting: { kind: 'medical', id: 'm' } }, o).kind, 'rendez_vous');
  assert.equal(C.detect(base, { ...base, press: true }, o).kind, 'conference');
  assert.equal(C.detect(base, { ...base, fixtures: 'g' }, o).kind, 'calendrier', 'une rencontre déplacée arrête toujours (courrier de calendrier)');
  for (const kind of Object.keys(C.STOPS).filter(k => C.STOPS[k].mandatory))
    assert.throws(() => C.validate({ fromDate: '2026-09-01', stops: { ignorer: [kind] } }), /obligatoire/, kind + ' ne peut pas être ignoré');
  // Blessures : titulaires par défaut, tout l'effectif sur réglage.
  assert.equal(C.detect(base, { ...base, injured: ['r1'] }, o), null);
  assert.equal(C.detect(base, { ...base, injured: ['r1'] }, C.validate({ fromDate: '2026-09-01', stops: { blessures: 'effectif' } })).kind, 'blessure');
  assert.match(C.detect(base, { ...base, injured: ['t1'] }, o).detail, /Titulaire blessé \(titulaire\)/);
  // Messages : la routine ne coupe pas l'avance en mode « importants ».
  const point = { ...base, serial: 4, inbox: [{ n: 4, title: 'Le point de la semaine', kind: 'club' }] };
  assert.equal(C.detect(base, point, o), null);
  assert.equal(C.detect(base, point, C.validate({ fromDate: '2026-09-01', stops: { messages: 'tous' } })).kind, 'message');
  const offre = { ...base, serial: 4, inbox: [{ n: 4, title: 'Offre pour votre ailier', kind: 'recruitment' }] };
  assert.equal(C.detect(base, offre, o).kind, 'message');
  assert.equal(C.detect(base, offre, C.validate({ fromDate: '2026-09-01', stops: { messages: 'aucun' } })), null);
  // Gabi : fatigue des titulaires seulement à l'approche d'un match.
  assert.equal(C.detect(base, { ...base, tired: ['t1'] }, o).kind, 'fatigue');
  assert.equal(C.detect(base, { ...base, tired: ['t1'], next: { date: '2026-10-30', opponent: 'X' } }, o), null);
  // Offre reçue pour un joueur de l'effectif (S.economy.offers) : arrêt facultatif, actif par défaut.
  const offres = { ...base, offers: [{ id: 'o1', player: 'Remplaçant' }] };
  assert.equal(C.detect({ ...base, offers: [] }, offres, o).kind, 'offre');
  assert.match(C.detect({ ...base, offers: [] }, offres, o).detail, /Offre reçue pour Remplaçant/);
  assert.equal(C.detect(offres, offres, o), null, 'une offre déjà vue n’arrête plus');
  assert.equal(C.detect({ ...base, offers: [] }, offres, C.validate({ fromDate: '2026-09-01', stops: { ignorer: ['offre'] } })), null);
  // Prochain arrêt prévisible (info-bulle) : le plus proche de la rencontre, de la reprise et d'un rendez-vous en file.
  assert.deepEqual(C.plan(base, null, ['info']), { kind: 'match', date: '2026-09-05', opponent: 'Rivaux' });
  // Veille du match : arrêt informatif annoncé (toujours actif), avant le match lui-même.
  assert.deepEqual(C.plan(base), { kind: 'info', date: '2026-09-04', detail: 'veille du match contre Rivaux' });
  assert.deepEqual(C.plan(base, '2026-09-03'), { kind: 'reprise', date: '2026-09-03' });
  // Décision de la préparation : arrêt obligatoire le jour dû, annoncée avant la reprise du même jour.
  const due = C.detect(base, { ...base, decisions: ['amicaux'] }, C.validate({ fromDate: '2026-09-01', stops: { ignorer: FACULTATIFS } }));
  assert.equal(due.kind, 'decision');
  assert.match(due.detail, /programme des matchs amicaux/);
  assert.equal(C.detect({ ...base, decisions: ['amicaux'] }, { ...base, decisions: ['amicaux'] }, o), null, 'déjà signalée');
  assert.deepEqual(C.plan({ ...base, decisionNext: { date: '2026-09-03', detail: 'Programme des matchs amicaux' } }, '2026-09-03'),
    { kind: 'decision', date: '2026-09-03', detail: 'Programme des matchs amicaux' });
  // Éléments « À noter » : arrêt informatif toujours actif (pas de niveaux). Un seul arrêt par semaine (décision de
  // Léo, 18/11/2026) : semaine glissante de 7 jours depuis le premier élément, arrêt le jour du dernier, qui les
  // résume tous. L'ancien réglage `flux` est encore accepté et ignoré.
  const vus = { ...base, today: '2026-09-02', notes: ['retour:2026-09-02', 'amical:2026-09-02'],
    notesBrief: { 'retour:2026-09-02': '3 internationaux de retour (A, B)', 'amical:2026-09-02': 'amical 1/3 gagné 20-10 contre X' } };
  for (const f of [undefined, 'allege', 'equilibre', 'complet']) {
    const stop = C.detect({ ...base, notes: [] }, vus, C.validate({ fromDate: '2026-09-01', stops: f ? { flux: f } : {} }));
    assert.equal(stop.kind, 'a_noter', 'flux ' + f);
    assert.equal(stop.detail, 'Ta semaine de préparation : 3 internationaux de retour (A, B) · amical 1/3 gagné 20-10 contre X.');
  }
  // Un élément suivant dans la même semaine : pas d'arrêt ; il arrive le jour du dernier et cite toute la semaine.
  const lundi = { ...base, today: '2026-09-02', notes: ['stage:2026-09-02'], notesNext: [{ date: '2026-09-05', kind: 'amical' }] };
  assert.equal(C.detect({ ...base, notes: [] }, lundi, o), null, 'élément en attente de la fin de semaine');
  const samedi = { ...base, today: '2026-09-05', notes: ['stage:2026-09-02', 'amical:2026-09-05'], notesNext: [{ date: '2026-09-12', kind: 'amical' }] };
  assert.equal(C.detect(lundi, samedi, o).detail, 'Ta semaine de préparation : bilan du stage · compte rendu de match amical.');
  assert.equal(C.detect({ ...samedi, today: '2026-09-11', notes: samedi.notes }, { ...base, today: '2026-09-12', notes: [...samedi.notes, 'amical:2026-09-12'] }, o).kind, 'a_noter', 'semaine suivante : nouvel arrêt');
  assert.equal(C.detect(vus, vus, o), null, 'déjà vus');
  assert.equal(C.validate({ fromDate: '2026-09-01', stops: { flux: 'tout' } }).flux, undefined, 'ancien flux ignoré');
  assert.throws(() => C.validate({ fromDate: '2026-09-01', stops: { flux: 3 } }), /invalides/);
  const prevus = { ...base, notesNext: [{ date: '2026-09-02', kind: 'retour' }, { date: '2026-09-04', kind: 'veille' }] };
  assert.deepEqual(C.plan(prevus), { kind: 'a_noter', date: '2026-09-04', detail: 'retour des internationaux, veille de la 1re journée' });
  // « Doit répondre » arrête toujours et passe avant un élément à noter du même jour.
  const stop = C.detect({ ...base, notes: [] }, { ...vus, decisions: ['stage'] }, C.validate({ fromDate: '2026-09-01', stops: { ignorer: FACULTATIFS } }));
  assert.equal(stop.kind, 'decision');
  assert.equal(C.STOPS[stop.kind].mandatory, true);
  assert.throws(() => C.validate({ fromDate: '2026-09-01', stops: { ignorer: ['decision'] } }), /obligatoire/);
  assert.equal(C.plan({ ...prevus, decisionNext: { date: '2026-09-02', detail: 'Orientation du stage' } }).kind, 'decision');
  assert.equal(C.plan({ ...base, meeting: { kind: 'board', id: 'b' } }).kind, 'rendez_vous');
  assert.equal(C.plan({ ...base, next: null }), null);
  assert.throws(() => C.validate({ fromDate: '2026-09-01', maxDays: 0 }), /jours/);
  assert.throws(() => C.validate({ fromDate: '2026-09-01', inconnu: 1 }), /invalides/);
});

let racine, origine;
before(() => {
  // Une seule carrière Monde créée (étape coûteuse), copiée pour chaque essai.
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-continuer-'));
  origine = path.join(racine, 'origine');
  const jeu = M.ouvrir({ dataDir: origine });
  try {
    // Départ par défaut de l'écran de création : « Reprise des premiers clubs », lundi 13 juillet 2026.
    const m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    assert.equal(m.meta.calendarToday, '2026-07-13');
    jeu.call('save');
  } finally { jeu.bridge.close(); }
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

let copies = 0;
function copie() {
  const dir = path.join(racine, 'copie-' + (++copies));
  fs.cpSync(origine, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  return dir;
}
const ouvrir = (dir, extra = {}) => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, ...extra });

const avancer = (jeu, model, extra = {}) => jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, ...extra });

test('Une seule commande : du 13/07 au jour du premier match', { timeout: 1500000 }, () => {
  const dir = copie();
  // Presse non obligatoire (option du pont) et rendez-vous du club coupés (comme tests/monde-harness.cjs) : seul le
  // calendrier peut arrêter l'avance.
  const jeu = ouvrir(dir, { mandatoryPress: false });
  try {
    // Rendez-vous du club coupés (comme tests/monde-harness.cjs) : seul le calendrier peut arrêter l'avance.
    jeu.bridge.vm.run("{const d=nativeSystems.domain('clubMeetings');d.observe=()=>{};delete S.clubMeetings;}");
    let model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, '2026-07-13');
    // Décisions de la préparation prises d'avance (« La reprise ») : elles n'arrêtent plus l'avance.
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    const t = performance.now();
    model = avancer(jeu, model, { stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    const duree = performance.now() - t;
    const a = model.meta.advanceUntilEvent;
    console.log('13/07 → premier match en une commande :', a.days, 'jours,', Math.round(duree), 'ms ·', a.stop.detail);
    assert.equal(a.stop.kind, 'match', JSON.stringify(a));
    assert.equal(model.meta.calendarCadence.matchReady, true, 'le jour du match est atteint, jamais dépassé');
    assert.equal(model.next.date ?? model.meta.calendarToday, model.meta.calendarToday);
    // La première rencontre est désormais un amical (lot 4, « jouer les amicaux »).
    assert.ok(a.days > 14, 'plusieurs semaines avancées en une commande');
    // Sauvegarde garantie à l'arrêt : le profil écrit est la carrière en mémoire.
    assert.equal(jeu.call('export', { proof: true }).meta.exportRoundTripSha256, sha(enregistre(dir)));
    // Le match ne peut pas être sauté : Continuer est refusé le jour du match, comme « Jour suivant ».
    const refus = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /rencontre|amical/i);
    // Le prochain arrêt annoncé (info-bulle) était bien ce match.
    assert.equal(model.meta.continuePlan?.kind, 'match', JSON.stringify(model.meta.continuePlan));
    assert.equal(model.meta.continuePlan.date, model.meta.calendarToday);
    // Après le match (résultat confirmé, rencontre gardée jusqu'à la clôture de la semaine) : Continuer repart
    // sans s'arrêter aussitôt sur un faux « Avance impossible » (constaté le 16/11/2026 : 1 jour puis blocage).
    model = M.jouerLeMatch(jeu, model);
    const jourDuMatch = model.meta.calendarToday;
    model = avancer(jeu, model, { stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    const apres = model.meta.advanceUntilEvent;
    console.log('après le match :', apres.days, 'jours ·', apres.stop.kind, '·', apres.stop.detail);
    assert.notEqual(apres.stop.kind, 'blocage', JSON.stringify(apres));
    assert.ok(model.meta.calendarToday > jourDuMatch);
  } finally { jeu.bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Arrêt sur un rendez-vous obligatoire, refus tant qu’il n’est pas réglé', { timeout: 1500000 }, () => {
  const dir = copie();
  const jeu = ouvrir(dir);
  try {
    let model = jeu.call('snapshot');
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    model = avancer(jeu, model, { stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    // Les jours d'amical arrêtent aussi « Continuer » : le match joué, on repart jusqu'au rendez-vous.
    for (let i = 0; i < 4 && model.meta.advanceUntilEvent.stop.kind === 'match'; i++) {
      model = M.jouerLeMatch(jeu, model);
      model = avancer(jeu, model, { stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    }
    const a = model.meta.advanceUntilEvent;
    assert.equal(a.stop.kind, 'rendez_vous', JSON.stringify(a));
    assert.ok(model.clubLife.clubMeetings.scene, 'le rendez-vous est là, en Réception');
    const date = model.meta.calendarToday, avant = enregistre(dir);
    const refus = jeu.brut('advance_until_event', { fromDate: date });
    assert.equal(refus.ok, false, 'un rendez-vous obligatoire n’est jamais sauté');
    assert.equal(refus.model.meta.calendarToday, date);
    assert.equal(enregistre(dir), avant, 'rien n’est écrit');
    model = jeu.regler(refus.model);
    model = avancer(jeu, model, { maxDays: 1 });
    assert.notEqual(model.meta.calendarToday, date, 'une fois réglé, Continuer repart');
  } finally { jeu.bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Même graine : état et profil identiques à N « Jour suivant » successifs', { timeout: 2400000 }, () => {
  // Parcours A : « Arrêter » dans une première journée sans événement, puis Continuer en tranches partielles
  // jusqu'aux arrêts réels du jeu, rendez-vous réglés à chaque arrêt.
  // Chaque parcours dans sa propre fonction : un seul pont Monde vivant à la fois (machine de 8 Go).
  const finalA = (() => {
  const dirA = copie(), A = ouvrir(dirA);
  const dates = [];
  const avancerParTranche = fromDate => {
    const retablir = installerHorloge();
    try { return A.brut('advance_until_event', { fromDate, budgetMs: 1, partial: true }); }
    finally { retablir(); }
  };
  try {
    let model = A.regler(A.call('snapshot')), partielles = 0;
    // Du 13 au 14 juillet, l'avant-saison ne change que la date et la reprise du club n'est pas encore due.
    const fromDate = model.meta.calendarToday;
    assert.equal(fromDate, '2026-07-13');
    assert.equal(model.meta.calendarCadence?.preseason, true);
    assert.equal(model.clubLife.clubMeetings.scene, null, 'rendez-vous de création déjà réglés');
    assert.ok(model.meta.continuePlan?.date > '2026-07-14', 'pas d’arrêt prévu le 14 juillet');
    const tranche = avancerParTranche(fromDate);
    assert.equal(tranche.ok, true, tranche.error);
    assert.equal(tranche.model, null, 'la première journée répond sans modèle');
    assert.equal(tranche.progress?.today, '2026-07-14', 'la tranche avance d’un seul jour avant « Arrêter »');
    assert.equal(tranche.progress.days, 1);
    model = A.call('advance_until_event', { fromDate: tranche.progress.today, stop: true });
    assert.equal(model.meta.advanceUntilEvent.stop.kind, 'arret');
    assert.equal(model.meta.calendarToday, tranche.progress.today, 'seule la tranche déjà jouée est gardée');
    const profilArrete = sha(enregistre(dirA));
    assert.equal(A.call('export', { proof: true }).meta.exportRoundTripSha256, profilArrete, 'profil écrit à l’arrêt');
    dates.push([model.meta.calendarToday, model.meta.advanceUntilEvent.stop.kind]);
    for (let arret = 0; arret < 4; arret++) {
      model = A.regler(model);
      // Arrêté un jour d'amical : « Jour suivant » le laisse au staff (parcours B fait de même).
      if (model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical') model = A.regler(A.call('advance_day', { fromDate: model.meta.calendarToday }));
      let r = avancerParTranche(model.meta.calendarToday);
      while (r.ok && !r.model) {
        partielles++;
        assert.ok(r.progress?.today > model.meta.calendarToday, 'la date défile');
        r = avancerParTranche(r.progress.today);
      }
      assert.equal(r.ok, true, r.error);
      model = r.model;
      dates.push([model.meta.calendarToday, model.meta.advanceUntilEvent.stop.kind]);
    }
    console.log('arrêts :', JSON.stringify(dates), '· tranches partielles :', partielles);
    assert.ok(partielles > 0, 'des réponses partielles ont été reçues');
    assert.equal(A.call('export', { proof: true }).meta.exportRoundTripSha256, sha(enregistre(dirA)), 'profil écrit après les avances');
    return { etat: sha(A.bridge.vm.run('JSON.stringify(S)')), graine: A.bridge.vm.seed(), profil: sha(enregistre(dirA)), date: model.meta.calendarToday };
  } finally { A.bridge.close(); fs.rmSync(dirA, { recursive: true, force: true }); }
  })();
  // Parcours B : « Jour suivant » jour par jour, mêmes rendez-vous réglés aux mêmes jours.
  (() => {
  const dirB = copie(), B = ouvrir(dirB);
  try {
    let model = B.call('snapshot');
    for (let j = 0; j < 130 && model.meta.calendarToday !== finalA.date; j++) {
      model = B.regler(model);
      model = B.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    assert.equal(model.meta.calendarToday, finalA.date);
    const etat = B.bridge.vm.run('JSON.stringify(S)');
    assert.equal(sha(etat), finalA.etat, 'état de carrière identique');
    assert.equal(B.bridge.vm.seed(), finalA.graine, 'graine identique');
    assert.equal(sha(enregistre(dirB)), finalA.profil, 'profil écrit identique');
  } finally { B.bridge.close(); fs.rmSync(dirB, { recursive: true, force: true }); }
  })();
});
