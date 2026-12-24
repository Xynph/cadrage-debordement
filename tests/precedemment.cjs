'use strict';
// « Précédemment… » (native/engine/precedemment.cjs) : contenu de la carte de reprise, lu sur l'état existant.
// Cas écrits à la main (modèle réduit gelé : toute écriture ferait échouer le test), puis la même lecture sur une
// vraie carrière Monde : dernier résultat après un match joué.
const test = require('node:test');
const assert = require('node:assert/strict');
const P = require('../native/engine/precedemment.cjs');


const gele = o => { if (o && typeof o === 'object') { Object.values(o).forEach(gele); Object.freeze(o); } return o; };
const club = (id, name) => ({ id, name });
const boite = (...statuts) => ({ clubMail: { mails: statuts.map((status, i) => ({ id: 'm' + i, status })) } });
function modele(extra = {}) {
  return gele({
    club: club(29, 'Valence Romans Drôme XV'),
    meta: { calendarToday: '2026-09-02' },
    calendar: [
      { id: 'f1', label: 'Deuxième division française · J1', phase: 'league', competitionRound: 0, played: true, score: [14, 18], date: '2026-09-05', home: club(16, 'Brive Corrèze XV'), away: club(29, 'Valence Romans Drôme XV') },
      { id: 'f2', label: 'Deuxième division française · J2', phase: 'league', competitionRound: 1, home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') },
    ],
    history: [{ pair: [3, 4], score: [10, 10], date: '2026-09-06', fixtureId: 'autre' }, { pair: [16, 29], score: [14, 18], tries: [2, 3], date: '2026-09-05', fixtureId: 'f1' }],
    clubLife: boite('nouveau', 'nouveau', 'repondu', 'info'),
    ...extra,
  });
}

test('le module rend le dernier résultat lisible, du côté du club', () => {
  const c = P.contenu(modele());
  assert.equal(c.afficher, true);
  assert.equal(c.dernier.resultat, 'Victoire');
  assert.equal(c.dernier.issue, 'victoire', 'le match d\'un autre club n\'est pas le dernier résultat du manager');
  assert.equal(c.dernier.domicile, false);
  assert.equal(c.dernier.score, '18 – 14', 'score vu du club, dans son sens');
  assert.equal(c.dernier.essaisTexte, '3 essais à 2');
  assert.equal(c.dernier.texte, 'Victoire à l\'extérieur contre Brive Corrèze XV, 18 à 14');
  assert.equal(c.dernier.competition, 'Deuxième division française · J1');
  assert.equal(c.modeles.courrier.un, '1 courrier à traiter', 'les mots viennent du moteur');
});

test('défaite, nul, domicile, essai au singulier : lus du côté du club', () => {
  const h = (pair, score, tries) => ({ ...modele(), calendar: [{ id: 'f2', label: 'Deuxième division française · J2', phase: 'league', competitionRound: 1, played: true, score, date: '2026-09-12', home: club(pair[0], 'x'), away: club(pair[1], 'y') }], history: tries ? [{ pair, score, tries, date: '2026-09-12', fixtureId: 'f2' }] : [] });
  const defaite = P.contenu(h([29, 7], [10, 12], [1, 2])).dernier;
  assert.equal(defaite.issue, 'defaite'); assert.equal(defaite.domicile, true); assert.equal(defaite.score, '10 – 12');
  assert.equal(defaite.texte, 'Défaite à domicile contre y, 10 à 12');
  assert.equal(defaite.essaisTexte, '1 essai à 2');
  const nul = P.contenu(h([7, 29], [15, 15])).dernier;
  assert.equal(nul.issue, 'nul');
  assert.equal(nul.essaisTexte, null, 'essais inconnus : pas de ligne inventée');
});

test('le résultat est celui du match réellement joué, même avant la clôture de la semaine (l\'historique est encore en retard)', () => {
  const m = modele({
    calendar: [
      { id: 'f1', label: 'Deuxième division française · J1', phase: 'league', competitionRound: 0, played: true, score: [14, 18], date: '2026-09-05', home: club(16, 'Brive Corrèze XV'), away: club(29, 'Valence Romans Drôme XV') },
      { id: 'f2', label: 'Deuxième division française · J2', phase: 'league', competitionRound: 1, played: true, score: [32, 10], date: '2026-09-12', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') },
    ],
  });
  const d = P.contenu(m).dernier;
  assert.equal(d.issue, 'victoire'); assert.equal(d.score, '32 – 10'); assert.equal(d.competition, 'Deuxième division française · J2');
  assert.equal(d.essaisTexte, null, 'pas encore dans l\'historique : pas d\'essais inventés');
});

test('semaine pas close : les essais viennent du match terminé que le moteur garde ; autre match ou autre score : aucun essai inventé', () => {
  const m = modele({ calendar: [{ id: 'f9', label: 'Deuxième division française · J9', phase: 'league', competitionRound: 8, played: true, score: [28, 25], date: '2026-10-30', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') }], history: [] });
  assert.equal(P.contenu(m, { pair: [29, 7], score: [28, 25], tries: [4, 3] }).dernier.essaisTexte, '4 essais à 3');
  assert.equal(P.contenu(modele({ calendar: [{ ...m.calendar[0], home: club(7, 'Aurillac Cantal XV'), away: club(29, 'Valence Romans Drôme XV'), score: [25, 28] }], history: [] }), { pair: [7, 29], score: [25, 28], tries: [3, 4] }).dernier.essaisTexte, '4 essais à 3', 'vu du club');
  assert.equal(P.contenu(m, { pair: [29, 7], score: [10, 25], tries: [1, 3] }).dernier.essaisTexte, null, 'autre score : pas les mêmes essais');
  assert.equal(P.contenu(m, { pair: [3, 4], score: [28, 25], tries: [4, 3] }).dernier.essaisTexte, null, 'autre match');
  assert.equal(P.contenu(m).dernier.essaisTexte, null);
});

test('phase finale : étape écrite comme au Calendrier, jamais « semi » ; tirs au but tranchés par le vainqueur du moteur', () => {
  const m = modele({ calendar: [{ id: 's', label: 'Élite française · semi', phase: 'semi', played: true, score: [20, 20], winner: 29, date: '2027-05-01', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') }], history: [] });
  const d = P.contenu(m).dernier;
  assert.equal(d.competition, 'Élite française · Demi-finale');
  assert.equal(d.issue, 'victoire');
  assert.doesNotMatch(JSON.stringify(P.contenu(m)), /\bsemi\b|\bfinal\b/);
});

test('les mots des courriers viennent du moteur ; le compte, lui, est celui du Bureau (interface) : le moteur n\'en rend aucun', () => {
  const c = P.contenu(modele());
  assert.equal(c.attente, undefined);
  assert.deepEqual(Object.keys(c.modeles.courrier).sort(), ['plusieurs', 'un']);
  assert.match(c.modeles.courrier.plusieurs, /\{n\} courriers à traiter/);
});

test('rien à dire : carrière neuve sans courrier ni résultat, ou sans club', () => {
  const neuve = modele({ history: [], calendar: [], clubLife: boite() });
  assert.equal(P.contenu(neuve).afficher, false);
  assert.equal(P.contenu(neuve).dernier, null);
  assert.equal(P.contenu({}).raison, 'rien-a-dire');
  assert.equal(P.contenu(null).raison, 'rien-a-dire');
  assert.equal(P.contenu(neuve).dernier, null);
});

test('lecture seule : modèle gelé, résultat identique à chaque appel, aucun champ de sauvegarde ajouté', () => {
  const m = modele(), avant = JSON.stringify(m);
  const a = JSON.stringify(P.contenu(m)), b = JSON.stringify(P.contenu(m));
  assert.equal(a, b);
  assert.equal(JSON.stringify(m), avant);
});

test('texte seulement : aucun mot « fictif », libellés tous issus du fichier de textes, aucune clé morte', () => {
  assert.doesNotMatch(JSON.stringify(P.TEXTES).toLowerCase(), /fictif|généré/);
  const c = P.contenu(modele());
  for (const ligne of [c.dernier.texte, c.dernier.essaisTexte]) assert.ok(ligne && !/[{}]/.test(ligne), 'variable non remplie : ' + ligne);
  // Chaque clé du JSON (hors note) est utilisée par le module.
  const source = require('node:fs').readFileSync(require.resolve('../native/engine/precedemment.cjs'), 'utf8');
  for (const cle of Object.keys(P.TEXTES).filter(k => k !== '_note')) assert.match(source, new RegExp('TEXTES\\.' + cle + '\\b'), 'clé de texte non utilisée : ' + cle);
});

test('vraie carrière Monde : dernier résultat après un match joué', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    let model = M.jusquAuMatch(jeu, M.creer(jeu, 29));
    const avant = P.contenu(model);
    assert.equal(avant.afficher, false, 'avant tout match : ni résultat ni courrier, rien à dire');
    model = M.jouerLeMatch(jeu, model);
    const c = P.contenu(model);
    assert.equal(c.afficher, true);
    assert.ok(c.dernier && /^(Victoire|Défaite|Match nul) /.test(c.dernier.texte), 'dernier résultat lu dans le modèle : ' + (c.dernier && c.dernier.texte));
    assert.ok(c.dernier.competition, 'compétition retrouvée par l\'identifiant de rencontre');
    assert.match(c.dernier.essaisTexte, /^\d+ essais? à \d+$/);
  } finally { jeu.fermer(); }
});

test('Ce qui a bougé : caps et blessures récentes de nos joueurs, trois lignes au plus, rien d’écrit ni de chiffre', () => {
  const squad = [
    { id: 'a', name: 'Leclerc', cap: { sens: 1, crans: 2 } },
    { id: 'b', name: 'Mercier', injury: 3, injuryDate: '2026-08-31' },
    { id: 'c', name: 'Dupuis', cap: { sens: -1, crans: 1 } },
    { id: 'd', name: 'Roux', cap: { sens: 1, crans: 1 } },
    { id: 'e', name: 'Ancien', injury: 9, injuryDate: '2026-06-01' },
  ];
  const c = P.contenu(modele({ squad }));
  assert.equal(c.bouge.length, 3, 'trois lignes au plus');
  assert.deepEqual(c.bouge.map(l => l.id), ['a', 'd', 'b'], 'les progrès les plus nets d’abord, puis la blessure récente ; le recul passe après');
  assert.equal(c.bouge[0].texte, 'Leclerc passe un cap');
  assert.ok(c.bouge.every(l => !/\d/.test(l.texte)), 'jamais un chiffre');
  assert.deepEqual(P.contenu(modele()).bouge, [], 'rien à dire sans effectif');
  assert.equal(c.bouge.some(l => l.id === 'e'), false, 'une vieille blessure n’est pas une nouvelle');
});
