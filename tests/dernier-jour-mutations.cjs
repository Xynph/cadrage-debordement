'use strict';
// Dernier jour des mutations (native/engine/dernier-jour-mutations.cjs, prompts/CADRAGE-dernier-jour-20261207.md) :
// dates limites réelles LNR 2026/2027, clôture qui contient le dernier jour, offres et rumeurs de dernière minute
// déterministes, bilan. Module pur non branché : aucun lancement de carrière (Monde uniquement si un jour il l'est).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const D = require('../native/engine/dernier-jour-mutations.cjs');
const CAL = require('../native/engine/calendrier-mutations.cjs');

test('non branché : actif=false et aucun module du jeu ne le charge', () => {
  assert.equal(D.REGLAGES.actif, false);
  const fs = require('node:fs'), path = require('node:path');
  const dir = path.join(__dirname, '..', 'native', 'engine');
  for (const f of fs.readdirSync(dir).filter(n => n.endsWith('.cjs') && n !== 'dernier-jour-mutations.cjs'))
    assert.ok(!fs.readFileSync(path.join(dir, f), 'utf8').includes('dernier-jour-mutations'), f + ' ne doit pas charger le module');
});

test('dates limites réelles 2026/2027 (Livre 4, art. 4020, 4036, 4039, 4044, 4054)', () => {
  const e = id => D.echeances('2026-06-30').find(x => x.id === id);
  assert.equal(e('mutations').fin, '2026-06-30');
  assert.equal(e('mutations').restants, 0);
  assert.equal(e('mutations').palier, 'dernier-jour');
  // Clubs promus : jusqu'au 7 juillet.
  assert.equal(D.echeances('2026-07-03', { promu: true }).find(x => x.id === 'mutations').fin, '2026-07-07');
  assert.equal(D.echeances('2026-07-03').find(x => x.id === 'mutations'), undefined);
  // Joueurs sans club : du 15 juillet au 31 décembre.
  assert.equal(D.echeances('2026-07-10').find(x => x.id === 'sans-club'), undefined);
  assert.equal(D.echeances('2026-12-29').find(x => x.id === 'sans-club').palier, 'derniers-jours');
  // Supplémentaires : jusqu'au 31 janvier (période à cheval sur le 1er janvier).
  const s = D.echeances('2026-12-29').find(x => x.id === 'supplementaires');
  assert.equal(s.fin, '2027-01-31');
  assert.equal(s.palier, 'ouverte');
  // Jokers médicaux et prêts : jusqu'au 6 avril.
  assert.equal(D.echeances('2027-03-31').find(x => x.id === 'jokers').palier, 'derniere-semaine');
  assert.equal(D.echeances('2027-04-07').find(x => x.id === 'jokers'), undefined);
  assert.equal(D.echeances('2027-04-06').find(x => x.id === 'prets').finLabel, '6 avril 2027');
  // Février-avril : seulement jokers et prêts ; tri par proximité.
  assert.deepEqual(D.echeances('2027-02-10').map(x => x.id), ['jokers', 'prets']);
});

test('clôture de semaine qui contient le dernier jour', () => {
  assert.equal(D.dernierJourDansCloture('2027-06-24'), '2027-06-30');
  assert.equal(D.dernierJourDansCloture('2027-06-23'), null);
  assert.equal(D.dernierJourDansCloture('2027-06-30', 'mutations', 1), '2027-06-30');
  assert.equal(D.dernierJourDansCloture('2027-06-29', 'mutations', 1), null);
  assert.equal(D.dernierJourDansCloture('2027-07-01'), null);
  assert.equal(D.dernierJourDansCloture('2027-07-01', 'mutations', 7, { promu: true }), '2027-07-07');
});

const SAISON = 1;
const joueurs = Array.from({ length: 10 }, (_, i) => ({ id: 'p' + i, nom: 'Joueur ' + i, poste: ['Talonneur', 'Ouvreur', 'Centre'][i % 3],
  valeur: 900000 - i * 60000, salaire: 6000 + i * 100, contractEnd: SAISON + 1 + (i % 2), club: 'Club joué', clubId: 1 }));
const clubs = Array.from({ length: 8 }, (_, i) => ({ id: 100 + i, nom: 'Club ' + i, caisse: 3000000, besoins: { Talonneur: 40, Ouvreur: 30, Centre: 25 } }));

test('offres de dernière minute : déterministes, bornées, plafonnées, joueurs bloqués exclus', () => {
  let vues = 0;
  for (const graine of [7, 4242, 1999, 99, 12345]) {
    const a = D.offresDerniereMinute({ graine, saison: SAISON, fin: '2027-06-30', joueurs, clubs });
    assert.deepEqual(D.offresDerniereMinute({ graine, saison: SAISON, fin: '2027-06-30', joueurs, clubs }), a, 'rejeu identique');
    assert.ok(a.length <= D.REGLAGES.offres.max);
    assert.equal(new Set(a.map(o => o.clubId)).size, a.length, 'un club au plus une fois');
    for (const o of a) {
      const p = joueurs.find(x => x.id === o.playerId);
      assert.ok(o.montant <= CAL.plafondIndemnite(p.salary ?? p.salaire, p.contractEnd, SAISON), 'plafond des salaires repris');
      assert.ok(o.montant >= CAL.REGLAGES.clubsGeres.plancherIndemnite);
      assert.equal(o.echeanceLabel, '30 juin 2027');
      vues++;
    }
  }
  assert.ok(vues > 0, 'au moins une offre sur cinq graines');
  const bloques = joueurs.map(p => ({ ...p, bloque: true }));
  assert.deepEqual(D.offresDerniereMinute({ graine: 7, saison: SAISON, fin: '2027-06-30', joueurs: bloques, clubs }), []);
  const finissants = joueurs.map(p => ({ ...p, contractEnd: SAISON }));
  assert.deepEqual(D.offresDerniereMinute({ graine: 7, saison: SAISON, fin: '2027-06-30', joueurs: finissants, clubs }), [], 'fin de contrat : pré-contrat seulement');
  const pauvres = clubs.map(c => ({ ...c, caisse: 400000 }));
  assert.deepEqual(D.offresDerniereMinute({ graine: 7, saison: SAISON, fin: '2027-06-30', joueurs, clubs: pauvres }), [], 'réserve de l’acheteur');
});

test('rumeurs de dernière minute : déterministes, vraies et fausses, jamais le club du joueur', () => {
  const monde = joueurs.map((p, i) => ({ ...p, clubId: 100 + (i % 8), club: 'Club ' + (i % 8) }));
  let vraies = 0, fausses = 0;
  for (const graine of [7, 4242, 1999, 99, 12345, 2026]) {
    const r = D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs });
    assert.deepEqual(D.rumeursDerniereMinute({ graine, saison: SAISON, joueurs: monde, clubs }), r);
    assert.ok(r.length <= D.REGLAGES.rumeurs.max);
    for (const x of r) { assert.notEqual(x.interesseId, x.clubId); x.vraie ? vraies++ : fausses++; }
  }
  assert.ok(vraies > 0 && fausses > 0, 'vraies ' + vraies + ', fausses ' + fausses);
});

test('bilan du dernier jour', () => {
  const b = D.bilan([{ texte: 'a', montant: 100, date: '2027-06-29' }, { texte: 'b', montant: 500, date: '2027-06-30' },
    { texte: 'c', montant: 300, date: '2027-06-30' }, { texte: 'd', montant: 200, date: '2027-06-30' }, { texte: 'e', montant: 50, date: '2027-06-30' }], { du: '2027-06-30', au: '2027-06-30' });
  assert.equal(b.n, 4);
  assert.equal(b.total, 1050);
  assert.deepEqual(b.top.map(x => x.texte), ['b', 'c', 'd']);
});
