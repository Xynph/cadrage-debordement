'use strict';
// Écrit tests/fixtures/godot-recit-cas.json : des récits produits par le VRAI moteur (native/engine/recit-saison.cjs)
// sur des récaps fabriqués (noms de clubs longs, quatre faits hors courbe, série de victoires, départ) pour le scénario
// Godot du récap (tests/godot-recap-saison.gd). Relancer après toute modification de recit-saison.cjs.
const fs = require('node:fs');
const path = require('node:path');
const recit = require('../native/engine/recit-saison.cjs')();
const NOMS = [['Severn Crown XV', 'SCX', '#2f4d7a'], ['Meadowbridge Rovers', 'MBR', '#8a5a2b'], ['Alder Fen XV', 'AFN', '#71322f'],
  ['Le Cap Table XV', 'HCX', '#7a2f3a'], ['La Rochelle Océan XV', 'MDS', '#3a4f8a'], ['Les Sables Marins XV', 'PMT', '#6b3040'],
  ['Rosegate Knights', 'RGK', '#4a5a7a'], ['Kingsey Forge', 'KGF', '#3a6a4a'], ['Westmoor Trail XV', 'WTX', '#2f6a5a'],
  ['Forge Valley Titans', 'FVT', '#7a3a3a'], ['Greycliff Ravens', 'GCR', '#3a5a4a'], ['Blackthorn Borough', 'BTB', '#5a3a3a'],
  ['Trentwood Archers', 'TWA', '#2f5a4a'], ['Northmere Blues', 'NMB', '#2f4a7a']];
const LONGS = { 0: 'Clermont-Ferrand Volcans XV', 1: 'Johannesburg Highveld XV', 3: 'Montpellier Garrigues XV', 4: 'Colomiers Aussonnelle XV' };
const clubs = (longs) => NOMS.map((n, i) => [longs && LONGS[i] ? LONGS[i] : n[0], n[1], n[2]]);
const pers = (id, name, pos, age, extra = {}) => ({ id, name, pos, age, ...extra });
const rondes = (res, rangs, adv, noms) => res.split('').map((r, i) => ({ round: i + 1, rank: rangs[i], result: r, home: i % 2 === 0, opponent: { id: adv[i] + 1, name: noms[adv[i]][0] }, score: r === 'V' ? [24, 18] : r === 'N' ? [15, 15] : [16, 22] }));
const RES = 'DNDVVVVDVVVVVDVDVDVVVDVDVV';
const RANGS = [9, 11, 9, 9, 8, 5, 4, 6, 5, 5, 5, 3, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3];
const ADV = [13, 11, 1, 6, 9, 8, 0, 12, 5, 7, 10, 3, 4, 0, 1, 9, 6, 11, 8, 13, 12, 10, 7, 5, 3, 4];
const rev = pers('treharne', 'Owen TREHARNE', '2e ligne', 20, { matchs: 18, moyenne: 6.8 });
const jow = pers('jowett', 'Brodie JOWETT', 'Pilier droit', 32, { weeks: 6 });
const cazalis = pers('cazalis', 'Yvan Cazalis', 'Talonneur', 36, { matchs: 18, moyenne: 7.1, raison: 'retraite' });
function base(noms, over) {
  return {
    season: 2026, label: '2026-2027', club: { id: 3, name: 'Alder Fen XV' }, verdict: { code: 'champion', word: 'CHAMPION', regularRank: 3 },
    record: { won: 17, drawn: 1, lost: 8 }, standings: new Array(14).fill(0), rounds: rondes(RES, RANGS, ADV, noms),
    winStreak: { n: 5, from: 9, to: 13 }, rankBest: { rank: 2, from: 13, to: 15 },
    highlight: { label: 'Finale', reason: 'Finale', opponent: { id: 1, name: noms[0][0] }, score: [24, 22], won: true },
    injuries: { count: 14, longest: jow }, soiree: { revelation: rev, departs: [cazalis] }, ...over,
  };
}
function cas(nom, noms, f, extra = {}) {
  const r = recit.build(f);
  return [nom, { clubs: noms, rounds: f.rounds.map(x => [x.opponent.id - 1, x.result, x.rank, x.home, x.score]), highlight: f.highlight ? { club: noms.findIndex(n => n[0] === f.highlight.opponent.name), label: f.highlight.label, reason: f.highlight.reason, score: f.highlight.score, won: f.highlight.won } : null, verdict: f.verdict, recit: r, ...extra }];
}
const n0 = clubs(false), nl = clubs(true);
// Cas A, trois longs noms, aucune finale : début, tournant (saut de 3 places), puis quatre faits hors courbe (blessure, révélation, plus large victoire, verdict).
const rangsSaut = [9, 10, 9, 8, 8, 4, 4, 5, 5, 6, 6, 7, 7, 7, 8, 8, 7, 7, 8, 8, 8, 9, 9, 9, 9, 9];
const resSaut = 'DNDVDVVDVDVDDDVDDVDDVDVDDD';
const advSaut = [0, 1, 3, 4, 9, 1, 0, 3, 4, 8, 10, 12, 0, 1, 3, 4, 9, 11, 0, 1, 3, 4, 5, 6, 7, 8];
const quatre = base(nl, { verdict: { code: 'eliminated', word: 'ÉLIMINÉ', regularRank: 9 }, record: { won: 8, drawn: 1, lost: 17 }, rounds: rondes(resSaut, rangsSaut, advSaut, nl),
  winStreak: null, rankBest: { rank: 4, from: 6, to: 7 }, highlight: { label: 'Journée 18', reason: 'Plus large victoire', opponent: { id: 2, name: nl[1][0] }, score: [48, 3], won: true },
  injuries: { count: 9, longest: pers('okonjo', 'Jean-Baptiste OKONJO', 'Deuxième ligne', 27, { weeks: 8 }) } });
// Cas B : série de cinq victoires, aucun saut de 3 places, pas de finale ni de plus large victoire.
const rangsSerie = [8, 8, 7, 7, 8, 8, 7, 6, 5, 4, 3, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 7, 7, 7];
const resSerie = 'DVDDVDVVVVVDDVDDVDVDDVDDVD';
const serie = base(nl, { verdict: { code: 'maintained', word: 'MAINTENU', regularRank: 7 }, record: { won: 11, drawn: 0, lost: 15 }, rounds: rondes(resSerie, rangsSerie, advSaut, nl),
  winStreak: { n: 5, from: 7, to: 11 }, rankBest: { rank: 3, from: 11, to: 13 }, highlight: null, injuries: { count: 3, longest: pers('x', 'Marc Lorand', 'Centre', 25, { weeks: 2 }) }, soiree: { revelation: null, departs: [] } });
// Cas C : pas de blessure de 4 semaines, un départ (retraite).
const depart = base(nl, { verdict: { code: 'maintained', word: 'MAINTENU', regularRank: 7 }, rounds: rondes(resSerie, rangsSerie, advSaut, nl), winStreak: null, highlight: null,
  injuries: { count: 3, longest: pers('x', 'Marc Lorand', 'Centre', 25, { weeks: 2 }) }, soiree: { revelation: rev, departs: [cazalis] } });
const sortie = Object.fromEntries([
  cas('reussie_normal', n0, base(n0, { injuries: { count: 1, longest: null }, soiree: { revelation: rev, departs: [] } })),
  cas('reussie_plein', n0, base(n0)),
  cas('quatre_longs', nl, quatre), cas('serie', nl, serie), cas('depart', nl, depart),
]);
const dest = path.join(__dirname, '..', 'tests', 'fixtures', 'godot-recit-cas.json');
fs.writeFileSync(dest, JSON.stringify(sortie, null, 1) + '\n');
for (const [k, v] of Object.entries(sortie)) console.log(k, v.recit ? v.recit.parties.map(p => p.cle).join(',') : 'null');
