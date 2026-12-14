'use strict';
// Prêts de pros sortants (native/engine/prets-pros.cjs) : règles seules, sur une carrière réduite construite ici (aucune
// VM, aucun tirage) : marqueur, liste et offres des clubs français, part de salaire, clause de rappel, réponse du joueur,
// quotas (8/6 prêtés, 6/8 accueillis, 3 du même prêteur, Nationale hors quota), dates limites (6 avril, 31 mars),
// un seul prêt par joueur, rappels (allers-retours, doublons), suivi hebdomadaire, remboursement, fin de saison.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const domaine = require('../native/engine/prets-pros.cjs');

const K = domaine.factory();
const R = K.REGLES;
const POS = ['pilier', 'talonneur', 'ailier'];

// Clubs 0-2 Élite, 3-4 deuxième division, 5 Nationale, 6 étranger. Club joué : 0.
function carriere() {
  const clubs = Array.from({ length: 7 }, (_, id) => ({
    id, name: 'Club ' + id, cash: 1000000,
    players: POS.flatMap((pos, i) => [0, 1, 2].map(k => ({ id: 'c' + id + '-' + pos + k, name: 'J' + id + pos + k, pos, rating: 60 + k * 5 + (id === 0 ? 0 : 1), age: 22, salary: 2000, injury: 0, condition: 100, contractEnd: 3 })))
  }));
  return {
    season: 1, club: 0, phase: 'league', live: null, round: 3, lineup: [], reserves: [], news: [], clubs,
    worldMode: { week: 3, leagues: { elite: { members: [0, 1, 2] }, accession: { members: [3, 4] }, nationale: { members: [5] }, prem: { members: [6] } } }
  };
}
const offre = (s, joueur, club, extra = {}) => {
  const st = s.pretsPros || K.creer(s);
  const o = { id: 'o-' + joueur + '-' + club, joueur, club, jour: '2026-09-01', expire: '2026-09-15', temps: 'titulaire', partAccueil: 80, interet: 90, statut: 'ouverte', ...extra };
  st.offres.push(o); return o;
};
const accepter = (s, o, opts = {}, jour = '2026-09-02') => K.accepter(s, o.id, { partPreteur: 20, rappel: false, rappelDoublons: false, ...opts }, jour);
const ou = (s, id) => s.clubs.findIndex(c => c.players.some(p => p.id === id));

test('Sans marqueur ni état : commandes refusées, aucune projection, validation inchangée', () => {
  const s = carriere(), avant = JSON.stringify(s);
  globalThis.S = s;
  try {
    assert.throws(() => K.execute('pret_pro_lister', { playerId: 'c0-pilier0', oui: true }), /pas encore ouverts/);
    assert.equal(K.project(), undefined);
    assert.equal(K.validate(s), true);
    assert.equal(K.semaine(s, '2026-09-01'), false);
    assert.equal(K.finSaison(s), false);
    assert.equal(K.clubSuivi(s, 1), false);
    assert.equal(JSON.stringify(s), avant);
  } finally { delete globalThis.S; }
  assert.deepEqual(domaine.commands, ['pret_pro_lister', 'pret_pro_accepter', 'pret_pro_refuser', 'pret_pro_rappeler', 'pret_pro_renvoyer', 'pret_pro_conclure']);
  assert.equal(R.marqueur.cle, 'vPrets');
  assert.equal(R.pretsEntrants, false); assert.equal(R.etranger, false);
});

test('Liste et offres : clubs français seulement, temps de jeu promis, déterministes, une par semaine', () => {
  const s = carriere();
  assert.throws(() => K.lister(s, 'inconnu', true, '2026-09-01'), /absent/);
  K.lister(s, 'c0-pilier1', true, '2026-09-01');
  assert.throws(() => K.lister(s, 'c0-pilier1', true, '2026-09-01'), /déjà proposé/);
  s.lineup = ['c0-ailier0'];
  assert.throws(() => K.lister(s, 'c0-ailier0', true, '2026-09-01'), /dans les 23/);
  const a = JSON.parse(JSON.stringify(s)), b = JSON.parse(JSON.stringify(s));
  for (const x of [a, b]) for (let w = 0; w < 6; w++) { x.worldMode.week = 10 + w; K.semaine(x, new Date(Date.UTC(2026, 8, 1 + w * 7)).toISOString().slice(0, 10)); }
  assert.deepEqual(a.pretsPros, b.pretsPros);
  const offres = a.pretsPros.offres;
  assert.ok(offres.length >= 1, 'offres : ' + offres.length);
  assert.ok(offres.filter(o => o.statut === 'ouverte').length <= R.offres.maxOuvertes);
  assert.ok(offres.every(o => o.statut === 'ouverte' ? o.expire >= '2026-10-06' : o.statut === 'expiree'));
  for (const o of offres) {
    assert.ok([1, 2, 3, 4, 5].includes(o.club), 'club français');
    // Le pilier 1 (65) : chaque club a deux piliers meilleurs (66, 71) → appoint ; le pilier 0 (60), aucune place.
    assert.equal(o.temps, 'appoint'); assert.equal(o.partAccueil, 40);
    assert.ok(o.interet >= R.offres.seuilInteret);
  }
  assert.equal(new Set(offres.map(o => o.club)).size, offres.length);
  // Même semaine relue : rien de plus.
  const n = offres.length; K.semaine(a, '2026-10-30'); assert.equal(a.pretsPros.offres.length, n);
  // Retiré de la liste : offres caduques.
  K.lister(a, 'c0-pilier1', false, '2026-10-30');
  assert.ok(a.pretsPros.offres.every(o => o.statut !== 'ouverte'));
  assert.equal(K.validate(a), true);
});

test('Accepter : part de salaire, clause de rappel, réponse du joueur, mouvement et suivi', () => {
  const s = carriere();
  let o = offre(s, 'c0-pilier2', 1, { partAccueil: 60, interet: 70 });
  assert.throws(() => accepter(s, o, { partPreteur: 35 }), /ne paie pas autant/);
  assert.throws(() => accepter(s, o, { partPreteur: 42 }), /part du salaire invalide/);
  assert.throws(() => accepter(s, o, { partPreteur: 40, rappelDoublons: true }), /refuse la clause/);
  assert.throws(() => accepter(s, o, {}, '2026-09-20'), /expirée/);
  assert.deepEqual(accepter(s, o, { partPreteur: 40 }), { ok: true });
  assert.equal(ou(s, 'c0-pilier2'), 1);
  const l = s.pretsPros.prets[0];
  assert.deepEqual([l.de, l.vers, l.partPreteur, l.rappel, l.statut, l.suivi], [0, 1, 40, false, 'en-cours', true]);
  assert.equal(K.clubSuivi(s, 1), true); assert.equal(K.clubSuivi(s, 2), false);
  assert.match(s.news[0], /prêté à Club 1/);
  // Un seul prêt par joueur et par saison.
  assert.throws(() => K.lister(s, 'c0-pilier2', true, '2026-09-03'), /absent|déjà prêté/);
  // Réponse du joueur : appoint refusé à 24 ans, descente de deux divisions refusée à 26 ans.
  const vieux = s.clubs[0].players.find(p => p.id === 'c0-talonneur0'); vieux.age = 24;
  o = offre(s, 'c0-talonneur0', 3, { temps: 'appoint', partAccueil: 40 });
  assert.deepEqual(accepter(s, o, { partPreteur: 60 }), { ok: false, raison: 'veut un vrai temps de jeu' });
  assert.equal(o.statut, 'refusee-joueur'); assert.equal(ou(s, 'c0-talonneur0'), 0);
  vieux.age = 26;
  o = offre(s, 'c0-talonneur0', 5, { id: 'o-nat' });
  assert.equal(accepter(s, o).raison, 'refuse de descendre aussi bas');
  vieux.age = 25;
  o = offre(s, 'c0-talonneur0', 5, { id: 'o-nat2' });
  assert.deepEqual(accepter(s, o), { ok: true });
  // Joueur blessé : pas de prêt.
  s.clubs[0].players.find(p => p.id === 'c0-ailier1').injury = 2;
  o = offre(s, 'c0-ailier1', 2);
  assert.throws(() => accepter(s, o), /blessé/);
  assert.equal(K.validate(s), true);
});

test('Quotas : 8 prêtés par l’Élite (Nationale hors quota), 6 accueillis en Élite, 3 du même prêteur, prêts existants comptés', () => {
  const s = carriere(), st = K.creer(s);
  const pret = (i, vers, de = 0) => ({ id: 'p' + i, joueur: 'x' + i, nom: 'x', de, vers, saison: 1, jour: '2026-09-01', temps: 'rotation', partPreteur: 40, rappel: false, rappelDoublons: false, statut: 'rappele', allersRetours: 1, doublon: false, suivi: true, semaines: [], rembourse: 0 });
  st.prets = [pret(1, 1), pret(2, 1)];
  assert.equal(K.quotas(s, st, 0, 1).ok, true);
  st.prets.push(pret(3, 1));
  assert.equal(K.quotas(s, st, 0, 1).ok, false, '3 du même prêteur');
  assert.equal(K.quotas(s, st, 0, 2).ok, true);
  st.prets = [1, 2, 3, 4, 5, 6, 7, 8].map(i => pret(i, i % 2 ? 3 : 4));
  assert.equal(K.quotas(s, st, 0, 2).sortants, 8);
  assert.equal(K.quotas(s, st, 0, 2).ok, false, '8 prêtés');
  assert.equal(K.quotas(s, st, 0, 5).ok, true, 'Nationale hors quota');
  // Accueil Élite : 6 au plus, prêts de l'ordinateur et du centre compris.
  st.prets = [];
  s.clubDirections = { loans: [1, 2, 3].map(i => ({ playerId: 'ia' + i, from: 3, to: 2, until: 1 })) };
  s.v78to81 = { loans: [{ id: 'cf1', from: 4, to: 2, season: 1 }, { id: 'cf2', from: 4, to: 2, season: 1 }] };
  assert.equal(K.quotas(s, st, 0, 2).entrants, 5); assert.equal(K.quotas(s, st, 0, 2).ok, true);
  s.v78to81.loans.push({ id: 'cf3', from: 4, to: 2, season: 1 });
  assert.equal(K.quotas(s, st, 0, 2).ok, false, '6 accueillis');
  // Deuxième division : prête 6, accueille 8.
  s.club = 3;
  st.prets = [1, 2, 3, 4, 5, 6].map(i => pret(i, [0, 1, 2, 4, 0, 1][i - 1], 3));
  assert.equal(K.quotas(s, st, 3, 4).ok, false);
  assert.equal(R.quotaPrets.accession, 6); assert.equal(R.quotaAccueil.accession, 8);
  // Joueur prêté par le centre de formation : pas de second prêt.
  s.club = 0; s.v78to81.loans.push({ id: 'c0-ailier2', from: 0, to: 4, season: 1 });
  assert.equal(K.eligible(s, st, s.clubs[0].players.find(p => p.id === 'c0-ailier2')), false);
});

test('Dates limites : 6 avril (Élite, deuxième division), 31 mars vers la Nationale', () => {
  const s = carriere();
  assert.equal(K.limite(s, 'elite'), '2027-04-06'); assert.equal(K.limite(s, 'nationale'), '2027-03-31');
  let o = offre(s, 'c0-pilier2', 1, { expire: '2027-05-01' });
  assert.throws(() => accepter(s, o, {}, '2027-04-07'), /date limite/);
  o = offre(s, 'c0-pilier1', 5, { expire: '2027-05-01' });
  assert.throws(() => accepter(s, o, {}, '2027-04-01'), /date limite/);
  assert.deepEqual(accepter(s, o, {}, '2027-03-31'), { ok: true });
  assert.throws(() => K.lister(s, 'c0-ailier2', true, '2027-04-07'), /date limite/);
});

test('Rappels : allers-retours entre divisions différentes, Élite-Élite seulement en doublon écrit au départ', () => {
  const s = carriere();
  // Élite → deuxième division avec clause : rappel puis renvoi, plusieurs fois.
  let o = offre(s, 'c0-pilier2', 3);
  accepter(s, o, { rappel: true });
  const l = s.pretsPros.prets[0];
  K.rappeler(s, l.id, '2026-10-01'); assert.equal(ou(s, 'c0-pilier2'), 0); assert.equal(l.statut, 'rappele');
  assert.throws(() => K.rappeler(s, l.id, '2026-10-02'), /introuvable/);
  K.renvoyer(s, l.id, '2026-10-08'); assert.equal(ou(s, 'c0-pilier2'), 3);
  K.rappeler(s, l.id, '2026-11-01'); K.renvoyer(s, l.id, '2026-11-08');
  assert.equal(l.allersRetours, 2);
  assert.throws(() => K.rappeler(s, l.id, '2027-04-07'), /date limite/);
  // Élite → Élite : la clause de rappel ne servirait jamais (refusée), seule la clause doublons est possible ;
  // rappel refusé hors doublon.
  o = offre(s, 'c0-talonneur2', 1);
  assert.throws(() => accepter(s, o, { rappel: true, rappelDoublons: true }), /rappel impossible entre deux clubs d’Élite/);
  assert.throws(() => accepter(s, o, { rappel: true }), /rappel impossible entre deux clubs d’Élite/);
  assert.equal(o.statut, 'ouverte');
  accepter(s, o, { rappelDoublons: true });
  const m = s.pretsPros.prets[1];
  assert.throws(() => K.rappeler(s, m.id, '2026-11-10'), /aucune clause de rappel/);
  // Doublon : un joueur du club joué est retenu par sa sélection ce jour-là.
  s.national = { career: { callups: [{ from: '2026-11-01', through: '2026-11-30', playerIds: ['c0-ailier0'] }] } };
  assert.equal(K.periodeDoublon(s, 0, '2026-11-10'), true); assert.equal(K.periodeDoublon(s, 0, '2026-12-10'), false);
  assert.deepEqual(K.rappeler(s, m.id, '2026-11-10'), { ok: true, doublon: true });
  K.renvoyer(s, m.id, '2026-11-30'); assert.equal(ou(s, 'c0-talonneur2'), 1);
  // Sans clause du tout : aucun rappel.
  o = offre(s, 'c0-ailier2', 4);
  accepter(s, o);
  assert.throws(() => K.rappeler(s, s.pretsPros.prets[2].id, '2026-10-01'), /aucune clause/);
  assert.equal(K.allersRetours(s, { de: 3, vers: 4 }), true);
  assert.equal(K.allersRetours(s, { de: 0, vers: 1 }), false);
  assert.equal(K.validate(s), true);
});

test('Semaine : part du salaire remboursée, suivi, prêt interrompu ; fin de saison : retours et archives', () => {
  const s = carriere();
  const o = offre(s, 'c0-pilier2', 3);
  accepter(s, o, { partPreteur: 25 });
  const l = s.pretsPros.prets[0], cash0 = s.clubs[0].cash, cash3 = s.clubs[3].cash;
  K.semaine(s, '2026-09-07');
  assert.equal(s.clubs[0].cash, cash0 - 500); assert.equal(s.clubs[3].cash, cash3 + 500); assert.equal(l.rembourse, 500);
  assert.deepEqual(l.semaines, [['2026-09-07', 0, 100]]);
  assert.equal(K.semaine(s, '2026-09-08'), false, 'une fois par semaine');
  s.worldMode.week++;
  s.clubs[3].players.find(p => p.id === 'c0-pilier2').injury = 3;
  K.semaine(s, '2026-09-14'); assert.equal(l.semaines[1][1], 3);
  // Un autre prêt dont le joueur quitte le club d'accueil : interrompu.
  const o2 = offre(s, 'c0-talonneur2', 4); accepter(s, o2);
  s.clubs[4].players = s.clubs[4].players.filter(p => p.id !== 'c0-talonneur2');
  s.worldMode.week++; K.semaine(s, '2026-09-21');
  assert.equal(s.pretsPros.prets[1].statut, 'interrompu');
  assert.equal(K.validate(s), true);
  // Fin de saison : le prêté revient, tout est archivé, la saison suivante repart à vide.
  s.phase = 'ended';
  K.finSaison(s);
  assert.equal(ou(s, 'c0-pilier2'), 0);
  assert.deepEqual(s.pretsPros.prets, []); assert.equal(s.pretsPros.saison, 2);
  assert.equal(s.pretsPros.archives[0].prets[0].statut, 'termine');
  s.season = 2; s.phase = 'league';
  assert.equal(K.validate(s), true);
  assert.equal(K.clubSuivi(s, 3), false);
});

test('Validation : état altéré refusé', () => {
  const s = carriere();
  accepter(s, offre(s, 'c0-pilier2', 3));
  const casse = f => { const x = JSON.parse(JSON.stringify(s)); f(x); assert.throws(() => K.validate(x), /Prêts de pros/); };
  casse(x => { x.pretsPros.version = 2; });
  casse(x => { x.pretsPros.inconnu = 1; });
  casse(x => { x.pretsPros.prets[0].statut = 'vendu'; });
  casse(x => { x.pretsPros.prets.push({ ...x.pretsPros.prets[0], id: 'autre' }); });
  casse(x => { x.clubs[3].players = x.clubs[3].players.filter(p => p.id !== 'c0-pilier2'); x.clubs[0].players.push({ id: 'c0-pilier2' }); });
  casse(x => { x.pretsPros.offres[0].club = 99; });
});

test('Club joué hors des divisions LNR : prêts fermés', () => {
  const s = carriere();
  for (const club of [5, 6]) {
    s.club = club;
    assert.equal(K.ouvert(s), false);
    assert.throws(() => K.creer(s), /réservés/);
  }
});

test('Liste commune des prêtés (marché, ventes, clubs de l’ordinateur) : en cours et rappelés, vide sans état', () => {
  const sortants = new Function(domaine.prelude + ';return pretsProsSortants;')();
  const s = carriere();
  assert.deepEqual(sortants(s), []);
  assert.deepEqual(sortants(null), []);
  accepter(s, offre(s, 'c0-pilier2', 3, { interet: 90 }), { rappel: true });
  accepter(s, offre(s, 'c0-talonneur2', 4));
  K.rappeler(s, s.pretsPros.prets[0].id, '2026-10-01');
  s.clubs[4].players = s.clubs[4].players.filter(p => p.id !== 'c0-talonneur2');
  s.worldMode.week++; K.semaine(s, '2026-10-05');
  // Le rappelé reste concerné par son prêt ; le prêt interrompu ne compte plus.
  assert.deepEqual(sortants(s), [{ id: 'c0-pilier2', from: 0, to: 3, season: 1 }]);
  s.pretsPros.prets[0].statut = 'en-cours';
  assert.deepEqual(sortants(s).map(l => l.id), ['c0-pilier2']);
  s.pretsPros.prets[0].saison = 0;
  assert.deepEqual(sortants(s), []);
});

// Rappel (décision de Léo, 14/12/2026) : la liste des prêtés dit en un mot pourquoi on ne peut pas rappeler.
test('Feuille des prêtés : raison courte quand le rappel est impossible, aucun reprêt après un rappel', () => {
  const s = carriere();
  let jour = '2026-10-01';
  globalThis.S = s; globalThis.CDWorldCareer = { calendarToday: () => jour };
  try {
    // Élite → Élite avec clause doublons seulement : hors doublon, la raison le dit.
    accepter(s, offre(s, 'c0-pilier2', 1), { rappelDoublons: true });
    // Élite → deuxième division avec clause : rappelable, puis plus de raison.
    accepter(s, offre(s, 'c0-pilier1', 3), { rappel: true });
    // Sans aucune clause.
    accepter(s, offre(s, 'c0-ailier2', 4));
    const lire = () => Object.fromEntries(K.feuille().prets.map(l => [l.joueur, l]));
    let f = lire();
    assert.deepEqual([f['c0-pilier2'].rappelable, f['c0-pilier2'].raison], [false, 'RAPPEL PENDANT LES DOUBLONS']);
    assert.deepEqual([f['c0-pilier1'].rappelable, f['c0-pilier1'].raison], [true, '']);
    assert.deepEqual([f['c0-ailier2'].rappelable, f['c0-ailier2'].raison], [false, 'PAS DE RAPPEL']);
    // Après la date limite : la raison l'écrit.
    jour = '2027-04-07';
    f = lire();
    assert.equal(f['c0-pilier1'].raison, 'DATE LIMITE PASSÉE');
    // Rappelé : le joueur compte toujours comme prêté de la saison, le staff ne peut pas le reprêter.
    jour = '2026-10-01';
    K.rappeler(s, s.pretsPros.prets.find(l => l.joueur === 'c0-pilier1').id, jour);
    const rappele = s.clubs[0].players.find(p => p.id === 'c0-pilier1');
    assert.equal(K.eligible(s, s.pretsPros, rappele), false);
    assert.throws(() => K.conclure(s, 'c0-pilier1', 3, jour), /déjà prêté cette saison/);
  } finally { delete globalThis.S; delete globalThis.CDWorldCareer; }
});
