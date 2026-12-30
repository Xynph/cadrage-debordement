'use strict';
// Récit d'après-match (30/12/2026) : une phrase-titre sous le score, choisie selon le vrai scénario du match, et un souvenir
// quand il existe (débuts ou premier essai d'un jeune du centre, cap de matchs, record du club battu ou approché).
//
// Lecture pure et DÉTERMINISTE : rien n'est écrit dans la carrière, aucun tirage. Tout vient de faits mesurés : fil du score
// (match-direct.cjs), résultats de la saison (S.history), mémoire du club et des joueurs, notes de match, records du club
// (records-club.cjs). Un fait inconnu (vieille sauvegarde, club repris en route) ne donne aucune phrase.
//  - `releve` : sérialisé dans la machine du moteur (worker.cjs, `nativeMatchRecit`), faits d'AVANT ce match ;
//  - `titre(f)` et `souvenir(r)` : fonctions pures, côté worker. Tournures : match-recit-textes.cjs.
// Variété sans mémoire à sauvegarder : la place d'une tournure vient du nombre de matchs du même genre déjà joués cette saison
// (résultats de S.history). Les places défilent dans l'ordre d'un match du même genre à l'autre, et une partie rechargée redonne
// le même texte.
const records = require('./records-club.cjs');
const TEXTES = require('./match-recit-textes.cjs');

// Fin de match : un basculement compte comme tardif à partir de cette minute ; une égalité rompue, un peu plus tard.
const TARD = 70, DERNIERES = 75;
const REMONTEE = 12, LARGE = 25, COURT = 7;
// Séries : dites à ces paliers seulement (rareté), dites « finies » à partir de SERIE_MIN.
const PALIERS = Object.freeze([3, 5, 8, 10, 15, 20, 25, 30]);
const SERIE_MIN = 3, JOUES_CLASSEMENT = 4;
const CAPS = Object.freeze([50, 100, 150, 200, 250, 300, 350, 400]);
const AGE_JEUNE = 22, ECART_RECORD = 20, MATCHS_RECORD = 10;

// Conditions des tournures. f : {m : notre écart, score:[nous, eux], essais:[nous, eux], pause : écart à la pause,
// h60 : [nous, eux] à la 60e, bascules : changements de meneur, jamaisMenes : jamais derrière au score, lieu : 'domicile'|'exterieur'|null} (souvenirs : faits du joueur).
const CONDITIONS = Object.freeze({
  domicile: f => f.lieu === 'domicile', exterieur: f => f.lieu === 'exterieur',
  aucunEssaiContre: f => f.essais[1] === 0, aucunEssaiPour: f => f.essais[0] === 0, cinqEssais: f => f.essais[0] >= 5,
  moinsEssais: f => f.essais[0] < f.essais[1], plusEssais: f => f.essais[0] > f.essais[1], autantEssais: f => f.essais[0] === f.essais[1] && f.essais[0] > 0,
  menesPause: f => f.pause < 0, menantPause: f => f.pause > 0, nulPause: f => f.pause === 0, pasDevantPause: f => f.pause <= 0,
  dejaLarge: f => Math.abs(f.pause) >= 21 && f.pause * f.m > 0, ecartCreuse: f => f.pause > 0 && f.m > f.pause,
  coupPourCoup: f => f.bascules >= 3, peuDePoints: f => f.score[0] + f.score[1] <= 25, beaucoupDePoints: f => f.score[0] + f.score[1] >= 60,
  finMuette: f => f.score[1] === f.h60[1], finMuettePour: f => f.score[0] === f.h60[0],
  finForte: f => f.score[0] - f.h60[0] > f.score[1] - f.h60[1], finDecisive: f => f.h60[0] - f.h60[1] <= 3,
  doublePour: f => f.score[1] > 0 && f.score[0] > 2 * f.score[1], doubleContre: f => f.score[0] > 0 && f.score[1] > 2 * f.score[0],
  jamaisMenes: f => f.jamaisMenes === true, peuMarque: f => f.score[0] <= 10,
  debuts: f => f.debuts === true, entre: f => f.titulaire === false, victoire: f => f.victoire === true,
});

// FNV-1a : point de départ du défilé, propre au club, à la saison et au genre de phrase.
function empreinte(texte) {
  let h = 2166136261;
  for (let i = 0; i < texte.length; i++) h = Math.imul(h ^ texte.charCodeAt(i), 16777619) >>> 0;
  return h;
}
// Tournure d'une liste de places : `rang` = combien de fois le genre s'est déjà présenté, `graine` = départ du défilé.
function tournure(liste, rang, graine, faits) {
  const place = liste[(empreinte(graine) % liste.length + rang) % liste.length];
  if (typeof place === 'string') return place;
  for (const x of place) if (typeof x === 'string' || CONDITIONS[x[0]](faits)) return typeof x === 'string' ? x : x[1];
  return '';
}
const quand = m => m > 80 ? 'après la sirène' : 'à la ' + m + 'e';
const accord = (n, mot) => n + ' ' + mot + (n > 1 ? 's' : '');

/**
 * Lecture du fil du score depuis notre camp : un pas par changement de score.
 * @param {Array<{minute:number,periode:number,score:number[],essais:number[]}>} fil état du score après chaque fait, dans l'ordre
 */
function lireFil(fil, camp) {
  const pas = [{ minute: 0, periode: 1, m: 0, score: [0, 0], essais: [0, 0] }];
  for (const x of fil || []) {
    const d = pas[pas.length - 1];
    if (d.score[0] === x.score[0] && d.score[1] === x.score[1]) continue;
    pas.push({ minute: x.minute, periode: x.periode, m: x.score[camp] - x.score[1 - camp], score: x.score, essais: x.essais });
  }
  return pas;
}
// Dernière bascule d'une condition : {minute, avant} du premier pas à partir duquel elle reste vraie jusqu'au bout.
function depuisQuand(pas, condition) {
  let i = pas.length;
  while (i > 0 && condition(pas[i - 1])) i--;
  return i === pas.length || i === 0 ? null : { minute: pas[i].minute, avant: pas[i - 1] };
}
function faitsDuFil(pas, u, lieu) {
  const nous = x => [x[u], x[1 - u]], fin = pas[pas.length - 1], a = c => pas.filter(c).at(-1);
  let bascules = 0, meneur = 0;
  for (const p of pas) if (p.m !== 0 && Math.sign(p.m) !== meneur) { if (meneur) bascules++; meneur = Math.sign(p.m); }
  return { m: fin.m, score: nous(fin.score), essais: nous(fin.essais), pause: a(p => p.periode === 1).m, h60: nous(a(p => p.minute <= 60).score), bascules, jamaisMenes: pas.every(p => p.m >= 0), lieu };
}

/**
 * Phrase-titre du match : premier cas vrai, par ordre d'importance.
 * @param {object} f {rencontre, camp, score:[a,b], fil, gagnant:0|1|null (départage compris), prolongation, force:'favori'|'outsider'|'egal'|null,
 *   acquis:(score,essais,'offensif'|'defensif')=>bool, avant:{officiel, club, derby, neutre, ecarts:[…], precedents:{victoire, nul, defaite}, rangs:[nous,eux]|null}|null}
 * @returns {{cle:string, issue:string, texte:string}|null}
 */
function titre(f) {
  const u = f?.camp;
  if (u !== 0 && u !== 1 || !Array.isArray(f.score)) return null;
  const e = f.score[u] - f.score[1 - u], gagnant = f.gagnant === 0 || f.gagnant === 1 ? f.gagnant : null;
  // Vainqueur contraire au score de ce match (aller-retour) : le score seul ne raconte pas l'affaire.
  if (gagnant !== null && e !== 0 && (e > 0) !== (gagnant === u)) return null;
  const issue = e > 0 || e === 0 && gagnant === u ? 'victoire' : e < 0 || gagnant !== null ? 'defaite' : 'nul';
  const pas = lireFil(f.fil, u), fin = pas[pas.length - 1];
  // Le fil doit finir sur le score du match ; sinon rien n'est raconté.
  if (fin.score[0] !== f.score[0] || fin.score[1] !== f.score[1]) return null;
  const a = f.avant?.officiel ? f.avant : { ecarts: [], derby: false, rangs: null, neutre: f.avant?.neutre };
  const passes = a.ecarts, ecart = Math.abs(e), genre = x => x > 0 ? 'victoire' : x < 0 ? 'defaite' : 'nul';
  const bande = x => Math.abs(x) <= COURT ? 'court' : Math.abs(x) < LARGE ? 'net' : 'large';
  const faits = faitsDuFil(pas, u, a.neutre ? null : u === 0 ? 'domicile' : 'exterieur');
  const cas = (cle, x = {}) => {
    // Rang : matchs de même issue déjà joués au club ; pour les cas définis par l'écart, de même ampleur cette saison (l'ampleur
    // des saisons passées n'est pas gardée : la moitié des matchs de même issue en tient lieu).
    const parEcart = ['court', 'net', 'large'].includes(cle), passe = a.precedents?.[issue] || 0;
    const rang = passes.filter(y => genre(y) === issue && (!parEcart || bande(y) === cle)).length + (parEcart ? Math.round(passe / 2) : passe);
    const t = tournure(TEXTES[issue][cle], rang, [a.club ?? '', issue, cle].join('|'), faits);
    return { cle, issue, texte: t.replaceAll('{a}', x.a ?? '').replaceAll('{n}', x.n ?? '').replaceAll('{t}', faits.essais[0]).replaceAll('{E}', accord(ecart, 'point')).replaceAll('{e}', ecart) };
  };
  const serie = r => { let n = 0; while (n < passes.length && genre(passes[passes.length - 1 - n]) === r) n++; return n; };
  // Rapport de force du coup d'envoi, écarté si le classement dit l'inverse.
  const force = f.force === 'outsider' && !(a.rangs && a.rangs[0] < a.rangs[1]) ? 'outsider' : f.force === 'favori' && !(a.rangs && a.rangs[0] > a.rangs[1]) ? 'favori' : null;
  if (e === 0 && gagnant !== null) return cas('departage');
  if (f.prolongation) return cas(issue === 'nul' ? 'nul' : 'prolongation');
  if (issue === 'nul') {
    const t = depuisQuand(pas, p => p.m === 0);
    if (t && t.minute >= TARD) return cas(t.avant.m < 0 ? 'nulArrache' : 'nulPerdu', { a: quand(t.minute) });
    return cas(a.derby ? 'derby' : force === 'outsider' ? 'exploit' : force === 'favori' ? 'favori' : 'nul');
  }
  const s = issue === 'victoire' ? 1 : -1;
  // `tete` : moment où le vainqueur passe devant pour de bon ; `mene` : dernier moment où il a cessé d'être mené.
  const tete = depuisQuand(pas, p => p.m * s > 0), mene = depuisQuand(pas, p => p.m * s >= 0);
  if (mene && mene.minute >= TARD) return cas('retournement', { a: quand(tete.minute) });
  if (s < 0 && ecart >= LARGE) return cas('large');
  const creux = Math.max(0, ...pas.map(p => -p.m * s));
  if (creux >= REMONTEE) return cas('remontee', { n: creux });
  if (s > 0 && force === 'outsider') return cas('exploit');
  if (a.derby) return cas('derby');
  if (tete.minute >= DERNIERES && tete.avant.minute > 0) return cas('arrache', { a: quand(tete.minute) });
  if (f.acquis) {
    const type = s > 0 ? 'offensif' : 'defensif', ok = p => p.m * s > 0 && f.acquis(p.score, p.essais, type) === true, acquis = ok(fin);
    const t = depuisQuand(pas, p => ok(p) === acquis);
    if (t && t.minute >= TARD) return cas(acquis ? 'bonusArrache' : 'bonusPerdu', { a: quand(t.minute) });
  }
  if (s > 0) {
    if (ecart >= LARGE) return cas('large');
    const noire = serie('defaite');
    if (passes.length >= SERIE_MIN && !passes.some(x => x > 0)) return cas('premiere');
    if (noire >= SERIE_MIN) return cas('finSerie', { n: noire });
    const n = serie('victoire') + 1;
    if (PALIERS.includes(n)) return cas(n === passes.length + 1 ? 'parfait' : 'serie', { n });
    // Mené de bout en bout : une fois sur deux seulement, sinon l'écart raconte le match.
    if (tete.avant.minute === 0 && tete.minute <= 15 && passes.length % 2 === 0) return cas('bout');
  } else {
    const belle = serie('victoire');
    if (belle >= SERIE_MIN) return cas('finSerie', { n: belle });
    if (force === 'favori') return cas('favori');
    const n = serie('defaite') + 1;
    if (PALIERS.includes(n)) return cas('serie', { n });
  }
  return cas(ecart <= COURT ? 'court' : 'net');
}

// Sérialisée dans la machine du moteur : faits d'avant ce match (S n'a pas encore enregistré la rencontre).
function releve(l) {
  if (!l || !l.finished || !(l.userSide >= 0)) return null;
  const s = S, u = l.userSide, ctx = l.worldContext, comp = ctx?.competitionId;
  if (!ctx || comp === 'amical' || comp === 'selection' || s.national?.role?.club === false || l.pair[u] !== s.club) return { officiel: false, neutre: ctx?.neutral === true };
  const obj = x => !!x && typeof x === 'object' && !Array.isArray(x), eux = l.pair[1 - u];
  const passes = (s.history || []).filter(r => Array.isArray(r?.pair) && r.pair.includes(s.club) && Array.isArray(r.score) && (r.season ?? s.season) === s.season && r.fixtureId !== ctx.id);
  const ecarts = passes.map(r => { const k = r.pair.indexOf(s.club); return r.score[k] - r.score[1 - k]; });
  let rangs = null;
  try {
    const rows = CDWorldCareer.rows({ ...s, history: (s.history || []).filter(r => r.fixtureId !== ctx.id) }, comp), i = rows.findIndex(r => r.clubId === s.club), j = rows.findIndex(r => r.clubId === eux);
    if (i >= 0 && j >= 0) rangs = { nous: i + 1, eux: j + 1, joues: Math.min(rows[i].played | 0, rows[j].played | 0) };
  } catch (e) { rangs = null; }
  // Mémoire du club : une ligne par saison passée. Complète si elle remonte à l'arrivée du manager au club.
  const toutes = obj(s.memoireClub) && Array.isArray(s.memoireClub.saisons) ? s.memoireClub.saisons.filter(x => x.saison < s.season) : [];
  const lignes = toutes.filter(x => x.club === s.club), premiere = lignes.length ? Math.min(...lignes.map(x => x.saison)) : s.season;
  const complete = (premiere === 1 || toutes.some(x => x.saison === premiere - 1 && x.club !== s.club)) && lignes.length === s.season - premiere;
  // Jeunes du centre : mêmes faits que le journal des débuts (memoire-joueurs.cjs) ; suivi 0 = passé inconnu, on se tait.
  const st = obj(s.matchNotes) ? s.matchNotes : {}, m = obj(s.memoireJoueurs) ? s.memoireJoueurs : {};
  const deja = Object.keys(st.detail || {}).length > 0 || Object.keys(st.passees || {}).length > 0 || (m.saisons || []).length > 0;
  const suivi = m.suivi?.[s.club] === undefined ? !deja : m.suivi[s.club] === 1;
  const minutes = typeof CDMatchNotes !== 'undefined' ? CDMatchNotes.contexte(l).minutes : {}, joueurs = [];
  const sh = l.sheets[u], quinze = new Set((sh.initial || []).slice(0, 15).filter(x => x != null).map(String));
  for (const id of new Set([...(sh.used || []), ...(sh.on || [])].filter(x => x != null).map(String))) {
    const p = matchPlayer(l, u, id);
    if (!p || !(minutes[id] > 0)) continue;
    let avant = 0;
    for (const x of lignes) avant += x.joueurs.find(j => j[0] === id)?.[2] || 0;
    if (st.saison === s.season) avant += (st.detail?.[id] || []).filter(d => d[3] > 0).length;
    const centre = /^(academy|youth)-/.test(id), totaux = m.totaux?.[id] || [], debuts = (m.debuts || []).filter(d => d[0] === id);
    const vierge = centre && !(st.joueurs?.[id]?.s?.[0] > 0) && !(st.passees?.[id]?.length) && !totaux.length && !debuts.some(d => d[1] !== 1) && avant === 0;
    const sansEssai = centre && !totaux.some(t => t[2] > 0) && !(st.joueurs?.[id]?.s?.[3] > 0) && !(st.passees?.[id] || []).some(x => x[4] > 0) && !debuts.some(d => d[1] === 3);
    joueurs.push({ id, nom: p.name, age: p.age, matchs: avant, minutes: Math.round(minutes[id]), titulaire: quinze.has(id), debuts: suivi && vierge, sansEssai: suivi && sansEssai });
  }
  let rel = null;
  try { rel = nativeSystems.domain('recordsClubReleve')?.project() || null; } catch (e) { rel = null; }
  return { officiel: true, club: s.club, saison: s.season, neutre: ctx.neutral === true, derby: typeof isDerby === 'function' && isDerby(s, s.club, eux), adversaire: eux, ecarts, rangs,
    precedents: { victoire: lignes.reduce((n, x) => n + x.bilan[0], 0), nul: lignes.reduce((n, x) => n + x.bilan[1], 0), defaite: lignes.reduce((n, x) => n + x.bilan[2], 0) },
    complete, matchs: passes.length + lignes.reduce((n, x) => n + x.bilan[0] + x.bilan[1] + x.bilan[2], 0),
    meilleurEcart: Math.max(0, ...ecarts, ...lignes.map(x => x.largeVictoire ? x.largeVictoire.pour - x.largeVictoire.contre : 0)),
    lances: Object.keys(m.totaux || {}).length, marqueurs: (m.debuts || []).filter(d => d[1] === 3).length, joueurs, records: rel };
}

const MOTS = { matchs: 'match', essais: 'essai', points: 'point' };

/**
 * Souvenir du match, ou null : un seul, le plus rare d'abord.
 * @param {object} avant relevé du moteur (`releve`)
 * @param {object} x {score:[nous, eux], joueurs:{id:{essais, points}} (notes du match), historiques? (tests)}
 * @returns {{cle:string, joueur:string|null, nom:string, texte:string}|null}
 */
function souvenir(avant, x) {
  if (!avant?.officiel) return null;
  const du = id => x.joueurs?.[id] || {}, ecart = x.score[0] - x.score[1];
  // `rang` : combien de souvenirs du même genre avant celui-ci (jeunes lancés, premiers essais), sinon matchs joués avec le club.
  const vers = (cle, p, n = '', rang = avant.matchs) => ({ cle, joueur: p ? p.id : null, nom: p ? p.nom : '',
    texte: tournure(TEXTES.souvenir[cle], rang, avant.club + '|' + cle, { debuts: p?.debuts, titulaire: p?.titulaire, victoire: ecart > 0 }).replaceAll('{n}', n).replaceAll('{m}', accord(p?.minutes ?? 0, 'minute')) });
  const tous = [...avant.joueurs].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
  let proche = null, recordConnu = false;
  // Records du club connus d'avant la carrière (tableau des Records) : comparés avant et après ce match.
  if (avant.records?.type === 'club' && avant.complete) {
    const rel = avant.records, apres = JSON.parse(JSON.stringify(rel));
    for (const p of tous) {
      let t = apres.totaux.find(y => y[0] === p.id);
      if (!t) apres.totaux.push(t = [p.id, p.nom, 0, 0, 0, rel.saison, rel.saison]);
      t[2]++; t[3] += du(p.id).essais | 0; if (t[4] !== null) t[4] += du(p.id).points | 0;
    }
    const options = x.historiques ? { historiques: x.historiques } : {};
    const a = records.build({ releve: rel, ...options })?.records || [], b = records.build({ releve: apres, ...options })?.records || [];
    for (const k of ['essais', 'points', 'matchs']) {
      const r0 = a.find(r => r.id === k), r = b.find(y => y.id === k);
      if (!r?.arrivee || !r.aujourdhui) continue;
      const p = tous.find(y => y.id === r.aujourdhui.id);
      if (p && r0.aujourdhui?.id !== p.id) return vers('record', p, accord(r.aujourdhui.valeur, MOTS[k]));
      const q = tous.find(y => y.id === r.approche?.id), reste = r.approche ? r.aujourdhui.valeur - r.approche.valeur : 0;
      if (!proche && q && reste >= 1 && (k === 'essais' && reste <= 3 && du(q.id).essais > 0 || k === 'points' && reste <= 10 && du(q.id).points > 0 || k === 'matchs' && (reste === 1 || reste === 5)))
        proche = vers('recordProche', q, accord(reste, MOTS[k]));
    }
    const v = a.find(r => r.id === 'largeVictoire');
    recordConnu = !!v?.arrivee;
    if (recordConnu && ecart > v.aujourdhui.valeur) return vers('recordVictoire', null, ecart);
  }
  if (!recordConnu && avant.complete && avant.matchs >= MATCHS_RECORD && ecart >= ECART_RECORD && ecart > avant.meilleurEcart) return vers('plusLarge', null, ecart);
  const jeunes = tous.filter(p => Number(p.age) <= AGE_JEUNE);
  const essai = jeunes.find(p => p.sansEssai && du(p.id).essais > 0);
  if (essai) return vers('premierEssai', essai, '', avant.marqueurs);
  const cap = avant.complete ? tous.filter(p => CAPS.includes(p.matchs + 1)).sort((a, b) => b.matchs - a.matchs)[0] : null;
  if (cap) return vers('cap', cap, cap.matchs + 1);
  const debut = jeunes.find(p => p.debuts);
  if (debut) return vers('debuts', debut, '', avant.lances);
  return proche;
}

/** Récit complet d'une rencontre finie : {titre, souvenir}. */
function raconter({ rencontre, camp, live, fil, force, acquis, avant, joueurs }) {
  const g = live.pair ? live.pair.indexOf(live.decision?.winner) : -1;
  const rangs = avant?.rangs && avant.rangs.joues >= JOUES_CLASSEMENT ? [avant.rangs.nous, avant.rangs.eux] : null;
  return {
    titre: titre({ rencontre, camp, score: live.score, fil, gagnant: g >= 0 ? g : null, prolongation: live.decision?.extraTime === true, force, acquis, avant: avant ? { ...avant, rangs } : null }),
    souvenir: camp === 0 || camp === 1 ? souvenir(avant, { score: [live.score[camp], live.score[1 - camp]], joueurs }) : null,
  };
}

module.exports = Object.freeze({ TEXTES, CONDITIONS, TARD, DERNIERES, REMONTEE, LARGE, COURT, PALIERS, CAPS, titre, souvenir, releve, raconter, tournure });
