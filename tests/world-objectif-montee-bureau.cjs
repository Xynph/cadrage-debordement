'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { after, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');

const objectif = model => model.clubLife.clubStrategy.board.objectives.find(o => o.type === 'rank');
const plan = model => model.clubLife.clubStrategy.board.plan.map(s => s.objectives.find(o => o.label === 'rank').target);
const source = fichier => fs.readFileSync(path.join(__dirname, '../native/godot', fichier), 'utf8');
const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
const { run } = jeu.bridge.vm;
let montee;

before(() => {
  const depart = creer(jeu, 14);
  assert.equal(objectif(depart).target, 6);
  jeu.call('preseason_advance', { fromDate: depart.meta.calendarToday, until: 'saison' });
  // Les affiches, scores et finales suivent le calendrier du Monde. Le club de Pro D2 gagne chaque match.
  assert.equal(run(`(() => {
    const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const w = S.worldMode, joues = new Set();
    const entry = CDWorldCareer.multiplex(S).entry;
    for (let reste = w.fixtures; reste.length; reste = w.fixtures.filter(f => !joues.has(f.id))) {
      for (const f of reste) {
        const pair = [f.homeId, f.awayId];
        const gagnant = pair.includes(S.club) ? S.club : Math.min(...pair);
        const tries = pair.map(id => id === gagnant ? 5 : 0);
        const stats = tries.map(n => ({ ...makeStats(), conversions: n, conversionAttempts: n }));
        S.round = f.week;
        const r = entry(f, { pair, score: tries.map(n => n * 7), tries, stats, duration: 80, weather: 'Sec' });
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          r.winner = gagnant;
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(r);
        joues.add(f.id);
      }
      calendrier.planStages(S);
    }
    w.week = CDWorldCareer.sizing(S).maxRound;
    calendrier.sync(S);
    const ordre = new Map(w.fixtures.map((f, i) => [f.id, i]));
    S.history.sort((a, b) => ordre.get(a.fixtureId) - ordre.get(b.fixtureId));
    S.worldManagement.champion = w.leagues.elite.champion;
    S.ending = 'La saison est terminée.';
    return w.movement.promoted.includes(S.club);
  })()`), true);
  montee = jeu.call('next_season', { confirmed: true });
  assert.equal(montee.meta.season, 2);
  assert.equal(montee.meta.leagueId, 'elite');
});

after(() => jeu.fermer());

test('Monde : Saison suivante fixe la cible et le plan dès la montée', () => {
  const rank = run(`(() => {
    const classement = S.worldMode.leagues.elite.members.map(id => {
      const notes = S.clubs[id].players.map(p => p.rating).sort((a, b) => b - a).slice(0, 23);
      return { id, force: notes.reduce((a, b) => a + b, 0) / notes.length };
    }).sort((a, b) => b.force - a.force || a.id - b.id);
    return classement.findIndex(c => c.id === S.club) + 1;
  })()`);
  const cible = Math.min(12, rank <= 5 ? Math.max(1, rank - 1) : rank);
  assert.notEqual(cible, 6, 'la montée doit distinguer la cible du catalogue de celle du moteur');
  assert.equal(objectif(montee).target, cible);
  assert.equal(objectif(montee).division, 'elite');
  const horizon = Math.max(1, cible - 3);
  assert.deepEqual(plan(montee), Array.from({ length: 5 }, (_, i) => Math.round(cible + (horizon - cible) * i / 4)));
});

test('Monde : un jalon automatique ancien encore ouvert est repris en semaine 1', () => {
  jeu.regler(montee);
  run(`{
    CDPreseason.open(S);
    const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const entry = CDWorldCareer.multiplex(S).entry;
    const stats = [4, 3].map(goals => ({ ...makeStats(), goals, goalAttempts: goals }));
    for (const f of S.worldMode.fixtures.filter(f => f.week === 0)) {
      S.history.push(entry(f, { pair: [f.homeId, f.awayId], score: [12, 9], tries: [0, 0],
        stats, weather: 'Sec', duration: 80 }));
    }
    S.worldMode.week = 1;
    calendrier.planStages(S);
    calendrier.sync(S);
    const o = S.nativeBoardCalendar.objectives.find(j => j.type === 'rank');
    o.target = 6;
    delete o.division;
  }`);
  const ancien = jeu.call('export').meta.exportText;
  const reprise = jeu.call('import', { text: ancien });
  // Ancienne partie : l'effectif de la montée n'a pas été gardé, la cible suit le dernier classement final
  // (champion de Pro D2, 13e derrière les 12 maintenus : maintien visé), quelle que soit la date de reprise.
  assert.deepEqual(objectif(reprise), { ...objectif(montee), target: 12 });
  assert.deepEqual(plan(reprise), [12, 11, 11, 10, 9]);
});

test('Monde : le verdict Manqué alimente le texte visible de la tuile Saison', () => {
  const verdict = run(`(() => {
    const b = CDBoardCalendar.create('club-'+S.club, S.season);
    const o = CDBoardCalendar.objective(b, { id: 'rank', type: 'rank', target: 11, deadline: 1 });
    return CDBoardCalendar.review(o, { week: 1, metrics: { rank: 12 } }).state.objectives[0].status;
  })()`);
  assert.equal(verdict, 'missed');
  const groupe = source('ui/immersive08/office_priorites_groupe.gd');
  assert.match(groupe, /"missed": \["Manqué", "bad"\]/);
  const bureau = source('ui/immersive08/office_saison.gd');
  // Contrat de lecture GDScript : le verdict doit alimenter le libellé de la jauge, lui-même dessiné.
  assert.ok(/var libelle[^\n]*objectif\.trend[^\n]*"Manqué"[\s\S]*"id": "OfficeSeasonObjective", "libelle": libelle/.test(bureau),
    'le verdict Manqué alimente le libellé visible');
  assert.match(bureau, /D\.text\(parent, [^\n]*str\(j\.libelle\)/);
});

test('Monde : la carte de chargement lit la cible affichée dans le Club', () => {
  const { board } = montee.clubLife.clubStrategy;
  assert.equal(board.rankLabel, `Top ${objectif(montee).target}`);
  assert.notEqual(board.rankLabel, montee.club.goal);
  assert.match(source('ui/immersive08/club_conseil.gd'), /str\(board\.get\("rankLabel"/);
  const chargement = source('main_etat.gd');
  const bloc = chargement.slice(chargement.indexOf('static func command_wait_context('), chargement.indexOf('static func wait_division('));
  assert.ok(/get\("clubStrategy"[\s\S]*board\.get\("rankLabel"/.test(bloc), 'le chargement lit la cible du conseil');
  assert.match(bloc, /Objectif fixé par la direction : %s\." % objectif\.to_lower\(\)/);
});
