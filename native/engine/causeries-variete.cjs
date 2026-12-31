'use strict';
// Causeries : ce que le manager lit sur les six déclarations (31/12/2026, demande de Léo : pas toujours les mêmes messages).
// Avant, la déclaration la plus précise de la banque gagnait toujours : à l'extérieur, les six mêmes phrases à chaque match.
//
// AFFICHAGE SEULEMENT : le moteur choisit, enregistre et joue la même déclaration (identifiant, ton, intention, effet) ;
// on remplace ici, sur le modèle rendu, le texte montré. Aucun tirage, aucune écriture dans la carrière : même partie
// rechargée, même texte. Pour chaque ton, huit phrases tournent d'un match à l'autre (rang du match) ; deux déclarations
// au plus parlent du match lui-même (derby, revanche, série, écart, pluie…), seulement quand c'est vrai.
const T = require('./causeries-tournures.json');

const PHASES = { pre: 'pre', half: 'half', post: 'post' };
const LARGE = { half: 14, post: 20 }, SERRE = { half: 3, post: 5 }, SERIE = 3, FAITS_MAX = 2;
const NOMBRES = ['zéro', 'une', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', 'neuf', 'dix', 'onze', 'douze'];
const majuscule = t => t.charAt(0).toUpperCase() + t.slice(1);
const modulo = (n, m) => ((n % m) + m) % m;

// Matchs du club cette saison avant celui-ci, du plus ancien au plus récent : {adv, pour, contre}.
function matchsAvant(model, club, ici) {
  const saison = model.meta?.season;
  return (Array.isArray(model.history) ? model.history : [])
    .filter(r => r && (r.season === undefined || r.season === saison) && Array.isArray(r.pair) && r.pair.includes(club) && Array.isArray(r.score) && r.fixtureId !== ici)
    .map(r => { const k = r.pair.indexOf(club); return { adv: r.pair[1 - k], pour: r.score[k], contre: r.score[1 - k], ligue: r.phase === undefined || r.phase === 'league' }; });
}
// Rang du match dans la carrière : avance de un à chaque match du club, ne bouge pas pendant le match.
// Les amicaux ne sont pas dans les résultats de la saison : on compte ceux déjà joués.
const numeroDuMatch = (model, club, ici) => (Number(model.meta?.season) || 1) * 17 + matchsAvant(model, club, ici).length
  + (/^amical/.test(String(ici)) ? (model.amicaux || []).filter(a => a?.score && !String(ici).endsWith(a.date)).length : 0);

function serie(matchs) {
  const issue = m => Math.sign(m.pour - m.contre), dernier = matchs.length ? issue(matchs[matchs.length - 1]) : 0;
  let n = 0; while (dernier && n < matchs.length && issue(matchs[matchs.length - 1 - n]) === dernier) n++;
  return { sens: dernier, n };
}

/** Situations vraies pour ce match, de la plus forte à la plus ordinaire, et valeurs des repères. */
function faits(model, scene) {
  const c = scene.context, club = c.club, adv = c.pair.find(id => id !== club), avant = matchsAvant(model, club, c.fixture), s = serie(avant);
  const cotes = [model.next?.home, model.next?.away, ...(model.live?.teams || [])], equipe = cotes.find(e => e && e.id === adv);
  const nom = equipe?.name || (model.league || []).find(e => e?.id === adv)?.name || '';
  const nous = c.score[c.userSide], eux = c.score[1 - c.userSide], ecart = nous - eux, abs = Math.abs(ecart), out = [];
  const v = { a: nom, s: nous + '-' + eux, e: abs + (abs > 1 ? ' points' : ' point'), n: '' };
  const met = model.live?.meteo || model.next?.meteo || {}, pluie = Number(met.pluie) >= 1, vent = Number(met.vent) >= 1;
  const derby = !!model.next?.derby, essais = Array.isArray(model.live?.tries) ? model.live.tries[c.userSide] : null;
  const poser = (ok, cle) => { if (ok && T.faits[scene.phase][cle]) out.push(cle); };
  if (scene.phase === 'pre') {
    const amical = /^amical/.test(String(c.fixture)), league = amical || ['league', 'pool', undefined].includes(c.competitionPhase);
    const duel = [...avant].reverse().find(m => m.adv === adv && m.pour !== m.contre);
    const rang = id => { const r = (model.league || []).findIndex(e => e?.id === id); return r < 0 ? null : Number((model.league[r].rank) ?? r + 1); };
    const jouees = Number((model.league || []).find(e => e?.id === club)?.played) || 0, moi = rang(club), lui = rang(adv);
    if (duel) v.s = duel.pour + '-' + duel.contre;
    if (s.n >= SERIE) v.n = NOMBRES[s.n] || String(s.n);
    poser(!league, 'finale'); poser(derby && nom, 'derby'); poser(!amical && !avant.length && c.competitionPhase === 'league' && Number(c.round) <= 1, 'premier');
    if (nom && duel) poser(true, duel.pour < duel.contre ? 'revanche' : 'dejaBattus');
    if (s.n >= SERIE && nom) poser(true, s.sens > 0 ? 'serieV' : 'serieD');
    if (nom && jouees >= 4 && c.competitionPhase === 'league' && moi && lui) { poser(lui === 1, 'leader'); poser(lui !== 1 && Math.abs(moi - lui) === 1, 'voisin'); }
    poser(c.pronostic === 'favorite', 'favorite'); poser(c.pronostic === 'underdog', 'underdog');
    poser(pluie, 'pluie'); poser(vent && !pluie, 'vent');
  } else if (scene.phase === 'half') {
    poser(ecart >= LARGE.half, 'largeDevant'); poser(ecart <= -LARGE.half, 'largeDerriere');
    poser(ecart > 0 && ecart <= SERRE.half, 'serreDevant'); poser(ecart < 0 && ecart >= -6, 'serreDerriere');
    poser(nous === 0 && ecart < 0, 'sansPoint'); poser(eux === 0 && ecart > 0, 'rienEncaisse'); poser(nous > 0 && essais === 0, 'sansEssai');
    poser(pluie, 'pluie'); poser(vent && !pluie, 'vent');
  } else {
    const gagne = c.result === 'win', perdu = c.result === 'loss', suite = s.sens === (gagne ? 1 : perdu ? -1 : 0) ? s.n + 1 : 1;
    if (suite >= SERIE) v.n = NOMBRES[suite] || String(suite);
    // Prolongation ou tirs au but : le vainqueur peut avoir un score égal ; les phrases d'écart se taisent.
    poser(gagne && derby, 'derbyV'); poser(perdu && derby, 'derbyD');
    poser(gagne && s.sens < 0 && s.n >= SERIE, 'finieD'); poser(perdu && s.sens > 0 && s.n >= SERIE, 'finieV');
    poser(gagne && avant.length >= 2 && !avant.some(m => m.pour > m.contre), 'premiereV');
    poser(gagne && ecart >= LARGE.post, 'largeV'); poser(perdu && ecart <= -LARGE.post, 'largeD');
    poser(gagne && ecart > 0 && ecart <= SERRE.post, 'serreV'); poser(perdu && ecart < 0 && ecart >= -SERRE.post, 'serreD');
    poser(gagne && suite >= SERIE, 'serieV'); poser(perdu && suite >= SERIE, 'serieD');
  }
  return { cles: out, valeurs: v };
}

const remplir = (texte, v) => majuscule(texte.replace(/\{(\w)\}/g, (_, k) => v[k]).replace(/ ([:!?;])/g, ' $1'));

// Huit places par ton : les phrases communes gardent la même place dans toutes les situations, une phrase ne revient donc
// jamais avant huit matchs.
function liste(phase, ton, situation) {
  const t = T[phase]?.[ton]; if (!t) return null;
  const propres = t[situation] || [], out = [];
  if (situation === 'draw' || situation === 'drawing') return propres;
  if (!propres.length) return t.commun;
  const places = propres.length + t.commun.length, pas = Math.floor(places / t.commun.length);
  for (let i = 0, p = 0, c = 0; i < places; i++) out.push(i % pas === 0 && c < t.commun.length ? t.commun[c++] : propres[p++]);
  return out;
}

/** Texte montré pour chaque ton de la scène : Map(ton → texte). */
function textes(model, scene) {
  const c = scene.context, numero = numeroDuMatch(model, c.club, c.fixture), out = new Map();
  const situation = scene.phase === 'pre' ? c.venue : scene.phase === 'half' ? c.scoreState : c.result;
  // Un cran de décalage par ton : les six déclarations d'un match ne sont pas toutes générales, ni toutes propres au lieu ou au score.
  Object.keys(T[scene.phase]).forEach((ton, i) => { const l = liste(scene.phase, ton, situation); if (l?.length) out.set(ton, l[modulo(numero + i, l.length)]); });
  // Faits du match : deux déclarations au plus, tons différents, en tournant d'un match à l'autre quand un fait dure (série, favori).
  const { cles, valeurs } = faits(model, scene), pris = new Set();
  for (const [rang, cle] of cles.entries()) {
    if (pris.size >= FAITS_MAX) break;
    const l = T.faits[scene.phase][cle], [ton, texte] = l[modulo(numero + rang, l.length)];
    if (pris.has(ton) || !out.has(ton)) continue;
    pris.add(ton); out.set(ton, remplir(texte, valeurs));
  }
  return out;
}

/** Modèle rendu : options et parole prononcée de la causerie ouverte, redites avec les mots de ce match.
 *  `accorder` (liste → liste) : accord au manager ou à la manager (accords-manager.cjs), le même que pour la banque. */
function varier(model, accorder = l => l) {
  const talks = model?.clubLife?.matchTalks, scene = talks?.scene;
  if (!scene || !PHASES[scene.phase] || !Array.isArray(scene.context?.pair) || !Array.isArray(scene.context.score)) return model;
  const choisis = [...textes(model, scene)], accordes = accorder(choisis.map(([, t]) => t));
  const mots = new Map(choisis.map(([ton], i) => [ton, accordes[i]])), dit = o => o && mots.has(o.tone) ? { ...o, text: mots.get(o.tone) } : o;
  model.clubLife = { ...model.clubLife, matchTalks: { ...talks, scene: { ...scene, options: scene.options.map(dit), decision: dit(scene.decision) } } };
  return model;
}

module.exports = Object.freeze({ varier, textes, faits, liste, numeroDuMatch, TOURNURES: T });
