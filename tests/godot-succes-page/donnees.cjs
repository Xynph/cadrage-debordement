'use strict';
// Données du test godot-succes-page : trois états passés à la vraie fonction pure `project` (node tests/godot-succes-page/donnees.cjs <dossier>).
const fs = require('node:fs');
const path = require('node:path');
const api = require('../../native/engine/succes-carriere.cjs')();
const sortie = process.argv[2];
const base = () => ({ season: 5, club: 7, phase: 'league', history: [], worldMode: { yearbook: [] }, memoireClub: { version: 1, saisons: [] }, nativeBoardReports: [], memoireJoueurs: { version: 1, mouvements: [], debuts: [], totaux: {} } });
const ligne = (saison, bilan, extra = {}) => ({ saison, club: 7, bilan, pour: 330, contre: 260, largeVictoire: { pour: 41, contre: 12, adversaire: 1, semaine: 3 }, affluence: { matchs: 10, total: 90000, max: 9400 }, capitaine: { id: 'c1', nom: 'Capi' }, joueurs: [['p1', 'A', 18, 4, 20], ['p2', 'B', 15, 5, null]], ...extra });
// Normal : le projet précédent (17 obtenus).
const n = base();
n.worldMode.yearbook = [
  { season: 1, champions: { prem: 8, accession: 7 }, standings: { prem: [8, 1, 2], accession: [7, 9, 1] }, movement: { promoted: [7] } },
  { season: 2, champions: { prem: 8 }, standings: { prem: [8, 7, 2] }, finalists: { prem: 7 } },
  { season: 3, champions: { prem: 7 }, standings: { prem: [7, 8, 2] }, finalists: { prem: 8 }, europe: { champions: { champion: 3, finalist: 7 } } },
  { season: 4, champions: { prem: 8 }, standings: { prem: [8, 3, 7] } },
];
n.memoireClub.saisons = [ligne(1, [11, 1, 4]), ligne(2, [10, 0, 8]), ligne(3, [14, 1, 3], { affluence: { matchs: 10, total: 110000, max: 12400 }, largeVictoire: { pour: 58, contre: 7, adversaire: 1, semaine: 5 } }), ligne(4, [9, 1, 8])];
n.nativeBoardReports = [{ season: 2, clubId: 7, objectives: [{ status: 'met' }] }, { season: 3, clubId: 7, objectives: [{ status: 'met' }, { status: 'met' }] }];
n.memoireJoueurs = { version: 1,
  mouvements: [[1, 7, 1, 'a', 3, 100000, 60, 'transfert', null], [1, 7, 1, 'b', 3, null, 60, 'libre', null], [2, 7, 1, 'c', 3, 120000, 61, 'transfert', null], [1, 7, 1, 'f1', 1, null, 55, 'formation', null], [2, 7, 1, 'f2', 1, null, 55, 'formation', null]],
  debuts: [['f1', 1, 1, 2, null, 20, 10, 3, 55, 7], ['f1', 2, 1, 5, null, 20, 10, 3, 55, 7], ['f1', 3, 2, 6, 40, 20, 10, 3, 55, 7]],
  totaux: { f1: [[1, 4, 1, 100], [2, 12, 3, 800], [4, 20, 4, 900]] } };
// Plein : 9 saisons riches.
const p = base();
p.season = 10;
for (let y = 1; y <= 9; y++) {
  const champ = y !== 5 && y !== 7;
  p.worldMode.yearbook.push({ season: y, champions: { prem: champ ? 7 : 8, ...(y === 1 ? { accession: 7 } : {}) }, standings: { prem: champ ? [7, 8, 2] : [8, 7, 2] }, finalists: { prem: 8 }, ...(y === 3 || y === 8 ? { europe: { champions: { champion: 7, finalist: 3 } } } : {}), ...(y === 1 ? { movement: { promoted: [7] } } : {}) });
  p.memoireClub.saisons.push(ligne(y, y === 4 ? [16, 0, 0] : [13, 1, 2], { pour: 520, joueurs: [['p1', 'A', 22, 9, 120], ['p2', 'B', 20, 7, 60], ['f1', 'F', 18, 6, 30]], capitaine: { id: 'c1', nom: 'Capi' }, affluence: { matchs: 10, total: 120000, max: 14000 }, largeVictoire: { pour: 62, contre: 7, adversaire: 1, semaine: 5 } }));
  p.nativeBoardReports.push({ season: y, clubId: 7, objectives: [{ status: 'met' }] });
  p.memoireJoueurs.mouvements.push([y, 7, 1, 'a' + y, 3, 400000, 60, y % 2 ? 'libre' : 'transfert', null], [y, 7, -1, 'a' + y, 3, 900000, 60, 'vente', null], [y, 7, 1, 'f' + y, 1, null, 55, 'formation', null]);
  p.memoireJoueurs.debuts.push(['f' + y, y, 1, 2, null, 20, 10, 3, 55, 7], ['f' + y, y, 2, 6, 40, 20, 10, 3, 55, 7], ['f' + y, y, 3, 8, 40, 20, 10, 3, 55, 7]);
  p.memoireJoueurs.totaux['f' + y] = [[y, 14, 3, 300]];
}
p.memoireJoueurs.mouvements.push([2, 7, -1, 'f1', 1, 300000, 55, 'vente', null]);
const sorties = { vide: base(), normal: n, plein: p };
for (const [k, s] of Object.entries(sorties)) {
  const m = api.project(s);
  fs.writeFileSync(path.join(sortie, k + '.json'), JSON.stringify(m));
  console.log(k, m.obtenus + '/' + m.total);
  if (k === 'plein') console.log('non obtenus :', m.liste.filter(x => !x.obtenu).map(x => x.id).join(' '));
}
