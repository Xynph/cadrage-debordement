'use strict';
// « Précédemment… » (native/engine/precedemment.cjs) : contenu de la carte de reprise, lu sur l'état existant.
// Cas écrits à la main (modèle réduit gelé : toute écriture ferait échouer le test), puis la même lecture sur une
// vraie carrière Monde : dernier résultat après un match joué, et un vrai courrier du club en attente de réponse.
const test = require('node:test');
const assert = require('node:assert/strict');
const P = require('../native/engine/precedemment.cjs');

// L'interface donne le nombre d'actions obligatoires (ActionObligatoire.en_attente(model).size()) : ici aucune.
const OK = { actionsObligatoires: 0 };
const gele = o => { if (o && typeof o === 'object') { Object.values(o).forEach(gele); Object.freeze(o); } return o; };
const club = (id, name) => ({ id, name });
const boite = (...statuts) => ({ clubMail: { mails: statuts.map((status, i) => ({ id: 'm' + i, status })) } });
function modele(extra = {}) {
  return gele({
    club: club(29, 'Valence Romans Drôme XV'),
    meta: { calendarToday: '2026-09-02' },
    calendar: [
      { id: 'f1', label: 'Deuxième division française · J1', home: club(16, 'Brive Corrèze XV'), away: club(29, 'Valence Romans Drôme XV') },
      { id: 'f2', label: 'Deuxième division française · J2', home: club(29, 'Valence Romans Drôme XV'), away: club(7, 'Aurillac Cantal XV') },
    ],
    history: [{ pair: [3, 4], score: [10, 10], date: '2026-09-06', fixtureId: 'autre' }, { pair: [16, 29], score: [14, 18], tries: [2, 3], date: '2026-09-05', fixtureId: 'f1' }],
    clubLife: boite('nouveau', 'nouveau', 'repondu', 'info'),
    ...extra,
  });
}

test('le module existe et rend une carte lisible : dernier résultat, courriers à traiter, un bouton', () => {
  const c = P.contenu(modele(), OK);
  assert.equal(c.afficher, true);
  assert.equal(c.passable, true);
  assert.equal(c.bloquant, false);
  assert.equal(c.bouton, 'Continuer');
  assert.equal(c.dernier.issue, 'victoire', 'le match d\'un autre club n\'est pas le dernier résultat du manager');
  assert.equal(c.dernier.domicile, false);
  assert.equal(c.dernier.score, '18 – 14', 'score vu du club, dans son sens');
  assert.equal(c.dernier.essaisTexte, '3 essais à 2');
  assert.equal(c.dernier.texte, 'Victoire à l\'extérieur contre Brive Corrèze XV, 18 à 14');
  assert.equal(c.dernier.competition, 'Deuxième division française · J1');
  assert.deepEqual(c.attente.map(a => a.texte), ['2 courriers à traiter'], 'seuls les courriers au statut « nouveau » comptent ; pas de ligne de match (le Bureau la montre déjà)');
});

test('défaite, nul, domicile, essai au singulier : lus du côté du club', () => {
  const h = (pair, score, tries) => ({ ...modele(), history: [{ pair, score, tries, date: '2026-09-05', fixtureId: 'f2' }] });
  const defaite = P.contenu(h([29, 7], [10, 12], [1, 2]), OK).dernier;
  assert.equal(defaite.issue, 'defaite'); assert.equal(defaite.domicile, true); assert.equal(defaite.score, '10 – 12');
  assert.equal(defaite.texte, 'Défaite à domicile contre Aurillac Cantal XV, 10 à 12');
  assert.equal(defaite.essaisTexte, '1 essai à 2');
  const nul = P.contenu(h([7, 29], [15, 15]), OK).dernier;
  assert.equal(nul.issue, 'nul');
  assert.equal(nul.essaisTexte, null, 'essais inconnus : pas de ligne inventée');
});

test('courrier : un seul, plusieurs, aucun', () => {
  const avec = clubLife => modele({ clubLife });
  assert.deepEqual(P.contenu(avec(boite('nouveau')), OK).attente.map(a => a.texte), ['1 courrier à traiter']);
  assert.deepEqual(P.contenu(avec(boite('repondu', 'classe', 'info')), OK).attente, [], 'rien à traiter : pas de ligne');
  assert.deepEqual(P.contenu(avec({}), OK).attente, []);
});

test('jamais à la toute première partie, jamais par-dessus une action obligatoire, jamais sans le nombre donné par l\'interface', () => {
  assert.deepEqual(P.contenu(modele(), { premierePartie: true, actionsObligatoires: 0 }), { afficher: false, raison: 'premiere-partie' });
  assert.deepEqual(P.contenu(modele(), { actionsObligatoires: 1 }), { afficher: false, raison: 'action-obligatoire' });
  assert.deepEqual(P.contenu(modele(), { actionsObligatoires: 3 }), { afficher: false, raison: 'action-obligatoire' });
  for (const options of [{}, { actionsObligatoires: undefined }, { actionsObligatoires: '0' }, { actionsObligatoires: NaN }]) {
    assert.deepEqual(P.contenu(modele(), options), { afficher: false, raison: 'actions-obligatoires-inconnues' }, 'le module ne devine pas les actions obligatoires');
  }
  // Un rendez-vous du club en attente n'est PAS deviné par le module : seul le nombre de l'interface compte.
  const rdv = modele({ clubLife: { ...boite(), clubMeetings: { scene: { id: 'x', completed: false }, queue: [] } } });
  assert.equal(P.contenu(rdv, OK).afficher, true);
  assert.equal(P.contenu(rdv, { actionsObligatoires: 1 }).raison, 'action-obligatoire');
});

test('rien à dire : carrière neuve sans courrier ni résultat, ou sans club', () => {
  const neuve = modele({ history: [], clubLife: boite() });
  assert.deepEqual(P.contenu(neuve, OK), { afficher: false, raison: 'rien-a-dire' });
  assert.equal(P.contenu({}, OK).raison, 'rien-a-dire');
  assert.equal(P.contenu(null, OK).raison, 'rien-a-dire');
  const courrierSeul = P.contenu(modele({ history: [] }), OK);
  assert.equal(courrierSeul.afficher, true, 'un courrier à traiter suffit');
  assert.equal(courrierSeul.dernier, null);
});

test('lecture seule : modèle gelé, résultat identique à chaque appel, aucun champ de sauvegarde ajouté', () => {
  const m = modele(), avant = JSON.stringify(m);
  const a = JSON.stringify(P.contenu(m, OK)), b = JSON.stringify(P.contenu(m, OK));
  assert.equal(a, b);
  assert.equal(JSON.stringify(m), avant);
});

test('texte seulement : aucun mot « fictif », libellés tous issus du fichier de textes, aucune clé morte', () => {
  assert.doesNotMatch(JSON.stringify(P.TEXTES).toLowerCase(), /fictif|généré/);
  const c = P.contenu(modele(), OK);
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
    const avant = P.contenu(model, OK);
    assert.equal(avant.afficher, false, 'avant tout match : ni résultat ni courrier, rien à dire');
    model = M.jouerLeMatch(jeu, model);
    const c = P.contenu(model, OK);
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
    assert.match(P.contenu(model, OK).attente[0].texte, /^\d+ courriers? à traiter$/);
    model = reel.call('club_mail_reply', { id: mail.id, choice: 'ambition' });
    assert.equal(P.courriersEnAttente(model), enAttente - 1, 'répondre retire le courrier de la carte');
  } finally { reel.fermer(); }
});
