'use strict';
// Dernier jour des transferts (native/engine/dernier-jour-mutations.cjs) : dates limites du jeu,
// paliers, clôture qui contient le dernier jour, offres et rumeurs de dernière minute déterministes (caisse, masse, place,
// garde de vente, besoin au poste), bilan. Fonctions pures : aucune carrière lancée (voir dernier-jour-transferts-carriere.cjs).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const D = require('../native/engine/dernier-jour-mutations.cjs');
const CAL = require('../native/engine/calendrier-mutations.cjs');

const SAISON = 1, FIN = '2027-06-30';
const joueur = (i, x = {}) => ({ id: 'p' + i, nom: 'Joueur ' + i, poste: ['Talonneur', 'Ouvreur', 'Centre'][i % 3], valeur: 900000 - i * 60000,
  salaire: 6000 + i * 100, contractEnd: SAISON + 1 + (i % 2), vendable: true, club: 'Club joué', clubId: 1, ...x });
const club = (i, x = {}) => ({ id: 100 + i, nom: 'Club ' + i, caisse: 3000000, masse: 100000, limiteMasse: 200000, places: 5,
  besoins: { Talonneur: 40, Ouvreur: 30, Centre: 25 }, ...x });
const JOUEURS = Array.from({ length: 10 }, (_, i) => joueur(i));
const CLUBS = Array.from({ length: 8 }, (_, i) => club(i));
// Toutes les offres sur plusieurs graines (pour que les exclusions mordent sur un cas où une offre existerait sinon).
const GRAINES = Array.from({ length: 40 }, (_, i) => i + 1);
const offres = (joueurs, clubs, graines = GRAINES) => graines.flatMap(graine => D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs, clubs }));

test('branché : actif, chargé par le moteur (worker.cjs), derrière le marqueur posé à la création', () => {
  assert.equal(D.REGLAGES.actif, true);
  const fs = require('node:fs'), path = require('node:path');
  const worker = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'worker.cjs'), 'utf8');
  assert.match(worker, /require\('\.\/dernier-jour-mutations\.cjs'\)/);
  assert.match(worker, /S\.dernierJourTransferts=\{version:1\}/);
  assert.match(D.BRANCHEMENT, /S\.dernierJourTransferts\.version===1/);
});

test('dates limites = celles du jeu (vente, sans club, supplémentaires, jokers, prêts élite)', () => {
  const fs = require('node:fs'), path = require('node:path');
  const VENTE = require('../native/engine/vente-joueurs.json'), CALJ = require('../native/engine/calendrier-mutations.json');
  const prets = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'prets-pros.cjs'), 'utf8').match(/dateLimite:Object\.freeze\(\{elite:'(\d\d-\d\d)'/)[1];
  const e = id => D.REGLAGES.echeances.find(x => x.id === id);
  const p = (x) => ({ debut: x.debut, fin: x.fin });
  assert.deepEqual(p(e('mutations')), VENTE.fenetres.periodes[0]);
  const chercher = (o, cle) => o && typeof o === 'object' ? (o[cle]?.periodes ? o[cle] : Object.values(o).map(v => chercher(v, cle)).find(Boolean)) : undefined;
  const periode = cle => chercher(CALJ, cle).periodes[0];
  assert.deepEqual(p(e('sans-club')), periode('libres'));
  assert.deepEqual(p(e('supplementaires')), periode('supplementaires'));
  assert.deepEqual(p(e('jokers')), periode('jokers'));
  assert.equal(e('prets').fin, prets);
  assert.equal(e('mutations').libelle, 'Transferts');
});

test('ouverture des transferts le 1er mai, fermeture le 30 juin', () => {
  assert.equal(D.echeances('2027-04-30').find(x => x.id === 'mutations'), undefined);
  assert.equal(D.echeances('2027-05-01').find(x => x.id === 'mutations').fin, '2027-06-30');
  const e = D.echeances('2027-06-30').find(x => x.id === 'mutations');
  assert.equal(e.restants, 0);
  assert.equal(e.palier, 'dernier-jour');
  assert.equal(D.echeances('2027-07-01').find(x => x.id === 'mutations'), undefined);
});

test('autres dates limites et prochaines échéances (pastilles de l’écran)', () => {
  assert.equal(D.echeances('2026-07-15').find(x => x.id === 'sans-club').fin, '2026-12-31');
  assert.equal(D.echeances('2026-07-01').find(x => x.id === 'supplementaires'), undefined);
  assert.equal(D.echeances('2027-01-01').find(x => x.id === 'supplementaires').fin, '2027-01-31');
  assert.equal(D.echeances('2027-03-31').find(x => x.id === 'jokers').palier, 'dernier-jour');
  assert.equal(D.echeances('2027-04-01').find(x => x.id === 'jokers'), undefined);
  assert.equal(D.echeances('2027-04-06').find(x => x.id === 'prets').finLabel, '6 avril 2027');
  assert.deepEqual(D.prochaines('2027-06-30').map(x => [x.id, x.fin]),
    [['mutations', '2027-06-30'], ['sans-club', '2027-12-31'], ['supplementaires', '2028-01-31'], ['jokers', '2028-03-31'], ['prets', '2028-04-06']]);
  assert.equal(D.prochaines('2027-06-30')[0].restants, 0);
});

test('paliers : bornes J-3 et J-7', () => {
  const p = jour => D.echeances(jour).find(x => x.id === 'mutations');
  assert.deepEqual([p('2027-06-27').restants, p('2027-06-27').palier], [3, 'derniers-jours']);
  assert.deepEqual([p('2027-06-26').restants, p('2027-06-26').palier], [4, 'derniere-semaine']);
  assert.deepEqual([p('2027-06-23').restants, p('2027-06-23').palier], [7, 'derniere-semaine']);
  assert.deepEqual([p('2027-06-22').restants, p('2027-06-22').palier], [8, 'ouverte']);
  assert.equal(p('2027-06-29').palier, 'derniers-jours');
});

test('date mal formée refusée', () => {
  for (const j of ['2027-6-30', '30/06/2027', '2027-02-30', '', null, undefined, 20270630])
    assert.throws(() => D.echeances(j), TypeError, String(j));
  assert.throws(() => D.dernierJourDansCloture('2027-13-01'), TypeError);
  assert.throws(() => D.offresDerniereMinute({ graine: 1, saison: SAISON, fin: '2027-06-31', joueurs: JOUEURS, clubs: CLUBS }), TypeError);
  assert.throws(() => D.bilan([], { au: '2027-06-31' }), TypeError);
});

test('clôture de semaine qui contient le dernier jour', () => {
  assert.equal(D.dernierJourDansCloture('2027-06-24'), '2027-06-30');
  assert.equal(D.dernierJourDansCloture('2027-06-23'), null);
  assert.equal(D.dernierJourDansCloture('2027-06-30', 'mutations', 1), '2027-06-30');
  assert.equal(D.dernierJourDansCloture('2027-06-29', 'mutations', 1), null);
  assert.equal(D.dernierJourDansCloture('2027-07-01'), null);
});

test('entrées obligatoires : garde de vente, caisse, masse, places', () => {
  const { vendable, ...sansGarde } = JOUEURS[0];
  assert.throws(() => D.offresDerniereMinute({ graine: 1, saison: SAISON, fin: FIN, joueurs: [sansGarde], clubs: CLUBS }), /vendable/);
  for (const k of ['caisse', 'masse', 'limiteMasse', 'places']) {
    const c = { ...CLUBS[0] }; delete c[k];
    assert.throws(() => D.offresDerniereMinute({ graine: 1, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: [c] }), new RegExp(k));
    assert.throws(() => D.rumeursDerniereMinute({ graine: 1, saison: SAISON, joueurs: JOUEURS, clubs: [c] }), new RegExp(k));
  }
});

test('offres : déterministes, bornées, montant = indemnité ordinaire, graine prise en compte', () => {
  const parGraine = new Set();
  for (const graine of GRAINES) {
    const a = D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: CLUBS });
    assert.deepEqual(D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: CLUBS }), a, 'rejeu identique');
    assert.ok(a.length <= D.REGLAGES.offres.max);
    assert.equal(new Set(a.map(o => o.clubId)).size, a.length);
    for (const o of a) {
      const p = JOUEURS.find(x => x.id === o.playerId);
      assert.equal(o.montant, CAL.indemnite(p.valeur, p.salaire, p.contractEnd, SAISON));
      assert.equal(o.echeanceLabel, '30 juin 2027');
    }
    parGraine.add(JSON.stringify(a));
  }
  assert.ok(parGraine.size > 3, 'la graine change le tirage (' + parGraine.size + ' résultats distincts)');
});

test('offres : joueurs exclus (fin de contrat, retraité, engagé, invendable)', () => {
  assert.ok(offres(JOUEURS, CLUBS).length > 0);
  for (const x of [{ contractEnd: SAISON }, { retraiteAnnoncee: true }, { engage: true }, { vendable: false }]) {
    const j = JOUEURS.map(p => ({ ...p, ...x }));
    assert.deepEqual(offres(j, CLUBS), [], JSON.stringify(x));
  }
  // Un seul joueur exclu : il n'apparaît jamais, les autres oui.
  const j = JOUEURS.map((p, i) => i === 0 ? { ...p, retraiteAnnoncee: true } : i === 1 ? { ...p, engage: true } : p);
  const o = offres(j, CLUBS);
  assert.ok(o.length > 0 && !o.some(x => x.playerId === 'p0' || x.playerId === 'p1'));
  assert.ok(offres(JOUEURS, CLUBS).some(x => x.playerId === 'p0'), 'p0 reçoit des offres sans retraite');
});

test('offres : acheteur sans caisse, sans masse, sans place ou sans besoin suffisant écarté', () => {
  const t = (x, msg) => assert.deepEqual(offres(JOUEURS, CLUBS.map(c => ({ ...c, ...x }))), [], msg);
  t({ caisse: 400000 }, 'réserve de caisse');
  t({ masse: 199000 }, 'limite de masse');
  t({ places: 0 }, 'place de la saison suivante');
  t({ besoins: { Talonneur: 19, Ouvreur: 19, Centre: 19 } }, 'besoin sous le minimum');
  assert.ok(offres(JOUEURS, CLUBS.map(c => ({ ...c, besoins: { Talonneur: 20, Ouvreur: 20, Centre: 20 } }))).length > 0, 'besoin au minimum accepté');
});

test('offres : un club une seule fois', () => {
  const seul = [club(0)];
  let deux = 0;
  for (const graine of GRAINES) {
    const a = D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: seul });
    assert.ok(a.length <= 1);
    if (a.length) deux += D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: [club(0), club(1)] }).length === 2 ? 1 : 0;
  }
  assert.ok(deux > 0, 'avec deux clubs, deux offres possibles');
});

test('rumeurs : déterministes, jamais le club du joueur, vraies seulement si l’intéressé peut conclure', () => {
  const monde = JOUEURS.map((p, i) => ({ ...p, clubId: 100 + (i % 8), club: 'Club ' + (i % 8) }));
  let vraies = 0, fausses = 0;
  for (const graine of GRAINES) {
    const r = D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs: CLUBS });
    assert.deepEqual(D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs: CLUBS }), r);
    assert.ok(r.length <= D.REGLAGES.rumeurs.max);
    for (const x of r) { assert.notEqual(x.interesseId, x.clubId); x.vraie ? vraies++ : fausses++; }
  }
  assert.ok(vraies > 0 && fausses > 0, 'vraies ' + vraies + ', fausses ' + fausses);
  for (const x of [{ caisse: 0 }, { masse: 200000 }, { places: 0 }]) {
    const r = GRAINES.flatMap(graine => D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs: CLUBS.map(c => ({ ...c, ...x })) }));
    assert.ok(r.length > 0 && r.every(y => !y.vraie), JSON.stringify(x));
  }
});

test('bilan du dernier jour : bornes du et au comprises', () => {
  const A = [{ texte: 'a', montant: 100, date: '2027-06-29' }, { texte: 'b', montant: 500, date: '2027-06-30' },
    { texte: 'c', montant: 300, date: '2027-06-30' }, { texte: 'd', montant: 200, date: '2027-06-30' }, { texte: 'e', montant: 50, date: '2027-06-30' },
    { texte: 'f', montant: 900, date: '2027-07-01' }];
  const b = D.bilan(A, { du: '2027-06-30', au: '2027-06-30' });
  assert.deepEqual([b.n, b.total, b.top.map(x => x.texte)], [4, 1050, ['b', 'c', 'd']]);
  assert.equal(D.bilan(A, { du: '2027-06-30' }).n, 5, 'sans borne au, le 1er juillet compte');
  assert.equal(D.bilan(A, { au: '2027-06-29' }).n, 1);
});

test('rumeurs : part de vraies pistes proche de tauxRealisation quand des clubs peuvent conclure', () => {
  const monde = JOUEURS.map((p, i) => ({ ...p, clubId: 100 + (i % 8), club: 'Club ' + (i % 8) }));
  const r = GRAINES.flatMap(graine => D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs: CLUBS }));
  const part = r.filter(x => x.vraie).length / r.length;
  assert.ok(r.length >= 100, 'échantillon ' + r.length);
  assert.ok(Math.abs(part - D.REGLAGES.rumeurs.tauxRealisation) < 0.12, 'part de vraies ' + part.toFixed(2));
  // Une vraie piste désigne toujours un club qui peut conclure.
  for (const x of r.filter(y => y.vraie)) {
    const c = CLUBS.find(k => k.id === x.interesseId), p = monde.find(k => k.id === x.playerId);
    assert.ok(D.peutAcheter(c, p, CAL.indemnite(p.valeur, p.salaire, p.contractEnd, SAISON), D.REGLAGES.rumeurs.reserveAcheteur));
  }
});

test('besoin du club en fonction (jeu branché) : même règle que la table par poste', () => {
  const avecFonction = CLUBS.map(c => { const { besoins, ...reste } = c; return { ...reste, besoin: p => besoins[p.poste] ?? 0 }; });
  for (const graine of GRAINES.slice(0, 10)) {
    assert.deepEqual(D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: avecFonction }),
      D.offresDerniereMinute({ graine, saison: SAISON, fin: FIN, joueurs: JOUEURS, clubs: CLUBS }));
  }
  const sansBesoin = CLUBS.map(c => ({ ...c, besoins: undefined, besoin: () => 0 }));
  assert.deepEqual(offres(JOUEURS, sansBesoin), []);
});
