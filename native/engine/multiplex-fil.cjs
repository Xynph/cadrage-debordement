'use strict';
// Fil du multiplex : ce qui vient de tomber sur les autres terrains (essais, points, bonus, places qui changent),
// tiré des seuls déroulés réellement joués (match-multiplex.cjs, lignes [minute, dom, ext, essaisDom, essaisExt]).
// Module pur (aucune écriture dans la carrière, aucun tirage), sans require : son texte est injecté tel quel dans la VM
// (native-systems.cjs, CDMultiplexFil) et lu par match-multiplex.cjs (journee : faits du multiplex B).
// Cadrage : prompts/CADRAGE-multiplex-20261207.md.

// LNR, Livre 2 « Sportif et compétitions » 2026/2027, article 2021 : tous les matchs de la dernière journée de la
// saison régulière ont leur coup d'envoi le même jour à la même heure (TOP 14 et PRO D2). Autres compétitions :
// non confirmé, d'où `null`. `round` commence à 0.
const LNR = Object.freeze(['elite', 'accession']);
function derniereJourneeSimultanee({competitionId, phase = 'league', round, rounds}) {
  if (!LNR.includes(competitionId)) return null;
  return phase === 'league' && round === rounds - 1;
}

function etatA(rows, minute) {
  let row = rows[0];
  for (const r of rows) {
    if (r[0] > minute) break;
    row = r;
  }
  return {score: [row[1], row[2]], tries: [row[3], row[4]]};
}

// Un camp marque entre deux relevés. Trois points : pénalité ou drop, le déroulé ne les distingue pas.
function nature(points, essais) {
  if (essais > 0) return 'essai';
  if (points === 2) return 'transformation';
  if (points === 3) return 'trois-points';
  return points < 0 || essais < 0 ? 'correction' : 'points';
}

// `matchs` : [{id, homeId, awayId, rows, reconstitue?}]. `minute` : minute montrée de notre match, rien au-delà.
// `bonus(score, tries)` : barème de la compétition (CDWorldCareer.matchBonus), seule source des bonus.
// `classement(etats)` : classement « si ça finit ainsi » ([{clubId}] dans l'ordre) ; `zones` : celles de
// world-standings-zones.json ({from, to, kind}). Sans eux, aucun événement de bonus ou de place.
function fil({matchs, minute = Infinity, bonus = null, classement = null, zones = []}) {
  // Un déroulé aux minutes reconstituées (match suivi de loin : score vrai, minutes réparties) ne dit pas quand les
  // points sont tombés : ses marques ne sont pas annoncées, et aucune place datée ne l'est.
  const dates = matchs.every(m => !m.reconstitue);
  const joues = matchs.filter(m => Array.isArray(m.rows) && m.rows.length);
  const etats = new Map(joues.map(m => [m.id, etatA(m.rows, 0)]));
  const minutes = [...new Set(joues.flatMap(m => m.rows.map(r => r[0])))].filter(x => x > 0 && x <= minute).sort((a, b) => a - b);
  const zoneDe = rang => zones.find(z => rang >= z.from && rang <= z.to)?.kind ?? null;
  const places = () => new Map(classement(joues.map(m => ({id: m.id, homeId: m.homeId, awayId: m.awayId, ...etats.get(m.id)})))
    .map((r, i) => [r.clubId, i + 1]));
  const suivrePlaces = dates && typeof classement === 'function' && zones.length > 0;
  let avant = suivrePlaces ? places() : null;
  const evenements = [];
  for (const t of minutes) {
    let bouge = false;
    for (const m of joues) {
      const vieux = etats.get(m.id), neuf = etatA(m.rows, t);
      const clubs = [m.homeId, m.awayId];
      const marques = [0, 1].map(i => ({points: neuf.score[i] - vieux.score[i], essais: neuf.tries[i] - vieux.tries[i]}));
      if (marques.every(x => !x.points && !x.essais)) continue;
      bouge = true;
      etats.set(m.id, neuf);
      if (m.reconstitue) continue;
      const commun = {minute: t, matchId: m.id, score: [...neuf.score]};
      marques.forEach((x, i) => {
        if (x.points || x.essais) evenements.push({...commun, type: nature(x.points, x.essais), clubId: clubs[i], points: x.points, essais: x.essais});
      });
      if (typeof bonus !== 'function') continue;
      const b0 = bonus(vieux.score, vieux.tries), b1 = bonus(neuf.score, neuf.tries);
      for (const i of [0, 1]) for (const [cle, nom] of [['bo', 'offensif'], ['bd', 'defensif']]) {
        if (!!b0[i][cle] !== !!b1[i][cle]) evenements.push({...commun, type: 'bonus', clubId: clubs[i], bonus: nom, acquis: !!b1[i][cle]});
      }
    }
    if (!bouge || !suivrePlaces) continue;
    const apres = places();
    for (const [clubId, rang] of apres) {
      const de = zoneDe(avant.get(clubId)), vers = zoneDe(rang);
      if (de !== vers) evenements.push({minute: t, type: 'zone', clubId, rang, de, vers});
    }
    avant = apres;
  }
  return evenements;
}

// Fil tel que l'écran le montre (multiplex B, « Ça tombe » et « Dernier fait ») : la transformation qui suit l'essai du
// même club dans le même match devient un seul fait (essai +7) ; les corrections ne sont pas montrées ; pour chaque club,
// seul son dernier changement de zone reste (un match serré fait entrer et sortir un club des dizaines de fois).
// Rien n'est ajouté : chaque fait gardé est un fait du déroulé.
function aLEcran(evenements) {
  const gardes = [];
  for (const e of evenements) {
    if (e.type === 'correction') continue;
    if (e.type === 'transformation') {
      const avant = [...gardes].reverse().find(x => x.matchId === e.matchId && x.clubId === e.clubId && x.type !== 'bonus' && x.type !== 'zone');
      if (avant && avant.type === 'essai' && avant.points === 5 && avant.essais === 1) {
        avant.points = 7;
        avant.score = [...e.score];
        continue;
      }
    }
    gardes.push({...e, ...(Array.isArray(e.score) ? {score: [...e.score]} : {})});
  }
  const dernier = new Map();
  gardes.forEach((e, i) => { if (e.type === 'zone') dernier.set(e.clubId, i); });
  return gardes.filter((e, i) => e.type !== 'zone' || dernier.get(e.clubId) === i);
}

module.exports = Object.freeze({derniereJourneeSimultanee, fil, aLEcran});
