'use strict';
// Compétitions › Statistiques (choix de Léo du 07/12/2026, trois maquettes « Joueurs », « Clubs », « Saison ») :
// projection moteur en lecture seule `competition_stats` (native/engine/stats-competition.cjs), carrière Monde.
//  1. calcul pur sur un état de synthèse : sommes des clubs, possession ramenée à la part, drops et essai de pénalité
//     retirés, vieille carrière (7 totaux : champs absents à null), championnat inconnu, rien de modifié ;
//  2. vrai jeu : avant la 1re journée (rien joué), puis après trois journées : état S inchangé, sommes des clubs égales
//     à l'historique, rang de la dernière journée égal au classement officiel, totaux des joueurs égaux aux notes de match ;
//     paramètres invalides refusés.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const Stats = require('../native/engine/stats-competition.cjs');

const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')'));

test('Statistiques de compétition : calcul pur (synthèse)', () => {
  const resultat = (round, pair, score, tries, stats) => ({ season: 2, competitionId: 'x', phase: 'league', competitionRound: round, pair, score, tries, stats });
  const feuille = (o) => ({ possession: 30, territory: 50, scrums: 10, scrumsWon: 8, lineouts: 12, lineoutsWon: 9, penalties: 7, yellows: 1, conversions: 3, conversionAttempts: 4, goals: 3, goalAttempts: 4, ...o });
  const s = {
    season: 2,
    worldMode: { leagues: { x: { members: [0, 1, 2] } }, fixtures: [0, 1, 2, 3].map(k => ({ competitionId: 'x', phase: 'league', competitionRound: k })) },
    history: [
      resultat(0, [0, 1], [20, 10], [2, 1], [feuille({ possession: 60, penaltyTries: 1 }), feuille({ possession: 40, drops: 1, dropAttempts: 2 })]),
      resultat(1, [2, 0], [15, 15], [1, 1], null),
      { season: 1, competitionId: 'x', phase: 'league', competitionRound: 0, pair: [0, 1], score: [50, 0] },
      { season: 2, competitionId: 'coupe', phase: 'league', competitionRound: 0, pair: [0, 1], score: [50, 0] },
    ],
    clubs: [
      { players: [{ id: 'p1-3-1', name: 'Un', pos: 'Ailier', age: 24 }, { id: 'vieux', name: 'Vieux', pos: 'Talonneur', age: 30 }, { id: 'muet', name: 'Muet', pos: 'Pilier', age: 22 }] },
      { players: [] }, { players: [] },
    ],
    matchNotes: { saison: 2, joueurs: { 'p1-3-1': { s: [2, 130, 160, 1, 9, 80, 1, 4, 2, 1, 12, 3, 3, 4], f: [62, 68] }, vieux: { s: [1, 60, 80, 0, 5, 10, 0], f: [60] }, muet: { s: [0, 0, 0, 0, 0, 0, 0], f: [] } } },
  };
  const avant = JSON.stringify(s);
  const ordre = (vue) => [0, 1, 2].map(id => ({ clubId: id, pts: vue.history.filter(r => r.season === 2 && r.competitionId === 'x').reduce((n, r) => n + (r.pair.includes(id) ? (r.score[r.pair.indexOf(id)] > r.score[1 - r.pair.indexOf(id)] ? 4 : r.score[0] === r.score[1] ? 2 : 0) : 0), 0) }))
    .sort((a, b) => b.pts - a.pts || a.clubId - b.clubId).map((r, i) => ({ ...r, rank: i + 1 }));
  const W = { rows: (vue, id, saison) => { assert.equal(id, 'x'); assert.equal(saison, 2); return ordre(vue); } };
  const r = Stats.collecte(s, W, { league: 'x' });
  assert.equal(JSON.stringify(s), avant, 'rien n’est modifié');
  assert.equal(r.disponible, true);
  assert.equal(r.journees, 4, 'quatre journées au calendrier');
  assert.equal(r.jouees, 2, 'deux journées jouées');
  const c0 = r.clubs.find(c => c.id === 0), c1 = r.clubs.find(c => c.id === 1);
  assert.deepEqual([c0.matchs, c0.pour, c0.contre, c0.victoires, c0.nuls, c0.essais, c0.essaisContre, c0.feuilles], [2, 35, 25, 1, 1, 3, 2, 1], 'club 0 : saison et championnat seuls');
  assert.equal(c0.possession, 0.6, 'possession ramenée à la part');
  assert.equal(c0.transformations, 2, 'essai de pénalité retiré des transformations');
  assert.equal(c0.transformationsTentees, 3);
  assert.equal(c1.butsPenalite, 2, 'drop retiré des buts de pénalité');
  assert.equal(c1.butsPenaliteTentes, 2);
  assert.equal(c1.drops, 1);
  assert.deepEqual(r.trajectoires[0], [1, 1], 'rang de la journée 1 puis 2');
  assert.deepEqual(r.trajectoires[2], [3, 2]);
  assert.equal(r.joueurs.length, 2, 'joueur sans match écarté');
  const un = r.joueurs.find(j => j.id === 'p1-3-1'), vieux = r.joueurs.find(j => j.id === 'vieux');
  assert.deepEqual([un.points, un.essais, un.plaquages, un.buts, un.butsTentes, un.club, un.portraitIndex], [12, 1, 9, 3, 4, 0, 3]);
  assert.deepEqual(un.forme, [6.2, 6.8]);
  assert.equal(vieux.matchs, 1);
  assert.equal(vieux.points, null, 'vieille carrière : champ absent à null, jamais inventé');
  assert.equal(vieux.franchissements, null);
  assert.equal(Stats.collecte(s, W, { league: 'inconnu' }).disponible, false, 'championnat hors Monde : rien');
  assert.equal(Stats.collecte({ ...s, matchNotes: { saison: 1, joueurs: s.matchNotes.joueurs } }, W, { league: 'x' }).joueurs.length, 0, 'notes d’une autre saison : aucun total');
  // Coupe d'Europe à poules : clubs des poules, toutes phases pour les sommes, rang dans la poule par journée de poule.
  const sc = {
    season: 2,
    worldMode: { leagues: {}, europe: { champions: { pools: [[0, 1], [2, 3]] } }, fixtures: [0, 1].map(k => ({ competitionId: 'champions', phase: 'pool', competitionRound: k })) },
    history: [
      { season: 2, competitionId: 'champions', phase: 'pool', poolId: 0, competitionRound: 0, pair: [0, 1], score: [10, 20] },
      { season: 2, competitionId: 'champions', phase: 'pool', poolId: 1, competitionRound: 0, pair: [2, 3], score: [30, 3] },
      { season: 2, competitionId: 'champions', phase: 'quarter', competitionRound: 5, pair: [1, 2], score: [12, 9] },
    ],
    clubs: [{ players: [] }, { players: [] }, { players: [] }, { players: [] }],
  };
  const Wc = { cupTables: (vue, id) => { assert.equal(id, 'champions'); return [[{ clubId: 1 }, { clubId: 0 }], [{ clubId: 2 }, { clubId: 3 }]]; } };
  const coupe = Stats.collecte(sc, Wc, { league: 'champions' });
  assert.equal(coupe.disponible, true, 'coupe à poules : statistiques disponibles');
  assert.equal(coupe.coupe, true);
  assert.deepEqual(coupe.poules, [[0, 1], [2, 3]]);
  assert.equal([coupe.journees, coupe.jouees].join(), '2,1', 'journées de poule');
  assert.deepEqual([coupe.clubs.find(c => c.id === 1).matchs, coupe.clubs.find(c => c.id === 1).pour], [2, 32], 'phase finale comptée dans les sommes');
  assert.deepEqual([coupe.trajectoires[0], coupe.trajectoires[1], coupe.trajectoires[3]], [[2], [1], [2]], 'rang dans la poule');
  assert.throws(() => Stats.valider({ league: 'x', club: 1 }), /invalides/);
  assert.throws(() => Stats.valider({ league: 3 }), /invalides/);
});

test('Statistiques de compétition : vrai jeu, lecture seule, sommes et classement officiel', { timeout: 900000 }, () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-competition-'));
  try {
    const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, dataDir });
    try {
      let model = M.creer(jeu, 0);
      const ligue = model.leagues.find(l => l.rows.some(r => r.id === 0)).id;
      const ouverture = jeu.brut('competition_stats', { league: ligue });
      assert.equal(ouverture.ok, true, ouverture.error);
      const o = ouverture.model.competitionStats;
      assert.equal(o.disponible, true);
      assert.equal(o.jouees, 0, 'première journée : rien joué');
      assert.ok(o.journees >= 10, 'journées au calendrier : ' + o.journees);
      assert.ok(o.clubs.every(c => c.matchs === 0) && Object.values(o.trajectoires).every(t => t.length === 0));
      model = M.jouer(jeu, model, 3);
      const etat = jeu.bridge.vm.run('JSON.stringify(S)');
      const reponse = jeu.brut('competition_stats', { league: ligue });
      assert.equal(reponse.ok, true, reponse.error);
      assert.equal(jeu.bridge.vm.run('JSON.stringify(S)'), etat, 'lecture seule : S inchangé');
      const st = reponse.model.competitionStats;
      assert.ok(st.jouees >= 2, 'journées jouées : ' + st.jouees);
      const saison = lire(jeu, 'S.season');
      const joues = lire(jeu, 'S.history').filter(r => r.season === saison && r.competitionId === ligue && r.phase === 'league');
      for (const c of st.clubs) {
        const siens = joues.filter(r => r.pair.includes(c.id));
        assert.equal(c.matchs, siens.length, 'matchs du club ' + c.id);
        assert.equal(c.pour, siens.reduce((n, r) => n + r.score[r.pair.indexOf(c.id)], 0), 'points marqués du club ' + c.id);
        assert.equal(c.contre, siens.reduce((n, r) => n + r.score[1 - r.pair.indexOf(c.id)], 0), 'points encaissés du club ' + c.id);
      }
      // Rang de la dernière journée jouée = classement officiel du modèle (mêmes départages).
      const rows = reponse.model.leagues.find(l => l.id === ligue).rows;
      for (const row of rows) {
        const t = st.trajectoires[row.id];
        assert.equal(t.length, st.jouees, 'un rang par journée jouée');
        assert.equal(t.at(-1), Number(row.rank), 'rang final du club ' + row.id);
      }
      const notes = lire(jeu, 'S.matchNotes.joueurs');
      assert.ok(st.joueurs.length >= 50, 'joueurs mesurés : ' + st.joueurs.length);
      for (const j of st.joueurs.slice(0, 80)) {
        const s = notes[j.id].s;
        Stats.TOTAUX.forEach((cle, i) => assert.equal(j[cle], s[i], j.id + ' · ' + cle));
        assert.ok(typeof j.name === 'string' && j.name.length > 0 && Number.isInteger(j.portraitIndex));
      }
      const clubsLigue = new Set(rows.map(r => r.id));
      assert.ok(st.joueurs.every(j => clubsLigue.has(j.club)), 'seulement les clubs du championnat');
      assert.equal(jeu.brut('competition_stats', { league: ligue, club: 0 }).ok, false, 'paramètre de trop refusé');
      assert.equal(jeu.brut('competition_stats', { league: 'hors-monde' }).model.competitionStats.disponible, false);
      // Les deux coupes d'Europe à poules répondent (vrai moteur, cupTables réel).
      for (const cup of ['champions', 'challenge']) {
        const c = jeu.brut('competition_stats', { league: cup });
        assert.equal(c.ok, true, c.error);
        const cs = c.model.competitionStats;
        assert.equal(cs.disponible, true, cup + ' : disponible');
        assert.ok(cs.coupe && cs.poules.length >= 3 && cs.clubs.length === cs.poules.flat().length, cup + ' : clubs des poules');
        assert.ok(cs.journees >= 4, cup + ' : journées de poule ' + cs.journees);
        for (const [cid, t] of Object.entries(cs.trajectoires)) assert.equal(t.length, cs.jouees, cup + ' : un rang par journée jouée · ' + cid);
      }
      assert.equal(jeu.bridge.vm.run('JSON.stringify(S)'), etat, 'coupes : S inchangé');
    } finally { jeu.fermer?.(); }
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
});
