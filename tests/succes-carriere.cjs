'use strict';
// Succès de carrière (native/engine/succes-carriere.cjs) : états fabriqués, idempotence, lecture seule,
// carrière neuve, garde-fou éthique. Aucun hasard, aucun réseau.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const api = require('../native/engine/succes-carriere.cjs')();

const neuf = () => ({ season: 1, club: 7, phase: 'league', history: [], worldMode: { yearbook: [] } });
const par = (liste, id) => liste.find(x => x.id === id);

function carriere() {
  const s = neuf();
  s.season = 5;
  s.worldMode.yearbook = [1, 2, 3].map(n => ({
    season: n, champions: { prem: 7, accession: 9 }, standings: { prem: [7, 8, 9], accession: [9, 1, 2] },
    finalists: { prem: 8 }, europe: { champions: { champion: n === 2 ? 7 : 3, finalist: 4 }, challenge: { champion: 5, finalist: 6 } },
    movement: n === 1 ? { promoted: [7] } : null,
  }));
  s.worldMode.yearbook.push({ season: 4, champions: { prem: 8 }, standings: { prem: [8, 1, 2, 7] }, europe: { champions: { champion: 3, finalist: 7 } } });
  const ligne = (saison, bilan, extra = {}) => ({
    saison, club: 7, bilan, pour: 400, contre: 200, largeVictoire: { pour: 55, contre: 10, adversaire: 1, semaine: 3 },
    affluence: { matchs: 10, total: 90000, max: 12000 }, capitaine: { id: 'c1', nom: 'Capi' },
    joueurs: [['p1', 'A', 20, 12, 60], ['p2', 'B', 15, 5, null]], ...extra,
  });
  s.memoireClub = { version: 1, saisons: [ligne(1, [10, 0, 0]), ligne(2, [9, 1, 2]), ligne(3, [12, 0, 4]), ligne(4, [3, 0, 9])] };
  s.nativeBoardReports = [{ season: 1, clubId: 7, objectives: [{ status: 'met' }, { status: 'met' }] }, { season: 2, clubId: 7, objectives: [{ status: 'met' }, { status: 'missed' }] }];
  s.memoireJoueurs = {
    version: 1,
    mouvements: [
      [1, 7, 1, 'a', 3, 100000, 60, 'transfert', null], [1, 7, 1, 'b', 3, null, 60, 'libre', null],
      [1, 7, 1, 'f1', 1, null, 55, 'formation', null], [2, 7, -1, 'a', 40, 350000, 62, 'vente', 8], [2, 7, -1, 'f1', 40, 50000, 62, 'vente', 8],
    ],
    debuts: [['f1', 1, 1, 2, null, 20, 10, 3, 55, 7], ['f1', 2, 1, 5, null, 20, 10, 3, 55, 7], ['f1', 3, 2, 6, 40, 20, 10, 3, 55, 7]],
    totaux: { f1: [[1, 20, 6, 1500], [2, 15, 5, 1100]] },
  };
  return s;
}

test('Succès déclenchés sur un état fabriqué, avec leur saison', () => {
  const l = api.liste(carriere());
  const ok = id => par(l, id).obtenu;
  for (const id of ['realisateur', 'premier_titre', 'trois_titres', 'titres_consecutifs', 'coupe_europe', 'finale_europe', 'double', 'montee', 'podium',
    'premier_forme', 'premiere_convocation', 'premiere_titularisation', 'premier_essai_jeune', 'jeune_trente_matchs',
    'premiere_victoire', 'dix_victoires', 'saison_sans_defaite', 'large_victoire', 'festival', 'fidele_cinquante', 'fidele_quatre_saisons',
    'capitaine_stable', 'objectifs_tenus', 'stade_garni', 'premiere_recrue', 'signature_libre', 'premiere_vente', 'belle_vente', 'plus_value', 'vente_formation']) assert.equal(ok(id), true, id);
  for (const id of ['cinq_formes', 'trois_jeunes_titulaires', 'objectifs_trois', 'cinquante_victoires', 'gros_transfert', 'cent_essais']) assert.equal(ok(id), false, id);
  assert.equal(par(l, 'premier_titre').saison, 1);
  assert.equal(par(l, 'trois_titres').saison, 2);
  assert.equal(par(l, 'coupe_europe').saison, 2);
  assert.equal(par(l, 'montee').saison, 1);
  assert.match(par(l, 'trois_titres').fait, /^4 titres$/);
  assert.equal(par(l, 'cinq_formes').saison, null);
  assert.match(par(l, 'cinq_formes').fait, /^1 \/ 5 /);
});

test('Saison en cours : seuls les cumuls comptent, jamais une saison inachevée pour les saisons « sans défaite »', () => {
  const s = neuf();
  s.history = Array.from({ length: 12 }, (_, i) => ({ season: 1, pair: [7, 2], score: [20, 10], week: i }));
  const l = api.liste(s);
  assert.equal(par(l, 'dix_victoires').obtenu, true);
  assert.equal(par(l, 'saison_sans_defaite').obtenu, false);
  s.phase = 'ended';
  assert.equal(par(api.liste(s), 'saison_sans_defaite').obtenu, true);
});

test('Idempotence : deux appels identiques, ids uniques et stables, 5 groupes, 30 à 50 succès', () => {
  const s = carriere();
  const a = api.liste(s), b = api.liste(s);
  assert.deepEqual(a, b);
  assert.ok(a.length >= 30 && a.length <= 50, String(a.length));
  assert.equal(new Set(a.map(x => x.id)).size, a.length);
  assert.equal(new Set(a.map(x => x.steam)).size, a.length);
  assert.deepEqual([...new Set(a.map(x => x.groupe))], ['parcours', 'jeunes', 'matchs', 'club', 'recrutement']);
  assert.ok(a.every(x => /^ACH_[A-Z0-9_]+$/.test(x.steam) && typeof x.obtenu === 'boolean' && typeof x.titre === 'string' && typeof x.fait === 'string'));
  // Un succès acquis le reste quand la carrière avance (faits conservés).
  const avant = new Set(a.filter(x => x.obtenu).map(x => x.id));
  s.season = 6; s.history = [];
  const c = api.liste(s);
  for (const id of avant) assert.equal(par(c, id).obtenu, true, id);
});

test('Lecture seule : S identique avant et après', () => {
  const s = carriere();
  const avant = JSON.stringify(s);
  api.liste(s); api.project(s); api.exportSteam(api.project(s));
  assert.equal(JSON.stringify(s), avant);
});

test('Carrière neuve ou état absent : tout à faux, sans plantage', () => {
  for (const s of [neuf(), {}, null, { memoireClub: 3, memoireJoueurs: { mouvements: 'x' }, worldMode: 5 }]) {
    const l = api.liste(s);
    assert.ok(l.every(x => x.obtenu === false && x.saison === null));
  }
  const p = api.project(neuf());
  assert.equal(p.obtenus, 0);
  assert.equal(p.groupes.length, 5);
});

test('Export neutre : identifiant et état seulement', () => {
  const l = api.liste(carriere());
  const e = api.exportSteam(l);
  assert.equal(e.length, l.length);
  assert.ok(e.every(x => Object.keys(x).join() === 'id,obtenu'));
  assert.deepEqual(api.exportSteam(api.project(carriere())), e);
});

test('Garde-fou : pas de monétisation, de série, de temps de jeu, ni de réseau dans le module', () => {
  const l = api.liste(carriere());
  const interdits = /série|quotidien|connexion|heure|jour\b|jours\b|achat|boutique|premium|payant|abonnement|gratuit|streak|daily|login|offre|bonus|limité|vite|urgence/i;
  for (const x of l) assert.doesNotMatch(x.titre + ' ' + x.fait, interdits, x.id);
  const src = fs.readFileSync(path.join(__dirname, '../native/engine/succes-carriere.cjs'), 'utf8');
  assert.doesNotMatch(src, /https?:|fetch\s*\(|require\(\s*['"](net|http|https|dgram|tls|child_process)['"]\)|XMLHttpRequest|WebSocket|Math\.random|Date\.now|new Date/);
  assert.doesNotMatch(src, /require\(/, 'module auto-contenu (injecté dans la VM)');
});

test('accord du nombre dans le fait d\'un succès non obtenu', () => {
  const s = require('../native/engine/succes-carriere.cjs')();
  const l = s.liste({});
  const un = l.find(x => x.id === 'coupe_europe');
  assert.match(un.fait, /^0 \/ 1 titre européen$/);
  const cinq = l.find(x => x.id === 'cinq_formes');
  assert.match(cinq.fait, /^0 \/ 5 joueurs formés$/);
});

test('« Sur le podium » : seulement la première division (ni champ, ni nationale, ni accession)', () => {
  const faux = (st) => { const s = neuf(); s.season = 3; s.worldMode.yearbook = [{ season: 1, champions: {}, standings: st }]; return par(api.liste(s), 'podium').obtenu; };
  assert.equal(faux({ champ: [1, 2, 7] }), false);
  assert.equal(faux({ nationale: [1, 7, 3] }), false);
  assert.equal(faux({ accession: [7, 1, 2] }), false);
  assert.equal(faux({ prem: [1, 2, 7] }), true);
});
