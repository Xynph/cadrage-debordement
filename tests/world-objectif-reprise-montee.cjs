'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
const { vm } = jeu.bridge;
const objectif = model => model.clubLife.clubStrategy.board.objectives.find(o => o.type === 'rank');
const exporter = () => jeu.call('export').meta.exportText;
let montee, ancienneSauvegarde, ancienneRenforcee;

function preparerMontee() {
  const depart = creer(jeu, 14);
  assert.equal(objectif(depart).target, 6);
  jeu.call('preseason_advance', { fromDate: depart.meta.calendarToday, until: 'saison' });
  // Injection des scores sur les vraies affiches, sans jouer une saison.
  // Le club gagne ses matchs, y compris les finales nécessaires à la montée.
  assert.equal(vm.run(`(() => {
    const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), s => CDWorldCareer.active(s),
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const w = S.worldMode;
    const joues = new Set();
    for (let reste = w.fixtures; reste.length; reste = w.fixtures.filter(f => !joues.has(f.id))) {
      for (const f of reste) {
        const pair = [f.homeId, f.awayId];
        const gagnant = pair.includes(S.club) ? S.club : Math.min(...pair);
        const score = pair.map(id => id === gagnant ? 35 : 0);
        const tries = pair.map(id => id === gagnant ? 5 : 0);
        const stats = tries.map(n => ({ goals: 0, goalAttempts: 0, conversions: n, conversionAttempts: n, drops: 0 }));
        S.round = f.week;
        const r = CDWorldCareer.multiplex(S).entry(f, {
          pair, score, tries, stats, duration: 80, weather: 'Sec'
        });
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
    S.history.sort((a, b) => w.fixtures.findIndex(f => f.id === a.fixtureId) -
      w.fixtures.findIndex(f => f.id === b.fixtureId));
    S.worldManagement.champion = w.leagues.elite.champion;
    S.ending = 'La saison est terminée.';
    return w.movement.promoted.includes(S.club);
  })()`), true, 'le club de Pro D2 fait partie des promus');
  const saison = jeu.call('next_season', { confirmed: true });
  assert.equal(saison.meta.season, 2);
  assert.equal(saison.meta.leagueId, 'elite');
  vm.run(`{
    const autres = S.worldMode.leagues.elite.members.filter(id => id !== S.club);
    const noter = (id, note) => S.clubs[id].players.forEach(joueur => {
      joueur.rating = note;
      joueur.dev.potential = Math.max(note, joueur.dev.potential);
    });
    autres.forEach((id, i) => noter(id, i < 10 ? 80 : 60));
    noter(S.club, 70);
  }`);
  // Même jalon automatique qu'avant la correction du changement de division.
  vm.run(`{
    const b = S.nativeBoardCalendar;
    b.objectives = b.objectives.filter(o => o.type !== 'rank');
    S.nativeBoardCalendar = CDBoardCalendar.objective(b, {
      id: 'pres:2:14:rank', type: 'rank', target: 6,
      deadline: CDWorldCareer.sizing(S).maxRound, weight: 2
    });
  }`);
  vm.run('validateCareer(S)');
  ancienneSauvegarde = exporter();
  // Même jalon d'origine repris plus tard, après avoir porté l'effectif au premier rang de l'Élite.
  vm.run('S.clubs[S.club].players.forEach(j => { j.rating = 95; j.dev.potential = Math.max(95, j.dev.potential); }); validateCareer(S);');
  ancienneRenforcee = exporter();
  vm.run('S.nativeBoardCalendar.objectives.find(o => o.type === "rank").target = 11');
  montee = jeu.call('snapshot');
}

test.before(preparerMontee);

test('Une ancienne sauvegarde promue recalcule le jalon du président à la reprise', () => {
  const repris = jeu.call('import', { text: ancienneSauvegarde });
  assert.deepEqual(objectif(repris), {
    id: 'pres:2:14:rank', type: 'rank', target: 12, division: 'elite',
    deadline: objectif(montee).deadline, weight: 2, status: 'pending'
  });
  // Champion de Pro D2 : 13e du dernier classement final (12 maintenus devant lui), cible plafonnée au maintien.
  assert.equal(repris.clubLife.clubStrategy.board.rankLabel, 'Top 12');
  const reparateur = exporter();
  assert.deepEqual(objectif(jeu.call('import', { text: reparateur })), objectif(repris));
});

test('Monde : la cible d’une ancienne partie promue ne dépend pas de la date de reprise', () => {
  const tot = objectif(jeu.call('import', { text: ancienneSauvegarde }));
  const tard = objectif(jeu.call('import', { text: ancienneRenforcee }));
  assert.deepEqual(tard, tot, 'effectif renforcé avant la reprise : même cible');
  assert.equal(tard.target, 12);
});

test('Le plan après une montée poursuit la trajectoire de la nouvelle division', () => {
  const { board } = montee.clubLife.clubStrategy;
  assert.deepEqual(board.plan.map(saison => saison.objectives.find(o => o.label === 'rank').target),
    [11, 10, 10, 9, 8]);
});

test('Le Bureau lit le statut définitif du jalon avant la tendance au classement', () => {
  const verdict = JSON.parse(vm.run(`(() => {
    const b = JSON.parse(JSON.stringify(S.nativeBoardCalendar));
    b.objectives.find(o => o.type === 'rank').target = 11;
    const journal = CDBoardCalendar.review(b, {
      week: CDWorldCareer.sizing(S).maxRound, metrics: { rank: 12 }
    });
    const jalon = journal.state.objectives.find(o => o.type === 'rank');
    return JSON.stringify({ ...jalon, rank: 12 });
  })()`));
  assert.equal(verdict.status, 'missed');
  // Contrat de lecture du seul consommateur GDScript, contrôlé sans lancer Godot.
  const source = fs.readFileSync(path.join(__dirname,
    '../native/godot/ui/immersive08/office_priorites_groupe.gd'), 'utf8');
  const fonction = source.slice(source.indexOf('static func objective_status('));
  const final = fonction.indexOf('"Manqué"');
  assert.ok(final >= 0 && final < fonction.indexOf('"à portée"'),
    'Top 11 / 12e : le Bureau doit retenir « Manqué » avant « à portée »');
});

test.after(() => jeu.fermer());
