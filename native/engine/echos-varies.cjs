'use strict';
// Compétitions › Rivalités › Échos (01/01/2027, demande de Léo : deux phrases revenaient sans fin).
//
// AFFICHAGE SEULEMENT : la carrière garde la réaction qu'elle écrivait déjà ; on remplace, sur la projection, le texte
// montré par une phrase choisie d'après des faits vrais au moment du match (écart, domicile, série, derby, adversaire
// en difficulté, essais, phase finale, fin de championnat). Aucun tirage, aucune écriture : l'ordre vient d'une
// empreinte. Les rencontres sont relues dans l'ordre depuis le début de la saison : même partie, même texte. Une phrase
// ne revient pas dans les PAGE rencontres suivantes (une page en montre cinq), ni chez le même club tant qu'il a du choix.
const PHRASES = require('./echos-varies.json');

function fabrique(T) {
  const PAGE = 14, MEMOIRE_CLUB = 12;
  const COURTE = 7, LARGE = 20;
  const NOMBRES = ['zéro', 'une', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', 'neuf', 'dix', 'onze', 'douze'];
  const empreinte = t => { let h = 2166136261; for (const c of String(t)) h = Math.imul(h ^ c.charCodeAt(0), 16777619); h ^= h >>> 15; h = Math.imul(h, 0x2c1b3c6d); return (h ^ (h >>> 13)) >>> 0; };

  // Faits de la rencontre vue par le club qui parle, d'après les rencontres précédentes (memoire).
  function situations(m, club, memoire) {
    if (m.winner === null) return ['nul'];
    const i = m.pair[0] === club ? 0 : 1, adv = m.pair[1 - i], ecart = Math.abs(m.score[0] - m.score[1]), out = [];
    const marge = ecart <= COURTE ? 'courte' : ecart >= LARGE ? 'large' : 'moyenne';
    const championnat = m.phase === 'league';
    if (m.phase === 'final') return ['finale'];
    if (['r16', 'quarter', 'semi', 'barrage', 'elimination'].includes(m.phase)) return ['eliminatoire'];
    const moi = memoire.clubs.get(club), lui = memoire.clubs.get(adv);
    if (memoire.derby(club, adv)) out.push('derby');
    if ((moi?.serie || 0) + 1 >= 3) out.push('serie');
    if (memoire.duels.get(club + ':' + adv) === 'battu') out.push('deuxFois'); // une seule rencontre avant, perdue
    if (championnat && lui && lui.joues >= 4 && lui.gagnes * 4 <= lui.joues && moi && moi.gagnes / moi.joues >= lui.gagnes / lui.joues + .25) out.push('malClasse');
    if (Array.isArray(m.tries)) {
      if (m.tries[0] + m.tries[1] >= 8 && Math.min(m.tries[0], m.tries[1]) >= 3) out.push('essais');
      else if (m.tries[1 - i] >= 5) out.push('essaisContre');
    }
    if (m.restants >= 1 && m.restants <= 3) out.push('sprint');
    // Le lieu et l'écart sont toujours vrais : ils complètent les faits rares, un match sur trois environ.
    const fond = [marge];
    if (m.neutral === false) fond.push(i === 0 ? 'domicile' : 'exterieur');
    return { rares: out, fond };
  }
  function bassin(s, cle) {
    if (Array.isArray(s)) return s[0];
    const h = empreinte(cle);
    const liste = s.rares.length && h % 3 ? s.rares : s.fond;
    return liste[(h >>> 4) % liste.length];
  }

  /** Relit les rencontres dans l'ordre et rend Map(id -> phrase). `suivie(id)` : la rencontre a un écho. */
  function choisir(matchs, suivie, derby) {
    const memoire = { clubs: new Map(), duels: new Map(), derby }, recents = [], parClub = new Map(), out = new Map();
    for (const m of matchs) {
      const [a, b] = m.pair, perdant = m.winner === null ? null : m.winner === a ? b : a;
      const club = perdant ?? b;
      if (suivie(m.id)) {
        const cle = m.id + ':' + club, type = bassin(situations(m, club, memoire), cle);
        const dites = parClub.get(club) || [], page = new Set(recents), siennes = new Set(dites);
        const ordre = T[type].map(t => [empreinte(cle + '|' + t), t]).sort((x, y) => x[0] - y[0]).map(x => x[1]);
        const serie = (memoire.clubs.get(club)?.serie || 0) + 1;
        const dire = t => t.replace('{N}', () => { const n = NOMBRES[serie] || String(serie); return n.charAt(0).toUpperCase() + n.slice(1); });
        const gabarit = ordre.find(t => !page.has(t) && !siennes.has(t)) ?? ordre.find(t => !page.has(t)) ?? ordre[0];
        recents.push(gabarit); if (recents.length > PAGE - 1) recents.shift();
        dites.push(gabarit); if (dites.length > MEMOIRE_CLUB) dites.shift(); parClub.set(club, dites);
        out.set(m.id, dire(gabarit));
      }
      for (const id of m.pair) {
        const c = memoire.clubs.get(id) || { joues: 0, gagnes: 0, serie: 0 };
        c.joues++; if (m.winner === id) c.gagnes++;
        c.serie = m.winner !== null && m.winner !== id ? c.serie + 1 : 0;
        memoire.clubs.set(id, c);
      }
      for (const [x, y] of [[a, b], [b, a]]) {
        const k = x + ':' + y;
        memoire.duels.set(k, !memoire.duels.has(k) && perdant === x ? 'battu' : 'autre');
      }
    }
    return out;
  }

  /** Remplace la réaction des échos projetés (`events`, le plus récent d'abord) ; `s` n'est que lu. */
  function varier(s, events, vainqueur, derby) {
    const suivis = new Set(events.map(e => e.id)), phrases = new Map();
    // Saison en cours : tous les résultats sont là. Rencontres de championnat restant à chaque club : calendrier.
    const lieux = new Map(), dates = new Map();
    for (const f of s.worldMode?.fixtures || []) {
      lieux.set(f.id, f);
      if (f.phase !== 'league') continue;
      for (const club of [f.homeId, f.awayId]) {
        const k = f.competitionId + ':' + club;
        if (!dates.has(k)) dates.set(k, []);
        dates.get(k).push(String(f.date));
      }
    }
    const courants = (s.history || []).filter(r => r.season === s.season).map(r => {
      const winner = vainqueur(r), f = lieux.get(r.fixtureId), perdant = winner === r.pair[0] ? r.pair[1] : r.pair[0];
      const liste = f && r.phase === 'league' ? dates.get(r.competitionId + ':' + perdant) : null;
      return { id: s.season + ':' + r.fixtureId, pair: r.pair, score: r.score, tries: r.tries, winner, phase: r.phase,
        neutral: f ? !!f.neutral : r.neutral, restants: liste ? liste.filter(d => d > String(f.date)).length : 0 };
    });
    const vus = s.interclubWorld?.observedSeason === s.season ? new Set(s.interclubWorld.seen) : new Set();
    for (const [id, t] of choisir(courants, id => vus.has(id) || suivis.has(id), derby)) phrases.set(id, t);
    // Échos des saisons closes (avant la première journée) : il ne reste que l'écho lui-même.
    const anciens = events.filter(e => e.season !== s.season).reverse();
    for (const saison of new Set(anciens.map(e => e.season))) {
      const matchs = anciens.filter(e => e.season === saison)
        .map(e => ({ id: e.id, pair: [e.a, e.b], score: [e.home, e.away], winner: e.winner, phase: e.phase }));
      for (const [id, t] of choisir(matchs, () => true, derby)) phrases.set(id, t);
    }
    // Nul d'une manche de barrage : rien n'est joué, la réaction d'origine reste (memoire-japon-echo).
    for (const e of events) if (phrases.has(e.id) && !(e.phase === 'promotion' && e.winner === null)) e.reaction = phrases.get(e.id);
    return events;
  }
  return Object.freeze({ varier, choisir, situations });
}

const api = fabrique(PHRASES);
module.exports = { ...api, PHRASES, prelude: 'const CDEchosVaries=(' + fabrique.toString() + ')(' + JSON.stringify(PHRASES) + ');' };
