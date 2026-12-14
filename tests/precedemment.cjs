'use strict';
// « Précédemment… » (native/engine/precedemment.cjs) : contenu de la carte de reprise, lu sur l'état existant.
// Cas écrits à la main (modèle réduit gelé : toute écriture ferait échouer le test), puis la même lecture sur une
// vraie carrière Monde : dernier résultat après un match joué, et un vrai courrier du club en attente de réponse.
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

test('le module existe et rend une carte lisible : dernier résultat, courriers à traiter, un bouton', () => {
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
  assert.deepEqual(c.attente.map(a => a.texte), ['2 courriers à traiter'], 'seuls les courriers au statut « nouveau » comptent ; pas de ligne de match (le Bureau la montre déjà)');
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

test('phase finale : étape écrite comme au Calendrier, jamais « semi » ; tirs au but tranchés par le vainqueur du moteur', () => {
  const m = modele({ calendar: [{ id: 's', label: 'Élite française · semi', phase: 'semi', played: true, score: [20, 20], winner: 29, date: '2027-05-01', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') }], history: [] });
  const d = P.contenu(m).dernier;
  assert.equal(d.competition, 'Élite française · Demi-finale');
  assert.equal(d.issue, 'victoire');
  assert.doesNotMatch(JSON.stringify(P.contenu(m)), /\bsemi\b|\bfinal\b/);
});

test('courrier : un seul, plusieurs, aucun', () => {
  const avec = clubLife => modele({ clubLife });
  assert.deepEqual(P.contenu(avec(boite('nouveau'))).attente.map(a => a.texte), ['1 courrier à traiter']);
  assert.deepEqual(P.contenu(avec(boite('repondu', 'classe', 'info'))).attente, [], 'rien à traiter : pas de ligne');
  assert.deepEqual(P.contenu(avec({})).attente, []);
});

test('rien à dire : carrière neuve sans courrier ni résultat, ou sans club', () => {
  const neuve = modele({ history: [], calendar: [], clubLife: boite() });
  assert.equal(P.contenu(neuve).afficher, false);
  assert.equal(P.contenu(neuve).dernier, null);
  assert.equal(P.contenu({}).raison, 'rien-a-dire');
  assert.equal(P.contenu(null).raison, 'rien-a-dire');
  const courrierSeul = P.contenu(modele({ history: [], calendar: [] }));
  assert.equal(courrierSeul.afficher, true, 'un courrier à traiter suffit');
  assert.equal(courrierSeul.dernier, null);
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
  for (const ligne of [c.dernier.texte, c.dernier.essaisTexte, ...c.attente.map(a => a.texte)]) assert.ok(ligne && !/[{}]/.test(ligne), 'variable non remplie : ' + ligne);
  // Chaque clé du JSON (hors note) est utilisée par le module.
  const source = require('node:fs').readFileSync(require.resolve('../native/engine/precedemment.cjs'), 'utf8');
  for (const cle of Object.keys(P.TEXTES).filter(k => k !== '_note')) assert.match(source, new RegExp('TEXTES\\.' + cle + '\\b'), 'clé de texte non utilisée : ' + cle);
});

test('vraie carrière Monde : dernier résultat après un match joué, puis un vrai courrier du club en attente', { timeout: 900000 }, () => {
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

  // Vrai courrier : l'arrivée d'un nouvel actionnaire (même mise en scène que tests/argent-proprietaire.cjs).
  const reel = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    let model = reel.regler(reel.call('new_career', { mode: 'world-champ', club: 19, start: 'veille' }));
    reel.bridge.vm.run(`(()=>{const k=S.clubBudget.clubs[S.club];k.type='association';proprietairesChanger([{id:S.club,de:'association',vers:'mecene',raison:'ambition'}]);budgetOuvrir(true,false);})()`);
    for (let j = 0; j < 12 && !model.clubLife.clubMail.mails.some(m => m.type === 'proprietaire_arrivee'); j++) model = reel.regler(reel.call('advance_day', { fromDate: model.meta.calendarToday }));
    const mail = model.clubLife.clubMail.mails.find(m => m.type === 'proprietaire_arrivee');
    assert.ok(mail, 'le courrier du nouvel actionnaire est arrivé');
    assert.equal(mail.status, 'nouveau');
    const enAttente = P.courriersEnAttente(model);
    assert.ok(enAttente >= 1 && enAttente === model.clubLife.clubMail.attente, 'même décompte que le moteur : ' + enAttente);
    assert.match(P.contenu(model).attente[0].texte, /^\d+ courriers? à traiter$/);
    model = reel.call('club_mail_reply', { id: mail.id, choice: 'ambition' });
    assert.equal(P.courriersEnAttente(model), enAttente - 1, 'répondre retire le courrier de la carte');
  } finally { reel.fermer(); }
});
