'use strict';
// Retraites d'un joueur marquant pour les suites et les captures : vraies fonctions du moteur (legendes-club.cjs) sur une mémoire de
// club fabriquée, avec les vrais joueurs d'une carrière Monde tout juste créée (une retraite n'arrive qu'après plusieurs saisons).
const legendes = require('../../native/engine/legendes-club.cjs');

/** Cinq histoires différentes : [nom du cas, saison, faits]. `i` : rang du joueur dans l'effectif. */
function cas(ids) {
  const [a, b, c, d, e] = ids, adv = n => n;
  const saisons = (s0, s1, f) => Array.from({ length: s1 - s0 + 1 }, (_, k) => [s0 + k, ...f(s0 + k)]);
  return [
    { nom: 'enfant-du-club', id: a, saison: 9, lignes: saisons(2, 9, s => [s === 2 ? 11 : 24, s === 5 ? 9 : 3, s === 5 ? 45 : 15]),
      debuts: [[a, 1, 2, 9, null, 24, 13, adv(3), 52], [a, 2, 2, 14, null, 26, 19, adv(5), 53]], brassard: true,
      anciens: 0, moments: [{ saison: 6, genre: 'titre', libelle: 'Champions · Championnat', adversaire: { id: 7 }, pour: 23, contre: 20, joueur: null }] },
    { nom: 'revenu-de-blessure', id: b, saison: 5, lignes: saisons(1, 5, s => [s === 3 ? 6 : 25, 1, s === 4 ? 212 : 96]),
      faits: [[b, 1, 2, 40, 30], [b, 2, 3, 24, 31]], mouvements: [], anciens: 1 },
    { nom: 'recrue', id: c, saison: 6, lignes: saisons(3, 6, () => [26, 6, 30]), mouvements: [[3, 1, c, 2, 120000, 70, 'transfert', null]], anciens: 2,
      moments: [{ saison: 4, genre: 'montee', libelle: 'Montée · Première division', adversaire: null, pour: null, contre: null, joueur: null }] },
    { nom: 'record-selection', id: d, saison: 7, lignes: saisons(1, 7, () => [27, 2, 10]), anciens: 3,
      moments: [{ saison: 6, genre: 'record', libelle: 'Record du club · 163 matchs', adversaire: null, pour: 163, contre: null, joueur: { id: d } },
        { saison: 3, genre: 'selection', libelle: 'Première sélection · France', adversaire: null, pour: null, contre: null, joueur: { id: d } }] },
    { nom: 'deux-souvenirs', id: e, saison: 4, lignes: saisons(1, 4, () => [22, 0, 0]), brassard: true, anciens: 4 },
  ];
}

/** model.legendesClub d'un cas (une seule scène, avec son hommage). */
function legendesDuCas(k, joueurs, club, { nomClub = () => null, feuille = [] } = {}) {
  const p = joueurs.find(j => String(j.id) === k.id);
  const memoire = { club, saisons: k.lignes.filter(l => l[0] < k.saison).map(l => ({ saison: l[0], capitaine: k.devine ? { id: k.id, nom: p.name } : null })), moments: k.moments || [] };
  const anciens = Array.from({ length: k.anciens || 0 }, (_, i) => 'ancien-' + i);
  const somme = n => k.lignes.reduce((t, l) => t + l[n], 0);
  const releve = { club, saison: k.saison, effectif: [[k.id, 70, k.saison + 1, k.saison]], fiches: [[k.id, p.name, p.pos, 35, p.appearanceId ?? null, p.appearanceBankVersion ?? null, null]],
    saisons: [1, 2].filter(n => !k.lignes.some(l => l[0] === n)).map(n => [n, 30, anciens.map(a => [a, 900, 60])])
      .concat(k.lignes.map(l => [l[0], 30, [[k.id, l[1] * 62, 70], ...(l[0] < 3 ? anciens.map(a => [a, 900, 60]) : [])]])),
    mouvements: [...(k.mouvements || []), ...anciens.map(a => [2, -1, a, 50, null, 60, 'retraite', null])],
    finClub: k.fini !== false, definitives: k.annoncee === false ? [] : [k.id], brassard: k.brassard ? k.id : null, managerRevenu: !!k.managerRevenu, partis: [], debuts: k.debuts || [], faits: k.faits || [],
    carrieres: [[k.id, k.lignes]], dernierDomicile: { semaine: 38, adversaire: 4, pour: 31, contre: 17, affluence: 12480, dernier: true, minutes: [[k.id, k.absent ? 0 : 58]] } };
  const records = { type: 'club', club, saison: k.saison, totaux: [[k.id, p.name, somme(1), somme(2), somme(3), k.lignes[0][0], k.saison], ...(k.autres || [])] };
  return legendes.build({ releve, records, memoire, historiques: k.historiques || { clubs: {} }, titres: new Map((k.moments || []).filter(m => m.genre === 'titre').map(m => [m.saison, 1])), nomClub, feuille });
}

module.exports = { cas, legendesDuCas };
