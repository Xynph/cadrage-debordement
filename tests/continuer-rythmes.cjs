'use strict';
// Rythme d'avancée de « Continuer » (Express / Équilibré / Complet, 11/12/2026) : la liste, cas par cas, de ce qui
// arrête l'avance dans chacun des trois rythmes. Règle pure (continuer.cjs + continuer-arrets.json), sans Godot ni
// carrière : signaux `before` / `after` fabriqués à la main, comme la partie 1 de continuer-arrets-saison.cjs.
//   RYTHMES_TABLE=1 node tests/continuer-rythmes.cjs   affiche le tableau (cas x rythme).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const C = require('../native/engine/continuer.cjs');

const DEPART = '2026-09-01';
const reglages = (rythme, extra = {}) => C.validate({ fromDate: DEPART, stops: { ...(rythme ? { rythme } : {}), ...extra } });

// Jour d'arrivée : veille d'un match du club (le 10/10), rien de neuf par rapport à la veille (`hier`).
const base = { today: '2026-10-09', matchReady: false, canAdvance: true, ended: false, live: false, meeting: null, press: false, pressIds: [],
  sceneActive: null, sceneIds: [], serial: 3, inbox: [], national: [], nationalTitles: {}, fixtures: 'f', next: { date: '2026-10-10', opponent: 'Rivaux' },
  starters: ['t1'], injured: [], names: { t1: 'Titulaire', r1: 'Remplaçant' }, tired: [], squad: 't1,r1', window: null, preseason: false,
  round: 12, season: 1, leagueId: 'champ', phases: { champ: { phase: 'league', champion: null } }, longInjured: [], injuryWeeks: {}, missions: [] };
const hier = { ...base, today: '2026-10-08' };
const mail = (id, nature, priorite = 30) => ({ id, nature, priorite, type: 't', sujet: 'Sujet ' + id, expediteur: 'Exp', ecran: 'Bureau' });

// Ce que voit le joueur : la liste des arrêts du jour (principal puis file), un mot par arrêt.
const cle = s => s.kind === 'info' ? 'info:' + s.type + (s.type === 'courrier' ? ':' + s.nature : '') : s.kind;
const jouer = (cas, rythme) => C.arrets(cas.before || hier, cas.after, reglages(rythme, cas.reglages), cas.reprise || null);
const liste = r => [r.stop, ...r.queue].filter(Boolean).map(cle);

const RIEN = null;
// [nom, après, { express, equilibre, complet }, { before, reprise, reglages }]. Attendu = clé du premier arrêt, ou RIEN.
const tous = x => ({ express: x, equilibre: x, complet: x });
const OBLIGATOIRES = [
  ['match (jour de match)', { ...base, matchReady: true }, tous('match')],
  ['rendez-vous obligatoire', { ...base, meeting: { kind: 'board', id: 'b', completed: false } }, tous('rendez_vous')],
  ['décision de préparation', { ...base, decisions: ['stage'] }, tous('decision')],
  ['conférence de presse', { ...base, press: true }, tous('conference')],
  ['conversation (joueur qui veut parler)', { ...base, sceneActive: 's1' }, tous('conversation')],
  ['imprévu', { ...base, imprevu: { id: 'i1', detail: 'Un imprévu', heure: '10:00' } }, tous('imprevu')],
  ['semaine de doublon', { ...base, doublon: { cle: 'd1', raison: 'retour' } }, tous('doublon')],
  ['calendrier modifié', { ...base, fixtures: 'g' }, tous('calendrier')],
  ['blocage (saison terminée)', { ...base, ended: true }, tous('blocage')],
];
const FACULTATIFS = [
  ['invitation de presse', { ...base, pressIds: ['p1'] }, { express: RIEN, equilibre: 'invitation', complet: 'invitation' }],
  ['courrier international', { ...base, national: ['n1'], nationalTitles: { n1: 'Convocation' } }, { express: RIEN, equilibre: 'international', complet: 'international' }],
  ['blessure d’un titulaire', { ...base, injured: ['t1'] }, { express: RIEN, equilibre: 'blessure', complet: 'blessure' }],
  ['blessure d’un remplaçant', { ...base, injured: ['r1'] }, { express: RIEN, equilibre: RIEN, complet: 'blessure' }],
  ['mouvement d’effectif', { ...base, squad: 't1,r1,x9' }, { express: RIEN, equilibre: 'effectif', complet: 'effectif' }],
  ['marché des transferts bouge', { ...base, window: 'ouverte' }, { express: RIEN, equilibre: 'marche', complet: 'marche' }],
  ['offre pour un joueur', { ...base, offers: [{ id: 'o1', player: 'Titulaire' }] }, { express: RIEN, equilibre: 'offre', complet: 'offre' }],
  ['fatigue à 3 jours du match', { ...base, tired: ['t1'], next: { date: '2026-10-12', opponent: 'Rivaux' } }, { express: RIEN, equilibre: 'fatigue', complet: 'fatigue' }],
  ['fatigue à 12 jours du match', { ...base, tired: ['t1'], next: { date: '2026-10-21', opponent: 'Rivaux' } }, { express: RIEN, equilibre: RIEN, complet: 'fatigue' }],
  ['retour de blessure', { ...base, injured: [] }, { express: RIEN, equilibre: RIEN, complet: 'retour' }, { before: { ...hier, injured: ['r1'] } }],
  ['reprise de l’entraînement', { ...base }, { express: RIEN, equilibre: 'reprise', complet: 'reprise' }, { reprise: '2026-10-09' }],
  ['« À noter » (semaine de préparation)', { ...base, notes: ['stage:2026-10-09'], notesNext: [] }, { express: RIEN, equilibre: 'a_noter', complet: 'a_noter' }, { before: { ...hier, notes: [] } }],
  ['ouverture de la saison', { ...base, preseason: false }, { express: RIEN, equilibre: 'ouverture', complet: 'ouverture' }, { before: { ...hier, preseason: true } }],
  ['message important', { ...base, serial: 4, inbox: [{ n: 4, title: 'Offre de contrat' }] }, { express: RIEN, equilibre: 'message', complet: 'message' }],
  ['message de routine', { ...base, serial: 4, inbox: [{ n: 4, title: 'Le point de la semaine' }] }, { express: RIEN, equilibre: RIEN, complet: 'message' }],
];
const VEILLE = { id: 'champ:2026:league:5:1', opponent: 'Rivaux', home: true, competitionId: 'champ', phase: 'league', sheet: 23, sheetInjured: 0, form: 'VVDNV', rank: 3, ownRank: 6 };
const info = t => ({ express: RIEN, equilibre: 'info:' + t, complet: 'info:' + t });
const INFORMATIFS = [
  ['info : veille de match', { ...base, veille: VEILLE }, info('veille')],
  ['info : effectif trop juste', { ...base, court: { date: '2026-10-10', fixtureId: 'f1', youth: 1, slots: [{ slot: 's1', label: 'Talonneur', number: 2 }] } }, info('effectif_court')],
  ['info : lendemain de match', { ...base, lendemain: { id: 'x', opponent: 'Autres', home: false, us: 20, them: 13, injured: 1 } }, info('lendemain')],
  ['info : rapport médical (absence longue)', { ...base, longInjured: ['r1'], injuryWeeks: { r1: 6 } }, info('medical')],
  ['info : fin de phase', { ...base, phases: { champ: { phase: 'semi', champion: null } }, standing: { rank: 2, points: 70, played: 26, size: 14 } }, info('fin_phase')],
  ['info : mi-saison', { ...base, miSaison: { rank: 4, points: 30, played: 13, size: 14, goal: null } }, info('mi_saison')],
  ['info : marché dans une semaine (mercato)', { ...base }, info('mercato'), { before: { ...hier, round: 11 } }],
  ['info : rapport de recruteur', { ...base, missions: [{ id: 'mission-1', n: 2 }] }, info('recruteur')],
];
const ACTION = 'info:courrier:action';
const COURRIERS = [
  ['courrier de nature action', { ...base, courrier: [mail('m1', 'action', 12)] }, tous(ACTION)],
  ['courrier de nature info', { ...base, courrier: [mail('m2', 'info')] }, { express: RIEN, equilibre: 'info:courrier:info', complet: 'info:courrier:info' }],
  ['courrier de routine seul', { ...base, courrier: [mail('m3', 'routine', 8)] }, tous(RIEN)],
  ['courriers action + info + routine le même jour', { ...base, courrier: [mail('m1', 'action', 12), mail('m2', 'info'), mail('m3', 'routine', 8)] },
    { express: ACTION, equilibre: 'info:courrier:info', complet: 'info:courrier:info' }],
  ['veille + courrier d’action (Express ne garde que le courrier)', { ...base, veille: VEILLE, courrier: [mail('m1', 'action', 12)] },
    { express: ACTION, equilibre: 'info:veille', complet: 'info:veille' }],
  // Règle « un courrier est arrivé » (réglage courrier:true, règle du courrier du jeu) : Express ne s'arrête plus dessus.
  ['courrier arrivé en Réception, règle courrier:true', { ...base, boite: [{ id: 'b1', sujet: 'Un courrier' }] }, { express: RIEN, equilibre: 'message', complet: 'message' }, { reglages: { courrier: true } }],
  // Lettres du conseil (24/12/2026) : un avertissement, un ultimatum ou un renvoi se voit toujours, même en Express, même sans réponse attendue.
  ...['renvoi_avertissement', 'renvoi_mi_saison', 'renvoi_ultimatum', 'renvoi_conseil'].map(type => ['lettre du conseil : ' + type, { ...base, boite: [{ id: 'b2', sujet: 'Le conseil', type, expediteur: 'Le président' }] }, tous('info:courrier:info')]),
  ['lettre du conseil avec ignorer:[info]', { ...base, boite: [{ id: 'b2', sujet: 'Le conseil', type: 'renvoi_avertissement' }] }, tous('info:courrier:info'), { reglages: { ignorer: ['info'] } }],
  ['lettre du conseil déjà vue hier', { ...base, boite: [{ id: 'b2', sujet: 'Le conseil', type: 'renvoi_avertissement' }] }, tous(RIEN), { before: { ...hier, boite: [{ id: 'b2', sujet: 'Le conseil', type: 'renvoi_avertissement' }] } }],
  ['ultimatum qui attend une réponse : un seul arrêt', { ...base, boite: [{ id: 'm1', sujet: 'Ultimatum', type: 'renvoi_ultimatum' }], courrier: [mail('m1', 'action', 1)] }, tous(ACTION)],
  ['courrier arrivé en Réception, sans la règle', { ...base, boite: [{ id: 'b1', sujet: 'Un courrier' }] }, tous(RIEN)],
  ['courrier déjà vu hier, règle courrier:true', { ...base, boite: [{ id: 'b1', sujet: 'Un courrier' }] }, tous(RIEN), { before: { ...hier, boite: [{ id: 'b1', sujet: 'Un courrier' }] }, reglages: { courrier: true } }],
  // `ignorer` (outils, essais) reste respecté ; en Express, il ne retire pas le courrier qui attend une réponse.
  ['blessure de titulaire avec ignorer:[blessure]', { ...base, injured: ['t1'] }, tous(RIEN), { reglages: { ignorer: ['blessure'] } }],
  ['courrier d’action avec ignorer:[info]', { ...base, courrier: [mail('m1', 'action', 12)] }, { express: ACTION, equilibre: RIEN, complet: RIEN }, { reglages: { ignorer: ['info'] } }],
];
const CAS = [...OBLIGATOIRES, ...FACULTATIFS, ...INFORMATIFS, ...COURRIERS];
const contexte = c => ({ after: c[1], ...(c[3] || {}) });

test('Tableau : ce qui arrête « Continuer » dans chacun des trois rythmes', () => {
  assert.ok(CAS.length >= 40, 'le tableau couvre tous les cas listés');
  const lignes = [];
  for (const c of CAS) {
    for (const rythme of C.RYTHMES) assert.equal(liste(jouer(contexte(c), rythme))[0] ?? RIEN, c[2][rythme], `${c[0]} / ${rythme} : ${JSON.stringify(liste(jouer(contexte(c), rythme)))}`);
    lignes.push([c[0].padEnd(62), ...C.RYTHMES.map(r => (c[2][r] ? 'ARRETE' : '-').padEnd(8))].join(' '));
  }
  if (process.env.RYTHMES_TABLE === '1') console.log(['cas'.padEnd(62), ...C.RYTHMES.map(r => r.padEnd(8))].join(' ') + '\n' + lignes.join('\n'));
});

test('Équilibré : sans clé rythme ou avec rythme:equilibre, exactement l’ancien comportement', () => {
  const attendu = { fromDate: DEPART, maxDays: 120, budgetMs: 0, partial: false, stop: false, messages: 'importants', blessures: 'titulaires', ignorer: [] };
  assert.deepEqual(reglages(null), attendu, 'défaut : aucune clé en plus');
  assert.deepEqual(reglages('equilibre'), attendu, 'equilibre explicite : identique');
  assert.deepEqual(reglages('equilibre', { courrier: true }), { ...attendu, courrier: true });
  assert.deepEqual(reglages(null, { courrier: true }), { ...attendu, courrier: true });
  const reglé = { messages: 'tous', blessures: 'effectif', ignorer: ['marche', 'offre'] };
  assert.deepEqual(reglages('equilibre', reglé), { ...attendu, ...reglé });
  assert.deepEqual(reglages(null, reglé), reglages('equilibre', reglé));
  assert.equal('rythme' in reglages('equilibre'), false);
  assert.equal(C.RYTHME_DEFAUT, 'equilibre');
  assert.deepEqual([...C.RYTHMES].sort(), ['complet', 'equilibre', 'express']);
  // Mêmes arrêts (principal et file) et mêmes éléments d'info avec ou sans la clé, sur tous les cas du tableau.
  for (const c of CAS) {
    const cas = contexte(c), av = cas.before || hier;
    assert.deepEqual(jouer(cas, 'equilibre'), jouer(cas, null), c[0]);
    assert.deepEqual(C.informatifs(av, cas.after, reglages('equilibre', cas.reglages)), C.informatifs(av, cas.after, reglages(null, cas.reglages)), c[0]);
  }
});

test('Un arrêt obligatoire n’est jamais sauté, et `ignorer` ne peut pas le viser', () => {
  const obligatoires = Object.keys(C.STOPS).filter(k => C.STOPS[k].mandatory);
  assert.ok(obligatoires.length >= 9);
  for (const rythme of [null, ...C.RYTHMES]) {
    for (const k of obligatoires) assert.throws(() => reglages(rythme, { ignorer: [k] }), /obligatoire/, `${rythme} / ${k}`);
    assert.throws(() => reglages(rythme, { ignorer: ['inconnu'] }), /obligatoire ou inconnu/);
    for (const k of obligatoires) assert.ok(!reglages(rythme).ignorer.includes(k), `${rythme} : ${k} jamais ignoré d’office`);
  }
  // Express ignore tous les facultatifs (dont « retour » et « info »), aucun obligatoire.
  assert.deepEqual([...reglages('express').ignorer].sort(), Object.keys(C.STOPS).filter(k => !C.STOPS[k].mandatory).sort());
  assert.deepEqual(reglages('equilibre').ignorer, []);
  assert.deepEqual(reglages('complet').ignorer, []);
  // Un jour chargé : le match passe en premier dans les trois rythmes.
  const charge = { ...base, matchReady: true, injured: ['t1'], pressIds: ['p1'], squad: 'x', courrier: [mail('m1', 'action', 12)] };
  for (const rythme of C.RYTHMES) assert.equal(C.arrets(hier, charge, reglages(rythme)).stop.kind, 'match', rythme);
});

test('Réglage de rythme : forme validée', () => {
  for (const mauvais of ['turbo', 'Express', '', 42, true]) assert.throws(() => reglages(mauvais === '' ? null : mauvais, mauvais === '' ? { rythme: '' } : {}), /Rythme d’avancée inconnu/, String(mauvais));
  const exp = reglages('express'), comp = reglages('complet');
  assert.equal(exp.rythme, 'express');
  assert.equal(comp.rythme, 'complet');
  assert.equal(comp.messages, 'tous');
  assert.equal(comp.blessures, 'effectif');
  assert.equal('courrier' in reglages('express', { courrier: true }), false, 'Express : plus d’arrêt « un courrier est arrivé »');
  assert.equal(reglages('complet', { courrier: true }).courrier, true);
});

test('C.plan : en Express le prochain arrêt prévisible ne propose plus veille, mi-saison, reprise ni « À noter »', () => {
  const plan = (after, rythme, reprise = null) => C.plan(after, reprise, reglages(rythme).ignorer);
  const jour = (extra, today = '2026-10-05') => ({ ...base, today, next: { date: '2026-10-20', opponent: 'Rivaux' }, ...extra });
  const match = { kind: 'match', date: '2026-10-20', opponent: 'Rivaux' };
  // Mi-saison le lendemain du 06/10.
  let a = jour({ halfDate: '2026-10-06' });
  assert.deepEqual(plan(a, 'equilibre'), { kind: 'info', date: '2026-10-07', detail: 'mi-saison' });
  assert.deepEqual(plan(a, 'complet'), { kind: 'info', date: '2026-10-07', detail: 'mi-saison' });
  assert.deepEqual(plan(a, 'express'), match);
  // Veille du match.
  a = jour({}, '2026-10-18');
  assert.deepEqual(plan(a, 'equilibre'), { kind: 'info', date: '2026-10-19', detail: 'veille du match contre Rivaux' });
  assert.deepEqual(plan(a, 'express'), match);
  // Reprise de l'entraînement.
  a = jour({});
  assert.equal(plan(a, 'equilibre', '2026-10-06').kind, 'reprise');
  assert.equal(plan(a, 'complet', '2026-10-06').kind, 'reprise');
  assert.deepEqual(plan(a, 'express', '2026-10-06'), match);
  // « À noter ».
  a = jour({ notes: [], notesNext: [{ date: '2026-10-07', kind: 'stage' }] });
  assert.equal(plan(a, 'equilibre').kind, 'a_noter');
  assert.deepEqual(plan(a, 'express'), match);
  // Gardés en Express : le match, la décision, le rendez-vous.
  assert.deepEqual(plan(jour({}), 'express'), match);
  a = jour({ halfDate: '2026-10-06', decisionNext: { date: '2026-10-06', detail: 'amicaux' } });
  assert.deepEqual(plan(a, 'express'), { kind: 'decision', date: '2026-10-06', detail: 'amicaux' });
  assert.deepEqual(plan(a, 'equilibre'), plan(a, 'express'), 'la décision du 06 passe avant la mi-saison du 07');
  a = jour({ meeting: { kind: 'board', id: 'b', completed: false } });
  assert.deepEqual(plan(a, 'express'), { kind: 'rendez_vous', date: '2026-10-06', detail: 'Rendez-vous avec la direction' });
  assert.deepEqual(plan(a, 'equilibre'), plan(a, 'express'));
  // Sans réglage : plan = plan Équilibré.
  a = jour({ halfDate: '2026-10-06' });
  assert.deepEqual(C.plan(a), plan(a, 'equilibre'));
});

test('Complet : chaque message du jour a son arrêt, Équilibré n’en montre qu’un, Express aucun', () => {
  const inbox = [{ n: 6, title: 'Dernier courrier' }, { n: 5, title: 'Le point de la semaine' }, { n: 4, title: 'Premier courrier' }];
  const jour = { ...base, serial: 6, inbox };
  const details = r => [r.stop, ...r.queue].filter(Boolean).map(s => s.detail);
  const eq = C.arrets(hier, jour, reglages(null));
  assert.equal(details(eq).length, 1, 'Équilibré : un seul arrêt (routine écartée)');
  const co = C.arrets(hier, jour, reglages('complet'));
  assert.equal(co.stop.kind, 'message');
  assert.equal(co.stop.detail, eq.stop.detail, 'Complet commence par le même arrêt qu’Équilibré');
  assert.equal(co.queue.length, 2, 'Complet : les trois messages, un arrêt chacun');
  assert.deepEqual(new Set(details(co)), new Set(['Dernier courrier', 'Le point de la semaine', 'Premier courrier']));
  assert.equal(C.arrets(hier, jour, reglages('express')).stop, null, 'Express : aucun');
  // Un arrêt principal d'un autre genre passe d'abord ; les messages suivent le même jour, sans avancer.
  const blesse = { ...jour, injured: ['t1'] };
  const r = C.arrets(hier, blesse, reglages('complet'));
  assert.deepEqual([r.stop, ...r.queue].map(s => s.kind), ['blessure', 'message', 'message', 'message']);
  assert.deepEqual(C.arrets(hier, blesse, reglages(null)).queue, [], 'Équilibré : la blessure seule, le message du jour est dans la Réception');
  // Rien de neuf dans la boîte : rien en plus.
  assert.equal(C.arrets(hier, { ...base, serial: 3 }, reglages('complet')).stop, null);
});

test('Lettre de renvoi : vue aussi une fois sans club, le reste du courrier du club se tait', () => {
  const lettre = { id: 'b3', sujet: 'On s’arrête là', type: 'renvoi_conseil', expediteur: 'Le président' };
  const apres = C.pourLeManager({ ...base, sansClub: true, boite: [lettre, { id: 'b4', sujet: 'Un joueur', type: 'temps_de_jeu' }] });
  for (const rythme of C.RYTHMES) assert.deepEqual(liste(C.arrets(hier, apres, reglages(rythme))), ['info:courrier:info'], rythme);
  assert.deepEqual(apres.boite, [lettre]);
});

test('Poste pris : un arrêt « Prise de poste », jamais « calendrier modifié » ni mouvements de l’ancien club', () => {
  const sans = C.pourLeManager({ ...hier, sansClub: true });
  const apres = { ...base, clubNom: 'Rivaux', fixtures: 'g', squad: 'z1,z2', offers: [{ id: 'o9', player: 'Z' }] };
  for (const rythme of C.RYTHMES) {
    const r = C.arrets(sans, apres, reglages(rythme));
    assert.deepEqual([liste(r), r.stop.detail], [['info:prise_de_poste'], 'Tu prends en charge Rivaux.'], rythme);
    assert.deepEqual(liste(C.arrets(sans, { ...apres, matchReady: true }, reglages(rythme))), ['match', 'info:prise_de_poste'], rythme + ' : un match reste devant');
  }
});

test('Complet, tout est lu : les messages déjà lus ne reviennent pas sur place, les autres arrêts du jour restent', () => {
  const jour = { ...base, serial: 6, inbox: [{ n: 6, title: 'C' }, { n: 5, title: 'B' }, { n: 4, title: 'A' }], injured: ['t1'], veille: VEILLE, courrier: [mail('m1', 'action', 12)] };
  const { queue } = C.arrets(hier, jour, reglages('complet'));
  assert.deepEqual(queue.map(cle), ['info:veille', ACTION, 'message', 'message', 'message']);
  assert.deepEqual(C.fileRestante(queue, reglages('complet', { dejaLu: true })).map(cle), ['info:veille', ACTION]);
  assert.deepEqual(C.fileRestante(queue, reglages('complet')), queue, 'sans confirmation de lecture : comme avant');
  assert.equal('dejaLu' in reglages('complet', { dejaLu: false }), false);
  assert.throws(() => reglages('complet', { dejaLu: 'oui' }), /Réglages d’arrêt invalides/);
});

test('Vrai moteur, lendemain de match en Complet : aucun message sur place une fois tout lu', { timeout: 280000 }, () => {
  const M = require('./helpers/carriere-monde.cjs'), jeu = M.ouvrir({ testVm: true, partieJoueur: true, mandatoryPress: false });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' })), joue = false;
    const avancer = lu => jeu.call('advance_until_event', { fromDate: m.meta.calendarToday, stops: { rythme: 'complet', courrier: true, ...(lu ? { dejaLu: true } : {}) } });
    for (let i = 0; i < 30; i++) {
      if (m.meta.calendarCadence?.matchReady) { m = jeu.regler(M.jouerLeMatch(jeu, m)); joue = true; continue; }
      const avant = m.meta.calendarToday;
      m = avancer(false);
      if (joue && m.meta.calendarToday !== avant && m.meta.advanceUntilEvent.queued >= 6) break;
      m = jeu.regler(m);
    }
    const jour = m.meta.calendarToday, prevus = m.meta.advanceUntilEvent.queued, surPlace = [];
    assert.ok(prevus >= 6, 'lendemain de match chargé : ' + prevus);
    for (let i = 0; i < 25 && m.meta.calendarToday === jour; i++) { m = jeu.regler(m); m = avancer(true); if (m.meta.calendarToday === jour) surPlace.push(m.meta.advanceUntilEvent.stop.kind); }
    assert.ok(m.meta.calendarToday > jour, 'le temps repart');
    assert.ok(!surPlace.includes('message') && surPlace.length < prevus, JSON.stringify({ prevus, surPlace }));
    console.log('Arrêts sur place : ' + prevus + ' prévus, ' + surPlace.length + ' montrés');
  } finally { jeu.fermer(); }
});
