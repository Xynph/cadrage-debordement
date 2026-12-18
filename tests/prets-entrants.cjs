'use strict';
// Prêts entrants (native/engine/prets-entrants.cjs) : règles seules, sur une carrière réduite construite ici (aucune VM, aucun
// tirage) : demande, réponse du prêteur et du joueur, part de salaire, durée et retour, quotas, date limite, paie du prêteur.
// Carrière Monde réelle : tests/prets-entrants-carriere.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const domaine = require('../native/engine/prets-entrants.cjs');
const sortants = require('../native/engine/prets-pros.cjs');

const P = sortants.factory();
globalThis.nativeSystems = { domain: id => { assert.equal(id, 'pretsPros'); return P; } };
const K = domaine.factory();
const R = K.REGLES;

// Clubs 0 (le nôtre), 1, 2 et 6 en Élite ; 3 et 4 en 2e division ; 5 en Nationale. Chaque club : quatre ouvreurs (75, 70, 65, 60)
// de 26 ans et trois piliers ; chez nous, le titulaire et la doublure sont blessés.
function carriere() {
  const ligne = (club, pos, k, note) => ({ id: 'c' + club + '-' + pos + k, name: 'J' + club + pos + k, pos, rating: note, age: 26, salary: 4000, injury: 0, condition: 100, contractEnd: 3 });
  const clubs = Array.from({ length: 9 }, (_, id) => ({
    id, name: 'Club ' + id, cash: 1000000,
    players: [...[75, 70, 65, 60].map((n, k) => ligne(id, 'ouvreur', k, n)), ...[72, 68, 64].map((n, k) => ligne(id, 'pilier', k, n))]
  }));
  clubs[0].players = clubs[0].players.filter(p => p.pos !== 'ouvreur' || p.rating >= 70);
  for (const p of clubs[0].players) if (p.pos === 'ouvreur') p.injury = 12;
  return {
    season: 1, club: 0, phase: 'league', live: null, round: 8, lineup: [], reserves: [], news: [], clubs,
    worldMode: { week: 8, leagues: { elite: { members: [0, 1, 2, 6, 7, 8] }, accession: { members: [3, 4] }, nationale: { members: [5] } } }
  };
}
const JOUR = '2026-10-05';
const ou = (s, id) => s.clubs.findIndex(c => c.players.some(p => p.id === id));
const joueur = (s, id) => s.clubs[ou(s, id)].players.find(p => p.id === id);
const demander = (s, playerId, part = 100, duree = 8, jour = JOUR) => K.demander(s, { playerId, part, duree }, jour);
// Un club qui accepte de parler de ce 3e ouvreur cette saison (réponse fixe, sans tirage).
const ouvert = (s, clubs = [1, 2, 6, 7, 8, 3, 4], rang = 2) => {
  const c = clubs.find(c => K._tests.compte(s, 'c' + c + '-ouvreur' + rang, c) === false);
  assert.ok(c !== undefined, 'au moins un club ouvert');
  return c;
};

test('Sans prêt : rien ne change, aucune clé ni projection', () => {
  const s = carriere(), avant = JSON.stringify(s);
  globalThis.S = s;
  try {
    assert.equal(K.project(), undefined);
    assert.equal(K.validate(s), true);
    assert.equal(K.observer(s, '2027-07-02'), 0);
    assert.equal(K.semaine(s, JOUR), false);
    assert.deepEqual(K.retours(s), []);
    assert.equal(K.estEntrant('c1-ouvreur2'), false);
    assert.equal(JSON.stringify(s), avant);
  } finally { delete globalThis.S; }
  assert.deepEqual(domaine.commands, ['pret_entrant_demander']);
});

test('Demande acceptée : le joueur arrive, seule notre part du salaire est chez nous', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  const r = demander(s, id, 75, 8);
  assert.equal(r.ok, true); assert.equal(r.accepte, true, r.raison);
  assert.equal(ou(s, id), 0);
  assert.equal(joueur(s, id).salary, 3000);
  assert.equal(s.clubs[c].cash, 1000000, 'aucune indemnité');
  const l = s.pretsEntrants.prets[0];
  assert.deepEqual([l.de, l.vers, l.part, l.salaire, l.salaireMoi, l.jour, l.fin, l.statut], [c, 0, 75, 4000, 3000, JOUR, '2026-11-30', 'en-cours']);
  assert.ok(s.news[0].includes(joueur(s, id).name));
  assert.equal(K.validate(s), true);
  assert.throws(() => demander(s, id), /prêté cette saison|déjà/);
});

test('Refus du prêteur avec sa raison : titulaire, doublure, blessés à son poste, salaire, pas envie', () => {
  const s = carriere(), c = ouvert(s), de = n => 'c' + c + '-ouvreur' + n;
  const refus = (r, code) => { assert.deepEqual([r.ok, r.accepte, r.code], [true, false, code]); assert.ok(r.raison.length > 10); assert.equal(/\d/.test(r.raison), false, 'aucun chiffre : ' + r.raison); };
  refus(demander(s, de(0)), 'titulaire');
  refus(demander(s, de(1)), 'doublure');
  refus(demander(s, de(2), 50), 'salaire');
  assert.equal(s.pretsEntrants, undefined, 'un refus n’écrit rien');
  // Le quatrième : la moitié suffit.
  const s2 = carriere(), c2 = ouvert(s2, [1, 2, 6, 7, 8], 3);
  refus(demander(s2, 'c' + c2 + '-ouvreur3', 25), 'salaire');
  assert.equal(demander(s2, 'c' + c2 + '-ouvreur3', 50).accepte, true);
  // Blessés chez eux : le troisième devient indispensable.
  const s3 = carriere(), c3 = ouvert(s3);
  s3.clubs[c3].players.find(p => p.id === 'c' + c3 + '-ouvreur0').injury = 6;
  refus(demander(s3, 'c' + c3 + '-ouvreur2'), 'blesses');
  // Un jeune : ils le prêtent pour qu'il joue, à moindre frais.
  const s4 = carriere(), c4 = ouvert(s4);
  s4.clubs[c4].players.find(p => p.id === 'c' + c4 + '-ouvreur2').age = 20;
  assert.equal(demander(s4, 'c' + c4 + '-ouvreur2', 50).accepte, true);
  // Le club qui ne veut pas : même réponse toute la saison, quelle que soit la part ou la semaine.
  const s5 = carriere(), non = 1;
  let graine = 0;
  while (graine < 200 && !K._tests.compte({ ...s5, careerVariation: { seed: graine } }, 'c1-ouvreur2', non)) graine++;
  s5.careerVariation = { seed: graine };
  refus(demander(s5, 'c' + non + '-ouvreur2', 100, 4), 'compte');
  s5.worldMode.week = 20;
  refus(demander(s5, 'c' + non + '-ouvreur2', 100, 'saison', '2027-01-10'), 'compte');
});

test('Refus du joueur : il ne vient pas pour être troisième à son poste, sauf s’il est jeune', () => {
  const s = carriere(), c = ouvert(s);
  for (const p of s.clubs[0].players) p.injury = 0;
  const r = demander(s, 'c' + c + '-ouvreur2');
  assert.deepEqual([r.accepte, r.code], [false, 'temps']);
  s.clubs[c].players.find(p => p.id === 'c' + c + '-ouvreur2').age = 22;
  assert.equal(demander(s, 'c' + c + '-ouvreur2').accepte, true);
});

test('Ce qui bloque avant toute réponse : date, pays, joueur indisponible, effectif, plafond, quotas', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  assert.throws(() => demander(s, id, 100, 8, '2027-04-07'), /date limite/i);
  assert.throws(() => demander(s, 'c5-ouvreur2'), /club prêteur/i);
  assert.throws(() => demander(s, 'c0-pilier2'), /déjà/i);
  assert.throws(() => demander(s, 'inconnu'), /introuvable/i);
  assert.throws(() => demander(s, id, 80), /part/i);
  assert.throws(() => demander(s, id, 100, 6), /durée/i);
  joueur(s, id).injury = 3; assert.throws(() => demander(s, id), /blessé/i); joueur(s, id).injury = 0;
  joueur(s, id).contractEnd = 0; assert.throws(() => demander(s, id), /contrat/i); joueur(s, id).contractEnd = 3;
  globalThis.professionalPlaces = () => 0;
  assert.throws(() => demander(s, id), /effectif complet/i);
  delete globalThis.professionalPlaces;
  globalThis.budgetPlafondAnnuel = club => (club.players.reduce((n, p) => n + p.salary, 0) + 2000) * 52;
  assert.throws(() => demander(s, id, 75), /plafond/i);
  assert.equal(demander(s, id, 50).code, 'salaire', 'la part payée seule compte sous le plafond');
  delete globalThis.budgetPlafondAnnuel;
  assert.equal(s.pretsEntrants, undefined);
});

test('Quotas réels : six accueillis en Élite, trois du même club, partagés avec les prêts sortants', () => {
  const s = carriere();
  for (const club of s.clubs) for (const p of club.players) if (club.id && p.pos === 'ouvreur') p.age = 20;
  const vivier = [1, 2, 6, 7, 8, 3, 4].flatMap(c => [2, 3].map(k => [c, 'c' + c + '-ouvreur' + k]));
  const pris = [];
  for (const [c, id] of vivier) {
    if (pris.length === 6) break;
    if (K._tests.compte(s, id, c)) continue;
    const r = demander(s, id);
    if (r.accepte) pris.push(id);
  }
  assert.equal(pris.length, 6, 'six arrivées possibles dans le vivier');
  const reste = vivier.find(([c, id]) => !pris.includes(id) && ou(s, id) === c);
  assert.throws(() => demander(s, reste[1]), /quota/i);
  // Le module des prêts sortants les voit aussi : un seul prêt par joueur et par saison.
  assert.equal(P.quotas(s, P.courant(s), Number(pris[0].slice(1, 2)), 0).entrants, 6);
  assert.equal(P.eligible(s, P.courant(s), joueur(s, pris[0])), false);
});

test('Durée et retour : à l’échéance, jamais avant, au plus tard le 1er juillet, salaire et fiche rendus', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  joueur(s, id).joinedSeason = 0; joueur(s, id).formerClub = 'Ancien';
  const avant = JSON.stringify(joueur(s, id));
  demander(s, id, 75, 4);
  s.lineup = [id, null]; s.reserves = [id];
  assert.equal(K.observer(s, '2026-11-01'), 0);
  assert.equal(K.observer(s, '2026-11-02'), 1);
  assert.equal(ou(s, id), c);
  assert.equal(JSON.stringify(joueur(s, id)), avant);
  assert.deepEqual([s.lineup, s.reserves], [[null, null], [null]]);
  assert.equal(s.pretsEntrants.prets[0].statut, 'termine');
  assert.equal(K.observer(s, '2026-11-09'), 0);
  assert.equal(K.validate(s), true);
  // Jusqu'à la fin de saison, ou une durée qui la dépasserait : retour le 1er juillet.
  for (const [duree, jour] of [['saison', JOUR], [12, '2027-04-06']]) {
    const t = carriere(), d = ouvert(t);
    demander(t, 'c' + d + '-ouvreur2', 100, duree, jour);
    const fin = t.pretsEntrants.prets[0].fin;
    assert.ok(fin <= '2027-07-01' && (duree !== 'saison' || fin === '2027-07-01'), fin);
    assert.deepEqual(K.retours(t), [{ from: d, playerId: 'c' + d + '-ouvreur2' }]);
    assert.equal(ou(t, 'c' + d + '-ouvreur2'), d);
    assert.deepEqual(K.retours(t), [], 'rien à refaire');
  }
});

test('Chaque semaine, le prêteur paie sa part ; fin de saison : tout rentre et s’archive', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  demander(s, id, 75, 'saison');
  assert.equal(K.semaine(s, '2026-10-12'), true);
  assert.equal(s.clubs[c].cash, 1000000 - 1000);
  assert.equal(K.semaine(s, '2026-10-12'), false, 'une fois par semaine');
  assert.equal(s.pretsEntrants.prets[0].paye, 1000);
  assert.equal(K.finSaison(s), true);
  assert.equal(ou(s, id), c);
  assert.equal(s.pretsEntrants.saison, 2);
  assert.equal(s.pretsEntrants.prets.length, 0);
  assert.equal(s.pretsEntrants.archives[0].prets[0].joueur, id);
  s.season = 2;
  assert.equal(K.validate(s), true);
});

test('Emprunté disparu avant l’échéance : prêt interrompu, la carrière reste enregistrable', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  demander(s, id, 100, 12);
  s.clubs[0].players = s.clubs[0].players.filter(p => p.id !== id);
  assert.equal(K.observer(s, '2026-10-06'), 0);
  assert.equal(s.pretsEntrants.prets[0].statut, 'interrompu');
  assert.equal(K.validate(s), true);
});

test('Ancienne carrière sans monde : l’observateur ne lit même pas la date', () => {
  globalThis.CDWorldCareer = { calendarToday: () => { throw TypeError('pas de worldMode'); } };
  try {
    assert.equal(K.observer({ season: 1, clubs: [] }), 0);
  } finally { delete globalThis.CDWorldCareer; }
});

test('Marché : un emprunté compte comme un prêt, et un état abîmé est refusé', () => {
  const s = carriere(), c = ouvert(s), id = 'c' + c + '-ouvreur2';
  demander(s, id);
  const liste = new Function(sortants.prelude + 'return pretsProsSortants;')()(s);
  assert.deepEqual(liste, [{ id, from: c, to: 0, season: 1 }]);
  const casse = JSON.parse(JSON.stringify(s));
  casse.clubs[0].players = casse.clubs[0].players.filter(p => p.id !== id);
  assert.throws(() => K.validate(casse), /Prêts entrants/);
});

// ------------------------------------------------------------------ la feuille des candidats (onglet Recrutement › Prêts)
function lireFeuille(s, payload = {}, jour = JOUR) {
  globalThis.S = s; globalThis.CDWorldCareer = { calendarToday: () => jour };
  try { return K.feuille(payload); } finally { delete globalThis.S; delete globalThis.CDWorldCareer; }
}

test('Feuille : les joueurs à partir du 3e chez eux que la demande examine, sans rien écrire', () => {
  const s = carriere(), x = id => joueur(s, id);
  x('c1-ouvreur2').injury = 3;          // blessé
  x('c2-ouvreur2').contractEnd = 0;     // contrat terminé
  x('c6-ouvreur2').age = 17;            // trop jeune
  const avant = JSON.stringify(s);
  const f = lireFeuille(s, { poste: 'ouvreur' });
  assert.equal(JSON.stringify(s), avant, 'lecture seule');
  assert.equal(f.ouvert, true); assert.equal(f.fermee, null); assert.equal(f.poste, 'ouvreur');
  const vus = new Set(f.candidats.map(c => c.id));
  for (const c of s.clubs) for (const p of c.players.filter(p => p.pos === 'ouvreur' && c.id !== s.club)) {
    let propose = false;
    // Ni leur titulaire ni leur première doublure : ils ne partent jamais, la liste ne les propose pas.
    try { propose = !['titulaire', 'doublure'].includes(demander(JSON.parse(avant), p.id, 100).code); } catch (e) { /* écarté d'office */ }
    assert.equal(vus.has(p.id), propose, p.id);
  }
  for (const id of ['c1-ouvreur2', 'c2-ouvreur2', 'c6-ouvreur2', 'c5-ouvreur2', 'c0-ouvreur0']) assert.equal(vus.has(id), false, id);
  const c = f.candidats.find(c => c.id === 'c3-ouvreur3');
  assert.deepEqual([c.playerId, c.clubId, c.clubName, c.division, c.rang, c.salary, c.clubPris], ['c3-ouvreur3', 3, 'Club 3', 'accession', 4, 4000, 0]);
  assert.equal('rating' in c, false, 'aucune note du moteur');
  assert.deepEqual(c.parts.map(p => [p.part, p.montant]), [[25, 1000], [50, 2000], [75, 3000], [100, 4000]]);
  assert.ok(c.parts.every(p => p.masseApres === f.masse + p.montant * 52 && p.blocage === null));
  const masse = s.clubs[0].players.reduce((n, p) => n + p.salary, 0) * 52;
  assert.equal(f.masse, masse);
  assert.deepEqual(f.blesses.map(b => b.id), ['c0-ouvreur0', 'c0-ouvreur1']);
  assert.deepEqual(f.quota, { pris: 0, max: 6, maxClub: 3 });
  assert.equal(f.limite, '2027-04-06');
  assert.deepEqual(f.durees, [{ duree: 4, fin: '2026-11-02' }, { duree: 8, fin: '2026-11-30' }, { duree: 12, fin: '2026-12-28' }, { duree: 'saison', fin: '2027-07-01' }]);
  const pilier = f.postes.find(p => p.pos === 'pilier');
  assert.equal(pilier.blesses, 0);
  assert.equal(pilier.n, lireFeuille(s, { poste: 'pilier' }).candidats.length);
  assert.equal(f.postes.find(p => p.pos === 'ouvreur').blesses, 2);
  assert.equal(lireFeuille(s).poste, 'ouvreur', 'sans choix : le poste de notre blessé');
});

test('Feuille : demande fermée avec sa raison, club prêteur au complet, club hors divisions', () => {
  const s = carriere();
  const tard = lireFeuille(s, { poste: 'ouvreur' }, '2027-04-07');
  assert.equal(tard.fermee, 'Date limite des prêts passée.');
  assert.deepEqual(tard.candidats, []);
  const c = [1, 2, 6, 7, 8, 3, 4].find(c => ['ouvreur2', 'ouvreur3', 'pilier2'].every(n => !K._tests.compte(s, 'c' + c + '-' + n, c)));
  assert.ok(c !== undefined, 'un club qui prête les trois');
  joueur(s, 'c' + c + '-pilier2').age = 20;    // à 24 ans et plus, il refuserait d’être 3e chez nous
  for (const id of ['c' + c + '-ouvreur2', 'c' + c + '-ouvreur3', 'c' + c + '-pilier2']) { const r = demander(s, id, 100); assert.equal(r.accepte, true, id + ' ' + r.raison); }
  const f = lireFeuille(s, { poste: 'pilier' });
  assert.equal(f.candidats.some(x => x.clubId === c), false, 'trois prêts de ce club : plus rien à y demander');
  assert.equal(f.quota.pris, 3);
  const n = carriere(); n.club = 5;
  assert.deepEqual(lireFeuille(n), { ouvert: false });
});

// ------------------------------------------------------------------ la note estimée par notre recruteur
const recruteur = level => ({ version: 1, people: [[{ id: 'r' + level, role: 'scout', clubId: 0, level, contractEnd: 3 }]] });
// Une carrière avec beaucoup de candidats au même poste, tous de Niveau 68 (l'erreur se lit sur la moyenne).
function vivierEstime(niveauRecruteur, graine = 7) {
  const s = carriere();
  s.careerVariation = { seed: graine };
  if (niveauRecruteur !== null) s.staffCareer = recruteur(niveauRecruteur);
  for (const club of s.clubs) {
    if (!club.id) continue;
    // Deux meilleurs devant eux : ils sont à partir du 3e chez eux, donc proposés.
    for (const [k, note] of [[8, 90], [9, 89]]) club.players.push({ id: 'c' + club.id + '-arriere' + k, name: 'A' + club.id + k, pos: 'arriere', rating: note, age: 26, salary: 4000, injury: 0, condition: 100, contractEnd: 3 });
    for (let k = 0; k < 8; k++) club.players.push({ id: 'c' + club.id + '-arriere' + k, name: 'A' + club.id + k, pos: 'arriere', rating: 68, age: 26, salary: 4000, injury: 0, condition: 100, contractEnd: 3 });
  }
  return s;
}
// L'estimation du recruteur (K.estimer) ne sort plus vers l'écran des Prêts (décision de Léo du 17/12/2026 : jamais observé =
// aucune note) ; elle reste son jugement interne (recherche ciblée : note minimum, classement de ses propositions).
const estimations = s => Object.fromEntries(lireFeuille(s, { poste: 'arriere' }).candidats.map(c => [c.id, K.estimer(s, joueur(s, c.id))]));
const ecart = s => { const v = Object.values(estimations(s)); assert.ok(v.length > 30); return v.reduce((n, x) => n + Math.abs(x - 68), 0) / v.length; };

test('Note estimée : entière, stable d’une visite à l’autre, propre à la carrière, rien d’écrit', () => {
  const s = vivierEstime(70), avant = JSON.stringify(s);
  const a = estimations(s);
  assert.ok(Object.values(a).every(Number.isSafeInteger), 'une estimation entière par joueur jamais observé');
  assert.deepEqual(estimations(s), a, 'la même à la visite suivante');
  s.worldMode.week += 3;
  assert.deepEqual(estimations(s), a, 'le temps seul ne la change pas');
  s.worldMode.week -= 3;
  assert.equal(JSON.stringify(s), avant, 'consulter n’écrit rien');
  assert.notDeepEqual(estimations(vivierEstime(70, 8)), a, 'une autre carrière, d’autres estimations');
  assert.ok(Object.values(a).some(x => x !== 68), 'le recruteur peut se tromper');
});

test('Note estimée : un recruteur faible (ou absent) se trompe plus, dans des bornes réglées', () => {
  const bon = ecart(vivierEstime(90)), faible = ecart(vivierEstime(45)), aucun = ecart(vivierEstime(null));
  assert.ok(faible > bon * 2, 'faible ' + faible + ' > bon ' + bon);
  assert.equal(aucun, faible, 'sans recruteur : comme le plus faible');
  const E = R.estimation;
  for (const [niveau, max] of [[90, E.bon.erreur], [45, E.faible.erreur]])
    for (const x of Object.values(estimations(vivierEstime(niveau)))) assert.ok(Math.abs(x - 68) <= max, niveau + ' : ' + x);
  // Le meilleur de nos recruteurs compte ; un contrat terminé ne compte plus.
  const s = vivierEstime(45);
  s.staffCareer.people[0].push({ id: 'r90', role: 'scout', clubId: 0, level: 90, contractEnd: 3 });
  assert.deepEqual(estimations(s), estimations(vivierEstime(90)));
  s.staffCareer.people[0][1].contractEnd = 0;
  assert.deepEqual(estimations(s), estimations(vivierEstime(45)));
});

test('Feuille des Prêts : aucune note estimée, observé ou non (l’écran reprend la note du staff, « — » sinon)', () => {
  const s = vivierEstime(70), vu = 'c1-arriere0';
  globalThis.nativeKnowledge = { stages: () => new Map([[vu, 'observed']]) };
  try {
    const f = lireFeuille(s, { poste: 'arriere' });
    assert.ok(f.candidats.length > 30);
    assert.ok(f.candidats.every(c => c.noteEstimee === undefined), 'aucune note estimée envoyée à l’écran');
  } finally { delete globalThis.nativeKnowledge; }
});
