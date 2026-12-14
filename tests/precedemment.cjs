'use strict';
// « Précédemment… » (native/engine/precedemment.cjs) : contenu de la carte de reprise, lu sur l'état existant.
// Cas écrits à la main (modèle réduit gelé : toute écriture ferait échouer le test), puis la même lecture sur une
// vraie carrière Monde pour vérifier que les champs lus existent bel et bien dans le modèle du moteur.
const test = require('node:test');
const assert = require('node:assert/strict');
const P = require('../native/engine/precedemment.cjs');

const gele = o => { if (o && typeof o === 'object') { Object.values(o).forEach(gele); Object.freeze(o); } return o; };
const club = (id, name) => ({ id, name });
function modele(extra = {}) {
  return gele({
    club: club(29, 'Valence Romans Drôme XV'),
    meta: { calendarToday: '2026-09-02' },
    calendar: [
      { id: 'f1', label: 'Deuxième division française · J1', home: club(16, 'Brive Corrèze XV'), away: club(29, 'Valence Romans Drôme XV') },
      { id: 'f2', label: 'Deuxième division française · J2', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') },
    ],
    history: [{ pair: [3, 4], score: [10, 10], date: '2026-09-06', fixtureId: 'autre' }, { pair: [16, 29], score: [14, 18], tries: [2, 3], date: '2026-09-05', fixtureId: 'f1' }],
    next: { pair: [29, 7], home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV'), date: '2026-09-04', label: 'Journée 2' },
    clubLife: { clubMail: { attente: 2 }, clubMeetings: { scene: null, queue: [] }, reprise: { available: false } },
    ...extra,
  });
}

test('le module existe et rend une carte lisible : dernier résultat, ce qui attend, un bouton', () => {
  const c = P.contenu(modele(), {});
  assert.equal(c.afficher, true);
  assert.equal(c.passable, true);
  assert.equal(c.bloquant, false);
  assert.equal(c.bouton, 'Continuer');
  assert.equal(c.dernier.issue, 'victoire', 'le match d\'un autre club n\'est pas le dernier résultat du manager');
  assert.equal(c.dernier.domicile, false);
  assert.equal(c.dernier.score, '18 – 14', 'score vu du club, dans son sens');
  assert.equal(c.dernier.essaisPour, 3);
  assert.equal(c.dernier.texte, 'Victoire à l\'extérieur contre Brive Corrèze XV, 18 à 14');
  assert.equal(c.dernier.competition, 'Deuxième division française · J1');
  assert.deepEqual(c.attente.map(a => a.type), ['match', 'courrier'], 'le match d\'abord');
  assert.equal(c.attente[0].texte, 'Match contre Aurillac Cantal XV dans 2 jours');
  assert.equal(c.attente[1].texte, '2 courriers à lire');
});

test('défaite, nul et domicile se lisent du côté du club', () => {
  const base = modele();
  const h = (pair, score) => ({ ...base, history: [{ pair, score, date: '2026-09-05', fixtureId: 'f2' }] });
  const defaite = P.contenu(h([29, 7], [10, 12]), {}).dernier;
  assert.equal(defaite.issue, 'defaite'); assert.equal(defaite.domicile, true); assert.equal(defaite.score, '10 – 12');
  assert.match(defaite.texte, /^Défaite à domicile contre Aurillac Cantal XV, 10 à 12$/);
  assert.equal(P.contenu(h([7, 29], [15, 15]), {}).dernier.issue, 'nul');
});

test('jour de match, veille, un seul courrier : les libellés suivent', () => {
  const m = jours => modele({ meta: { calendarToday: jours } });
  assert.equal(P.contenu(m('2026-09-04'), {}).attente[0].texte, 'Match aujourd\'hui contre Aurillac Cantal XV');
  assert.equal(P.contenu(m('2026-09-03'), {}).attente[0].texte, 'Match demain contre Aurillac Cantal XV');
  const un = modele({ clubLife: { clubMail: { attente: 1 }, clubMeetings: {} } });
  assert.equal(P.contenu(un, {}).attente.at(-1).texte, '1 courrier à lire');
  const sans = modele({ clubLife: { clubMail: { attente: 0 }, clubMeetings: {} } });
  assert.deepEqual(P.contenu(sans, {}).attente.map(a => a.type), ['match'], 'pas de courrier : pas de ligne');
});

test('jamais à la toute première partie, jamais par-dessus un courrier obligatoire', () => {
  assert.deepEqual(P.contenu(modele(), { premierePartie: true }), { afficher: false, raison: 'premiere-partie' });
  const rdv = modele({ clubLife: { clubMeetings: { scene: { id: 'x', completed: false }, queue: [] }, clubMail: { attente: 0 } } });
  assert.deepEqual(P.contenu(rdv, {}), { afficher: false, raison: 'action-obligatoire' });
  const file = modele({ clubLife: { clubMeetings: { queue: [{ id: 'a' }] }, clubMail: { attente: 0 } } });
  assert.equal(P.contenu(file, {}).raison, 'action-obligatoire');
  const decision = modele({ clubLife: { reprise: { due: ['d1'] }, clubMail: { attente: 0 } } });
  assert.equal(P.contenu(decision, {}).raison, 'action-obligatoire');
  assert.equal(P.contenu(modele(), { actionsObligatoires: 1 }).raison, 'action-obligatoire', 'courrier de sélection connu de l\'interface');
  assert.equal(P.contenu(modele(), { actionsObligatoires: 0 }).afficher, true);
});

test('rien à dire : carrière neuve sans courrier ni match, ou sans club', () => {
  const neuve = modele({ history: [], next: null, clubLife: { clubMail: { attente: 0 } } });
  assert.deepEqual(P.contenu(neuve, {}), { afficher: false, raison: 'rien-a-dire' });
  assert.equal(P.contenu({}, {}).raison, 'rien-a-dire');
  assert.equal(P.contenu(null, {}).raison, 'rien-a-dire');
  const sansMatch = modele({ next: null });
  assert.equal(P.contenu(sansMatch, {}).afficher, true, 'un résultat suffit');
});

test('lecture seule : modèle gelé, résultat identique à chaque appel, aucun champ de sauvegarde ajouté', () => {
  const m = modele(), avant = JSON.stringify(m);
  const a = JSON.stringify(P.contenu(m, {})), b = JSON.stringify(P.contenu(m, {}));
  assert.equal(a, b);
  assert.equal(JSON.stringify(m), avant);
});

test('texte seulement : aucun mot « fictif », libellés tous issus du fichier de textes', () => {
  assert.doesNotMatch(JSON.stringify(P.TEXTES).toLowerCase(), /fictif|généré/);
  const c = P.contenu(modele(), {});
  for (const ligne of [c.dernier.texte, ...c.attente.map(a => a.texte)]) assert.ok(ligne && !/[{}]/.test(ligne), 'variable non remplie : ' + ligne);
});

test('vraie carrière Monde : les champs lus existent (dernier résultat après un match joué)', { timeout: 600000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    let model = M.jusquAuMatch(jeu, M.creer(jeu, 29));
    const avant = P.contenu(model, {});
    assert.equal(avant.afficher, true, 'veille de match : un rendez-vous suffit');
    assert.equal(avant.dernier, null, 'aucun match joué : pas de dernier résultat');
    assert.equal(avant.attente[0].type, 'match');
    model = M.jouerLeMatch(jeu, model);
    const c = P.contenu(model, {});
    assert.equal(c.afficher, true);
    assert.ok(c.dernier && /^(Victoire|Défaite|Match nul) /.test(c.dernier.texte), 'dernier résultat lu dans le modèle : ' + (c.dernier && c.dernier.texte));
    assert.ok(c.dernier.competition, 'compétition retrouvée par l\'identifiant de rencontre');
  } finally { jeu.fermer(); }
});
