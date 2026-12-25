'use strict';
// Dilemmes de gestion (native/engine/dilemmes.cjs) : règles pures sur un état de carrière minimal.
// Le branchement dans la vraie carrière est dans tests/dilemmes-carriere.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const D = require('../native/engine/dilemmes.cjs');
const R = D.REGLES;

const joueur = (i, o = {}) => ({ id: 'p' + i, name: 'Joueur ' + i, pos: 'Ailier', fam: i % 5, age: 27, rating: 80 - i, condition: 95, injury: 0, salary: 400, contractEnd: 3, potential: 70, satisfaction: { score: 70 }, ...o });
// Club de 24 joueurs, 15 titulaires, caisse confortable, un match à domicile dans 5 jours : aucun signal.
function etat(o = {}) {
  const players = Array.from({ length: 24 }, (_, i) => joueur(i));
  const s = {
    dilemmesVersion: 1, season: 1, club: 1, careerVariation: { seed: 'essai' }, history: [], morale: 70,
    pressRelations: { fanTrust: 70, mediaTrust: 60, boardPressure: 30 },
    clubs: { 1: { id: 1, name: 'Nous', cash: 90000000, form: ['V', 'D', 'V'], players }, 2: { id: 2, name: 'Lyon-Est' } },
    lineup: players.slice(0, 15).map(p => p.id),
    worldMode: { fixtures: [{ id: 'f1', homeId: 1, awayId: 2, date: '2026-10-20', phase: 'league' }] },
  };
  return Object.assign(s, o);
}
const AUJ = '2026-10-15';
const joueurs = s => s.clubs[1].players;
const modele = id => R.modeles.find(m => m.id === id);
const ouvre = (s, id, jour = AUJ) => {
  const sig = D.signaux[modele(id).signal](s, jour);
  assert.ok(sig, 'signal ' + id);
  return D.ouvrir(s, id, sig, jour);
};

test('Catalogue : 10 à 15 dilemmes, 2 ou 3 options, chacune avec un bénéfice ET un coût, rien de plus long qu’une ligne', () => {
  assert.ok(R.modeles.length >= 10 && R.modeles.length <= 15);
  for (const m of R.modeles) {
    assert.ok(m.options.length >= 2 && m.options.length <= 3, m.id);
    assert.ok(m.options.some(o => o.id === m.defaut), 'défaut ' + m.id);
    assert.ok(D.signaux[m.signal], 'signal ' + m.id);
    assert.ok(m.accroche.length <= 70, 'accroche ' + m.id);
    for (const o of m.options) {
      assert.ok(R.axes[o.benefice.axe] && R.axes[o.cout.axe], 'axes ' + m.id + '/' + o.id);
      assert.notEqual(o.benefice.axe, o.cout.axe, 'bénéfice et coût sur des axes différents ' + m.id + '/' + o.id);
      assert.ok(o.libelle.length <= 36 && o.precision.length <= 60 && o.benefice.mot.length <= 28 && o.cout.mot.length <= 28, 'texte court ' + m.id + '/' + o.id);
      assert.ok(o.immediat.length > 0 || o.suites.length > 0, 'une option fait quelque chose ' + m.id + '/' + o.id);
      for (const su of o.suites) assert.ok(su.courrier.texte.length <= 140, 'courrier court ' + m.id);
    }
    // Aucune option « évidente » : le coût et le bénéfice annoncés sont réellement dans les effets (axes directs).
    const direct = { caisse: 'cash', vestiaire: 'vestiaire', supporters: 'supporters', presse: 'presse', conseil: 'conseil' };
    for (const o of m.options) {
      const ks = new Set([...o.immediat, ...o.suites.flatMap(x => x.effets)].map(e => e.k));
      for (const a of [o.benefice.axe, o.cout.axe]) if (direct[a]) assert.ok(ks.has(direct[a]), 'effet réel pour ' + a + ' dans ' + m.id + '/' + o.id);
    }
  }
  // Noms fictifs : ni marque ni vrai nom dans les textes.
  assert.doesNotMatch(JSON.stringify(R.modeles), /Total|Orange|Toulouse|Dupont|Ntamack/);
});

test('Sans marque de carrière : aucun dilemme, aucun bloc ajouté, sauvegarde valide', () => {
  const s = etat({ dilemmesVersion: undefined });
  delete s.dilemmesVersion;
  assert.equal(D.tirer(s, AUJ), null);
  assert.equal(D.peutOuvrir(s, AUJ).raison, 'inactif');
  assert.equal(s.dilemmes, undefined);
  assert.equal(D.valider(s), true);
  assert.deepEqual(D.vue(s), { ouvert: null, suivi: [] });
  assert.throws(() => D.valider({ clubs: {}, dilemmes: { dossiers: [] } }), /sans version/);
});

test('Déclenchement lié à la situation : chaque dilemme exige son signal réel', () => {
  const s = etat();
  assert.deepEqual(D.eligibles(s, AUJ).map(e => e.modele), [], 'club tranquille : rien');
  // Alerte médicale : un cadre titulaire légèrement touché, match dans 5 jours → pas encore ; dans 3 jours → oui.
  joueurs(s)[0].injury = 1;
  assert.equal(D.signaux.alerte_medicale(s, AUJ), null);
  assert.equal(D.signaux.alerte_medicale(s, '2026-10-17').acteurs.joueur.id, 'p0');
  joueurs(s)[0].injury = 6;
  assert.equal(D.signaux.alerte_medicale(s, '2026-10-17'), null, 'trop blessé : pas un dilemme');
  joueurs(s)[0].injury = 0;
  // Trésorerie : sponsor et mécène.
  s.clubs[1].cash = 100;
  assert.ok(D.eligibles(s, AUJ).map(e => e.modele).includes('sponsor_image'));
  assert.ok(D.eligibles(s, AUJ).map(e => e.modele).includes('mecene_protege'));
  s.clubs[1].cash = 90000000;
  // Supporters froids.
  s.pressRelations.fanTrust = 40;
  assert.deepEqual(D.eligibles(s, AUJ).map(e => e.modele), ['supporters_prix']);
  s.pressRelations.fanTrust = 70;
  // Série de victoires.
  s.clubs[1].form = ['D', 'V', 'V', 'V', 'V'];
  assert.deepEqual(D.eligibles(s, AUJ).map(e => e.modele), ['serie_victoires']);
  s.clubs[1].form = ['V', 'V', 'V', 'D'];
  // Propos après défaite : un joueur de la tête de liste mécontent.
  s.clubs[1].form = ['V', 'D'];
  joueurs(s)[3].satisfaction.score = 40;
  assert.equal(D.signaux.propos_vestiaire(s, AUJ).acteurs.joueur.id, 'p3');
  s.clubs[1].form = ['D', 'V'];
  assert.equal(D.signaux.propos_vestiaire(s, AUJ), null, 'pas de défaite au dernier match : pas de propos');
  joueurs(s)[3].satisfaction.score = 70;
  // Fatigue : tous les titulaires à 70 de condition, match dans 2 jours.
  for (const p of joueurs(s).slice(0, 15)) p.condition = 70;
  assert.ok(D.signaux.fatigue_collective(s, '2026-10-18'));
  assert.equal(D.signaux.fatigue_collective(s, '2026-10-10'), null, 'match trop loin');
  for (const p of joueurs(s)) p.condition = 95;
  // Jeune qui réclame sa place : un jeune de 19 ans remplaçant de même poste qu'un titulaire en forme.
  const j = joueur(30, { age: 19, rating: 76, fam: 0 });
  joueurs(s).push(j);
  assert.equal(D.signaux.jeune_temps_de_jeu(s, AUJ).acteurs.joueur.id, 'p30');
  j.rating = 50;
  assert.equal(D.signaux.jeune_temps_de_jeu(s, AUJ), null, 'trop faible : pas de réclamation');
  joueurs(s).pop();
  // Vieille gloire : 36 ans, parmi les 12 meilleurs, fin de contrat cette saison.
  Object.assign(joueurs(s)[2], { age: 36, contractEnd: 1 });
  assert.equal(D.signaux.vieille_gloire(s, AUJ).acteurs.joueur.id, 'p2');
  Object.assign(joueurs(s)[2], { age: 27, contractEnd: 3 });
  // Prodige.
  Object.assign(joueurs(s)[20], { age: 19, potential: 90 });
  assert.equal(D.signaux.prodige_convoite(s, AUJ).acteurs.joueur.id, 'p20');
  // Formation : deux jeunes à fort potentiel.
  Object.assign(joueurs(s)[21], { age: 18, potential: 80 });
  Object.assign(joueurs(s)[20], { age: 18, potential: 80 });
  assert.ok(D.signaux.formation_ou_premiere(s, AUJ));
  // Déplacement : caisse tendue + match à l'extérieur dans 3 jours.
  s.clubs[1].cash = 100;
  s.worldMode.fixtures[0] = { id: 'f2', homeId: 2, awayId: 1, date: '2026-10-18', phase: 'league' };
  assert.equal(D.signaux.deplacement(s, AUJ).faits.adversaire, 'Lyon-Est');
});

test('Rythme sobre : un seul dilemme ouvert, 21 jours d’écart, 5 par saison, jamais deux fois le même', () => {
  const s = etat();
  s.pressRelations.fanTrust = 40;
  s.clubs[1].cash = 100;
  const a = ouvre(s, 'supporters_prix');
  assert.equal(a.etat, 'ouvert');
  assert.equal(D.peutOuvrir(s, '2026-10-16').raison, 'en-cours');
  assert.equal(D.tirer(s, '2026-10-16'), null);
  D.decider(s, a.id, 'maintenir', AUJ);
  assert.equal(D.peutOuvrir(s, '2026-10-20').raison, 'ecart', 'trop tôt après la précédente ouverture');
  assert.equal(D.peutOuvrir(s, '2026-11-05').ok, true, '21 jours plus tard');
  // Le même dilemme ne revient pas dans la saison.
  assert.ok(!D.eligibles(s, '2026-11-10').map(e => e.modele).includes('supporters_prix'));
  // Plafond de saison : 5.
  s.dilemmes.dossiers = Array.from({ length: R.plafonds.parSaison }, (_, i) => ({ ...s.dilemmes.dossiers[0], id: 'x' + i, modele: R.modeles[i].id, ouvert: '2026-0' + (i + 1) + '-01', etat: 'clos' }));
  assert.equal(D.peutOuvrir(s, '2027-01-20').raison, 'plafond');
  s.season = 2;
  assert.equal(D.peutOuvrir(s, '2027-09-20').ok, true, 'nouvelle saison : plafond remis');
});

test('Tirage par empreinte : le même état donne la même ouverture, le flux aléatoire du moteur n’est pas touché', () => {
  const faire = () => {
    const s = etat();
    s.pressRelations.fanTrust = 40;
    const sorties = [];
    const avant = Math.random;
    let appels = 0;
    Math.random = () => { appels++; return 0.5; };
    try { for (let j = 0; j < 30; j++) { const d = D.tirer(s, '2026-10-' + String(j + 1).padStart(2, '0')); if (d) sorties.push([d.id, d.ouvert, d.echeance]); } }
    finally { Math.random = avant; }
    assert.equal(appels, 0);
    return JSON.stringify([sorties, s.dilemmes]);
  };
  assert.equal(faire(), faire());
  assert.ok(JSON.parse(faire())[0].length >= 1, 'un dilemme finit par s’ouvrir');
});

test('Décision : effets d’engagement, courrier plus tard, dossier clos', () => {
  const s = etat();
  s.pressRelations.fanTrust = 40;
  const d = ouvre(s, 'supporters_prix');
  const evs = D.decider(s, d.id, 'familles', AUJ);
  assert.equal(evs.length, 1);
  assert.equal(evs[0].etape, 'engage');
  assert.ok(evs[0].effets.some(e => e.k === 'cash' && e.sem < 0), 'la caisse paie');
  assert.ok(evs[0].effets.some(e => e.k === 'supporters' && e.v > 0), 'les supporters gagnent');
  assert.equal(d.etat, 'clos', 'sans suite : clos tout de suite');
  assert.throws(() => D.decider(s, d.id, 'baisser', AUJ), /déjà tranché/);
  // Option à suites : jouer malgré l'alerte (rechute ou tenue, une seule des deux, 4 jours plus tard).
  const s2 = etat();
  joueurs(s2)[0].injury = 1;
  const a = ouvre(s2, 'alerte_medicale', '2026-10-17');
  const e1 = D.decider(s2, a.id, 'jouer', '2026-10-17');
  assert.ok(e1[0].effets.some(e => e.k === 'joueur' && e.champ === 'injury' && e.zero));
  assert.equal(a.etat, 'engage');
  assert.equal(a.suites.length, 1, 'une seule issue tirée dans le groupe');
  assert.deepEqual(D.avancer(s2, '2026-10-20'), [], 'pas avant la date');
  const suite = D.avancer(s2, '2026-10-21');
  assert.equal(suite.length, 1);
  assert.equal(suite[0].etape, 'suite');
  assert.match(suite[0].courrier.sujet, /Joueur 0/);
  assert.equal(a.etat, 'clos');
  assert.deepEqual(D.avancer(s2, '2026-12-01'), [], 'rien ne se rejoue');
});

test('Marge de revirement : visible, une seule fois, avec un coût, jamais d’annulation magique', () => {
  const s = etat();
  s.pressRelations.fanTrust = 40;
  s.clubs[1].cash = 100;
  const d = ouvre(s, 'sponsor_image');
  assert.deepEqual(D.decider(s, d.id, 'accepter', AUJ), [], 'rien n’est appliqué pendant la marge');
  assert.equal(d.etat, 'grace');
  assert.equal(d.finGrace, '2026-10-18');
  const v = D.vue(s).ouvert;
  assert.equal(v.revirement, true);
  assert.equal(v.finGrace, '2026-10-18');
  assert.equal(D.ouvert(s).id, d.id, 'toujours ouvert pendant la marge : pas de second dilemme');
  assert.equal(D.peutOuvrir(s, '2026-10-16').raison, 'en-cours');
  // Revirement vers une option sans marge : coûte, engage tout de suite.
  const ev = D.revenir(s, d.id, 'refuser', '2026-10-16');
  assert.equal(ev[0].etape, 'engage');
  assert.ok(ev[0].effets.some(e => e.k === 'vestiaire' && e.v < 0) && ev[0].effets.some(e => e.k === 'presse' && e.v < 0), 'le revirement coûte');
  assert.equal(d.choisi.revire, true);
  assert.throws(() => D.revenir(s, d.id, 'accepter', '2026-10-16'), /terminée/);
  // Passé la marge : engagé, plus de retour en arrière.
  const s2 = etat();
  s2.clubs[1].cash = 100;
  const d2 = ouvre(s2, 'sponsor_image');
  D.decider(s2, d2.id, 'accepter', AUJ);
  const evs = D.avancer(s2, '2026-10-18');
  assert.equal(evs[0].etape, 'engage');
  assert.ok(evs[0].effets.some(e => e.k === 'cash' && e.sem > 0));
  assert.throws(() => D.revenir(s2, d2.id, 'refuser', '2026-10-18'), /terminée/);
  // Revenir sur la même option, ou hors marge, est refusé.
  const s3 = etat();
  s3.clubs[1].cash = 100;
  const d3 = ouvre(s3, 'sponsor_image');
  D.decider(s3, d3.id, 'accepter', AUJ);
  assert.throws(() => D.revenir(s3, d3.id, 'accepter', '2026-10-16'), /invalide/);
  assert.throws(() => D.revenir(s3, d3.id, 'refuser', '2026-10-18'), /terminée/);
});

test('Sans réponse à l’échéance : l’option par défaut s’applique, avec ses coûts', () => {
  const s = etat();
  s.pressRelations.fanTrust = 40;
  const d = ouvre(s, 'supporters_prix');
  assert.equal(D.avancer(s, d.echeance).length, 0, 'jusqu’à l’échéance incluse, le choix reste libre');
  const evs = D.avancer(s, '2026-10-21');
  assert.equal(evs[0].etape, 'engage');
  assert.equal(d.choisi.id, 'maintenir');
  assert.equal(d.choisi.parDefaut, true);
  assert.equal(d.choisi.date, d.echeance);
  // Un dilemme lié à un match n'attend jamais après la veille du match.
  const s2 = etat();
  joueurs(s2)[0].injury = 1;
  const a = ouvre(s2, 'alerte_medicale', '2026-10-18');
  assert.equal(a.echeance, '2026-10-19');
});

test('Écran : bénéfice et coût en mots, jamais d’effet chiffré ; l’argent seul porte un montant', () => {
  const s = etat();
  s.clubs[1].cash = 100;
  ouvre(s, 'sponsor_image');
  const v = D.vue(s).ouvert;
  assert.equal(v.options.length, 3);
  const texte = JSON.stringify(v);
  assert.doesNotMatch(texte, /"(effets|immediat|suites|sem|poids|v)"/, 'aucune valeur interne');
  for (const o of v.options) {
    assert.match(o.benefice.mot, /^[^0-9]+$/);
    assert.match(o.cout.mot, /^[^0-9]+$/);
    assert.ok(o.benefice.axeLibelle && o.cout.axeLibelle);
  }
  assert.match(v.options[0].precision, /k€/, 'le contrat annonce son montant');
  assert.doesNotMatch(v.options[1].precision, /k€/);
  assert.equal(v.options.filter(o => o.parDefaut).length, 1);
  // Aucune phrase de plus d'une ligne dans l'accroche.
  assert.doesNotMatch(v.accroche, /\n/);
});

test('Argent : une « semaine » est la vraie masse salariale hebdomadaire du club, au millier d’euros', () => {
  const s = etat();
  const masse = s.clubs[1].players.reduce((n, p) => n + p.salary, 0); // salaires en euros par semaine, comme budgetMasse
  assert.equal(D.semaine(s), masse);
  assert.ok(Math.abs(D.montant(s, -4) + 4 * masse) <= 500, 'quatre semaines de salaires, pas 77');
  // Ligne de journal d'avant le 25/12/2026 : ancien montant, 19 fois trop fort.
  globalThis.nativeAncienDilemmeSalaires = true;
  try { assert.equal(D.montant(s, -4), Math.round(-4 * masse * 1000 / 52 / 10000) * 10000); } finally { delete globalThis.nativeAncienDilemmeSalaires; }
});

test('« Couper en deux » coûte moitié moins que les deux autres choix ; une ancienne ligne de journal garde son prix', () => {
  const prix = () => {
    const s = etat();
    for (const i of [20, 21]) Object.assign(joueurs(s)[i], { age: 18, potential: 80 });
    const d = ouvre(s, 'formation_ou_premiere'), choix = Object.fromEntries(D.vue(s).ouvert.options.map(o => [o.id, o.precision]));
    const effets = D.decider(s, d.id, 'partager', AUJ).flatMap(e => e.effets), v = k => effets.find(e => e.k === k).v;
    return { choix, sem: effets.find(e => e.k === 'cash').sem, conseil: v('conseil'), vestiaire: v('vestiaire') };
  };
  const autres = modele('formation_ou_premiere').options.filter(o => o.id !== 'partager').map(o => o.immediat.find(e => e.k === 'cash').sem);
  assert.deepEqual(autres, [-4, -4], 'les deux autres choix ne bougent pas');
  const neuf = prix();
  assert.equal(neuf.sem, -2);
  assert.equal(neuf.conseil, 1, 'la direction s’agace deux fois moins');
  assert.equal(neuf.vestiaire, 1);
  assert.notEqual(neuf.choix.partager.split('−')[1], neuf.choix.formation.split('−')[1], 'le prix affiché suit');
  globalThis.nativeAncienDemiEnveloppe = true;
  try {
    const avant = prix();
    assert.deepEqual([avant.sem, avant.conseil, avant.vestiaire], [-4, 2, 1]);
    assert.equal(avant.choix.partager.split('−')[1], avant.choix.formation.split('−')[1]);
  } finally { delete globalThis.nativeAncienDemiEnveloppe; }
});

test('Sauvegarde : un seul ouvert, dossiers stricts', () => {
  const s = etat();
  s.pressRelations.fanTrust = 40;
  const d = ouvre(s, 'supporters_prix');
  assert.equal(D.valider(s), true);
  D.decider(s, d.id, 'baisser', AUJ);
  assert.equal(D.valider(s), true);
  const faux = JSON.parse(JSON.stringify(s));
  faux.dilemmes.dossiers.push({ ...faux.dilemmes.dossiers[0], id: 'autre', etat: 'ouvert', choisi: null, finGrace: null, suites: [] });
  assert.throws(() => D.valider(faux), /Plusieurs dilemmes ouverts/);
  const faux2 = JSON.parse(JSON.stringify(s));
  faux2.dilemmes.dossiers[0].modele = 'inconnu';
  assert.throws(() => D.valider(faux2), /invalide/);
  const faux3 = JSON.parse(JSON.stringify(s));
  faux3.dilemmesVersion = 2;
  assert.throws(() => D.valider(faux3), /inconnue/);
});
