'use strict';
// Courrier du club, façon Football Manager (décision de Léo, 16/11/2026) : chaque jour de la carrière Monde, des
// interlocuteurs du club (kiné, capitaine, adjoint, recruteur, agent, presse, président, commission…) écrivent au
// manager. Contenu en données (club-mail.json) : types, expéditeurs, formulations, réponses, effets, seuils, cadence.
//
// Règles :
//  - Recevoir un mail ne change rien au monde. La génération lit l'état et n'écrit que la boîte (S.clubMail) ; le
//    choix d'une formulation ou d'une variante vient d'une empreinte (date, club, type, sujet), jamais du flux de
//    hasard du moteur.
//  - La réponse du manager est une décision comme les autres : commande `club_mail_reply` {id, choice}
//    (choix « deleguer » : l'adjoint Gabi répond à sa place, voir adjoint()),
//    notée au journal d'actions (#762) et rejouée à l'identique. Les effets passent par les mécaniques existantes
//    (moral, confiance de la direction, relations presse, satisfaction, promesse de temps de jeu, charge physique,
//    séance collective, préparation collective, promotion d'un jeune, trésorerie) et restent mesurés. Les échéances
//    de discipline sont réglées au changement de jour, avant la réception.
//  - Cadence : plafond par jour, par catégorie et par semaine, intervalle par type, mémoire des sujets déjà écrits ;
//    chaque type a une nature (18/11/2026) : « action » (réponse attendue) arrête « Continuer » à lui seul ;
//    « info » est rangé dans l'arrêt d'info du jour (un seul par jour) ; « routine » n'arrête jamais à lui seul
//    (continuer.cjs). Rien ne disparaît : tout reste en Réception.
const DATA = require('./club-mail.json');
const { classeClub } = require('./courrier-classe.cjs');
const { baseName, deChampionnat, nameOf } = require('./competition-identities.cjs');
const { cadresPartants, CADRE } = require('./legendes-club.cjs');
// Matchs d'avant carrière des légendes qui ont un joueur du jeu, par club : le courrier d'adieux compte les mêmes cadres que
// Club › Histoire › Légendes.
const AVANT_CARRIERE = {};
for (const [club, entree] of Object.entries(require('./records-historiques.json').clubs || {}))
  for (const l of entree?.legendes || []) if (l?.id && l.nom) (AVANT_CARRIERE[club] ??= {})[l.id] = Number.isSafeInteger(l.matchs) ? l.matchs : null;
// Noms lus à la source unique (competition-identities.cjs), précédés de l'article (« de l’Élite… » → « l’Élite… »).
const LIGUES_QUOTA = Object.fromEntries(['elite', 'accession', 'prem'].map(id => [id, deChampionnat(baseName(id)).replace(/^de /, '')]));
const COUPES = { champions: nameOf('champions'), challenge: nameOf('challenge') };
// Vieux courriers : les sauvegardes d'avant les noms inventés portent l'ancien texte de la ligue ou de la coupe dans leurs
// variables. Repli par condensat sha256 du texte normalisé (minuscules, sans accents, espaces simples), aucun nom en clair.
const ANCIENS = {
  ligues: {
    '75289989edda63b85b8cfeb935a67ddc6a8fc28ae83a04c3b1ea0ec35e50d1ce': 'elite',
    '05f1b9a503c7966979304e3bce24f20a7085f3369fb4bef0b2d39555f7ff108d': 'accession',
    'e94d706c9a8dccb985767c815b1ca0fb595296e19f2c083c98a2905952c9094c': 'prem',
  },
  coupes: {
    '06f401b037dc4c4b17e891e0440421ea6e58b52d1927a42f73ac0732dcb8f293': 'champions',
    '9af5e83cd4e2d98f4f72be732d62c7412bb4de2cbda8f80eddd558eeefcdde85': 'challenge',
  },
};
const QUOTAS_PUBLICS = Object.fromEntries(Object.keys(LIGUES_QUOTA).map(id => [id, deChampionnat(baseName(id))]));
const files = Object.freeze([]), commands = Object.freeze(['club_mail_reply']);
// Données injectées dans la VM avant les domaines (native-systems.cjs, bootstrap).
const prelude = 'const nativeClubMailData=JSON.parse(' + JSON.stringify(JSON.stringify(DATA)) + ');'
  + 'const nativeClubMailLiguesQuota=' + JSON.stringify(LIGUES_QUOTA) + ';'
  + 'const nativeClubMailQuotasPublics=' + JSON.stringify(QUOTAS_PUBLICS) + ';'
  + 'const nativeClubMailCoupes=' + JSON.stringify(COUPES) + ';'
  + 'const nativeClubMailAnciens=' + JSON.stringify(ANCIENS) + ';'
  + 'const nativeClubMailAvantCarriere=' + JSON.stringify(AVANT_CARRIERE) + ';'
  + 'const nativeClubMailCadre=' + JSON.stringify(CADRE) + ';'
  + 'const nativeClubMailCadresPartants=(' + cadresPartants.toString() + ');'
  + 'const nativeClubMailClasse=(' + classeClub.toString() + ');';

function factory() {
  const D = typeof nativeClubMailData !== 'undefined' ? nativeClubMailData : { types: {}, cadence: {}, categories: {} };
  const C = D.cadence || {}, TYPES = D.types || {}, BL = D.blessures || {};
  const DAY = 86400000;
  const MAX_SUITES_ORDINAIRES = 20;
const MAX_CARTES_DEPART = 60;
  const copy = x => JSON.parse(JSON.stringify(x)), obj = x => !!x && typeof x === 'object' && !Array.isArray(x);
  const int = (x, a, b) => Number.isSafeInteger(x) && x >= a && x <= b;
  const date = x => typeof x === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(x);
  const text = (x, max = 200, multiline = false) => typeof x === 'string' && x.length <= max
    && !(multiline ? /[\u0000-\u0009\u000b-\u001f]/ : /[\u0000-\u001f]/).test(x);
  const check = (ok, message) => { if (!ok) throw Error('Courrier du club : ' + message + '.'); };
  const clampN = (n, a, b) => Math.max(a, Math.min(b, n));
  const shift = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * DAY).toISOString().slice(0, 10);
  const dow = iso => (new Date(iso + 'T00:00:00Z').getUTCDay() + 6) % 7; // 0 = lundi
  const monday = iso => shift(iso, -dow(iso));
  const dayNumber = iso => Math.floor(Date.parse(iso + 'T00:00:00Z') / DAY);
  const daysBetweenIso = (a, b) => dayNumber(b) - dayNumber(a);
  // Protocole commotion (club-support.cjs) : disponibilités, antécédents, avis du spécialiste.
  const commotionApi = () => typeof nativeSystems !== 'undefined' ? nativeSystems.domain('clubSupport')?.commotion || null : null;
  const shortDate = iso => iso.slice(8, 10) + '/' + iso.slice(5, 7);
  const euros = n => Math.round(n).toLocaleString('fr-FR').replace(/ | /g, ' ');
  const ordinal = n => n + (n === 1 ? 'er' : 'e');
  // Empreinte FNV-1a : formulations et variantes, sans toucher au flux de hasard du moteur.
  const hash = str => { let h = 2166136261; for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619) >>> 0; } return h >>> 0; };
  // Condensat sha256 (texte normalisé) : repli des vieux courriers sans nom en clair.
  const sha256 = text => {
    const rr = (v, n) => (v >>> n) | (v << (32 - n)), K = [], H = [];
    for (let c = 2, k = 0; k < 64; c++) {
      let prime = true; for (let i = 2; i * i <= c; i++) if (c % i === 0) { prime = false; break; }
      if (!prime) continue;
      if (k < 8) H[k] = (Math.pow(c, 0.5) % 1) * 4294967296 | 0;
      K[k++] = (Math.pow(c, 1 / 3) % 1) * 4294967296 | 0;
    }
    const bin = unescape(encodeURIComponent(text)), len = bin.length * 8, words = [];
    for (let i = 0; i < bin.length; i++) words[i >> 2] |= bin.charCodeAt(i) << (24 - (i % 4) * 8);
    words[len >> 5] |= 0x80 << (24 - len % 32);
    words[(((len + 64) >> 9) << 4) + 15] = len;
    for (let j = 0; j < words.length; j += 16) {
      const w = [], h = H.slice();
      for (let i = 0; i < 64; i++) {
        if (i < 16) w[i] = words[j + i] | 0;
        else { const a = w[i - 15], b = w[i - 2]; w[i] = (w[i - 16] + (rr(a, 7) ^ rr(a, 18) ^ (a >>> 3)) + w[i - 7] + (rr(b, 17) ^ rr(b, 19) ^ (b >>> 10))) | 0; }
        const [a, b, c, d, e, f, g, hh] = h;
        const t1 = (hh + (rr(e, 6) ^ rr(e, 11) ^ rr(e, 25)) + ((e & f) ^ (~e & g)) + K[i] + w[i]) | 0;
        const t2 = ((rr(a, 2) ^ rr(a, 13) ^ rr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
        h.splice(0, 8, (t1 + t2) | 0, a, b, c, (d + t1) | 0, e, f, g);
      }
      for (let i = 0; i < 8; i++) H[i] = (H[i] + h[i]) | 0;
    }
    return H.map(v => (v >>> 0).toString(16).padStart(8, '0')).join('');
  };
  const ancien = (table, texte) => table[sha256(String(texte ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/\s+/g, ' ').trim())];
  const pick = (list, seed) => Array.isArray(list) && list.length ? list[hash(seed) % list.length] : '';
  const world = s => !!s && typeof CDWorldCareer !== 'undefined' && CDWorldCareer.active(s) && s.worldMode?.day !== undefined;
  const pending = s => typeof CDPreseason !== 'undefined' && !!CDPreseason.pending(s);
  const todayOf = s => { try { return CDWorldCareer.calendarToday(s); } catch { return null; } };
  const STATUS = ['nouveau', 'repondu', 'classe', 'info'];
  const CAUSES = ['match', 'entrainement', 'rechute'];
  const fold = x => String(x || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  // Type de blessure (données « blessures ») : parmi ceux dont la durée couvre l'indisponibilité, au poids de la ligne,
  // par empreinte stable du joueur et du jour (aucun tirage dans le flux de hasard du moteur).
  const tables = {};
  function tableBlessures(ancien) {
    return tables[ancien] ??= Object.fromEntries(Object.entries(BL.types || {}).filter(([, t]) => !ancien || t.noms !== true)
      .map(([k, t]) => [k, ancien || !t.nouveau ? t : { ...t, ...t.nouveau }]));
  }
  function injuryKind(p, s, d) {
    // Protocole commotion en cours : la blessure est la commotion. Lignes de journal sans la marque amicauxJouables : comme alors.
    if (globalThis.nativeAncienAmicaux !== true && p.commotion?.protocole && BL.types?.commotion) return 'commotion';
    // Marque « nomsBlessures » : table élargie (types « noms », durée et poids « nouveau ») ; ligne de journal sans elle : table d'avant.
    // Réglage de consignes (set_tactics) : sa ligne ne porte jamais la marque (journal léger), donc table d'avant en direct comme au rejeu.
    const weeks = Number(p.injury) || 0, types = tableBlessures(globalThis.nativeAncienNomsBlessures === true || (typeof nativeCommand === 'string' && nativeCommand === 'set_tactics'));
    const line = (BL.avants || []).some(w => fold(p.pos).includes(w)) ? 'avants' : 'arrieres';
    let pool = Object.entries(types).filter(([, t]) => weeks >= t.semaines[0] && weeks <= t.semaines[1] && (t.poids?.[line] ?? 1) > 0);
    if (!pool.length) pool = Object.entries(types).filter(([, t]) => (t.poids?.[line] ?? 1) > 0).sort((a, b) => Math.abs(a[1].semaines[1] - weeks) - Math.abs(b[1].semaines[1] - weeks)).slice(0, 1);
    if (!pool.length) return null;
    const total = pool.reduce((a, [, t]) => a + (t.poids?.[line] ?? 1), 0);
    let roll = hash('blessure:' + p.id + ':' + (s.season ?? 0) + ':' + d) % total;
    for (const [key, t] of pool) { roll -= t.poids?.[line] ?? 1; if (roll < 0) return key; }
    return pool[0][0];
  }
  // Après chaque commande et à chaque réception : type, cause et date des blessures nouvelles ; effacés à la guérison.
  function typeInjuries(s, d) {
    if (!s || !s.clubs || !date(d)) return;
    const own = s.clubs[s.club], news = Array.isArray(s.news) ? s.news.slice(0, 12).map(String) : [];
    for (const club of Object.values(s.clubs)) for (const p of club?.players || []) {
      if (!(p.injury > 0)) {
        // Guérison d'un joueur suivi par le médecin (réponse au bulletin) : tirage de rechute par empreinte stable,
        // au risque fixé par les réponses (données « blessures.rechute »).
        if (club === own && p.injuryRelapse !== undefined && relapses(p, s, d)) { p.injury = Math.max(1, Number(BL.rechute?.semaines) || 2); p.injuryCause = 'rechute'; p.injuryOrigin = { type: 'rechute', season: s.season ?? null, round: s.round ?? null }; p.injuryDate = d; delete p.injuryRelapse; continue; }
        if (p.injuryType !== undefined || p.injuryCause !== undefined || p.injuryOrigin !== undefined || p.injuryDate !== undefined || p.injuryRelapse !== undefined) { delete p.injuryType; delete p.injuryCause; delete p.injuryOrigin; delete p.injuryDate; delete p.injuryRelapse; }
        continue;
      }
      if (p.injuryType !== undefined) continue;
      const kind = injuryKind(p, s, d);
      if (!kind) continue;
      p.injuryType = kind; p.injuryDate = d;
      if (club === own) {
        // L'origine a été enregistrée sur la blessure quand elle est survenue (installHooks : match, entraînement,
        // reprise) ; le journal ne sert plus qu'aux blessures d'une ancienne sauvegarde, sans origine enregistrée.
        const origin = p.injuryOrigin;
        if (obj(origin) && CAUSES.includes(origin.type)) p.injuryCause = origin.type;
        else if (p.medicalV68?.stage === 'termine') p.injuryCause = 'rechute';
        else {
          const line = news.find(n => n.includes(String(p.name)) && /bless/i.test(n));
          if (line) p.injuryCause = /entra[iî]nement/i.test(line) ? 'entrainement' : 'match';
        }
      }
    }
  }
  // Risque de rechute (en %) d'un blessé : base des données tant qu'aucune réponse ne l'a modifié.
  const relapseRisk = p => clampN(Number.isFinite(p?.injuryRelapse) ? p.injuryRelapse : (Number(BL.rechute?.base) || 0), 0, 100);
  // Fragilité du joueur (fragilite.cjs) : le risque de rechute est modulé comme les autres risques de blessure.
  const relapseChance = p => clampN(Math.round(relapseRisk(p) * (typeof facteurFragilite === 'function' ? facteurFragilite(p) : 1)), 0, 100);
  const relapses = (p, s, d) => hash('rechute:' + p.id + ':' + (s.season ?? 0) + ':' + d) % 100 < relapseChance(p);
  // Effets médicaux réellement applicables à ce joueur (rechute, date de retour) : la même source sert au texte
  // affiché et à l'application, pour qu'aucune conséquence affichée ne soit détachée de ce qui se passe.
  function medicalEffects(e, p) {
    const out = {};
    if (!p || !(p.injury > 0)) return out;
    if (Number.isFinite(e.rechute) && e.rechute) { const before = relapseRisk(p), after = clampN(before + e.rechute, 0, 100); if (after !== before) out.rechute = { before, after }; }
    if (Number.isFinite(e.retour) && e.retour) { const weeks = Math.max(1, p.injury + e.retour); if (weeks !== p.injury) out.retour = { weeks, delta: weeks - p.injury }; }
    return out;
  }
  // Origine de la blessure dans le bulletin : entraînement, rechute, ou rencontre (adversaire nommé, domicile ou
  // extérieur, notre score d'abord) ; la rencontre est la dernière jouée au plus tard le jour de la blessure.
  function causeText(p, results, name, d) {
    const origin = obj(p.injuryOrigin) && CAUSES.includes(p.injuryOrigin.type) ? p.injuryOrigin : null;
    if (origin?.type === 'match') return matchCause(origin, results, name);
    if (origin && !p.injuryCause) p = { ...p, injuryCause: origin.type };
    if (p.injuryCause === 'entrainement') return "Il s'est blessé à l'entraînement, le " + shortDate(p.injuryDate) + '.';
    if (p.injuryCause === 'rechute') return "Il a rechuté à l'entraînement, le " + shortDate(p.injuryDate) + ', à son retour de blessure.';
    if (p.injuryCause !== 'match') return '';
    const r = [...results].filter(x => !x.date || x.date <= (p.injuryDate || d)).pop();
    if (!r) return 'Il est sorti touché lors du dernier match.';
    const opp = name(r.opp) || "l'adversaire";
    return 'Il est sorti touché ' + (r.home ? 'à domicile contre ' + opp : 'sur le terrain de ' + opp) + ' (' + r.us + '-' + r.them + (r.date ? ', le ' + shortDate(r.date) : '') + ').';
  }
  // Rencontre enregistrée sur la blessure (id de la rencontre, adversaire, lieu, score) : l'adversaire se nomme par
  // son identifiant dans la base du monde, puis par le nom gardé à la blessure (club hors base du championnat,
  // rencontre de coupe d'Europe ou amicale), puis par le résultat archivé de la même rencontre.
  function matchCause(o, results, name) {
    const archived = o.fixtureId ? results.find(x => x.fixtureId === o.fixtureId) : null;
    const opp = (o.opp !== undefined && o.opp !== null && name(o.opp)) || (typeof o.oppName === 'string' && o.oppName) || (archived && name(archived.opp)) || "l'adversaire";
    const home = typeof o.home === 'boolean' ? o.home : archived?.home;
    const us = Number.isFinite(o.us) ? o.us : archived?.us, them = Number.isFinite(o.them) ? o.them : archived?.them;
    const when = o.date || archived?.date;
    const where = home === undefined || o.neutral === true ? 'contre ' + opp : home ? 'à domicile contre ' + opp : 'sur le terrain de ' + opp;
    return 'Il est sorti touché ' + where + (Number.isFinite(us) && Number.isFinite(them) ? ' (' + us + '-' + them + (when ? ', le ' + shortDate(when) : '') + ')' : '') + '.';
  }
  const injuryLabel = key => BL.types?.[key]?.libelle || 'Blessure';
  const EFFECTS = ['moral', 'confiance', 'supporters', 'medias', 'pression', 'satisfaction', 'fatigue', 'condition', 'plan', 'entrainement', 'focus', 'promesse', 'promouvoir', 'caisse', 'suite', 'appel', 'contratDS', 'pret', 'consigneDS', 'orientation', 'a2r', 'reprise', 'rechute', 'retour', 'doublon', 'repos_liste', 'specialiste'];
  const ORIENTATION_LABELS = { equilibre: 'répartition proposée', installations: 'priorité aux installations', staff: 'priorité au staff', accueil: 'priorité à l’accueil' };
  const PLAN_LABELS = { repos: 'repos', normal: 'charge allégée', intense: 'charge intense', collective: 'auto' };
  const MODE_LABELS = { repos: 'récupération', normal: 'normal', intense: 'intense' };
  const FOCUS_LABELS = { aucune: 'aucune', conquete: 'conquête', defence: 'défense', pied: 'jeu au pied' };

  function blank() { return { version: 1, seq: 0, last: null, mails: [], sent: {}, suites: [], memo: { injured: [], squad: [], arrivals: {}, apps: {}, missions: [], pools: [], calendar: [], lastF: {}, lastType: {}, cartons: 0 } }; }
  function ensure(s) { if (!obj(s.clubMail)) s.clubMail = blank(); return s.clubMail; }

  // ------------------------------------------------------------------ faits du jour (lecture seule)
  function facts(s, d) {
    const club = s.clubs[s.club], players = club?.players || [], byId = new Map(players.map(p => [p.id, p]));
    const name = id => s.clubs?.[id]?.name || '';
    const own = (s.worldMode.fixtures || []).filter(f => f.homeId === s.club || f.awayId === s.club).sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0);
    const hist = (s.history || []).filter(r => Array.isArray(r.pair) && Array.isArray(r.score));
    const mine = hist.filter(r => r.pair.includes(s.club));
    const results = mine.map(r => { const i = r.pair.indexOf(s.club); return { date: r.date || null, fixtureId: r.fixtureId || null, opp: r.pair[1 - i], home: i === 0, us: r.score[i], them: r.score[1 - i], stats: r.stats?.[i] || null, other: r.stats?.[1 - i] || null, phase: r.phase || null, season: r.season ?? s.season }; });
    // Rencontre jouée mais pas encore archivée (clôture de la semaine) : le direct terminé.
    const live = s.live && s.live.finished && Array.isArray(s.live.pair) && s.live.pair.includes(s.club) && Array.isArray(s.live.score) ? s.live : null;
    const resultFor = f => {
      const r = results.find(x => x.fixtureId === f.id);
      if (r) return r;
      if (live && live.pair.includes(f.homeId) && live.pair.includes(f.awayId)) { const i = live.pair.indexOf(s.club); return { date: f.date, fixtureId: f.id, opp: live.pair[1 - i], home: i === 0, us: live.score[i], them: live.score[1 - i], stats: live.stats?.[i] || null, other: live.stats?.[1 - i] || null, phase: f.phase, season: s.season }; }
      return null;
    };
    // Le résultat du direct terminé compte avant même la clôture de la semaine.
    if (live) { const f = own.filter(x => x.date <= d && live.pair.includes(x.homeId) && live.pair.includes(x.awayId) && !results.some(r => r.fixtureId === x.id)).pop(); if (f) results.push(resultFor(f)); }
    const outcome = r => r.us > r.them ? 'V' : r.us < r.them ? 'D' : 'N';
    const season = results.filter(r => r.season === s.season);
    const streak = kind => { let n = 0; for (let i = season.length - 1; i >= 0 && outcome(season[i]) === kind; i--) n++; return n; };
    const yesterday = shift(d, -1);
    const playedOn = day => { const f = own.find(x => x.date === day); const r = f ? resultFor(f) : null; return f && r ? { fixture: f, result: r } : null; };
    const next = own.find(f => f.date >= d && !resultFor(f)) || null;
    const lineup = (s.lineup || []).slice(0, 15).map(id => byId.get(id)).filter(Boolean);
    const sheet = new Set([...(s.lineup || []), ...(s.reserves || [])]);
    const opponent = f => f ? (f.homeId === s.club ? f.awayId : f.homeId) : null;
    const form = id => hist.filter(r => r.pair.includes(id)).slice(-5).map(r => { const i = r.pair.indexOf(id); return r.score[i] > r.score[1 - i] ? 'V' : r.score[i] < r.score[1 - i] ? 'D' : 'N'; }).join('-');
    const derby = id => {
      if (id === null || id === undefined) return false;
      if (typeof isDerby === 'function') return isDerby(s, s.clubs?.[s.club]?.id ?? s.club, s.clubs?.[id]?.id ?? id);
      const a = s.clubs?.[s.club]?.id ?? s.club, b = s.clubs?.[id]?.id ?? id, pair = [a, b].sort((x, y) => x < y ? -1 : x > y ? 1 : 0);
      const t = s.interclubWorld?.pairs?.[pair[0] + ':' + pair[1]]?.tension;
      return Number.isFinite(t) && t >= (D.seuilDerby ?? 60);
    };
    const lid = (() => { try { return CDWorldCareer.leagueId(s); } catch { return null; } })();
    const rows = () => { try { return CDWorldCareer.rows(s, lid) || []; } catch { return []; } };
    const mean = list => list.length ? list.reduce((a, b) => a + b, 0) / list.length : 0;
    return { s, d, club, players, byId, name, own, results, season, outcome, streak, yesterday, playedOn, next, lineup, sheet, opponent, form, derby, lid, rows, mean, dow: dow(d), hist };
  }

  const fatigueOf = p => Number(p.physicalLoad?.fatigue) || 0;
  const conditionOf = p => Math.round(Number(p.condition ?? 100));
  // Courriers de repos et avis de Gabi (retour d'un testeur, 16/12/2026) : auteur et motif tirés de la situation, pas le
  // même joueur en boucle, et un avis de Gabi qui peut contredire l'auteur. Journal d'avant `courrierRepos` : comme avant.
  const reposAncien = () => globalThis.nativeAncienCourrierRepos === true;
  const REPOS = { joueur: 28, surcharge: 6, gene: 13 };
  const REPONSE_AVIS = { surcharge: { reposer: 'reposer', alleger: 'alleger', ignorer: 'ignorer' }, gene: { reposer: 'preserver', alleger: 'medecin', ignorer: 'aligner' } };
  // Aligné mais suspendu ou retenu en sélection : ni courrier de repos ni courrier de gêne.
  const retenu = (F, p) => !reposAncien() && (p.suspension > 0 || typeof CDWorldCareer.clubReleaseOn === 'function' && [F.d, F.next?.date].some(j => j && CDWorldCareer.clubReleaseOn(F.s, p.id, j)));
  function joueurARepos(F, st, type, list, cle) {
    if (reposAncien()) return list[0];
    const r = st.memo.repos || {};
    if (r.types?.[type] && F.d < shift(r.types[type], REPOS[type])) return undefined;
    return list.find(p => p.id !== r.dernier && !(r.joueurs?.[p.id] && F.d < shift(r.joueurs[p.id], REPOS.joueur)) && !st.sent[type + ':' + cle(p)]);
  }
  // Prochaine rencontre à moins de huit jours qui compte : un derby, ou un des quatre premiers après quatre journées.
  function grosMatch(F) {
    if (!F.next || daysBetweenIso(F.d, F.next.date) > 7) return false;
    const opp = F.opponent(F.next), rang = F.season.length >= 4 ? F.rows().findIndex(r => (r.id ?? r.club) === opp) : -1;
    return F.derby(opp) || rang >= 0 && rang < 4;
  }
  function situationRepos(F, p) {
    const age = Number(p.age) || 25, forme = conditionOf(p), envie = Number(p.satisfaction?.score ?? 65);
    const choc = grosMatch(F), matchs = Number(p.dev?.appearances) || 0;
    const motifs = [forme <= 52 && 'rouge', envie < 50 && 'las', choc && 'choc', age >= 31 && 'ancien', age <= 22 && 'jeune',
      F.season.length >= 5 && matchs >= F.season.length - 1 && 'enchaine', envie >= 70 && forme > 52 && 'envie', 'charge'].filter(Boolean);
    const notes = F.lineup.map(x => Number(x.rating) || 0).sort((a, b) => a - b), cadre = (Number(p.rating) || 0) >= (notes[Math.floor(notes.length / 2)] || 0);
    const blesses = F.players.filter(x => x.injury > 0).length;
    const avis = forme <= 50 ? ['reposer', 'rouge'] : age >= 33 ? ['reposer', 'ancien'] : envie < 45 ? ['reposer', 'las']
      : blesses >= 5 ? ['alleger', 'infirmerie'] : choc && cadre && forme >= 52 ? ['ignorer', 'choc'] : F.streak('D') >= 2 && cadre ? ['ignorer', 'serie']
      : age <= 21 && forme >= 55 ? ['ignorer', 'jeune'] : envie >= 80 && forme >= 58 ? ['ignorer', 'envie']
      : !F.next || daysBetweenIso(F.d, F.next.date) > 8 ? ['reposer', 'treve'] : forme <= 57 ? ['reposer', 'defaut'] : ['alleger', 'defaut'];
    return { motifs, avis: avis[0], raison: avis[1], veille: !!F.next && daysBetweenIso(F.d, F.next.date) <= 1 };
  }
  // Avis de Gabi sur la séance de la semaine (courrier « La séance de la semaine »).
  function avisSeance(F, condition) {
    const jours = F.next ? daysBetweenIso(F.d, F.next.date) : null;
    if (F.players.filter(p => p.injury > 0).length >= 5) return ['alleger', 'infirmerie'];
    if (condition <= 80) return ['alleger', 'fatigue'];
    if (jours !== null && jours <= 2) return ['alleger', 'veille'];
    if (jours === null || jours > 8) return ['intense', 'treve'];
    if (F.streak('D') >= 2) return ['intense', 'serie'];
    if (F.streak('V') >= 3) return ['alleger', 'recompense'];
    return condition >= 93 && hash(F.d + '|seance') % 2 ? ['intense', 'frais'] : ['garder', 'defaut'];
  }
  // La veille du match (toujours, pour la gêne) : phrases propres quand le conseil général parlerait de « la semaine ».
  const motsDe = (type, avis, raison, veille) => {
    const liste = type === 'gene' ? 'veille' : veille ? 'veilleCharge' : null;
    return liste && D.avisGabi[liste]?.[avis]?.[raison] ? [liste, avis, raison] : [avis, raison];
  };
  // Retirer un joueur de la feuille et le remplacer, par la règle de la feuille réparée (comblerFeuille) : {} s'il n'y
  // est pas, null si le match est en cours ou la feuille ne resterait pas complète.
  function retrait(s, joueur) {
    const club = s.clubs[s.club], feuille = [...(s.lineup || []), ...(s.reserves || [])], place = feuille.indexOf(joueur);
    if (place < 0) return {};
    if (s.live || s.phase === 'ended' || typeof nativePositionAptitudes === 'undefined' || !nativePositionAptitudes.comblerFeuille) return null;
    const sans = feuille.map(id => id === joueur ? null : id);
    const neuve = nativePositionAptitudes.comblerFeuille({ ...club, players: club.players.filter(p => p.id !== joueur) }, sans.slice(0, 15), sans.slice(15));
    const apres = [...neuve.lineup, ...neuve.bench];
    if (apres.filter(Boolean).length < feuille.filter(Boolean).length || apres.includes(joueur)) return null;
    return { lineup: neuve.lineup, bench: neuve.bench, remplacant: club.players.find(p => p.id === apres[place])?.name };
  }
  // Phrase de Gabi (chemin « avis:raison:n » dans les données), jamais la même que la précédente.
  function motDeGabi(st, chemin, graine) {
    const list = chemin.reduce((o, k) => o?.[k], D.avisGabi) || [];
    if (!list.length) return '';
    const memo = chemin[0] === 'seance' ? 'gabiSeance' : 'gabiMot';
    let n = hash(graine) % list.length;
    if (list.length > 1 && list[n] === st.memo[memo]) n = (n + 1) % list.length;
    st.memo[memo] = list[n];
    return chemin.join(':') + ':' + n;
  }
  // Formulation d'un courrier de repos : le motif le plus fort qu'on n'a pas lu récemment dans ce type de courrier,
  // d'un autre auteur que le dernier courrier de repos et que le dernier de ce type.
  function formulationRepos(t, motifs, auteur, propre, graine, veille) {
    // La veille du match, aucun texte qui renvoie à « la semaine ».
    const tous = (t.formulations || []).map((x, i) => ({ ...x, i })).filter(x => x.motif && motifs.includes(x.motif) && !(veille && /semaine|quelques jours|week-end/i.test(x.sujet + ' ' + x.corps)));
    let libres = tous.filter(x => x.expediteur !== auteur && x.expediteur !== propre.auteur && x.i !== propre.f);
    if (!libres.length) libres = tous.filter(x => x.expediteur !== auteur && x.i !== propre.f);
    if (!libres.length) libres = tous.filter(x => x.i !== propre.f);
    const motif = motifs.find(m => !(propre.motifs || []).includes(m) && libres.some(x => x.motif === m));
    const choix = motif ? libres.filter(x => x.motif === motif) : libres.length ? libres : tous;
    return choix[hash(graine) % choix.length];
  }
  // Réponses d'un courrier, avec les libellés propres à sa formulation (même effets).
  const reponsesDe = m => {
    const t = TYPES[m.type] || {}, propres = t.formulations?.[m.f]?.reponses;
    return propres ? (t.reponses || []).map(r => ({ ...r, ...(propres[r.id] || {}) })) : t.reponses || [];
  };
  const renvoiManager = () => typeof nativeSystems === 'undefined' ? null : nativeSystems.domain('renvoiManager');
  const captain = F => {
    let lead = null; try { lead = typeof CDRelationsV70 !== 'undefined' ? CDRelationsV70.leader(F.s) : null; } catch { lead = null; }
    if (!lead) lead = [...F.players].filter(p => !p.injury).sort((a, b) => (b.attributesV2?.leadership ?? 0) - (a.attributesV2?.leadership ?? 0) || String(a.id).localeCompare(String(b.id)))[0] || null;
    return lead;
  };
  const playerVars = p => ({ joueur: String(p.name || ''), poste: String(p.pos || ''), age: Number(p.age) || 0, note: Number(p.rating) || 0, matchs: Number(p.dev?.appearances) || 0, minutes: Number(p.dev?.minutes) || 0, parcours: parcours(Number(p.dev?.appearances) || 0) });
  const careerApps = p => (Array.isArray(p.dev?.history) ? p.dev.history.reduce((a, h) => a + (Number(h?.appearances) || 0), 0) : 0) + (Number(p.dev?.appearances) || 0);
  // Total jamais inférieur à celui déjà vu : l'historique de développement est tronqué à 12 saisons.
  const careerTotal = (p, seen) => Math.max(careerApps(p), Number(seen?.[p.id]) || 0);
  const parcours = n => n > 1 ? n + ' matchs disputés cette saison' : n === 1 ? 'un seul match disputé cette saison' : 'pas encore de match officiel cette saison';
  // Contexte du club joint à chaque courrier (textes plus riches) : classement, forme récente, prochain adversaire.
  const clubVars = F => {
    let classement = 'encore sans classement';
    try { const rows = F.rows(), i = rows.findIndex(r => r.clubId === F.s.club); if (i >= 0 && F.season.length) classement = ordinal(i + 1) + ' sur ' + rows.length + ' au classement'; } catch { /* classement indisponible */ }
    const forme = F.season.slice(-5).map(F.outcome).join('-') || 'aucun match joué';
    return { classement, forme, prochain: F.next ? F.name(F.opponent(F.next)) : 'notre prochain adversaire' };
  };

  // Jalon de classement du conseil, lu comme la tuile du Bureau (office_priorites_groupe.gd, objective_status) :
  // même cible, même verdict, même tournure que son infobulle (« Objectif du conseil : Top 12 · Atteint »).
  const objectifConseil = F => {
    const o = (F.s.nativeBoardCalendar?.objectives || []).find(x => x?.type === 'rank' && Number(x.target) > 0);
    if (!o) return '';
    let tendance = { met: 'Atteint', missed: 'Manqué', unverified: 'Non vérifié' }[o.status];
    if (!tendance) {
      let rang = null;
      try { const i = F.rows().findIndex(r => r.clubId === F.s.club); if (i >= 0 && F.season.length) rang = i + 1; } catch { /* classement indisponible */ }
      const ecart = rang === null ? null : o.target - rang;
      tendance = ecart === null ? 'à lancer' : ecart >= 2 ? 'en avance' : ecart >= 0 ? 'dans l’objectif' : ecart >= -2 ? 'à portée' : 'en retard';
    }
    return 'Objectif du conseil : ' + (o.target > 1 ? 'Top ' + o.target : 'Titre') + ' · ' + tendance + '.';
  };
  // Ligne de journal sans marque de direction (club-directions.cjs, RULES) : courrier du président sans le jalon, comme main.
  const ancienCourrier = () => typeof nativeDirectionRulesVersion !== 'undefined' && nativeDirectionRulesVersion < 2;

  // Bilan de la saison précédente du club du manager (s.jiff.results) -> variables du courrier de la ligue.
  // ------------------------------------------------------------------ mercato (docs/gdd/calendrier-mutations.md § 3 ter)
  // Période des mutations (vente-joueurs.json, `fenetres`) lue sur la date seule ; échos hors période, point hebdomadaire,
  // ouverture et dernière semaine pendant. Les accords prennent tous effet à la bascule de saison (lendemain de la fin
  // de période). Ce qui a déjà été annoncé est noté (memo.mercatoVus, ids préfixés par la saison) : ni répété d'un
  // courrier à l'autre, ni redonné en courrier individuel après la période.
  const MK = D.mercato || {};
  const VJ = () => typeof nativeVenteJoueurs !== 'undefined' && nativeVenteJoueurs && typeof nativeVenteJoueurs.fenetre === 'function' ? nativeVenteJoueurs : null;
  const dansPeriode = (md, p) => p.debut <= p.fin ? md >= p.debut && md <= p.fin : md >= p.debut || md <= p.fin;
  const periodesMutations = () => (VJ()?.REGLAGES?.fenetres?.periodes || []).filter(p => obj(p) && /^\d{2}-\d{2}$/.test(p.debut) && /^\d{2}-\d{2}$/.test(p.fin));
  // 'ouverte' {debut, fin} | 'fermee' {fin : prochaine fin de période} | null (pas de calendrier des mutations).
  function mercato(d) {
    const V = VJ(); if (!V || !date(d)) return null;
    const f = V.fenetre(d, V.REGLAGES); if (f.mode !== 'fenetres') return null;
    const md = d.slice(5), an = Number(d.slice(0, 4)), list = periodesMutations();
    if (!list.length) return null;
    const p = f.ouverte ? list.find(x => dansPeriode(md, x)) : null;
    if (p) return { ouverte: true, debut: (p.debut <= md ? an : an - 1) + '-' + p.debut, fin: (p.fin >= md ? an : an + 1) + '-' + p.fin };
    const fin = list.map(x => { const iso = an + '-' + x.fin; return iso >= d ? iso : (an + 1) + '-' + x.fin; }).sort()[0];
    return { ouverte: false, fin };
  }
  const dateLongue = iso => VJ()?.dateFr ? VJ().dateFr(iso) : shortDate(iso);
  const montant = n => VJ()?.euros ? VJ().euros(n) : euros(n) + ' €';
  const semaineMonde = s => Number.isInteger(s.worldMode?.week) ? s.worldMode.week : Number(s.round) || 0;
  const vuId = (s, id) => (s.season ?? 0) + ':' + id;
  const dejaVu = (st, s, id) => (st.memo.mercatoVus || []).includes(vuId(s, id));
  function voir(st, s, ids) {
    const vus = Array.isArray(st.memo.mercatoVus) ? st.memo.mercatoVus : [];
    for (const id of ids) { const k = vuId(s, id); if (!vus.includes(k)) vus.push(k); }
    st.memo.mercatoVus = vus.slice(-(MK.memoire ?? 600));
  }
  // Faits du mercato écrits par le moteur (calendrier-mutations.cjs : S.calendrierMutations.mercato.semaines) ;
  // absents ou d'une autre saison : rien.
  function faitsMercato(s, types) {
    const m = s.calendrierMutations?.mercato;
    if (!obj(m) || (m.saison !== undefined && m.saison !== s.season) || !obj(m.semaines)) return [];
    const wk = semaineMonde(s), out = [];
    for (const k of Object.keys(m.semaines).map(Number).filter(Number.isInteger).sort((a, b) => a - b)) {
      if (k > wk || !Array.isArray(m.semaines[k])) continue;
      // La date d'arrivée est dite une fois en fin de courrier : retirée de chaque ligne d'accord.
      m.semaines[k].forEach(x => { if (obj(x) && types.includes(x.type) && text(x.texte, 300) && x.texte) out.push({ id: 'm:' + k + ':' + hash(x.type + ':' + x.texte), texte: x.texte.replace(/\s*:\s*il arrivera le 1er juillet\.?$/, '.'), type: x.type, montant: Number(x.montant) || 0, semaine: k }); });
    }
    return out;
  }
  const parMontant = list => [...list].sort((a, b) => b.montant - a.montant || a.semaine - b.semaine || a.id.localeCompare(b.id));
  // Offres en cours pour les joueurs du club (mêmes offres que les courriers « offre_transfert »).
  function offresClub(s) {
    const e = s.economy, own = s.clubs?.[s.club]; if (!e || !own || !Array.isArray(e.offers)) return [];
    return e.offers.filter(o => o.expires >= e.week).map(o => {
      const p = own.players.find(x => x.id === o.playerId), b = s.clubs[o.buyer];
      return p && b ? { id: 'o:' + o.id, texte: b.name + ' propose ' + montant(o.fee) + ' pour ' + p.name + ' (' + String(p.pos || '').toLowerCase() + ')' } : null;
    }).filter(Boolean);
  }
  // Accords conclus par le club (ventes et achats), qui prennent effet à la bascule de saison.
  function accordsClub(s) {
    const list = Array.isArray(s.venteJoueurs?.accords) ? s.venteJoueurs.accords : [];
    return list.filter(a => obj(a) && a.clubId === s.club && text(a.id, 60)).map(a => ({ id: 'a:' + a.id,
      texte: a.sens === 'achat' ? String(a.joueur || 'Un joueur') + ' arrive de ' + String(s.clubs?.[a.seller]?.name || a.vendeur || 'un autre club') + ' pour ' + montant(a.fee || 0)
        : String(a.joueur || 'Un joueur') + ' part à ' + String(s.clubs?.[a.buyer]?.name || a.acheteur || 'un autre club') + ' pour ' + montant(a.fee || 0) + (a.imposee ? ' (décision du président)' : '') }));
  }
  // Section de liste d'un courrier : titre (vide s'il n'y a rien), lignes nom_a…, « et N autres ».
  function section(vars, nom, titre, items, max) {
    vars[nom] = items.length ? titre : '';
    'abcdef'.slice(0, max).split('').forEach((l, i) => { vars[nom + '_' + l] = items[i]?.texte || ''; });
    const n = items.length - max;
    vars[nom + '_plus'] = n > 0 ? 'et ' + n + ' autre' + (n > 1 ? 's' : '') : '';
  }
  const titre = (k, vars) => fill(MK.titres?.[k] || '', vars);
  const mercatoVars = (P, d) => ({ fin: dateLongue(P.fin), arrivee: dateLongue(shift(P.fin, 1)), semaine: shortDate(monday(d)) });

  const quotaLigue = (F, keep) => {
    const r = (F.s.jiff?.results || []).find(x => x.clubId === F.s.club && x.season === F.s.season - 1);
    if (!r || !keep(r)) return [];
    const ligue = nativeClubMailLiguesQuota[r.league] || 'ton championnat';
    const eqp = r.league === 'prem';
    return [{ key: 'quota:' + r.season, vars: { ligue, ligue_id: r.league, regle: eqp ? 'EQP' : 'JIFF', moyenne: String(r.average).replace('.', ','), objectif: eqp ? 15 : String(r.target ?? 16).replace('.', ','), points: r.deduction, montant: euros(r.fine || 0), prime: euros(r.bonus || 0), feuilles: r.sheets } }];
  };

  // ------------------------------------------------------------------ déclencheurs : [{key, vars, player?}]
  const MOMENTS_SOUVENIR = { 1: 'Première convocation', 2: 'Première titularisation', 3: 'Premier essai' };
  const MOTIFS_DEPART = { retraite: 'Il avait raccroché les crampons.', vente: 'Il avait rejoint un autre club.', finContrat: 'Son contrat s’était achevé.' };
  const T = {
    bilan_kine(F) {
      if (F.dow !== 0) return [];
      const hurt = F.players.filter(p => p.injury > 0).sort((a, b) => b.injury - a.injury);
      if (!hurt.length) return [];
      return [{ key: F.d, vars: { n: hurt.length, liste: hurt.slice(0, 4).map(p => p.name + ' (' + p.injury + ' sem.)').join(', ') + (hurt.length > 4 ? ' et ' + (hurt.length - 4) + ' autre(s)' : '') } }];
    },
    // Bulletin du médecin sur une blessure nouvelle : type, cause (rencontre ou entraînement), pronostic, conseil,
    // effet sur la prochaine rencontre et état de l'infirmerie.
    blessure(F) {
      const fresh = F.players.filter(p => p.injury > 0 && p.injuryType && date(p.injuryDate) && p.injuryDate >= F.yesterday).sort((a, b) => b.injury - a.injury || String(a.id).localeCompare(String(b.id)));
      const hurt = F.players.filter(p => p.injury > 0).sort((a, b) => b.injury - a.injury);
      return fresh.map(p => {
        const label = injuryLabel(p.injuryType), weeks = Number(p.injury) || 1;
        const cause = causeText(p, F.results, F.name, F.d);
        let impact = '';
        if (F.next) {
          const days = dayNumber(F.next.date) - dayNumber(F.d), opp = F.name(F.opponent(F.next));
          impact = weeks * 7 > days ? 'Il manquera le prochain match contre ' + opp + ' (' + shortDate(F.next.date) + ') : prévois son remplaçant dans la composition.' : 'Il devrait être rétabli pour le prochain match contre ' + opp + ' (' + shortDate(F.next.date) + ').';
        }
        const list = hurt.slice(0, 5).map(x => x.name + ' (' + injuryLabel(x.injuryType).toLowerCase() + ', ' + x.injury + ' sem.)').join(', ') + (hurt.length > 5 ? ' et ' + (hurt.length - 5) + ' autre(s)' : '');
        return { key: p.id + ':' + p.injuryDate, player: p.id, vars: { ...playerVars(p), blessure: label, blessure_bas: label.charAt(0).toLowerCase() + label.slice(1), cause, duree: weeks > 1 ? weeks + ' semaines' : 'une semaine', retour: shortDate(shift(F.d, weeks * 7)), conseil: BL.types?.[p.injuryType]?.conseil || 'Reprise progressive conseillée.', impact, infirmerie: list || p.name } };
      });
    },
    retour_blesse(F, t, st) {
      const back = (st.memo.injured || []).map(id => F.byId.get(id)).filter(p => p && !(p.injury > 0));
      return back.slice(0, 1).map(p => ({ key: p.id + ':' + F.d, player: p.id, vars: playerVars(p) }));
    },
    // Tests de reprise d'avant-match du médecin (tests-physiques.cjs) : un message par rencontre, dès les tests faits.
    tests_reprise(F) {
      const t = F.s.testsPhysiques?.tests;
      if (!obj(t) || !F.next || String(F.next.id) !== t.fixture || !Array.isArray(t.joueurs) || !t.joueurs.length || F.d > t.date) return [];
      const ligne = j => {
        const p = F.byId.get(j.id); if (!p) return null;
        const minutes = j.conseil <= 0 ? 'à ne pas aligner' : j.conseil >= 80 ? 'match entier' : j.conseil + '′ au plus';
        return p.name + ' (' + (j.ok ? 'réussi' : 'échoué') + ', ' + minutes + ')';
      };
      const lignes = t.joueurs.map(ligne).filter(Boolean);
      if (!lignes.length) return [];
      const opp = F.opponent(F.next);
      return [{ key: t.fixture, club: opp, vars: { adversaire: F.name(opp), match: shortDate(F.next.date), liste: lignes.join(', ') + '.', n: lignes.length } }];
    },
    surcharge(F, t, st) {
      const sx = t.seuils || {};
      const list = F.lineup.filter(p => !(p.injury > 0) && !retenu(F, p) && fatigueOf(p) >= (sx.fatigue ?? 25) && conditionOf(p) <= (sx.condition ?? 62)).sort((a, b) => fatigueOf(b) - fatigueOf(a) || String(a.id).localeCompare(String(b.id)));
      const cle = p => p.id + ':' + Math.floor(dayNumber(F.d) / 14), p = joueurARepos(F, st, 'surcharge', list, cle); if (!p) return [];
      return [{ key: cle(p), player: p.id, vars: { ...playerVars(p), fatigue: Math.round(fatigueOf(p)), condition: conditionOf(p), minutes: Number(p.dev?.minutes) || 0 }, ...(reposAncien() ? {} : { repos: situationRepos(F, p) }) }];
    },
    gene(F, t, st) {
      if (!F.next || F.next.date !== shift(F.d, 1)) return [];
      const list = F.lineup.filter(p => !(p.injury > 0) && !retenu(F, p) && conditionOf(p) < (t.seuils?.condition ?? 72) && conditionOf(p) >= (t.seuils?.conditionMin ?? 45)).sort((a, b) => conditionOf(a) - conditionOf(b) || String(a.id).localeCompare(String(b.id)));
      const p = joueurARepos(F, st, 'gene', list, () => F.next.id); if (!p) return [];
      return [{ key: F.next.id, player: p.id, club: F.opponent(F.next), vars: { ...playerVars(p), condition: conditionOf(p), adversaire: F.name(F.opponent(F.next)) }, ...(reposAncien() ? {} : { repos: situationRepos(F, p) }) }];
    },
    moral_groupe(F) {
      if (F.dow !== 2) return [];
      const cap = captain(F); if (!cap) return [];
      const m = Math.round(F.s.morale ?? 70), band = m >= 75 ? 'haut' : m >= 55 ? 'moyen' : 'bas';
      return [{ key: F.d, player: cap.id, vars: { capitaine: cap.name, moral: m, humeur: pick(D.humeurs?.[band], F.d + band) } }];
    },
    temps_de_jeu(F, t, st) {
      if (!(F.s.round >= 3) || F.dow === 5) return [];
      const ratings = F.players.map(p => p.rating).sort((a, b) => a - b), median = ratings[Math.floor(ratings.length / 2)] || 0;
      const played = F.season.length;
      // Matchs manqués en protocole commotion : une absence médicale n'est pas un manque de temps de jeu.
      const missed = p => { const c = commotionApi(); return c ? c.missedMatches(F.s, p, F.season) : 0; };
      // Sans absence médicale : règle d'origine ; avec, on juge sur au moins trois matchs où il était disponible.
      const deficit = p => { const m = missed(p), dispo = played - m; return (m === 0 || dispo >= 3) && (Number(p.dev?.appearances) || 0) <= Math.floor(dispo / 3); };
      const list = F.players.filter(p => !F.sheet.has(p.id) && !(p.injury > 0) && (p.age || 0) >= 20 && p.rating >= median - 2 && !p.satisfaction?.promise && !(p.rolePromis?.palier > 0) && deficit(p))
        .sort((a, b) => b.rating - a.rating || String(a.id).localeCompare(String(b.id)));
      // Le plus lésé qui n'a pas déjà écrit dans cette fenêtre de 30 jours (marque plaintesSuivantes) ; avant, un joueur
      // déjà servi bloquait la plainte de tous les autres jusqu'à la fenêtre suivante.
      const cle = p => p.id + ':' + F.s.season + ':' + Math.floor(dayNumber(F.d) / 30);
      const p = globalThis.nativeAncienPlaintesSuivantes === true ? list[0] : list.find(x => !st?.sent?.['temps_de_jeu:' + cle(x)]); if (!p) return [];
      return [{ key: cle(p), player: p.id, vars: { ...playerVars(p), minutes: Number(p.dev?.minutes) || 0 } }];
    },
    // Rôle promis au contrat non tenu (role-contrat.cjs, marque de carrière rolesPromis) : `palier` du type.
    role_promis(F, t) {
      if (typeof rolePromisCourriers !== 'function') return [];
      return rolePromisCourriers(t.palier).map(x => ({ key: x.key, player: x.p.id, vars: { ...playerVars(x.p), role: { titulaire: 'une place de titulaire', rotation: 'une place dans la rotation' }[x.role] || 'du temps de jeu' } }));
    },
    promesse_tenue(F) { return promiseOutcome(F, 'kept'); },
    promesse_rompue(F) { return promiseOutcome(F, 'broken'); },
    cadre_rdv(F) {
      const last = F.season[F.season.length - 1], n = F.streak('D');
      if (!last || n < 2 || (last.date !== F.yesterday && last.date !== shift(F.d, -2))) return [];
      const p = [...F.players].filter(x => !(x.injury > 0) && (x.age || 0) >= 28).sort((a, b) => (b.attributesV2?.leadership ?? 0) - (a.attributesV2?.leadership ?? 0) || String(a.id).localeCompare(String(b.id)))[0];
      if (!p) return [];
      // Une seule demande par série : clé = première défaite de la série.
      const start = F.season[F.season.length - n];
      return [{ key: 'serie:' + (start.fixtureId || start.date), player: p.id, vars: { ...playerVars(p), defaites: n } }];
    },
    recrue(F, t, st) {
      const arrivals = st.memo.arrivals || {};
      const p = F.players.filter(x => arrivals[x.id] && F.d >= shift(arrivals[x.id], 21) && F.d <= shift(arrivals[x.id], 35)).sort((a, b) => String(a.id).localeCompare(String(b.id)))[0];
      if (!p) return [];
      const cap = captain(F), bien = (p.satisfaction?.score ?? 65) >= 64 && (Number(p.dev?.appearances) || 0) >= 1;
      return [{ key: p.id, player: p.id, vars: { ...playerVars(p), capitaine: cap?.name || 'Le capitaine', integration: pick(t.variantes?.[bien ? 'bien' : 'mal'], p.id) } }];
    },
    seance_adjoint(F) {
      if (F.dow !== 1 || F.s.trained) return [];
      const condition = Math.round(F.mean(F.players.filter(p => !(p.injury > 0)).map(conditionOf)));
      return [{ key: F.d, vars: { mode: MODE_LABELS[F.s.training] || String(F.s.training || 'normal'), condition }, ...(reposAncien() ? {} : { seance: avisSeance(F, condition) }) }];
    },
    // Lendemain d'un match du club : trois enseignements tirés des vraies statistiques, axe de semaine proposé.
    // Rapport de l'analyste vidéo (revue FM27, idée 28) : le dernier match du club, jusqu'à trois jours après.
    analyse_video(F) {
      const last = F.season[F.season.length - 1];
      if (!last?.date || last.date < shift(F.d, -3) || last.date >= F.d) return [];
      return [{ key: last.fixtureId || last.date, club: last.opp, vars: { adversaire: F.name(last.opp), score: last.us + '-' + last.them } }];
    },
    bilan_match(F) {
      const last = F.season[F.season.length - 1];
      // Après la clôture du match (réponse possible), au plus trois jours après la rencontre.
      if (F.s.live || !last?.stats || !last.date || last.date < shift(F.d, -3) || last.date >= F.d) return [];
      const s0 = last.stats, o = last.other || {}, pct = (a, b) => b > 0 ? Math.round(a / b * 100) : null;
      // Drops (drops, dropAttempts) : comptés avec les buts du moteur, retirés de la réussite au pied sur pénalités.
      const x = { ...s0, goals: s0.goals - (Number(s0.drops) || 0), goalAttempts: s0.goalAttempts - (Number(s0.dropAttempts) || 0) };
      const notes = [];
      const melee = pct(x.scrumsWon, x.scrums), touche = pct(x.lineoutsWon, x.lineouts), pied = pct(x.goals, x.goalAttempts);
      if (melee !== null) notes.push({ poids: (85 - melee) * 1.2, axe: 'conquete', texte: melee < 80 ? 'mêlée en difficulté, ' + x.scrumsWon + ' sur ' + x.scrums + ' conservées' : 'mêlée solide, ' + x.scrumsWon + ' sur ' + x.scrums });
      if (touche !== null) notes.push({ poids: (90 - touche) * 1.2, axe: 'conquete', texte: touche < 85 ? 'touche fragile, ' + x.lineoutsWon + ' sur ' + x.lineouts + ' gagnées' : 'touche propre, ' + x.lineoutsWon + ' sur ' + x.lineouts });
      if (Number.isFinite(x.penalties)) notes.push({ poids: (x.penalties - 9) * 4 + (Number(x.yellows) || 0) * 12, axe: 'defence', texte: x.penalties >= 10 || x.yellows > 0 ? x.penalties + ' pénalités concédées' + (x.yellows > 0 ? ' et ' + x.yellows + ' carton' + (x.yellows > 1 ? 's' : '') + ' jaune' + (x.yellows > 1 ? 's' : '') : '') + ', trop de cadeaux' : 'discipline tenue, ' + x.penalties + ' pénalités seulement' });
      if (pied !== null) notes.push({ poids: (75 - pied) * 0.8, axe: 'pied', texte: pied < 70 ? 'buteur en délicatesse, ' + x.goals + ' sur ' + x.goalAttempts + ' face aux perches' : 'buteur précis, ' + x.goals + ' sur ' + x.goalAttempts });
      const tot = (Number(x.territory) || 0) + (Number(o.territory) || 0);
      if (tot > 0) { const t = Math.round(x.territory / tot * 100); notes.push({ poids: (50 - t) * 1.5, axe: 'pied', texte: t < 50 ? 'on a joué dans notre camp, ' + t + ' % de territoire' : 'on a occupé le terrain, ' + t + ' % de territoire' }); }
      if (notes.length < 3) return [];
      notes.sort((a, b) => b.poids - a.poids || a.axe.localeCompare(b.axe));
      const top = notes.slice(0, 3), axe = top[0].poids > 0 ? top[0].axe : null;
      const AXES = { conquete: 'la conquête', defence: 'la défense et la discipline', pied: 'le jeu au pied' };
      const res = last.us > last.them ? 'la victoire' : last.us < last.them ? 'la défaite' : 'le nul';
      return [{ key: last.fixtureId || last.date, club: last.opp, vars: { adversaire: F.name(last.opp), score: last.us + '-' + last.them, resultat: res, un: top[0].texte, deux: top[1].texte, trois: top[2].texte, axe: axe ? AXES[axe] : 'notre plan de jeu' } }];
    },
    // Lundi : le tour du championnat du club (résultats marquants de la semaine passée, série en cours, leader).
    // Un lundi déjà plein (trois mails par jour au plus, souvent le bilan du match et un mail plus prioritaire) le
    // repousse au mardi ou au mercredi : clé de la semaine, la semaine passée reste celle d'avant le lundi.
    tour_championnats(F) {
      if (F.dow > 2) return [];
      const lundi = shift(F.d, -F.dow);
      const from = shift(lundi, -7), week = F.hist.filter(r => r.date && r.date >= from && r.date < lundi && !r.pair.includes(F.s.club));
      const members = new Set((F.s.worldMode?.leagues?.[F.lid]?.members || []).map(String));
      const inLeague = r => !members.size || (members.has(String(r.pair[0])) && members.has(String(r.pair[1])));
      const games = week.filter(inLeague);
      if (games.length < 2) return [];
      const big = [...games].sort((a, b) => Math.abs(b.score[0] - b.score[1]) - Math.abs(a.score[0] - a.score[1]) || String(a.date).localeCompare(String(b.date)))[0];
      const w = big.score[0] >= big.score[1] ? 0 : 1;
      const carton = F.name(big.pair[w]) + ' ' + big.score[w] + '-' + big.score[1 - w] + ' face à ' + F.name(big.pair[1 - w]);
      const rows = F.rows(), rank = id => rows.findIndex(r => String(r.clubId) === String(id));
      let surprise = 'la hiérarchie a été respectée';
      const ups = games.filter(r => r.score[0] !== r.score[1]).map(r => { const win = r.score[0] > r.score[1] ? 0 : 1, a = rank(r.pair[win]), b = rank(r.pair[1 - win]); return { r, win, ecart: a >= 0 && b >= 0 ? a - b : 0 }; }).filter(u => u.ecart >= 4).sort((a, b) => b.ecart - a.ecart);
      if (ups[0]) surprise = F.name(ups[0].r.pair[ups[0].win]) + ' a fait tomber ' + F.name(ups[0].r.pair[1 - ups[0].win]);
      const leader = rows[0] ? F.name(rows[0].clubId) + ' (' + (rows[0].points ?? 0) + ' pts)' : null;
      if (!leader) return [];
      const runs = [...members].map(id => { let n = 0; const mine = F.hist.filter(r => r.pair.map(String).includes(id)); for (let i = mine.length - 1; i >= 0; i--) { const k = mine[i].pair.map(String).indexOf(id); if (mine[i].score[k] > mine[i].score[1 - k]) n++; else break; } return { id, n }; }).filter(x => x.n >= 3 && String(x.id) !== String(F.s.club)).sort((a, b) => b.n - a.n || a.id.localeCompare(b.id));
      const serie = runs[0] ? F.name(Number.isNaN(Number(runs[0].id)) ? runs[0].id : Number(runs[0].id)) || F.name(runs[0].id) : '';
      return [{ key: lundi, vars: { carton, surprise, leader, serie: serie ? serie + ' enchaîne ' + runs[0].n + ' victoires de suite' : 'aucune équipe ne s’envole' } }];
    },
    analyste(F) {
      if (!F.next || F.next.date !== shift(F.d, 2)) return [];
      const opp = F.opponent(F.next), recent = F.hist.filter(r => r.pair.includes(opp)).slice(-3).map(r => r.stats?.[r.pair.indexOf(opp)]).filter(Boolean);
      const sum = k => recent.reduce((a, x) => a + (Number(x[k]) || 0), 0);
      const scrum = sum('scrums') ? sum('scrumsWon') / sum('scrums') : 1, touche = sum('lineouts') ? sum('lineoutsWon') / sum('lineouts') : 1, pens = recent.length ? sum('penalties') / recent.length : 0;
      const faiblesse = scrum < 0.7 ? 'leur mêlée, qui recule sous la pression' : touche < 0.8 ? 'leur alignement en touche' : pens >= 10 ? 'leur discipline, ils concèdent beaucoup de pénalités' : 'leur défense sur les extérieurs';
      return [{ key: F.next.id, club: opp, vars: { adversaire: F.name(opp), forme: F.form(opp) || 'inconnue', faiblesse } }];
    },
    tests_physiques(F) {
      if (F.dow !== 0 || Number(F.d.slice(8)) > 7) return [];
      const fit = F.players.filter(p => !(p.injury > 0));
      return [{ key: F.d.slice(0, 7), vars: { condition: Math.round(F.mean(fit.map(conditionOf))), 'chargés': fit.filter(p => fatigueOf(p) >= 20).length } }];
    },
    entraineur_avants(F) {
      if (F.dow !== 3) return [];
      const last = F.season[F.season.length - 1];
      if (!last?.stats || !(last.date >= shift(F.d, -5))) return [];
      const x = last.stats;
      if (!(x.scrums > 0 && x.lineouts > 0)) return [];
      if (x.scrumsWon / x.scrums >= 0.85 && x.lineoutsWon / x.lineouts >= 0.9) return [];
      return [{ key: last.fixtureId || last.date, vars: { melees: x.scrumsWon, melees_total: x.scrums, touches: x.lineoutsWon, touches_total: x.lineouts } }];
    },
    entraineur_arrieres(F) {
      if (F.dow !== 3) return [];
      const last = F.season[F.season.length - 1];
      if (!last?.stats || !last.other || !(last.date >= shift(F.d, -5)) || !(Number(last.stats.territory) < Number(last.other.territory))) return [];
      return [{ key: last.fixtureId || last.date, vars: {} }];
    },
    recruteur(F, t, st) {
      const seen = new Set(st.memo.missions || []), reports = F.s.manager?.reports || [];
      // Recherches « comme FM » (recherche-ciblee.cjs, S.rechercheFM) : les joueurs trouvés, jamais observés, donc sans
      // note (décision de Léo, 17/12/2026) ; son préféré est celui qu'il estime le mieux, pas le premier du moteur.
      const done = [...(F.s.manager?.missions || []), ...(F.s.rechercheFM?.recherches || [])].filter(m => m.status === 'done' && !seen.has(m.id));
      return done.slice(0, 1).flatMap(m => {
        const list = m.fm ? m.fm.resultats.slice().sort((a, b) => b.noteEstimee - a.noteEstimee || (a.nom < b.nom ? -1 : a.nom > b.nom ? 1 : 0)).map(r => ({ playerId: r.playerId, name: r.nom, pos: r.poste, age: r.age, note: null })) : reports.filter(r => r.mission === m.id), best = list[0];
        if (!best) return [];
        return [{ key: m.id, player: String(best.playerId || ''), vars: { n: list.length, joueur: String(best.name || ''), poste: String(best.pos || ''), age: Number(best.age) || 0, note: Number(best.note) || 0, ...(m.fm ? { fm: true } : {}) } }];
      });
    },
    agent(F) {
      if (F.dow !== 2 || !(F.s.round >= 2) || typeof managerPool !== 'function') return [];
      let pool = []; try { pool = managerPool(); } catch { pool = []; }
      const top = pool.filter(p => (p.age || 0) >= 21 && (p.age || 0) <= 31 && !(p.injury > 0)).sort((a, b) => b.rating - a.rating || String(a.id).localeCompare(String(b.id))).slice(0, 12);
      const p = top.length ? top[hash(F.d + ':' + F.s.club) % top.length] : null;
      if (!p) return [];
      return [{ key: String(p.id), player: String(p.id), vars: { ...playerVars(p), salaire: euros(Number(p.salary) || 0) } }];
    },
    // Décisions du directeur sportif sur les fins de contrat (prolongations-staff.cjs) : une par mail.
    ds_contrats(F, t) {
      const desk = F.s.manager?.contractDesk;
      if (!desk || desk.season !== F.s.season || !Array.isArray(desk.decisions)) return [];
      const d = F.s.clubDirections?.clubs?.[F.s.club]?.director, signature = d && typeof d.name === 'string' && d.name ? d.name + ', directeur sportif' : 'Le directeur sportif';
      const raisons = typeof nativeProlongations !== 'undefined' ? nativeProlongations.RAISONS : {};
      return desk.decisions.filter(x => x.d === t.decision && !x.final && x.etat === 'actif' && x.date && x.date <= F.d).map(x => {
        const p = F.byId.get(x.id) || null;
        return { key: x.id + ':' + desk.season + ':' + x.d, player: x.id, vars: { ...(p ? playerVars(p) : { joueur: x.name, poste: x.pos, age: x.age }), signature, raison: raisons[x.raison] || '', salaire: euros(x.salary * 52), fin: typeof libelleSaison === 'function' ? libelleSaison(x.end) : String(x.end), ancien: euros(x.oldSalary * 52) } };
      });
    },
    // Staff renouvelé par le directeur sportif (staff-renouvellement.cjs) : un courrier par série de décisions.
    ds_staff(F) {
      const desk = F.s.manager?.staffDesk;
      if (!desk || !Array.isArray(desk.lots)) return [];
      const d = F.s.clubDirections?.clubs?.[F.s.club]?.director, signature = d && typeof d.name === 'string' && d.name ? d.name + ', directeur sportif' : 'Le directeur sportif';
      const raisons = typeof nativeStaffRenouvellement !== 'undefined' ? nativeStaffRenouvellement.RAISONS : {};
      const saison = x => typeof libelleSaison === 'function' ? libelleSaison(x + 1) : String(x + 1);
      return desk.lots.filter(l => l.date && l.date <= F.d && l.date >= shift(F.d, -14)).map(l => {
        const lignes = [];
        if (l.prolonges.length) lignes.push('Prolongés : ' + l.prolonges.map(x => x.name + ' (' + x.role + ', jusqu’à la fin de la saison ' + saison(x.fin) + ')').join(', ') + '.');
        if (l.departs.length) lignes.push('Je laisse partir en fin de saison : ' + l.departs.map(x => x.name + ' (' + x.role + ' : ' + (raisons[x.raison] || '') + ')').join(', ') + '.');
        if (l.recrues.length) lignes.push('Arrivés au club : ' + l.recrues.map(x => x.name + ' (' + x.role + ')').join(', ') + '.');
        if (l.refus) lignes.push(l.refus + ' signature' + (l.refus > 1 ? 's' : '') + ' n’ont pas pu se faire, faute de moyens.');
        return { key: l.id, vars: { signature, resume: lignes.join('\n\n'), n: l.prolonges.length + l.departs.length + l.recrues.length } };
      });
    },
    contrats(F) {
      if (F.dow !== 4 || !(F.s.round >= 6)) return [];
      const list = F.players.filter(p => p.contractEnd === F.s.season).sort((a, b) => b.rating - a.rating);
      if (!list.length) return [];
      const relais = typeof dsContratsActif === 'function' && dsContratsActif() ? ' Comme convenu, ceux que tu n’auras pas réglés d’ici mars, je les trancherai moi-même et je te tiendrai au courant.' : '';
      return [{ key: F.d.slice(0, 7), vars: { relais, n: list.length, liste: list.slice(0, 5).map(p => p.name + ' (' + String(p.pos || '').toLowerCase() + ')').join(', ') + (list.length > 5 ? ' et ' + (list.length - 5) + ' autre(s)' : '') } }];
    },
    prolongation(F) {
      if (!(F.s.round >= 8) || F.dow !== 1) return [];
      const top = [...F.players].sort((a, b) => b.rating - a.rating).slice(0, 10).filter(p => p.contractEnd === F.s.season && (p.satisfaction?.score ?? 65) >= 55);
      const p = top[0]; if (!p) return [];
      return [{ key: p.id + ':' + F.s.season, player: p.id, vars: playerVars(p) }];
    },
    article(F, t) {
      const g = F.playedOn(F.yesterday); if (!g) return [];
      const r = g.result, o = F.outcome(r), band = o === 'V' ? 'victoire' : o === 'D' ? 'defaite' : 'nul';
      return [{ key: g.fixture.id, club: r.opp, vars: { adversaire: F.name(r.opp), score: r.us + '-' + r.them, titre: pick(t.variantes?.[band], g.fixture.id) } }];
    },
    rumeur(F) {
      if (F.dow !== 5 || !(F.s.round >= 4)) return [];
      const p = [...F.players].sort((a, b) => b.rating - a.rating).slice(0, 8).find(x => x.contractEnd === F.s.season);
      if (!p) return [];
      return [{ key: p.id + ':' + F.s.season, player: p.id, vars: playerVars(p) }];
    },
    critique(F) {
      const last = F.season[F.season.length - 1], n = F.streak('D');
      if (!last || n < 3 || last.date !== F.yesterday) return [];
      return [{ key: 'crit:' + (last.fixtureId || last.date), vars: { defaites: n } }];
    },
    une_derby(F) {
      if (!F.next || F.next.date !== shift(F.d, 4) || !F.derby(F.opponent(F.next))) return [];
      return [{ key: F.next.id, club: F.opponent(F.next), vars: { adversaire: F.name(F.opponent(F.next)) } }];
    },
    // La veille d'un derby (rival désigné : tension du registre ou rivalité d'origine, `isDerby`) : un seul courrier par
    // match, jamais pour un adversaire ordinaire. Une phrase de Gabi, un mot des supporters, le dernier duel et le bilan.
    // Textes tirés sans répéter ceux du courrier précédent. Journal d'avant `veilleDerby` : rien, comme avant.
    veille_derby(F, t, st) {
      if (globalThis.nativeAncienVeilleDerby === true || !F.next || F.next.date !== shift(F.d, 1)) return [];
      const opp = F.opponent(F.next);
      if (!F.derby(opp)) return [];
      const dernier = st.memo.veilleDerby || {}, mots = k => (t.variantes?.[k] || []);
      const choisir = k => { const l = mots(k); if (!l.length) return -1; let n = hash(F.d + '|' + F.next.id + '|' + k) % l.length; if (l.length > 1 && n === dernier[k]) n = (n + 1) % l.length; return n; };
      const g = choisir('gabi'), su = choisir('supporters');
      // Un enfant du pays dans la feuille du moment (enfants-pays.cjs) : Gabi parle de lui.
      let gabi = mots('gabi')[g] || '';
      const local = nativeSystems.domain('enfantsPays')?.surLaFeuille(F.s) || [], pays = mots('pays');
      if (local.length && pays.length) gabi = pays[hash(F.next.id + '|pays') % pays.length].replaceAll('{joueur}', local[hash(F.next.id + '|joueur') % local.length].name);
      let rappel = '', duel = {};
      try {
        const b = nativeSystems.domain('clubSheet').faceAFace(F.s, F.s.club, opp, F.s.history || [], 5);
        const l = b.last?.[0];
        // Faits pour l'écran (écussons, dernier score, cinq derniers duels, bilan) : lus tels quels, rien d'inventé.
        if (b.played && l) duel = { dernierPour: l.for, dernierContre: l.against, dernierDate: l.date || '', cinq: b.last.map(x => x.outcome).join(''), bilanV: b.won, bilanN: b.drawn, bilanD: b.lost };
        const plur = (n, un, plus) => n + ' ' + (n > 1 ? plus : un);
        if (!b.played || !l) rappel = 'Premier duel sous ta direction.';
        else {
          const issue = { V: 'victoire', D: 'défaite', N: 'nul' }[l.outcome] || 'rencontre';
          rappel = 'Dernier duel' + (l.date ? ', le ' + shortDate(l.date) : '') + ' : ' + issue + ' ' + l.for + '-' + l.against + '.\n'
            + 'Bilan : ' + [plur(b.won, 'victoire', 'victoires'), plur(b.drawn, 'nul', 'nuls'), plur(b.lost, 'défaite', 'défaites')].join(', ') + '.';
        }
      } catch (e) { rappel = ''; }
      return [{ key: F.next.id, club: opp, memoVeille: { gabi: g, supporters: su }, vars: { ...duel, adversaire: F.name(opp), gabi, supporters: mots('supporters')[su] || '', rappel } }];
    },
    affluence(F, t) {
      const g = F.playedOn(F.yesterday); if (!g || !g.result.home) return [];
      // Tribunes décrites d'après le public réel du match (affluence / capacité) ; sans chiffre, l'humeur des supporters.
      const cap = Number(F.club.stadiumCapacity) || 0, vu = (F.hist || []).find(r => r.fixtureId === g.fixture.id)?.affluence;
      let band;
      if (Number.isFinite(vu) && cap > 0) band = vu / cap >= 0.85 ? 'plein' : vu / cap >= 0.6 ? 'moyen' : 'faible';
      else { let h = null; try { h = nativeSystems.domain('clubStrategy').humeur(); } catch (e) { h = null; } const fans = Number.isFinite(h) ? h : 50; band = fans >= 60 ? 'plein' : fans >= 40 ? 'moyen' : 'faible'; }
      return [{ key: g.fixture.id, club: g.result.opp, vars: { adversaire: F.name(g.result.opp), capacite: euros(Number(F.club.stadiumCapacity) || 0), ambiance: pick(t.variantes?.[band], g.fixture.id) } }];
    },
    sponsor(F) {
      if (F.dow !== 4 || F.season.length < 3) return [];
      const last = F.season.slice(-5), wins = last.filter(r => F.outcome(r) === 'V').length;
      return [{ key: F.d, vars: { etat: wins * 2 >= last.length ? 'satisfait' : 'inquiet', bilan: wins + ' victoire(s) sur les ' + last.length + ' derniers matchs' } }];
    },
    president(F, t) {
      if (F.dow !== 0 || !(F.s.round >= 3)) return [];
      const c = Math.round(F.s.trust ?? 50), band = c >= 70 ? 'haute' : c >= 45 ? 'moyenne' : 'basse';
      // Le mot du président suit aussi les derniers résultats : pas de félicitations après deux défaites de suite, pas de
      // reproche sur la régularité après deux victoires.
      const fin = F.outcome ? F.season.slice(-2).map(F.outcome).join('') : '';
      const serie = fin === 'DD' && band !== 'basse' ? t.variantes?.serie_noire : fin === 'VV' && band !== 'haute' ? t.variantes?.releve : null;
      return [{ key: F.d, vars: { confiance: c, niveau: { haute: 'solide', moyenne: 'réelle mais conditionnelle', basse: 'entamée' }[band], message: [pick(serie || t.variantes?.[band], F.d), ancienCourrier() ? '' : objectifConseil(F)].filter(Boolean).join(' ') } }];
    },
    // Décision de l'A2R (a2r.cjs) : un courrier par audition, du type qui correspond au niveau décidé.
    a2r(F, t) {
      const v = typeof a2rCourrier === 'function' ? a2rCourrier(t.niveau) : null;
      return v ? [{ key: v.cle, vars: v.vars }] : [];
    },
    // Le président reprend la main après des achats (president-reprise.cjs) : un seul courrier par intervention.
    reprise_president() {
      const v = typeof repriseCourrier === 'function' ? repriseCourrier() : null;
      return v ? [{ key: v.cle, vars: v.vars }] : [];
    },
    // Vente de joueurs (vente-joueurs.cjs) : une offre reçue = un courrier ; accord exécuté ou tombé = un courrier.
    // Pendant la période des mutations, les offres sont regroupées dans le « Point mercato » ; une offre déjà annoncée
    // là n'est pas redonnée seule après la période.
    // Offre reçue pour un joueur mis sur la liste des prêts (prets-pros.cjs).
    pret_offre(F) {
      return (F.s.pretsPros?.offres || []).filter(o => o.statut === 'ouverte' && o.expire >= F.d).flatMap(o => {
        const p = F.players.find(x => x.id === o.joueur);
        return p ? [{ key: o.id, player: p.id, club: o.club, vars: { ...playerVars(p), accueil: F.name(o.club), temps: { titulaire: 'une place de titulaire', rotation: 'du temps de jeu en rotation', appoint: 'un rôle de doublure' }[o.temps] || '' } }] : [];
      });
    },
    offre_transfert(F, t, st) {
      if (typeof venteCourriers !== 'function' || mercato(F.d)?.ouverte) return [];
      return venteCourriers(F.s).filter(c => !dejaVu(st, F.s, 'o:' + c.key));
    },
    // Échos du mercato (hors période) : accords entre clubs gérés, pré-contrats et rumeurs de la semaine, en liste courte.
    echos_mercato(F, t, st) {
      const P = mercato(F.d); if (!P || P.ouverte) return [];
      const items = faitsMercato(F.s, MK.echos?.types || ['achat', 'accord', 'precontrat', 'rumeur']).filter(x => !dejaVu(st, F.s, x.id));
      if (!items.length) return [];
      const vars = { arrivee: dateLongue(shift(P.fin, 1)) };
      section(vars, 'echo', '', items, MK.echos?.lignes ?? 6);
      return [{ key: F.s.season + ':' + semaineMonde(F.s), vars, vus: items.map(x => x.id) }];
    },
    // Point mercato (période, hors première et dernière semaine) : offres reçues, accords du club, principaux accords du Monde.
    point_mercato(F, t, st) {
      const P = mercato(F.d); if (!P || !P.ouverte || F.d <= shift(P.debut, 6) || shift(F.d, 7) > P.fin) return [];
      const L = MK.point || {}, vars = mercatoVars(P, F.d), nouveau = x => !dejaVu(st, F.s, x.id);
      const offres = offresClub(F.s).filter(nouveau), accords = accordsClub(F.s).filter(nouveau);
      const monde = faitsMercato(F.s, MK.monde?.types || ['achat', 'accord']).filter(nouveau);
      if (!offres.length && !accords.length && !monde.length) return [];
      section(vars, 'offres', titre('offres', vars), offres, L.offres ?? 4);
      section(vars, 'accords', titre('accords', vars), accords, L.accords ?? 3);
      section(vars, 'monde', titre('monde', vars), parMontant(monde).slice(0, L.monde ?? 3), L.monde ?? 3);
      return [{ key: F.s.season + ':' + semaineMonde(F.s), vars, vus: [...offres, ...accords, ...monde].map(x => x.id) }];
    },
    // Ouverture (première semaine de la période), une fois par saison : accords déjà conclus, offres nouvelles.
    mercato_ouverture(F, t, st) {
      const P = mercato(F.d); if (!P || !P.ouverte || F.d > shift(P.debut, 6)) return [];
      const vars = mercatoVars(P, F.d), offres = offresClub(F.s).filter(x => !dejaVu(st, F.s, x.id)), accords = accordsClub(F.s);
      section(vars, 'accords', titre('accords_conclus', vars), accords, MK.point?.accords ?? 3);
      section(vars, 'offres', titre('offres', vars), offres, MK.point?.offres ?? 4);
      vars.rien = offres.length || accords.length ? '' : titre('rien', vars);
      return [{ key: P.fin.slice(0, 4), vars, vus: [...offres, ...accords].map(x => x.id) }];
    },
    // Dernière semaine (date + 7 jours après la fin de période), une fois par saison : offres en attente, plus gros accords.
    mercato_derniere(F, t, st) {
      const P = mercato(F.d); if (!P || !P.ouverte || shift(F.d, 7) <= P.fin) return [];
      const vars = mercatoVars(P, F.d), offres = offresClub(F.s), accords = accordsClub(F.s).filter(x => !dejaVu(st, F.s, x.id));
      const monde = faitsMercato(F.s, MK.monde?.types || ['achat', 'accord']);
      section(vars, 'offres', titre('offres_attente', vars), offres, MK.point?.offres ?? 4);
      section(vars, 'accords', titre('accords', vars), accords, MK.point?.accords ?? 3);
      section(vars, 'monde', titre('monde_saison', vars), parMontant(monde).slice(0, MK.point?.monde ?? 3), MK.point?.monde ?? 3);
      return [{ key: P.fin.slice(0, 4), vars, vus: [...offres, ...accords, ...monde].map(x => x.id) }];
    },
    // Dernier jour des transferts (dernier-jour-mutations.cjs, carrières créées avec son marqueur) : le jour même, une fois.
    transferts_dernier_jour(F) { return typeof djCourriers === 'function' ? djCourriers(F.s, F.d) : []; },
    // Affaires de transfert (affaires-transferts.cjs) : « [joueur] a signé » ; ouvre l'écran de l'affaire (affaireId).
    affaire_signature(F) { return typeof affairesTransfertsCourriers === 'function' ? affairesTransfertsCourriers(F.s) : []; },
    affaire_signature_libre(F) { return typeof affairesTransfertsCourriersLibres === 'function' ? affairesTransfertsCourriersLibres(F.s) : []; },
    // Affaire perdue : un club rival a pris le joueur (sans montant du rival).
    affaire_perdue(F) { return typeof affairesTransfertsCourriersPerdus === 'function' ? affairesTransfertsCourriersPerdus(F.s) : []; },
    vente_executee(F) { return typeof venteCourriersAccords === 'function' ? venteCourriersAccords(F.s, 'executee', F.d) : []; },
    vente_annulee(F) { return typeof venteCourriersAccords === 'function' ? venteCourriersAccords(F.s, 'annulee', F.d) : []; },
    // Pré-contrats (calendrier-mutations.cjs) : un autre club approche un joueur en fin de contrat, puis il signe ailleurs.
    precontrat_approche(F) { return typeof calCourriers === 'function' ? calCourriers(F.s, 'approche') : []; },
    precontrat_signe(F) { return typeof calCourriers === 'function' ? calCourriers(F.s, 'signe') : []; },
    // Investissements des excédents (club-investments.cjs) : une fois par saison, tant que le manager n'a pas orienté.
    // Bilan de fin de championnat : remis par bilanChampionnat (hors quotas), jamais par la tournée du jour.
    bilan_championnat() { return []; },
    // Point de crise : écrit hors quotas par pointCrise (réception du jour), jamais par la boucle des déclencheurs.
    point_crise() { return []; },
    // Récit d'une défaite : écrit par recitDefaite (réception du jour), jamais par la boucle des déclencheurs.
    defaite_recit() { return []; },
    investissements(F) {
      const v = typeof investCourrier === 'function' ? investCourrier() : null;
      return v ? [{ key: 'investissements:' + F.s.season, vars: v }] : [];
    },
    // L'argent du propriétaire (club-owner.cjs) : prêt de l'actionnaire, changement de propriétaire du club joué.
    pret_actionnaire(F) {
      const v = typeof pretCourrier === 'function' ? pretCourrier() : null;
      return v ? [{ key: 'pret:' + F.s.season, vars: v }] : [];
    },
    proprietaire_arrivee(F) {
      const v = typeof proprietaireCourrier === 'function' ? proprietaireCourrier() : null;
      return v && v.arrivee === 'oui' ? [{ key: 'arrivee:' + F.s.season, vars: v }] : [];
    },
    // Bilan du quota de joueurs formés localement (jiff.cjs) : courrier de la ligue au début de la saison suivante, quand la
    // saison finie a coûté des points (JIFF), une amende (EQP) ou rapporté la prime du fonds JIFF. Rien si le quota est tenu.
    // Droit au joker médical ouvert (joker-medical.cjs) : une lettre par absence.
    joker_medical(F) {
      const d = typeof nativeSystems !== 'undefined' ? nativeSystems.domain('jokerMedical') : null;
      return (d?.ouvertures(F.s) || []).map(o => ({ key: o.playerId + ':' + F.s.season + ':' + o.debut, player: o.playerId,
        vars: { joueur: o.name, poste: o.pos, retour: shortDate(o.retour), limite: shortDate(o.limite) } }));
    },
    quota_retrait(F) { return quotaLigue(F, r => r.deduction > 0); },
    quota_amende(F) { return quotaLigue(F, r => r.fine > 0); },
    quota_prime(F) { return quotaLigue(F, r => r.bonus > 0 && !(r.deduction > 0)); },
    proprietaire_depart(F) {
      const v = typeof proprietaireCourrier === 'function' ? proprietaireCourrier() : null;
      return v && v.arrivee === 'non' ? [{ key: 'depart:' + F.s.season, vars: v }] : [];
    },
    supporters_derby(F, t) {
      const g = F.playedOn(F.yesterday); if (!g || !F.derby(g.result.opp)) return [];
      const o = F.outcome(g.result), band = o === 'V' ? 'victoire' : o === 'D' ? 'defaite' : 'nul';
      return [{ key: g.fixture.id, club: g.result.opp, vars: { adversaire: F.name(g.result.opp), reaction: pick(t.variantes?.[band], g.fixture.id) } }];
    },
    // La veille du match (comme la météo) : l'arbitre réellement désigné (match-pilotage.js, même fixtureId et même
    // competitionId que le direct : `worldContext.id` / `worldContext.competitionId`), sinon le profil d'ambiance.
    arbitre(F) {
      if (!F.next || F.next.date !== shift(F.d, 1)) return [];
      const adversaire = F.name(F.opponent(F.next));
      const a = typeof arbitreDuMatch === 'function' ? arbitreDuMatch(F.next.id, F.next.competitionId) : null;
      if (!a) return [{ key: F.next.id, club: F.opponent(F.next), vars: { adversaire, arbitre: 'l’arbitre désigné', tendances: 'non communiquées', resume: 'Profil : ' + pick(D.profilsArbitre, F.next.id) + '.', conseil: 'À intégrer dans tes consignes.', profil: pick(D.profilsArbitre, F.next.id) } }];
      const mots = {
        rucks: ['très pointilleux sur les rucks', 'plutôt strict sur les rucks', 'sans manie sur les rucks', 'plutôt tolérant sur les rucks', 'laisse vivre les rucks'],
        melee: ['très pointilleux en mêlée', 'plutôt strict en mêlée', 'sans manie en mêlée', 'plutôt tolérant en mêlée', 'laisse vivre la mêlée'],
        horsJeu: ['très pointilleux sur le hors-jeu', 'plutôt strict sur le hors-jeu', 'sans manie sur le hors-jeu', 'plutôt tolérant sur le hors-jeu', 'laisse vivre le hors-jeu'],
        cartons: ['sort vite les cartons', 'plutôt prompt à sortir les cartons', 'carton à dose normale', 'plutôt patient avant le carton', 'très patient avant le carton']
      };
      const accord = t => a.f ? t.replace(/pointilleux/g, 'pointilleuse').replace(/tolérant/g, 'tolérante').replace(/prompt/g, 'prompte') : t;
      const mot = k => accord(mots[k][5 - Math.min(5, Math.max(1, Math.round(Number(a[k]) || 3)))]) + ' (' + (Math.round(Number(a[k]) || 3)) + '/5)';
      const tendances = ['rucks', 'melee', 'horsJeu', 'cartons'].map(mot).join(' ; ');
      const sev = [['rucks', 'ne conteste pas chaque ruck'], ['melee', 'soigne la première poussée en mêlée'], ['horsJeu', 'garde la ligne défensive bien alignée'], ['cartons', 'évite les fautes gratuites']].filter(([k]) => a[k] >= 4);
      const conseil = sev.length ? 'À intégrer dans les consignes : ' + sev.map(x => x[1]).join(', ') + '.' : 'Rien de marquant : joue ton match, les consignes en direct feront le reste.';
      return [{ key: F.next.id, club: F.opponent(F.next), vars: { adversaire, arbitre: a.nom + ' (' + a.pays + ')', tendances, resume: a.resume, conseil, profil: a.resume } }];
    },
    // Veille du match (avec la météo, dont il dépend) : plan de jeu probable de l'adversaire lu par notre staff
    // (avant-match.cjs planAdverse : même calcul que le choix de l'IA au coup d'envoi, lecture faillible).
    plan_adverse(F) {
      const f = F.next;
      if (!f || (f.date !== F.d && f.date !== shift(F.d, 1)) || F.s.worldMode?.day === undefined || typeof CDWorldCareer === 'undefined' || typeof CDWorldCareer.meteoPrevue !== 'function') return [];
      const kept = F.s.worldMode.meteo, m = kept && kept.fixtureId === f.id ? kept : CDWorldCareer.meteoPrevue(F.s, f);
      let plan = null;
      try { plan = nativeSystems.domain('avantMatch').planAdverse(F.s, f, m.weather); } catch (e) { plan = null; }
      if (!plan) return [];
      const l = plan.lecteur || {}, lecteur = l.nom ? l.nom + ', notre ' + l.role + ',' : 'le staff';
      const confiance = { sure: 'La lecture est nette.', probable: 'C’est le scénario le plus probable.', incertaine: 'La lecture reste incertaine : ne mets pas tout sur cette carte.' }[plan.confiance] || '';
      const bas = plan.titre.charAt(0).toLowerCase() + plan.titre.slice(1);
      return [{ key: f.id, club: F.opponent(f), vars: { adversaire: F.name(F.opponent(f)), quand: f.date === F.d ? 'aujourd’hui' : 'demain', lecteur, titre_bas: bas, raison: plan.raison, confiance, conseil: plan.conseil, style: plan.style } }];
    },
    rivaux(F) {
      const g = F.playedOn(shift(F.d, -2)); if (!g || g.fixture.competitionId !== F.lid) return [];
      const rows = F.rows(), i = rows.findIndex(r => r.clubId === F.s.club);
      if (i < 0) return [];
      const near = rows.slice(Math.max(0, i - 2), i + 3).filter(r => r.clubId !== F.s.club).map(r => r.clubId);
      const lines = near.map(id => { const r = [...F.hist].reverse().find(x => x.pair.includes(id) && x.date && x.date >= shift(F.d, -4)); if (!r) return null; const k = r.pair.indexOf(id); return F.name(id) + ' ' + r.score[k] + '-' + r.score[1 - k] + ' contre ' + F.name(r.pair[1 - k]); }).filter(Boolean);
      if (!lines.length) return [];
      return [{ key: g.fixture.id, vars: { liste: lines.join(' ; '), rang: ordinal(i + 1) + ' sur ' + rows.length } }];
    },
    tirage(F, t, st) {
      const seen = new Set(st.memo.pools || []), out = [];
      for (const [id, cup] of Object.entries(F.s.worldMode.europe || {})) {
        const pool = (cup.pools || []).find(p => Array.isArray(p) && p.includes(F.s.club));
        if (!pool || seen.has(id + ':' + F.s.season)) continue;
        out.push({ key: id + ':' + F.s.season, vars: { competition: nativeClubMailCoupes[id] || id, liste: pool.filter(c => c !== F.s.club).map(F.name).join(', ') } });
      }
      return out.slice(0, 1);
    },
    tele(F, t, st) {
      const seen = new Set(st.memo.calendar || []);
      const m = (F.s.calendarMail?.messages || []).find(x => x.status === 'pending' && !seen.has(x.id));
      return m ? [{ key: m.id, vars: { adversaire: String(m.opponent || ''), date: shortDate(m.toDate) } }] : [];
    },
    discipline(F, t, st) {
      const sx = t.seuils || {}, cards = F.season.reduce((a, r) => a + (Number(r.stats?.yellows) || 0), 0), step = sx.cartons || 6;
      const level = Math.floor(cards / step);
      if (level <= (st.memo.cartons || 0)) return [];
      return [{ key: F.s.season + ':' + level, vars: { cartons: cards, amende: euros(sx.amende || 5000), frais: euros(sx.frais || 1500) } }];
    },
    pepite(F, t) {
      if (!(F.s.round >= 4)) return [];
      const sx = t.seuils || {}, academy = F.s.development?.academy || [];
      const p = academy.filter(x => (x.age || 0) >= (sx.age ?? 18) && (Number(x.dev?.potential) || 0) >= (sx.potentiel ?? 68) && x.rating >= (sx.note ?? 58) && !(x.injury > 0))
        .sort((a, b) => (b.dev?.potential || 0) - (a.dev?.potential || 0) || String(a.id).localeCompare(String(b.id)))[0];
      if (!p) return [];
      return [{ key: p.id + ':' + F.s.season, player: p.id, vars: { ...playerVars(p), note: p.rating, potentiel: Number(p.dev?.potential) || 0 } }];
    },
    // Jeune du centre convoité et sans protection (academy.cjs convoites, carrières à vrais choix) : prévenu au printemps, à temps
    // pour le fidéliser. Une fois par jeune et par saison, le plus décidé d'abord ; seul un jeune annoncé peut partir.
    jeune_convoite(F, t) {
      if (typeof CDNativeAcademy === 'undefined' || typeof CDNativeAcademy.convoites !== 'function' || semaineMonde(F.s) < (t.seuils?.semaine ?? 28)) return [];
      return CDNativeAcademy.convoites(F.s).filter(x => x.tir < x.chance + (t.seuils?.marge ?? 10)).slice(0, t.seuils?.candidats ?? 4)
        .map(x => ({ key: x.p.id + ':' + F.s.season, player: x.p.id, club: x.clubs[0].club, vars: { ...playerVars(x.p), rival: F.s.clubs[x.clubs[0].club]?.name || '' } }));
    },
    rapport_centre(F) {
      if (F.dow !== 4) return [];
      const academy = F.s.development?.academy || [];
      if (!academy.length) return [];
      const best = [...academy].sort((a, b) => (b.dev?.potential || 0) - (a.dev?.potential || 0) || String(a.id).localeCompare(String(b.id))).slice(0, 3);
      return [{ key: F.d.slice(0, 7), vars: { n: academy.length, note: Math.round(F.mean(academy.map(p => p.rating))), liste: best.map(p => p.name + ' (' + String(p.pos || '').toLowerCase() + ', ' + p.age + ' ans)').join(', ') } }];
    },
    selection_jeune(F, t, st) {
      const played = F.s.youthNational?.played?.[String(F.s.season)];
      if (!played || !Object.keys(played).length || (st.memo.youth || 0) === F.s.season) return [];
      return [{ key: 'jeunes:' + F.s.season, vars: { competition: 'compétitions internationales de jeunes' } }];
    },
    anniversaire(F) {
      const md = F.d.slice(5);
      const p = F.players.filter(x => { const day = hash(String(x.id)) % 365; return new Date(Date.UTC(2001, 0, 1 + day)).toISOString().slice(5, 10) === md; }).sort((a, b) => String(a.id).localeCompare(String(b.id)))[0];
      return p ? [{ key: p.id + ':' + F.s.season, player: p.id, vars: playerVars(p) }] : [];
    },
    // « Il y a un an » : un fait réel de la mémoire du club (mémoire des saisons et des joueurs), daté de la saison précédente à
    // quelques semaines près de la semaine actuelle. Un seul candidat, jamais deux fois le même (mémoire permanente
    // st.memo.souvenirs) ; le rythme (une fois par mois au plus) vient de l'intervalle du type. Rien d'inventé : aucun fait
    // en mémoire, aucun courrier. Journal d'avant la marque souvenirAnnee : rien.
    souvenir(F, t, st) {
      if (globalThis.nativeAncienSouvenir === true) return [];
      const s = F.s, an = s.season - 1, w = semaineMonde(s), fenetre = t.fenetre ?? 2, vus = new Set(st.memo.souvenirs || []);
      if (!(an >= 1)) return [];
      const proche = semaine => Number.isSafeInteger(semaine) && Math.abs(semaine - w) <= fenetre;
      const releve = nativeSystems.domain('memoireJoueurs')?.project();
      const fiche = id => releve?.fiches?.find(f => f[0] === id) || null;
      const present = id => F.byId.has(id) || (s.development?.academy || []).some(p => String(p.id) === id);
      const lien = id => present(id) ? 'parcours' : 'histoire';
      const out = [];
      const ligne = (Array.isArray(s.memoireClub?.saisons) ? s.memoireClub.saisons : []).find(l => l.saison === an && l.club === s.club);
      const g = ligne?.largeVictoire;
      if (g && proche(g.semaine) && F.name(g.adversaire)) out.push({ prio: 5, key: 'v:' + an, vars: { genre: 'victoire', lien: 'histoire', adversaire: F.name(g.adversaire), score: g.pour + '-' + g.contre, adv: g.adversaire, pour: g.pour, contre: g.contre, saison: an, semaine: g.semaine } });
      for (const e of releve?.debuts || []) {
        const [id, moment, saison, semaine, minute, pour, contre, adv] = e, f = fiche(id);
        if (saison !== an || !proche(semaine) || !f || !MOMENTS_SOUVENIR[moment]) continue;
        const detail = [moment === 3 && minute !== null ? minute + 'e minute' : null, pour + '-' + contre, F.name(adv) ? 'face à ' + F.name(adv) : null].filter(Boolean).join(' · ');
        out.push({ prio: [0, 1, 4, 6][moment], key: 'd:' + id + ':' + moment, player: id, vars: { genre: 'debut', lien: lien(id), joueur: f[1], moment: MOMENTS_SOUVENIR[moment], detail, moment_id: moment, minute: minute ?? -1, pour, contre, adv, adversaire: F.name(adv) || '', niveau: e[8] ?? -1, saison: an, semaine } });
      }
      const minutes = new Map();
      for (const [saison, , liste] of releve?.saisons || []) if (saison === an) for (const [id, m] of liste) minutes.set(id, m);
      for (const [saison, sens, id, semaine, , , motif] of releve?.mouvements || []) {
        const f = fiche(id);
        if (saison !== an || !proche(semaine) || !f) continue;
        if (sens === 1 && motif === 'transfert' && F.byId.has(id)) out.push({ prio: 2, key: 'a:' + id, player: id, vars: { genre: 'arrivee', lien: 'parcours', joueur: f[1], saison: an, semaine } });
        else if (sens === -1 && MOTIFS_DEPART[motif] && !F.byId.has(id) && (minutes.get(id) || 0) >= (t.minutesCadre ?? 600))
          out.push({ prio: 3, key: 'p:' + id, player: id, vars: { genre: 'depart', lien: 'histoire', joueur: f[1], motif: MOTIFS_DEPART[motif], saison: an, semaine } });
      }
      const premier = out.filter(c => !vus.has(c.key) && !st.sent['souvenir:' + c.key]).sort((a, b) => b.prio - a.prio || (a.key < b.key ? -1 : 1))[0];
      return premier ? [{ key: premier.key, ...(premier.player ? { player: premier.player } : {}), vars: premier.vars }] : [];
    },
    jalon(F, t, st) {
      const apps = st.memo.apps || {}, marks = [10, 20, 30];
      for (const p of F.players) {
        const now = Number(p.dev?.appearances) || 0, before = apps[p.id] ?? now;
        const m = marks.find(x => before < x && now >= x);
        if (m) return [{ key: p.id + ':' + F.s.season + ':' + m, player: p.id, vars: { ...playerVars(p), n: m } }];
      }
      return [];
    },
    // Cap de carrière d'un joueur de l'effectif (50e, 100e, 150e… match en carrière, tous clubs confondus) : matchs des
    // saisons closes (historique de développement) + saison en cours. La mémoire garde le total vu la veille ; un joueur
    // arrivé en cours de route ou une première réception n'écrit rien.
    jalon_carriere(F, t, st) {
      const seen = st.memo.careerApps || {}, marks = t.seuils?.caps || [50, 100, 150, 200, 250, 300], out = [];
      for (const p of F.players) {
        const now = careerTotal(p, seen), before = seen[p.id] ?? now;
        const m = marks.slice().reverse().find(x => before < x && now >= x);
        if (m) out.push({ key: p.id + ':' + m, player: p.id, vars: { ...playerVars(p), n: m, carriere: now } });
      }
      return out;
    },
    serie(F) {
      const last = F.season[F.season.length - 1], n = F.streak('V');
      if (!last || last.date !== F.yesterday || ![4, 6, 8, 10].includes(n)) return [];
      return [{ key: F.s.season + ':' + n, vars: { n } }];
    },
    // Bulletin météo de la veille (world-career.cjs, météo fixée la veille et reprise au coup d'envoi) : une fois par
    // match, le jour où l'annonce tombe (la veille ; le jour même si la carrière n'est arrivée qu'alors).
    meteo(F) {
      const m = annonceMeteo(F);
      if (!m) return [];
      const camp = id => F.name(id) || 'l’adversaire';
      const nous = F.next.homeId === F.s.club ? 0 : 1, pair = [F.next.homeId, F.next.awayId];
      const ciel = String(m.libelle || '').trim();
      const vent = m.ventDos ? ' Le vent soufflera dans le dos de ' + camp(pair[m.ventDos[0]]) + ' en première période' + (m.ventDos[0] === nous ? ' : à nous d’en profiter avant la pause.' : ', puis dans le nôtre après la pause.') : '';
      return [{ key: F.next.id, club: F.opponent(F.next), vars: { adversaire: F.name(F.opponent(F.next)), quand: F.next.date === F.d ? 'aujourd’hui' : 'demain', ciel: ciel.charAt(0).toUpperCase() + ciel.slice(1), ciel_bas: ciel, vent, conseil: m.conseil || '' } }];
    },
    // Doublon (doublons.cjs) : le prochain match de championnat du club tombe dans une fenêtre internationale. Un seul
    // courrier par rencontre, une semaine avant au plus (dès que les convocations sont connues), jamais le jour même.
    doublon(F, t) {
      const f = F.next;
      if (!f || f.phase !== 'league' || f.competitionId !== F.lid || F.d < shift(f.date, -7) || F.d >= f.date || typeof nativeSystems === 'undefined') return [];
      // Écran de la semaine de doublon (marque `semaineDoublon`) : un seul titulaire absent suffit à écrire au manager.
      const seuils = typeof nativeSemaineDoublon !== 'undefined' && nativeSemaineDoublon === true ? { absents: 1, titulaires: 1 } : t.seuils || {};
      const v = nativeSystems.domain('doublons').impact(F.s, f, seuils);
      return v ? [{ key: f.id, vars: v }] : [];
    },
    // Protocole des Bleus (liste de 33) : un courrier de la cellule FFR-LNR par match, pour le joueur le mieux noté qui doit souffler.
    cellule(F) {
      const f = F.next;
      if (!f || typeof nativeSystems === 'undefined' || F.d >= f.date || F.d < shift(f.date, -5) || F.d < monday(f.date)) return [];
      const v = nativeSystems.domain('doublons').aMenager(F.s, f);
      if (!v) return [];
      return [{ key: f.id, player: v.player.id, vars: { ...playerVars(v.player), matchs: v.matchs, repos: v.repos, adversaire: v.opponent, jour: v.jour, rencontre: f.id } }];
    },
    // Médecin du club : commotion confirmée (protocole World Rugby, club-support.cjs), une fois par commotion, dans les
    // jours qui suivent le match. `seuils.exception` : courrier où l'exception à 7 jours peut être demandée.
    commotion(F, t) {
      const c = commotionApi(); if (!c) return [];
      const wanted = !!t.seuils?.exception;
      return F.players.filter(p => { const prot = c.protocol(p); return prot && prot.date < F.d && F.d <= shift(prot.date, 6) && F.d < prot.retour && (prot.exception === 'possible') === wanted; })
        .sort((a, b) => String(a.id).localeCompare(String(b.id))).slice(0, 2).map(p => {
          const prot = c.protocol(p), n = p.commotion.n;
          const antecedents = prot.antecedent ? 'Il a des antécédents (' + n + ' commotion' + (n > 1 ? 's' : '') + ' en carrière, dont une récente) : 12 jours au minimum, sans exception possible.' : n > 1 ? 'C’est sa ' + n + 'e commotion en carrière.' : 'C’est sa première commotion.';
          return { key: p.id + ':' + prot.date, player: p.id, vars: { ...playerVars(p), match: shortDate(prot.date), retour: shortDate(prot.retour), jours: daysBetweenIso(prot.date, prot.retour), motif: c.MOTIFS[prot.critere], antecedents, septieme: shortDate(c.shiftDate(prot.date, c.RULES.exception)) } };
        });
    },
    pelouse(F) {
      if (!F.next || F.next.date !== shift(F.d, 1) || F.next.homeId !== F.s.club) return [];
      // Pelouse cohérente avec la météo annoncée : pluie (glissante), forte pluie (lourde), sinon la saison.
      const mt = annonceMeteo(F), month = Number(F.d.slice(5, 7)), season = month >= 6 && month <= 8 ? 'ete' : month >= 9 && month <= 11 ? 'automne' : month === 12 || month <= 2 ? 'hiver' : 'printemps';
      const band = mt && mt.pluie === 2 ? 'deluge' : mt && mt.pluie ? 'pluie' : mt && mt.chaleur ? 'ete' : season;
      return [{ key: F.next.id, club: F.opponent(F.next), vars: { adversaire: F.name(F.opponent(F.next)), pelouse: pick(D.pelouses?.[band], F.next.id) } }];
    },
  };
  function promiseOutcome(F, status) {
    for (const p of F.players) {
      const h = (p.satisfaction?.history || []).filter(x => x.status === status && x.season === F.s.season && x.round >= F.s.round - 1).pop();
      if (h) return [{ key: p.id + ':' + h.season + ':' + h.round, player: p.id, vars: playerVars(p) }];
    }
    return [];
  }

  // ------------------------------------------------------------------ réception (la boîte seule est écrite)
  function remember(s, st, F) {
    const m = st.memo;
    m.injured = F.players.filter(p => p.injury > 0).map(p => p.id).slice(0, 80);
    const before = new Set(m.squad || []), first = !(m.squad || []).length;
    const arrivals = {};
    for (const p of F.players) {
      if (m.arrivals?.[p.id]) arrivals[p.id] = m.arrivals[p.id];
      else if (!first && !before.has(p.id)) arrivals[p.id] = F.d;
    }
    for (const [id, d] of Object.entries(arrivals)) if (d < shift(F.d, -40)) delete arrivals[id];
    m.arrivals = arrivals;
    m.squad = F.players.map(p => p.id).slice(0, 120);
    m.apps = Object.fromEntries(F.players.map(p => [p.id, Number(p.dev?.appearances) || 0]));
    // Un cap franchi mais pas encore écrit (plafond du jour ou de la semaine atteint) reste « à venir » : la mémoire n'avance pas.
    const caps = TYPES.jalon_carriere?.seuils?.caps || [50, 100, 150, 200, 250, 300], seenApps = m.careerApps || {};
    m.careerApps = Object.fromEntries(F.players.map(p => {
      const now = careerTotal(p, seenApps), before = seenApps[p.id] ?? now;
      const pendant = caps.some(x => before < x && now >= x && !st.sent['jalon_carriere:' + p.id + ':' + x]);
      return [p.id, pendant ? before : now];
    }));
    m.missions = [...(s.manager?.missions || []), ...(s.rechercheFM?.recherches || [])].filter(x => x.status === 'done').map(x => String(x.id)).slice(-30);
    m.pools = Object.entries(s.worldMode.europe || {}).filter(([, c]) => (c.pools || []).some(p => Array.isArray(p) && p.includes(s.club))).map(([id]) => id + ':' + s.season);
    m.calendar = (s.calendarMail?.messages || []).map(x => x.id).slice(-40);
    const t = TYPES.discipline?.seuils?.cartons || 6, cards = F.season.reduce((a, r) => a + (Number(r.stats?.yellows) || 0), 0);
    m.cartons = Math.max(m.cartons || 0, Math.floor(cards / t));
    if (s.youthNational?.played?.[String(s.season)] && Object.keys(s.youthNational.played[String(s.season)]).length) m.youth = s.season;
  }

  // Météo annoncée du prochain match (format du modèle natif : libellé, conseil, ventDos, pluie…), ou null. Celle
  // gardée dans la carrière, sinon la même prévision recalculée (la réception peut précéder l'enregistrement).
  function annonceMeteo(F) {
    const f = F.next;
    if (!f || (f.date !== F.d && f.date !== shift(F.d, 1)) || typeof CDWorldCareer === 'undefined' || typeof CDWorldCareer.meteoPrevue !== 'function' || F.s.worldMode?.day === undefined || typeof meteoLibelle !== 'function') return null;
    const kept = F.s.worldMode.meteo, m = kept && kept.fixtureId === f.id ? kept : CDWorldCareer.meteoPrevue(F.s, f);
    const l = { pair: [f.homeId, f.awayId], weather: m.weather, weatherVersion: 1, windVersion: typeof WIND_DIRECTION_RULES !== 'undefined' && WIND_DIRECTION_RULES ? 1 : undefined, meteo: { pluie: m.pluie, vent: m.vent, chaleur: m.chaleur, terrain: m.terrain, sens: m.sens } };
    return { libelle: meteoLibelle(l), conseil: meteoConseilBase(l, l.meteo), ventDos: ventSensActif(l) ? [m.sens, 1 - m.sens] : null, pluie: m.pluie, chaleur: m.chaleur };
  }
  const expire = (m, d) => m.status === 'nouveau' && d > shift(m.date, C.delaiReponse ?? 7);
  function debitDiscipline(s, clubId, amount) {
    const title = 'Commission de discipline · amende';
    if (clubId === s.club) {
      ledgerEntry(title, -amount);
      return;
    }
    // Au changement de club, la mobilité a déjà archivé le journal du club quitté.
    s.clubs[clubId].cash -= amount;
    const archive = s.managerMobility.archives.find(x => x.clubId === clubId);
    if (archive) {
      archive.ledger.unshift({ title, amount: -amount });
      archive.ledger.length = Math.min(archive.ledger.length, 100);
    }
  }

  function settleDiscipline(s, d) {
    const st = s.clubMail;
    if (!st) return;
    const sx = TYPES.discipline?.seuils || {};
    const mutation = s.managerMobility?.history?.at(-1);
    // Changement de club en cours de saison (renvoi-manager.cjs) : quitterClub a déjà tout réglé pour l'ancien club.
    const clubId = !mutation?.renvoi && mutation?.arrivalSeason === s.season && mutation.departureSeason === st.memo.season ? mutation.fromClub : s.club;
    for (const m of st.mails) {
      if (m.type === 'discipline' && expire(m, d)) debitDiscipline(s, clubId, sx.amende || 5000);
    }
    jugerAppels(s, clubId, d);
  }
  // Appels arrivés à leur date (d : null, tous) : verdict écrit, amende alourdie à la charge du club fautif.
  function jugerAppels(s, clubId, d) {
    const st = s.clubMail, sx = TYPES.discipline?.seuils || {};
    for (const su of st.suites) {
      // Une suite déjà rédigée attend seulement sa remise, y compris dans les sauvegardes antérieures.
      if (su.type !== 'verdict_appel' || d !== null && su.date > d || su.vars.verdict) continue;
      const favorable = hash(su.key + ':' + clubId + ':appel') % 2 === 0;
      const montant = sx.alourdie || 7500;
      if (!favorable) debitDiscipline(s, clubId, montant);
      su.vars.verdict = favorable ? 'Appel gagné : l’amende est annulée.' : 'Appel rejeté : l’amende est portée à ' + euros(montant) + ' €.';
      const m = st.mails.find(x => x.id === su.key);
      if (m) m.verdict = su.vars.verdict;
    }
  }

  // Prise de poste dans un autre club (chasse du 12/12/2026) : les demandes encore « à répondre » concernent l'ancien
  // club (ses joueurs, sa direction). Elles sont classées sans réponse, comme à leur échéance : aucun effet de réponse,
  // l'amende d'une convocation de discipline restée sans suite revient à l'ancien club. Les suites prévues pour l'ancien
  // club tombent (sauf le verdict d'un appel déjà formé, déjà porté à l'ancien club). Le courrier reste consultable.
  // Journal d'avant la marque `courrierMutation` (worker.cjs, nativeAncienCourrierMutation) : boîte inchangée.
  function quitterClub(s, ancien, renvoi = s?.managerMobility?.history?.at(-1)?.renvoi === true) {
    const st = s?.clubMail;
    // La marque `courrierMutation` n'est écrite qu'au passage de saison : un renvoi (renvoi-manager.cjs) classe toujours.
    if (!obj(st) || !Array.isArray(st.mails) || globalThis.nativeAncienCourrierMutation === true && !renvoi) return 0;
    const sx = TYPES.discipline?.seuils || {};
    let n = 0;
    for (const m of st.mails) {
      if (m.status !== 'nouveau') continue;
      if (m.type === 'discipline' && s.clubs?.[ancien]) debitDiscipline(s, ancien, sx.amende || 5000);
      m.status = 'classe';
      n++;
    }
    if (Array.isArray(st.suites)) st.suites = st.suites.filter(su => su.type === 'verdict_appel');
    // Effectif du nouveau club : point de départ de la mémoire, pas des recrues.
    if (renvoi) { if (s.clubs?.[ancien]) jugerAppels(s, ancien, null); st.memo.squad = []; st.memo.arrivals = {}; }
    return n;
  }

  // Courrier à décision : il propose des réponses au manager (plan adverse, discipline…), lui demande d'agir (joker médical) ou annonce
  // une offre à régler sur son écran avant une date (drapeau `aRegler` du type).
  const aDecision = t => (t.reponses || []).length > 0 || t.nature === 'action' || t.aRegler === true;
  function receive(s, d) {
    typeInjuries(s, d);
    const st = ensure(s), F = facts(s, d);
    // Première réception (nouvelle carrière, ancienne sauvegarde) : mémoire seule, aucun mail.
    const first = st.last === null;
    // Une signature ne peut être annoncée qu'une fois tant que son dossier est conservé.
    // Journée d'un journal écrit avant le lot : comme l'ancien moteur, seule la trace d'envoi compte.
    const signatures = new Map(globalThis.nativeRejeuAncienneCloture ? [] : Object.values(s.affairesTransferts?.affaires || {})
      .filter(a => a.sens === 'achat' && a.statut === 'conclu')
      .map(a => ['affaire_signature' + (a.libre === true ? '_libre' : '') + ':sig:' + a.id, a.conclu]));
    const annoncees = new Set((st.memo.signatures || []).filter(key => signatures.has(key)));
    // Ancienne boîte : au dernier jour traité, la lettre et sa clé pouvaient déjà avoir été purgées.
    const purgeAncienne = st.memo.signatures === undefined && st.last ? shift(st.last, -(C.memoire ?? 150)) : null;
    for (const [key, conclu] of signatures) {
      if (st.sent[key] || (purgeAncienne && conclu < purgeAncienne)) annoncees.add(key);
    }
    for (const m of st.mails) {
      if (expire(m, d)) m.status = 'classe';
      if (!m.affaire) continue;
      const key = m.type + ':sig:' + m.affaire;
      // Une ancienne boîte peut encore contenir la lettre dont la trace a déjà été élaguée.
      if (signatures.has(key)) annoncees.add(key);
    }
    const candidates = [];
    if (!first) {
      const context = clubVars(F);
      for (const su of st.suites) {
        if (su.date <= d && (su.type !== 'verdict_appel' || su.vars.verdict)) candidates.push({ type: su.type, key: su.key, vars: { ...su.vars, ...context }, player: su.player, suite: su });
      }
      st.suites = st.suites.filter(su => su.date > d || su.type === 'verdict_appel');
      for (const [type, t] of Object.entries(TYPES)) {
        const trigger = T[t.declencheur];
        if (!trigger || t.declencheur === 'suite') continue;
        let list = [];
        try { list = trigger(F, t, st) || []; } catch (e) { list = []; }
        for (const c of list) candidates.push({ type, ...c, vars: { ...context, ...(c.vars || {}) } });
      }
    }
    // Décisions du directeur sportif (prolongations, départs) : en alternance, à priorité égale, pour que le quota
    // hebdomadaire des contrats ne soit pas pris tout entier par un seul type (18/11/2026).
    const rang = {}, alterne = c => TYPES[c.type]?.declencheur === 'ds_contrats';
    for (const c of candidates) if (alterne(c)) c.rang = rang[c.type] = (rang[c.type] ?? -1) + 1;
    // Point de crise (marqueur pointCrise) : hors quotas, il prend la place du débrief de ce match.
    let recit = false;
    if (!first && !criseAncienne()) { const k = pointCrise(s, st, F, d); if (k) st.sent['bilan_match:' + k] = d; if (!defaiteAncienne()) recit = recitDefaite(s, st, F, d, !!k) && !k; }
    candidates.sort((a, b) => (TYPES[a.type]?.priorite ?? 99) - (TYPES[b.type]?.priorite ?? 99) || (a.rang ?? 0) - (b.rang ?? 0) || (a.type < b.type ? -1 : a.type > b.type ? 1 : 0));
    const week = monday(d), counts = {};
    for (const m of st.mails) if (m.date >= week) { const c = TYPES[m.type]?.categorie; counts[c] = (counts[c] || 0) + 1; }
    // Le récit de défaite posté par cette réception compte dans le plafond du jour (marque plafondRecit).
    let received = recit && !plafondAncien() ? 1 : 0;
    const players = new Set(), plafond = plafondJour(s), libre = plafond === Infinity, sansPlafond = s.courrierSansLimite?.version >= 2;
    for (const c of candidates) {
      if (received >= plafond) break;
      const t = TYPES[c.type]; if (!t) continue;
      const key = c.type + ':' + c.key, cat = t.categorie;
      if (!c.suite && (st.sent[key] || annoncees.has(key))) continue;
      if (!c.suite && t.intervalle && st.memo.lastType?.[c.type] && d < shift(st.memo.lastType[c.type], t.intervalle)) continue;
      // Plafond de la semaine : plus aucun depuis la version 2 du marqueur (23/12/2026), sinon une lettre dont le jour est passé se
      // perd. Version 1 : les courriers du lundi le remplissaient avant la veille du match, il n'y vaut plus pour un courrier à décision.
      if (!c.suite && !sansPlafond && !t.horsPlafond && !(libre && aDecision(t)) && (counts[cat] || 0) >= (C.semaine?.[cat] ?? 2)) continue;
      // Un même joueur n'écrit (ou n'est cité) qu'une fois par jour. Version 2 : seulement pour deux lettres de repos, qui diraient la
      // même chose ; sinon un anniversaire ou un jalon tombé le jour d'une autre lettre se perdait.
      if (c.player && players.has(c.player) && (!sansPlafond || c.repos && st.memo.repos?.joueurs?.[c.player] === d)) continue;
      const n = (t.formulations || []).filter(x => !x.motif).length || 1;
      let f = hash(d + '|' + s.club + '|' + key) % n;
      if (n > 1 && st.memo.lastF[c.type] === f) f = (f + 1) % n;
      if (c.repos) {
        const r = st.memo.repos ??= { joueurs: {}, types: {}, par: {} }, propre = r.par[c.type] || { motifs: [] };
        const cap = captain(F), motifs = c.repos.motifs;
        const sans = cap && cap.id !== c.player ? t : { ...t, formulations: (t.formulations || []).map(x => String(x.expediteur).includes('{capitaine}') ? {} : x) };
        const choisie = formulationRepos(sans, motifs, r.auteur, propre, d + '|' + key, c.repos.veille);
        f = choisie.i;
        for (const [id, jour] of Object.entries(r.joueurs)) if (jour < shift(d, -REPOS.joueur)) delete r.joueurs[id];
        r.joueurs[c.player] = d; r.types[c.type] = d; r.dernier = c.player; r.auteur = choisie.expediteur;
        r.par[c.type] = { auteur: choisie.expediteur, f, motifs: [choisie.motif, ...propre.motifs].slice(0, 3) };
        // Personne pour le remplacer : Gabi ne dit pas « au repos », il donne un avis qu'il peut suivre.
        if (c.type === 'gene' && c.repos.avis === 'reposer' && !retrait(s, c.player)) c.repos = { ...c.repos, avis: 'alleger', raison: 'defaut' };
        c.vars = { ...c.vars, capitaine: cap?.name || '', avis: REPONSE_AVIS[c.type][c.repos.avis], mot: motDeGabi(st, motsDe(c.type, c.repos.avis, c.repos.raison, c.repos.veille), d + '|' + key) };
      }
      if (c.seance) c.vars = { ...c.vars, avis: c.seance[0], mot: motDeGabi(st, ['seance', ...c.seance], d + '|' + key) };
      st.memo.lastF[c.type] = f; if (c.memoVeille) st.memo.veilleDerby = c.memoVeille;
      st.memo.lastType[c.type] = d;
      if (c.type === 'souvenir') st.memo.souvenirs = [...(st.memo.souvenirs || []), c.key].slice(-200);
      st.sent[key] = d;
      if (signatures.has(key)) annoncees.add(key);
      counts[cat] = (counts[cat] || 0) + 1;
      if (c.player) players.add(c.player);
      received++;
      const versionCourrier = t.declencheur === 'ds_contrats' && contractRulesVersion() > 0 ? { contrats: 1 } : {};
      st.mails.push({ id: 'mail-' + (++st.seq), type: c.type, date: d, f, ...versionCourrier, vars: sanitize(c.vars || {}), player: c.player ? String(c.player) : null, ...(c.club != null && c.club !== '' ? { club: c.club } : {}), ...(typeof c.affaire === 'string' && c.affaire ? { affaire: c.affaire } : {}), status: (t.reponses || []).length ? 'nouveau' : 'info', choice: null });
      if (c.suite?.type === 'verdict_appel') st.suites.splice(st.suites.indexOf(c.suite), 1);
      // Mercato : faits annoncés dans ce courrier, ni répétés au suivant ni redonnés seuls.
      if (Array.isArray(c.vus) && c.vus.length) voir(st, s, c.vus);
    }
    remember(s, st, F);
    st.memo.season = s.season;
    armerBilan(s, st);
    // Créée à la première signature annoncée seulement : sans elle, la boîte reste celle de l'ancien moteur.
    if (!globalThis.nativeRejeuAncienneCloture && (annoncees.size || st.memo.signatures !== undefined)) st.memo.signatures = [...annoncees];
    // Mémoire bornée : sujets récents, boîte plafonnée (les demandes en attente restent).
    const horizon = shift(d, -(C.memoire ?? 150));
    for (const [k, v] of Object.entries(st.sent)) if (v < horizon) delete st.sent[k];
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    st.last = d;
  }
  function sanitize(vars) {
    const out = {};
    for (const [k, v] of Object.entries(vars)) if (/^[a-zé_]{1,24}$/i.test(k)) out[k] = typeof v === 'number' && Number.isFinite(v) ? v : String(v ?? '').slice(0, 400);
    return out;
  }

  // ------------------------------------------------------------------ affichage
  // {poste_bas} se déduit du poste au rendu : vaut aussi pour les courriers déjà enregistrés.
  const fill = (template, vars) => String(template || '').replace(/\{([^}]+)\}/g, (_, k) => k === 'poste_bas' ? String(vars.poste ?? '').toLowerCase() : vars[k] === undefined ? '' : String(vars[k]));
  const pluriel = n => Number(n) > 1 ? 's' : '';
  const accorderListe = liste => String(liste ?? '').replace(/( et (\d+) autre)\(s\)$/, (_, texte, n) => texte + pluriel(n));
  // Commotion : la date du protocole fait foi partout (bulletin, bilan d'infirmerie, dossier). Tout ce qui suit ne
  // touche qu'au texte affiché : le courrier enregistré, la disponibilité et les tirages restent tels quels.
  const commotionDe = m => {
    const hist = typeof S !== 'undefined' && m.player ? S?.clubs?.[S.club]?.players?.find(p => p.id === m.player)?.commotion?.hist : null;
    return (hist || []).find(h => h.date <= m.date && (m.date < h.retour || m.date <= shift(h.date, 12))) || null;
  };
  // Listes d'absents (bilan du kiné, infirmerie du bulletin) : le commotionné y est daté par son protocole au lieu des
  // semaines. Passé le retour, seule une entrée qui dit encore « commotion » est reprise (autre blessure sinon).
  function listeCommotion(liste, m) {
    let out = String(liste ?? '');
    for (const p of (typeof S !== 'undefined' && S?.clubs?.[S.club]?.players) || []) {
      if (!p.commotion?.hist) continue;
      const h = commotionDe({ player: p.id, date: m.date }), debut = p.name + ' (', i = out.indexOf(debut);
      if (!h || i < 0) continue;
      // Le type de blessure qui précède la durée peut porter ses propres parenthèses.
      const de = i + debut.length, x = /^((?:(?:[^()]|\([^()]*\))*?, )?)\d+ sem\.(?=\))/.exec(out.slice(de));
      if (!x || (m.date >= h.retour && !/commotion/i.test(x[1]))) continue;
      out = out.slice(0, de) + x[1] + 'retour ' + shortDate(h.retour) + out.slice(de + x[0].length);
    }
    return out;
  }
  // Effet sur la prochaine rencontre, redit avec la date du protocole.
  function impactCommotion(texte, retour) {
    const x = /contre (.+) \((\d{2})\/(\d{2})\)/.exec(String(texte || ''));
    if (!x) return texte;
    const ecart = Number(x[3]) - Number(retour.slice(5, 7)), annee = Number(retour.slice(0, 4)) + (ecart < -6 ? 1 : ecart > 6 ? -1 : 0);
    const match = annee + '-' + x[3] + '-' + x[2];
    return match < retour ? 'Il manquera le prochain match contre ' + x[1] + ' (' + x[2] + '/' + x[3] + ') : prévois son remplaçant dans la composition.' : 'Il devrait être rétabli pour le prochain match contre ' + x[1] + ' (' + x[2] + '/' + x[3] + ').';
  }
  function render(m) {
    // Courrier d'une recherche « comme FM » (vars.fm) : ses propres textes, sans note (décision de Léo, 17/12/2026).
    const t = TYPES[m.type] || {}, recherche = m.vars?.fm === true && t.formulationsRecherche?.length ? t.formulationsRecherche : null;
    let form = recherche ? recherche[m.f % recherche.length] : (t.formulations || [])[m.f] || (t.formulations || [])[0] || {};
    if (m.type === 'souvenir') { const L = (t.formulations || []).filter(x => x.genre === m.vars?.genre); if (L.length) form = L[m.f % L.length]; }
    // Les courriers enregistrent les faits bruts. Accorder au rendu vaut aussi pour les sauvegardes existantes.
    let vars = m.vars, ligueId;
    if (['quota_retrait', 'quota_amende', 'quota_prime'].includes(m.type)) {
      const ligue = String(vars.ligue || 'ton championnat');
      ligueId = Object.hasOwn(nativeClubMailQuotasPublics, vars.ligue_id) ? vars.ligue_id
        : Object.keys(nativeClubMailLiguesQuota).find(id => nativeClubMailLiguesQuota[id] === ligue) ?? ancien(nativeClubMailAnciens.ligues, ligue);
      const deLigue = ligueId ? nativeClubMailQuotasPublics[ligueId]
        : ligue.startsWith('le ') ? 'du ' + ligue.slice(3) : 'de ' + ligue;
      const moyenneTexte = String(vars.moyenne ?? '').trim();
      const moyenne = Number(moyenneTexte.replace(',', '.'));
      vars = { ...vars, ligue: ligueId ? nativeClubMailLiguesQuota[ligueId] : ligue, de_ligue: deLigue,
        points_s: pluriel(vars.points), feuilles_s: pluriel(vars.feuilles),
        joueurs_selectionnables: moyenne < 2 ? 'joueur sélectionnable' : 'joueurs sélectionnables' };
      if (m.type === 'quota_amende') {
        const feuilles = String(vars.feuilles ?? '').trim();
        vars.sur_feuilles = feuilles ? ` sur ${feuilles} journée${vars.feuilles_s}` : '';
        vars.bilan_eqp = fill(moyenneTexte ? form.bilan : form.bilan_sans_moyenne, vars);
      }
    } else if (m.type === 'tirage') {
      const coupe = ancien(nativeClubMailAnciens.coupes, vars.competition);
      if (coupe) vars = { ...vars, competition: nativeClubMailCoupes[coupe] };
    } else if (['kine_bilan', 'contrats'].includes(m.type)) {
      vars = { ...vars, n_s: pluriel(vars.n), arrivent: Number(vars.n) === 1 ? 'arrive' : 'arrivent', liste: accorderListe(m.type === 'kine_bilan' ? listeCommotion(vars.liste, m) : vars.liste) };
    } else if (m.type === 'blessure') {
      vars = { ...vars, infirmerie: accorderListe(listeCommotion(vars.infirmerie, m)) };
      const h = commotionDe(m);
      if (h) vars = { ...vars, retour: shortDate(h.retour), duree: daysBetweenIso(h.date, h.retour) + ' jours', impact: impactCommotion(vars.impact, h.retour) };
    } else if (m.type === 'tests_physiques') {
      vars = { ...vars, charges_s: pluriel(vars.chargés) };
    } else if (m.type === 'recruteur') {
      const suffixe = pluriel(vars.n);
      vars = { ...vars, n_s: suffixe, profils_notes: suffixe ? 'Les autres profils, avec mes notes de match, sont dans Recrutement.' : 'Mes notes de match sont dans Recrutement.' };
    } else if (m.type === 'sponsor') {
      const bilan = String(vars.bilan ?? '').replace(/^(\d+) victoire\(s\)(?= sur les )/, (_, n) => n + ' victoire' + pluriel(n));
      vars = { ...vars, bilan };
    } else if (m.type === 'surcharge' || m.type === 'temps_de_jeu') {
      vars = { ...vars, minutes_s: pluriel(vars.minutes) };
    } else if (m.type === 'entraineur_avants') {
      vars = { ...vars, melees_s: pluriel(vars.melees), touches_s: pluriel(vars.touches) };
    } else if (m.type === 'rapport_centre') {
      const seul = Number(vars.n) === 1;
      vars = { ...vars, n_s: pluriel(vars.n), prometteurs: seul ? 'Le plus prometteur' : 'Les plus prometteurs',
        entrainement_centre: seul ? 'Il s’entraîne bien et commence' : "Ils s'entraînent bien et commencent" };
    } else if (m.type === 'ds_staff') {
      const resume = String(vars.resume ?? '').replace(/^1 signature n’ont pas pu se faire, faute de moyens\.$/m, '1 signature n’a pas pu se faire, faute de moyens.');
      vars = { ...vars, resume };
    } else if (m.type === 'pret_actionnaire') {
      vars = { ...vars, saisons_s: pluriel(vars.saisons) };
    } else if (m.type === 'proprietaire_arrivee') {
      const ancien = String(vars.ancien ?? '').trim();
      vars = { ...vars,
        de_ancien: ancien ? (ancien === 'association' ? ' de l’association' : ' du ' + ancien) : '',
        a_ancien: ancien ? (ancien === 'association' ? ' à l’association' : ' au ' + ancien) : '' };
    } else if (m.type === 'proprietaire_depart') {
      const nouveau = vars.nouveau ?? '';
      vars = { ...vars, a_nouveau: nouveau === 'association' ? 'à une association' : 'à un ' + nouveau };
    } else if (m.type === 'depart_suivi') {
      // « de Benoît » mais « d’Aphiwe » : élision devant une voyelle ou un h.
      const nom = String(vars.joueur ?? '');
      vars = { ...vars, de_joueur: /^[aeiouyhàâäéèêëîïôöùûüœæ]/i.test(nom) ? 'd’' + nom : 'de ' + nom };
    } else if (m.type === 'doublon') {
      const seul = Number(vars.n) === 1;
      const titulaires = Number(vars.titulaires);
      const nations = vars.nations;
      const depart = seul ? 'Il part' : 'Ils partent';
      const selection = nations && nations !== 'leur sélection'
        ? `${depart} en sélection (${nations})`
        : seul ? 'Il rejoint sa sélection' : 'Ils rejoignent leur sélection';
      vars = { ...vars, internationaux_manquent: seul ? 'international manque' : 'internationaux manquent',
        joueurs_absents: seul ? 'joueur' : 'joueurs', joueurs_partis: seul ? 'joueur parti' : 'joueurs partis',
        partent_en_selection: selection,
        dont_xv_type: titulaires > 0 ? `, dont ${titulaires} de ton XV type` : '',
        dont_titulaires_habituels: titulaires > 0 ? `, dont ${titulaires} ${titulaires === 1 ? 'titulaire habituel' : 'titulaires habituels'}` : '' };
    }
    const modele = m.contrats || !form.corpsBase ? form.corps : form.corpsBase;
    let corps = fill(typeof accordCourrier === 'function' ? accordCourrier(modele) : modele, vars);
    // Courrier en liste (mercato) : puces et titres vides retirés.
    // « 1er juillet » ne se coupe pas en fin de ligne (espace insécable).
    if (t.liste) corps = corps.split('\n').filter(l => l.trim() !== '•').join('\n').replace(/\n{3,}/g, '\n\n').trim().replace(/\b1er (?=\p{L})/gu, '1er ');
    const mot = String(m.vars.mot || '').split(':'), phrase = mot.length > 1 ? mot.reduce((o, k) => o?.[k], D.avisGabi) : null;
    const mot_ = typeof phrase === 'string' ? fill(phrase, vars) : '';
    return { sujet: fill(form.sujet, vars), corps: mot_ ? corps + '\n\n' + ((form.expediteur || t.expediteur).startsWith('Gabi') ? 'Mon avis' : 'Gabi ajoute') + ' : « ' + mot_ + ' »' : corps, ...(mot_ ? { motGabi: mot_ } : {}), expediteur: agentDuMail(m)?.nom || fill(form.expediteur || t.expediteur, m.vars), ligueId };
  }
  // Agent nommé qui écrit pour son client (agents-joueurs.cjs) : courrier « agent » seulement.
  function agentDuMail(m) {
    if (m.type !== 'agent' || typeof m.player !== 'string' || typeof agentJoueurId !== 'function' || typeof agentJoueur !== 'function') return null;
    const id = agentJoueurId(m.player), a = id ? agentJoueur(id) : null;
    return a ? { id, nom: a.nom, agence: a.agence } : null;
  }
  const SIGN = n => (n > 0 ? '+' : '−') + Math.abs(n);
  function effectText(e, p = null, d = null, mail = null) {
    const out = [], med = medicalEffects(e, p);
    if (med.rechute) out.push('Risque de rechute ' + SIGN(med.rechute.after - med.rechute.before) + ' (' + med.rechute.after + ' %)');
    // En protocole commotion, aucune réponse ne déplace le retour : ne pas annoncer une autre date.
    if (med.retour && !p?.commotion?.protocole) { const n = Math.abs(med.retour.delta); out.push('Retour ' + (med.retour.delta < 0 ? 'avancé' : 'retardé') + (date(d) ? ' au ' + shortDate(shift(d, med.retour.weeks * 7)) : n > 1 ? ' de ' + n + ' semaines' : " d'une semaine")); }
    const gauge = { moral: 'Moral', confiance: 'Confiance de la direction', supporters: 'Supporters', medias: 'Médias', pression: 'Pression', satisfaction: 'Satisfaction', fatigue: 'Charge', condition: 'Condition' };
    for (const [k, l] of Object.entries(gauge)) if (Number.isFinite(e[k]) && e[k]) out.push(l + ' ' + SIGN(e[k]));
    if (e.plan) out.push('Charge individuelle : ' + (PLAN_LABELS[e.plan] || e.plan));
    if (e.entrainement) out.push('Séance : ' + (MODE_LABELS[e.entrainement] || e.entrainement));
    if (e.focus) out.push('Préparation : ' + (FOCUS_LABELS[e.focus] || e.focus));
    if (e.promesse) out.push('Promesse de temps de jeu (3 rencontres)');
    if (e.role) out.push({ revoir: 'Un rôle de moins', patienter: 'Deux matchs de répit', laisser: 'Sur la liste des transferts', refuser: 'Il reste, sans prolonger' }[e.role] || e.role);
    if (e.promouvoir) out.push('Premier contrat professionnel');
    if (e.fideliser) { const f = mail && typeof CDNativeAcademy !== 'undefined' ? CDNativeAcademy.fidelisation(S, mail.player) : null; out.push(f?.prix ? 'Coût ' + euros(f.prix) + ' €' : 'Il reste au centre'); }
    if (Number.isFinite(e.caisse) && e.caisse) out.push((e.caisse > 0 ? 'Recette ' : 'Coût ') + euros(Math.abs(e.caisse)) + ' €');
    if (e.appel) { const sx = TYPES.discipline?.seuils || {}; out.push('Frais ' + euros(sx.frais || 1500) + ' € ; amende annulée ou portée à ' + euros(sx.alourdie || 7500) + ' €'); }
    if (e.doublon) out.push({ rotation: 'Cadres fatigués en récupération jusqu’au match', forte: 'Meilleure feuille possible', jeunes: 'Jeunes du centre : premier contrat professionnel' }[e.doublon] || e.doublon);
    if (e.repos_liste) out.push({ reposer: 'Il sort de la feuille', amenagement: 'Accord possible, pas garanti', ignorer: 'Relation avec la fédération −3' }[e.repos_liste] || e.repos_liste);
    if (e.orientation) out.push('Investissements : ' + (ORIENTATION_LABELS[e.orientation] || e.orientation));
    if (e.pret === 'vendre') out.push('Vente immédiate, prix affecté au remboursement');
    if (e.pret === 'accepter') out.push('Remboursement sur plusieurs saisons');
    if (e.a2r === 'apport') out.push('Demande d’apport au propriétaire');
    if (e.a2r === 'appel') out.push('Frais ' + euros(typeof nativeA2R !== 'undefined' ? nativeA2R.APPEL.frais : 15000) + ' € ; mesure allégée si l’appel est gagné');
    if (e.reprise === 'lister') out.push('Joueurs désignés proposés aux autres clubs');
    if (e.reprise === 'confier') out.push('Le président vend sans attendre');
    if (e.reprise === 'delai') out.push('Deux semaines de plus');
    if (e.suite) out.push('Suite dans ' + e.suite.jours + ' jours');
    if (e.specialiste) out.push('Retour possible au 7e jour, sans garantie');
    if (e.contratDS === 'annuler') out.push('Il partira à la fin de son contrat ; prime remboursée');
    if (e.contratDS === 'forcer') {
      if (mail && !mail.contrats) out.push('Prolongation au salaire demandé');
      else out.push(p && typeof dsContratsSalaireDemande === 'function' ? 'Prolongation à ' + money(dsContratsSalaireDemande(p)) + ' par semaine' : 'Prolongation');
    }
    if (e.consigneDS) out.push('Consigne : ' + ({ econome: 'économe', jeunes: 'miser sur les jeunes', equilibre: 'équilibre' }[e.consigneDS] || e.consigneDS));
    return out.join(' · ');
  }
  // Raison pour laquelle une réponse n'est pas possible aujourd'hui ('' : possible).
  function unavailable(s, m, r) {
    // Match terminé et résultat confirmé (calendrier journalier : S.live reste jusqu'à la clôture de la semaine) : on répond.
    if (!s || (s.live && !(s.live.finished && s.worldMode?.resultConfirmed)) || s.phase === 'ended') return 'Indisponible pendant un match ou après la saison.';
    // « Le recevoir » (conversation en tête à tête, conversations.cjs) : réponse posée par la conversation elle-même, une fois finie.
    if (r.conversation) { const conv = typeof nativeSystems === 'undefined' ? null : nativeSystems.domain('conversations'); if (!conv?.courrierTenu?.(s, m.id)) return 'Reçois-le d’abord en tête à tête.'; }
    // Sursis demandé au conseil, poste proposé après un renvoi (renvoi-manager.cjs).
    if (r.renvoi) { const raison = renvoiManager()?.refus(s, m, r.renvoi) ?? 'Indisponible.'; if (raison) return raison; }
    const e = r.effets || {}, club = s.clubs[s.club], p = m.player ? club.players.find(x => x.id === m.player) : null;
    const playerEffects = ['satisfaction', 'fatigue', 'condition', 'plan', 'promesse', 'rechute', 'retour', 'specialiste'].some(k => e[k] !== undefined);
    if (playerEffects && !p) return 'Ce joueur ne fait plus partie de l’effectif.';
    if ((e.entrainement || e.focus) && s.trained) return 'La séance de la semaine est déjà faite.';
    if (e.focus && s.collectivePrepVersion !== 1) return 'Préparation collective indisponible.';
    if (Number.isFinite(e.caisse) && e.caisse < 0 && (club.cash ?? 0) < -e.caisse) return 'Trésorerie insuffisante.';
    if (e.doublon || e.repos_liste) {
      if (typeof nativeSystems === 'undefined') return 'Indisponible.';
      const raison = nativeSystems.domain('doublons').refus(s, m, e.doublon || e.repos_liste);
      if (raison) return raison;
    }
    if (e.orientation && !(typeof investCourrier === 'function' && investCourrier())) return 'La répartition de cette saison est déjà arrêtée.';
    if (e.pret === 'vendre') { const raison = typeof pretVenteRefus === 'function' ? pretVenteRefus() : 'Vente impossible.'; if (raison) return raison; }
    if (e.pret === 'accepter' && !(typeof pretCourrier === 'function' && pretCourrier())) return 'Le président a déjà tranché.';
    if (e.a2r) { if (typeof a2rRefus !== 'function') return 'Décision de l’A2R indisponible.'; const raison = a2rRefus(e.a2r); if (raison) return raison; }
    if (e.reprise) { if (typeof repriseRefus !== 'function') return 'Le président a déjà tranché.'; const raison = repriseRefus(e.reprise); if (raison) return raison; }
    if (e.appel) { const sx = TYPES.discipline?.seuils || {}; if ((club.cash ?? 0) < (sx.frais || 1500) + (sx.alourdie || 7500)) return 'Trésorerie insuffisante pour un appel.'; }
    // Promesse : makePlayingPromise la refuse tant que le match de la semaine n'est pas clos (S.live), même confirmé.
    if (e.promesse) {
      // makePlayingPromise refuse tant que le match reste ouvert (résultat confirmé, journée pas encore close).
      if (s.live) return 'Promesse possible une fois la journée close.';
      if (typeof satisfactionActive !== 'function' || !satisfactionActive() || s.phase !== 'league' || s.round > 23 || Object.keys(s.economy?.talks || {}).length || p.injury || p.satisfaction?.promise) return 'Promesse impossible : phase régulière, joueur apte et sans promesse en cours.';
    }
    if (e.role) { const raison = !p ? 'Ce joueur ne fait plus partie de l’effectif.' : s.live ? 'Possible une fois la journée close.' : typeof rolePromisRefus === 'function' ? rolePromisRefus(p, e.role) : 'Indisponible.'; if (raison) return raison; }
    if (e.contratDS || e.consigneDS) {
      if (typeof dsContratsRefus !== 'function') return 'Le directeur sportif ne gère pas les contrats.';
      const raison = dsContratsRefus(e.contratDS || e.consigneDS, m.player);
      if (raison) return raison;
    }
    if (e.specialiste) {
      const prot = p ? commotionApi()?.protocol(p) : null;
      if (!prot) return 'Il a terminé son protocole commotion.';
      if (prot.exception !== 'possible') return prot.exception === 'non' ? 'L’exception à 7 jours n’est pas ouverte : 12 jours de repos.' : 'Le spécialiste a déjà rendu son avis.';
    }
    // Promouvoir un jeune (promoteYouth) est refusé tant que la journée reste ouverte : après le match, S.live demeure
    // jusqu'à la clôture de la semaine, même résultat confirmé (même garde que la promesse de temps de jeu).
    if ((e.promouvoir || e.doublon === 'jeunes') && s.live) return 'Promotion possible une fois la journée close.';
    if (e.fideliser) { const raison = typeof CDNativeAcademy === 'undefined' ? 'Indisponible.' : CDNativeAcademy.fidelisation(s, m.player).refus; if (raison) return raison; }
    if (e.promouvoir) {
      const y = (s.development?.academy || []).find(x => x.id === m.player);
      if (!y) return 'Ce jeune n’est plus au centre.';
      if (typeof professionalPlaces === 'function' && professionalPlaces() <= 0) return 'Effectif professionnel complet.';
    }
    return '';
  }

  // Nature d'un type de courrier (club-mail.json) et rang d'importance dans la journée : réponse attendue d'abord,
  // puis information, puis routine ; à nature égale, la priorité du type (plus petite = plus importante).
  // Repli pour un type encore écrit avec l'ancien drapeau `arret` (branche antérieure) : arret → action, sinon routine.
  function nature(type) { const t = TYPES[type] || {}, n = t.nature; return n === 'action' || n === 'info' || n === 'routine' ? n : t.arret ? 'action' : 'routine'; }
  function rang(type) { return ({ action: 3, info: 2, routine: 1 })[nature(type)] * 1000 - Math.min(999, TYPES[type]?.priorite ?? 99); }

  // ------------------------------------------------------------------ délégation à l'adjoint (Léo, 23/11/2026)
  // « Déléguer » (choix `deleguer` de `club_mail_reply`) : Gabi répond à la place du manager avec une des réponses du
  // mail. Choix déterministe (aucun tirage, rejoué à l'identique par le journal) parmi les réponses possibles
  // aujourd'hui qui n'ouvrent pas un écran : chaque réponse est notée selon ses effets et le contexte (moral du groupe,
  // confiance de la direction, trésorerie, charge, satisfaction et rechute du joueur, fatigue de l'effectif). Gabi est
  // prudent : pas de dépense qui pèse sur la caisse, pas de promesse ni de décision de structure (vente, appel, A2R,
  // contrats, promotion, consignes) quand une réponse plus sage existe. À égalité, la première réponse du type.
  // Aucune réponse possible hors écran (commotion : l'infirmerie décide) : pas de délégation.
  const DELEGUER = 'deleguer';
  const fatigueJoueur = p => Number(p?.physicalLoad?.fatigue) || 0;
  function contexteAdjoint(s, m) {
    const club = s.clubs[s.club], p = m.player ? club.players.find(x => x.id === m.player) || null : null;
    const charges = club.players.map(fatigueJoueur);
    return { p, moral: s.morale ?? 70, confiance: s.trust ?? 50, caisse: Math.max(0, club.cash ?? 0),
      fatigue: p ? fatigueJoueur(p) : 0, effectif: charges.length ? charges.reduce((a, b) => a + b, 0) / charges.length : 0,
      satisfaction: p?.satisfaction?.score ?? 65, focus: s.collectiveFocus ?? null };
  }
  // Note d'une réponse pour l'adjoint (plus haute = préférée).
  function noteAdjoint(x, r) {
    const e = r.effets || {};
    let n = 0;
    const cout = euros => euros / 4000 + 30 * euros / Math.max(x.caisse, 1000);
    if (Number.isFinite(e.moral)) n += e.moral * (x.moral < 55 ? 4.5 : 3);
    if (Number.isFinite(e.confiance)) n += e.confiance * (x.confiance < 40 ? 4 : 2);
    if (Number.isFinite(e.supporters)) n += e.supporters * 1.5;
    if (Number.isFinite(e.medias)) n += e.medias;
    if (Number.isFinite(e.pression)) n -= e.pression * 1.5;
    if (Number.isFinite(e.satisfaction)) n += e.satisfaction * (x.satisfaction < 50 ? 1.5 : 1);
    if (Number.isFinite(e.fatigue)) n -= e.fatigue * (x.fatigue >= 60 ? 0.6 : 0.25);
    if (Number.isFinite(e.condition)) n += e.condition * 0.3;
    const med = medicalEffects(e, x.p);
    if (med.rechute) n -= (med.rechute.after - med.rechute.before) * 0.5;
    if (med.retour) n -= med.retour.delta * 2;
    // Charge individuelle : besoin de repos selon la fatigue du joueur ; jamais de pleine charge pour un joueur qui
    // relève de blessure (risque de rechute en cours).
    const besoin = (x.fatigue - 45) / 10;
    if (e.plan === 'repos') n += 2 * besoin - 0.5;
    if (e.plan === 'normal') n += Math.max(0.5, 0.5 + besoin * 0.5);
    if (e.plan === 'collective' || e.plan === 'intense') n -= 2 + Math.max(0, besoin) + (Number(x.p?.injuryRelapse) > 0 ? 2 : 0);
    // Séance collective selon la fatigue moyenne de l'effectif.
    if (e.entrainement === 'repos') n += (x.effectif - 35) / 5;
    if (e.entrainement === 'intense') n += (25 - x.effectif) / 5 - 1;
    if (e.focus) n += e.focus === x.focus ? 0 : 0.5;
    if (Number.isFinite(e.caisse) && e.caisse < 0) n -= cout(-e.caisse);
    if (Number.isFinite(e.caisse) && e.caisse > 0) n += e.caisse / 4000 * (x.caisse < 200000 ? 2 : 1);
    if (e.appel) { const sx = TYPES.discipline?.seuils || {}; n -= cout((sx.frais || 1500) + (sx.alourdie || 7500) / 2); }
    if (e.suite && !e.appel) n += 1;
    if (e.promesse) n += x.satisfaction < 45 ? 2 : -2;
    if (e.role) n -= 6;
    if (e.promouvoir) n -= 1;
    if (e.pret === 'vendre') n -= 6;
    if (e.contratDS) n -= 3;
    if (e.consigneDS) n -= 3;
    if (e.a2r === 'appel') n -= 3;
    if (e.repos_liste === 'ignorer') n -= 3;
    return Math.round(n * 1000);
  }
  // Réponse que Gabi donnerait aujourd'hui (objet de club-mail.json) ou null ; `dispo(r)` : vrai si possible.
  function adjoint(s, m, dispo = r => !unavailable(s, m, r)) {
    // Choix d'un nouveau club (sansDelegation) : ni Gabi ni le staff ne répondent à la place du manager.
    if (!s || !m || m.status !== 'nouveau' || TYPES[m.type]?.sansDelegation) return null;
    // Courrier où Gabi a donné son avis : délégué, il fait ce qu'il a dit, même si la réponse propose d'ouvrir un
    // écran à qui la donne lui-même (« Le préserver » : délégué, rien ne s'ouvre).
    const dit = m.vars?.avis && reponsesDe(m).find(r => r.id === m.vars.avis && dispo(r) && (m.type !== 'gene' || r.id !== 'preserver' || retrait(s, m.player)));
    if (dit) return dit;
    const options = reponsesDe(m).filter(r => !r.ouvrir && dispo(r));
    if (!options.length) return null;
    const x = contexteAdjoint(s, m);
    let best = null, top = -Infinity;
    for (const r of options) { const n = noteAdjoint(x, r); if (n > top) { top = n; best = r; } }
    return best;
  }
  // Famille d'une réponse pour l'interface (couleur et pictogramme) : effet favorable dominant, sinon coût, attente,
  // refus ou rien. Ordre : écran, soin, effort, jeu, promesse, direction, compétition, argent, presse, groupe.
  function genre(r) {
    const e = r.effets || {}, pos = k => Number.isFinite(e[k]) && e[k] > 0;
    if (r.ouvrir) return 'ecran';
    if (r.renvoi) return 'direction';
    if (e.specialiste || e.plan === 'repos' || e.plan === 'normal' || e.entrainement === 'repos' || (Number.isFinite(e.fatigue) && e.fatigue < 0) || (Number.isFinite(e.rechute) && e.rechute < 0)) return 'soin';
    if (e.entrainement === 'intense' || e.plan === 'collective' || e.plan === 'intense' || pos('fatigue') || pos('rechute')) return 'effort';
    if (e.focus) return 'jeu';
    if (e.promesse) return 'promesse';
    if (e.role === 'revoir' || e.role === 'laisser') return 'direction';
    if (e.role === 'patienter') return 'attente';
    if (e.orientation || e.a2r || e.reprise || e.pret || e.contratDS || e.consigneDS || e.promouvoir || e.fideliser || pos('confiance') || (Number.isFinite(e.pression) && e.pression < 0)) return 'direction';
    if (e.doublon || e.repos_liste) return 'competition';
    if (pos('caisse')) return 'argent';
    if (pos('medias') || pos('supporters')) return 'presse';
    if (pos('moral') || pos('satisfaction') || pos('condition')) return 'groupe';
    if ((Number.isFinite(e.caisse) && e.caisse < 0) || e.appel) return 'argent';
    if (e.suite) return 'attente';
    if (['moral', 'satisfaction', 'medias', 'supporters', 'confiance'].some(k => Number.isFinite(e[k]) && e[k] < 0)) return 'refus';
    return 'neutre';
  }

  // Commotion d'un amical : le courrier du club ne tourne qu'à l'ouverture du calendrier, souvent après la fin du
  // protocole. Le courrier du médecin est alors composé à l'affichage, jamais enregistré (rejeu inchangé).
  function medecinPreparation() {
    const s = typeof S === 'undefined' ? null : S, c = commotionApi(), t = TYPES.commotion;
    const matchs = s?.reprise?.amicaux?.matchs;
    if (!c || !t || !Array.isArray(matchs)) return [];
    const auj = (typeof CDPreseason !== 'undefined' ? CDPreseason.pending(s)?.today : null) || todayOf(s);
    const out = [];
    for (const match of matchs) for (const b of match.r?.blesses || []) {
      if (!b.commotion) continue;
      const p = s.clubs[s.club]?.players?.find(x => x.id === b.id), h = p?.commotion?.hist?.find(x => x.date === match.date);
      if (!h) continue;
      const cle = p.id + ':' + h.date, st = s.clubMail;
      if (st?.sent?.['commotion:' + cle] || st?.sent?.['commotion_exception:' + cle] || st?.mails?.some(m => String(m.type).startsWith('commotion') && m.player === p.id && m.vars?.match === shortDate(h.date))) continue;
      const prot = c.protocol(p)?.date === h.date ? c.protocol(p) : null;
      const jour = shift(h.date, 1);
      const m = { type: 'commotion', f: 2, player: p.id, date: date(auj) && auj < jour ? auj : jour,
        vars: { ...playerVars(p), match: shortDate(h.date), retour: shortDate(h.retour), jours: daysBetweenIso(h.date, h.retour), motif: prot ? c.MOTIFS[prot.critere] : 'commotion confirmée', antecedents: '' } };
      const r = render(m), cat = D.categories?.[t.categorie] || {};
      out.push({ id: 'med-' + (hash(cle) % 100000), type: m.type, date: m.date, categorie: t.categorie, categorieLabel: cat.label || 'Club', expediteur: r.expediteur, sujet: r.sujet, corps: r.corps,
        arret: false, nature: 'info', classe: 'savoir', importance: rang(m.type), ecran: t.ecran || cat.ecran || 'Bureau', joueur: p.id, club: null, affaireId: null, status: 'info', choice: null, resultat: null, reponses: [], delegue: false, reponse: null });
    }
    return out;
  }
  // L'objet d'un courrier « à trancher » attend-il encore ? Offre : toujours en cours à la semaine du monde ; approche de
  // pré-contrat : toujours ouverte ; joker médical : ouverture toujours là. Les autres types : vrai.
  function objetEnAttente(m) {
    try {
      if (m.type === 'offre_transfert') return typeof m.affaire === 'string' && (S.economy?.offers || []).some(o => 'v:' + o.id === m.affaire && o.expires >= S.economy.week);
      if (m.type === 'precontrat_approche') return typeof calCourriers === 'function' && calCourriers(S, 'approche').some(c => String(c.player) === String(m.player) && String(c.club) === String(m.club));
      if (m.type === 'joker_medical') { const d = typeof nativeSystems !== 'undefined' ? nativeSystems.domain('jokerMedical') : null; return !d || (d.ouvertures(S) || []).some(o => String(o.playerId) === String(m.player)); }
    } catch (e) { return true; }
    return true;
  }
  function project() {
    if (typeof S === 'undefined' || !S || !obj(S.clubMail)) return { mails: medecinPreparation(), reponses: {}, delegues: {}, attente: 0, pointCrise: null, blessures: Object.fromEntries(Object.entries(BL.types || {}).map(([k, t]) => [k, t.libelle])) };
    const st = S.clubMail, list = sansAdieuxAnnules(S, st.mails.slice(-(C.projection ?? 80))).reverse();
    const reponses = {};
    for (const m of st.mails) if (m.choice) reponses[m.id] = m.choice;
    const medecin = medecinPreparation();
    const projection = {
      mails: list.map(m => {
        const t = TYPES[m.type] || {}, r = render(m), cat = D.categories?.[t.categorie] || {};
        const chosen = reponsesDe(m).find(x => x.id === m.choice);
        const mail = { id: m.id, type: m.type, date: m.date, ...(m.type.startsWith('imprevu_') ? { heureFixe: m.vars.heure } : {}), categorie: t.categorie || 'moments', categorieLabel: cat.label || 'Club', expediteur: r.expediteur, sujet: r.sujet, corps: r.corps, ...(r.motGabi ? { motGabi: r.motGabi } : {}),
          ...(m.type === 'souvenir' ? { souvenir: { ...m.vars } } : {}),
          ...(m.type === 'debut_jeune' ? { debut: { genre: m.vars.genre, poste: m.vars.poste, age: m.vars.age, ...(m.vars.club !== undefined && m.vars.club !== '' ? { club: Number(m.vars.club) } : {}) } } : {}),
          arret: nature(m.type) === 'action', nature: nature(m.type), classe: nativeClubMailClasse(TYPES, m.type, m.status, objetEnAttente(m)), importance: rang(m.type), ecran: m.type === 'souvenir' && ['parcours', 'histoire'].includes(m.vars.lien) ? m.vars.lien : t.ecran || cat.ecran || 'Bureau', joueur: m.player, club: m.club ?? null, affaireId: m.affaire ?? null, status: m.status, choice: m.choice, resultat: chosen ? resultatReponse(m, chosen) : null,
          reponses: [], delegue: m.delegue === true, reponse: chosen ? { id: chosen.id, libelle: chosen.libelle, genre: genre(chosen) } : null };
        if (r.ligueId) mail.ligueId = r.ligueId;
        if (m.bilan) mail.bilan = JSON.parse(JSON.stringify(m.bilan));
        if (m.type === 'defaite_recit') { mail.recit = { genre: m.vars.genre, role: m.vars.role, joueur: m.vars.joueur || '', adversaire: m.vars.adversaire, pour: m.vars.pour, contre: m.vars.contre, club: m.vars.adv }; mail.ecran = m.player !== null && ['jeune', 'staff'].includes(m.vars.role) ? 'parcours' : 'histoire'; }
        if (m.crise) mail.crise = { defaites: m.crise.defaites, gabi: m.crise.gabi, indicateurs: copy(m.crise.indicateurs), actions: actionsCrise(S, m.crise) };
        if (m.cartes) mail.cartes = cartesDuMail(S, m);
        // Veille du derby : faits du duel pour l'écran (écussons, dernier score, cinq derniers, bilan), tels que le moteur les a lus.
        if (m.type === 'veille_derby' && obj(m.vars)) mail.vars = copy(m.vars);
        const agent = agentDuMail(m);
        if (agent) { mail.agent = agent.id; mail.agence = agent.agence; }
        // Écran de la semaine de doublon (marque `semaineDoublon`) : le courrier ouvre l'écran, plus de réponse toute faite.
        if (m.type === 'doublon' && typeof nativeSemaineDoublon !== 'undefined' && nativeSemaineDoublon === true) {
          mail.ecran = 'doublon';
          mail.corps = String(mail.corps).split(String.fromCharCode(10, 10))[0];
          if (m.status === 'nouveau') return mail;
        }
        if (m.status !== 'nouveau') return mail;
        const raisons = {};
        // « Le recevoir » (conversation) n'est pas une tuile de réponse : la Réception l'ouvre par son propre bouton.
        mail.reponses = reponsesDe(m).filter(x => !x.conversation).map(x => { const raison = raisons[x.id] = unavailable(S, m, x); return { id: x.id, libelle: x.libelle, effets: effectText(x.effets || {}, m.player ? S.clubs[S.club]?.players?.find(y => y.id === m.player) : null, todayOf(S) || m.date, m) || (x.renvoi ? renvoiManager()?.annonce(x.renvoi) ?? '' : ''), disponible: !raison, raison, ouvrir: !!x.ouvrir, genre: genre(x) }; });
        // Réponse que Gabi donnerait s'il recevait la délégation (null : pas de délégation possible).
        mail.adjoint = adjoint(S, m, x => !raisons[x.id])?.id ?? null;
        return mail;
      }),
      reponses, attente: st.mails.filter(m => m.status === 'nouveau').length,
      // Mails auxquels Gabi a répondu (délégation) : affichage « Gabi a répondu », retouché dès le clic par l'interface.
      delegues: Object.fromEntries(st.mails.filter(m => m.delegue === true).map(m => [m.id, true])),
      blessures: Object.fromEntries(Object.entries(BL.types || {}).map(([k, t]) => [k, t.libelle])),
      pointCrise: criseEnCours(S),
    };
    // Du plus récent au plus ancien, comme la boîte.
    if (medecin.length) projection.mails = [...projection.mails, ...medecin].sort((a, b) => String(b.date).localeCompare(String(a.date)));
    return projection;
  }

  // Courrier du jour vu par « Continuer » (continuer.cjs), le plus important d'abord, avec sa nature (décision de
  // Léo, 18/11/2026) : « action » arrête l'avance à lui seul, « info » est rangé dans l'arrêt d'info du jour,
  // « routine » n'arrête jamais à lui seul. Tous restent en Réception, lisibles et avec leurs réponses.
  function stops(s) {
    if (!s || !obj(s.clubMail) || !world(s)) return [];
    const d = todayOf(s);
    return s.clubMail.mails.filter(m => m.date === d && TYPES[m.type] && m.status === 'nouveau')
      .sort((a, b) => rang(b.type) - rang(a.type) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0))
      .map(m => { const r = render(m); return { id: m.id, type: m.type, nature: nature(m.type), priorite: TYPES[m.type].priorite ?? 99, sujet: r.sujet, expediteur: r.expediteur, ecran: TYPES[m.type].ecran || 'Bureau', joueur: m.player }; });
  }

  // Courriers arrivés après `depuis` (fenêtre Traitement de « Continuer », tranches partielles sans modèle) : liste
  // légère, lue sans projection ni écriture ni tirage (render est un simple remplissage de textes), les plus récents
  // d'abord, au plus `max`.
  function recus(s, depuis, max = 30) {
    if (!s || !obj(s.clubMail) || !Array.isArray(s.clubMail.mails) || !date(depuis)) return [];
    const out = [];
    for (let i = s.clubMail.mails.length - 1; i >= 0 && out.length < max; i--) {
      const m = s.clubMail.mails[i];
      if (!m || !(m.date > depuis) || !TYPES[m.type]) continue;
      const t = TYPES[m.type], r = render(m), cat = D.categories?.[t.categorie] || {};
      // Expéditeur à illustrer (visage du joueur, blason du club, agent) : mêmes champs que project().
      const c = { id: m.id, type: m.type, date: m.date, categorie: t.categorie || 'moments', categorieLabel: cat.label || 'Club', expediteur: r.expediteur, sujet: r.sujet, joueur: m.player ?? null, club: m.club ?? null, ...(t.sansArret === true ? { sansArret: true } : {}) };
      const agent = agentDuMail(m);
      if (agent) c.agent = agent.id;
      out.push(c);
    }
    return out;
  }

  // ------------------------------------------------------------------ réponse du manager
  function apply(s, m, r) {
    const e = r.effets || {}, club = s.clubs[s.club], p = m.player ? club.players.find(x => x.id === m.player) : null, d = todayOf(s) || m.date;
    if (Number.isFinite(e.moral)) s.morale = clampN((s.morale ?? 70) + e.moral, 25, 98);
    if (Number.isFinite(e.confiance)) s.trust = clampN((s.trust ?? 50) + e.confiance, 0, 100);
    const pr = s.pressRelations;
    for (const [k, f] of [['supporters', 'fanTrust'], ['medias', 'mediaTrust'], ['pression', 'boardPressure']]) if (Number.isFinite(e[k]) && pr && Number.isFinite(pr[f])) pr[f] = clampN(pr[f] + e[k], 0, 100);
    if (p && Number.isFinite(e.satisfaction) && typeof ensureSatisfaction === 'function') { const st = ensureSatisfaction(p); if (st) st.score = clampN(st.score + e.satisfaction, 20, 95); }
    if (p && Number.isFinite(e.fatigue) && typeof ensurePhysicalLoad === 'function') { const l = ensurePhysicalLoad(p); l.fatigue = clampN(Math.round(l.fatigue + e.fatigue), 0, 100); }
    if (p && Number.isFinite(e.condition)) p.condition = clampN(p.condition + e.condition, 0, 100);
    if (p && e.plan && typeof setPhysicalPlan === 'function') setPhysicalPlan(p, e.plan);
    const med = medicalEffects(e, p);
    if (med.rechute) p.injuryRelapse = med.rechute.after;
    if (med.retour) p.injury = med.retour.weeks;
    if (r.renvoi) { const verdict = renvoiManager().repondre(s, m, r.renvoi); if (verdict) m.verdict = verdict; }
    if (e.entrainement) s.training = e.entrainement;
    if (e.focus) s.collectiveFocus = e.focus;
    if (e.promesse) check(makePlayingPromise(p.id, e.promesse) === true, 'promesse refusée');
    if (e.role) check(rolePromisRepondre(p, e.role) === true, 'réponse refusée');
    if (e.promouvoir) check(promoteYouth(m.player) === true, 'promotion refusée');
    if (e.fideliser) check(CDNativeAcademy.fidelisation(s, m.player).agir?.() === true, 'fidélisation refusée');
    if (e.contratDS) {
      check(dsContratsAction(e.contratDS, m.player) === true, 'décision refusée');
      if (e.contratDS === 'forcer' && !dsContratsHistorique()) {
        m.verdict = 'À ' + nativeProlongations.conditionsSignature(dsContratsSalaireSuivant(p)) + '.';
      }
    }
    if (e.consigneDS) check(dsContratsAction(e.consigneDS, m.player) === true, 'consigne refusée');
    if (e.doublon || e.repos_liste) m.verdict = String(nativeSystems.domain('doublons').agir(s, m, e.doublon || e.repos_liste)).slice(0, 190);
    if (e.orientation) check(investOrienter(e.orientation) === true, 'répartition refusée');
    if (e.pret) {
      check(pretRepondre(e.pret) === true, 'réponse au prêt refusée');
      if (e.pret === 'vendre' && typeof pretVerdictVente === 'function') { const v = pretVerdictVente(); if (v) m.verdict = v; }
    }
    if (e.a2r) { const r = a2rAction(e.a2r); check(!!r && r.ok, r?.raison || 'réponse refusée'); if (r.verdict) m.verdict = r.verdict; }
    if (e.reprise) { const r = repriseAction(e.reprise); check(!!r && r.ok, r?.raison || 'réponse refusée'); if (r.verdict) m.verdict = r.verdict; }
    if (e.specialiste) {
      const avis = commotionApi()?.specialistReview(s, p);
      check(!!avis, 'avis du spécialiste indisponible');
      m.verdict = avis.favorable ? 'Avis favorable du spécialiste indépendant : il pourra rejouer dès le ' + shortDate(avis.retour) + ' (7e jour).' : 'Avis défavorable du spécialiste indépendant : il observera les 12 jours, retour possible le ' + shortDate(avis.retour) + '.';
    }
    if (Number.isFinite(e.caisse) && e.caisse) ledgerEntry('Courrier · ' + render(m).sujet.slice(0, 60), e.caisse);
    if (e.appel) ledgerEntry('Commission de discipline · frais d’appel', -(TYPES.discipline?.seuils?.frais || 1500));
    if (e.suite && TYPES[e.suite.type]) {
      const vars = { ...m.vars };
      if (e.suite.type === 'rapport_agent') {
        let q = null; try { q = managerPool().find(x => String(x.id) === m.player) || null; } catch { q = null; }
        const ratings = club.players.map(x => x.rating).sort((a, b) => a - b), median = ratings[Math.floor(ratings.length / 2)] || 0;
        vars.note = q ? q.rating : '?';
        vars.potentiel = q ? Math.round((Number(q.dev?.potential) || q.rating) / 5) * 5 : '?';
        vars.avis = !q ? 'Il n’est plus disponible sur le marché.' : q.rating >= median + 3 ? 'Il serait un vrai renfort pour nous.' : q.rating >= median - 2 ? 'Un joueur de rotation correct, sans plus.' : 'Pas au niveau de notre effectif, à mon avis.';
      }
      const suites = s.clubMail.suites;
      suites.push({ type: e.suite.type, key: m.id, date: shift(d, e.suite.jours), player: m.player, vars: sanitize(vars) });
      const ordinaires = suites.filter(su => su.type !== 'verdict_appel');
      if (ordinaires.length > MAX_SUITES_ORDINAIRES) suites.splice(suites.indexOf(ordinaires[0]), 1);
    }
  }

  function resultatReponse(m, r) {
    // resultatVerdict : confirmation propre à la réponse dont le verdict complète le texte (règles de la décision).
    if (m.type === 'gene' && r.id === 'preserver' && m.vars?.remplacant) return 'Il est mis au repos et sort de la feuille : ' + m.vars.remplacant + ' prend sa place.';
    if (m.verdict) return (r.resultatVerdict || r.resultat) + ' ' + m.verdict;
    return !m.contrats && r.resultatBase ? r.resultatBase : r.resultat;
  }
  // `gabi` : le courrier confié au staff (responsabilites.cjs) répond avec l'identifiant choisi par Gabi.
  function execute(command, payload, gabi = false) {
    check(typeof S !== 'undefined' && !!S, 'aucune carrière');
    check(command === 'club_mail_reply', 'commande inconnue');
    check(obj(payload) && Object.keys(payload).every(k => ['id', 'choice'].includes(k)) && text(payload.id, 40) && text(payload.choice, 40), 'paramètres invalides');
    const st = S.clubMail, m = obj(st) ? st.mails.find(x => x.id === payload.id) : null;
    check(!!m, 'ce mail n’existe plus');
    check(m.status === 'nouveau', m.status === 'repondu' ? 'tu as déjà répondu à ce mail' : 'ce mail n’appelle plus de réponse');
    // « deleguer » : Gabi choisit à la place du manager (adjoint) ; jamais une réponse qui ouvre un écran.
    const delegue = payload.choice === DELEGUER;
    const r = delegue ? adjoint(S, m) : reponsesDe(m).find(x => x.id === payload.choice);
    check(!!r, delegue ? 'Gabi ne peut pas répondre à ta place à ce mail' : 'réponse inconnue');
    const reason = unavailable(S, m, r);
    check(!reason, reason.replace(/\.$/, ''));
    // Gabi agit comme il le dit : « Le préserver » le sort aussi de la feuille.
    const sortie = (delegue || gabi === true) && m.type === 'gene' && r.id === 'preserver' ? retrait(S, m.player) : null;
    apply(S, m, r);
    if (sortie?.lineup) {
      S.lineup = sortie.lineup; S.reserves = sortie.bench; m.vars.remplacant = String(sortie.remplacant || '');
      nativeSystems.domain('espoirsMatch')?.returnOwn(S);
    }
    m.status = 'repondu';
    m.choice = r.id;
    if (delegue) m.delegue = true;
    validate(S);
    return { clubMailReply: { id: m.id, choice: r.id, delegue, resultat: resultatReponse(m, r), ouvrir: !delegue && !!r.ouvrir, ecran: r.ecran || TYPES[m.type].ecran || null, joueur: m.player } };
  }

  // Après chaque commande : une réception par jour de calendrier (carrière Monde journalière, saison ouverte).
  // Courrier récapitulatif à la fin de notre championnat : champion, meilleurs joueurs, nos classements et le XV du
  // championnat, en photographie (m.bilan) pour rester lisible les saisons suivantes. Il n'est « armé » (à la réception
  // d'un jour, armerBilan) que si le championnat a été vu sans champion : une sauvegarde déjà au-delà de la finale ne reçoit rien après coup.
  // Journal d'avant le marqueur bilanCourrier : rien n'est écrit.
  function bilanChampionnat(s) {
    if (globalThis.nativeAncienBilanCourrier === true || !obj(s.clubMail) || !obj(s.clubMail.memo) || !TYPES.bilan_championnat) return false;
    let lid = null;
    try { lid = CDWorldCareer.leagueId(s); } catch (e) { return false; }
    const league = s.worldMode?.leagues?.[lid], st = s.clubMail;
    if (!league || league.champion === null || league.champion === undefined) return false;
    const d = todayOf(s);
    if (st.memo.bilanArme !== s.season || !date(d)) return false;
    delete st.memo.bilanArme;
    const key = 'bilan_championnat:' + s.season + ':' + lid;
    if (st.sent[key]) return false;
    const bilan = photoChampionnat(s, lid, league);
    st.sent[key] = d;
    const n = (TYPES.bilan_championnat.formulations || []).length || 1;
    st.mails.push({ id: 'mail-' + (++st.seq), type: 'bilan_championnat', date: d, f: hash(d + '|' + s.club + '|' + key) % n,
      vars: sanitize({ ligue: bilan.ligue, champion: bilan.champion?.nom || '', finaliste: bilan.finaliste?.nom || '', rang: bilan.nous.rang }),
      player: null, status: 'info', choice: null, bilan });
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }
  function armerBilan(s, st) {
    if (globalThis.nativeAncienBilanCourrier === true) return;
    let league = null;
    try { league = s.worldMode.leagues[CDWorldCareer.leagueId(s)]; } catch (e) { return; }
    if (league && (league.champion === null || league.champion === undefined)) st.memo.bilanArme = s.season;
  }
  function photoChampionnat(s, lid, league) {
    const club = i => { const c = s.clubs[i]; return c ? { id: i, nom: String(c.name || ''), abbr: String(c.abbr || ''), couleur: String(c.color || '') } : null; };
    let fiche = null;
    try { fiche = (nativeSystems.domain('matchNotes').project().equipeType?.ligues || []).find(l => l.id === lid) || null; } catch (e) { fiche = null; }
    const xv = fiche?.saison?.saison === s.season ? fiche.saison.joueurs.map(j => ({ n: j.numero, id: j.id, nom: String(j.name || ''), club: club(j.club.id), note: j.noteMatch, matchs: j.matchs })) : [];
    let table = [];
    try { table = CDWorldCareer.rows(s, lid); } catch (e) { table = []; }
    const mien = table.find(r => r.clubId === s.club) || null;
    const place = (valeur, sens) => mien ? 1 + table.filter(r => (valeur(r) - valeur(mien)) * sens > 0).length : null;
    const nous = { rang: mien ? table.indexOf(mien) + 1 : null, clubs: table.length, points: mien?.points ?? null,
      attaque: place(r => r.pf, 1), defense: place(r => r.pa, -1), joueursXv: xv.filter(j => j.club?.id === s.club).length };
    const meilleurs = xv.slice().sort((a, b) => b.note - a.note || a.n - b.n).slice(0, 3);
    let marqueur = null;
    for (const [id, e] of Object.entries(s.matchNotes?.reg?.[lid] || {})) {
      if (!(e[3] > 0) || (marqueur && e[3] <= marqueur.essais)) continue;
      const c = s.clubs.findIndex(x => x.players.some(p => p.id === id));
      if (c < 0) continue;
      marqueur = { id, nom: String(s.clubs[c].players.find(p => p.id === id).name || ''), club: club(c), essais: e[3] };
    }
    return { saison: s.season, ligue: String(fiche?.nom || ''), champion: club(league.champion),
      finaliste: lid === 'jlo-d2' || league.finalist === null || league.finalist === undefined ? null : club(league.finalist),
      nous, meilleurs, marqueur, xv };
  }

  // ------------------------------------------------------------------ point de crise (choix C de Léo, 16/12/2026)
  // Après la 3e défaite officielle de suite, une fois par série (clé : sa première défaite ; une victoire ou un nul la
  // ferme), Gabi écrit le lendemain du match à la place du débrief : ce qui cloche, tiré des chiffres réels des matchs
  // de la série (S.history des deux côtés, fiches de match de nos joueurs), et une ligne par levier existant. La photo
  // (chiffres, réplique, joueurs) est gardée sur le courrier (m.crise) ; l'état de chaque levier se calcule à
  // l'affichage, sans écriture. Hors quotas, sans réponse, sans tirage. Journal d'avant `pointCrise` : rien d'écrit.
  const criseAncienne = () => globalThis.nativeAncienPointCrise === true;
  const NOMBRES = ['Zéro', 'Une', 'Deux', 'Trois', 'Quatre', 'Cinq', 'Six', 'Sept', 'Huit', 'Neuf', 'Dix'];
  const virgule = x => String(Math.round(x * 10) / 10).replace('.', ',');
  const nomCourt = n => { const t = String(n || '').trim().split(/\s+/); return t.length > 1 ? t.slice(1).join(' ') : t[0] || ''; };
  const LABELS_CRISE = { plaquages: 'Plaquages manqués', penalites: 'Pénalités concédées', touche: 'Touches gagnées', melee: 'Mêlées gagnées', fraicheur: 'Fraîcheur', moral: 'Moral' };
  const ORDRE_CRISE = ['plaquages', 'penalites', 'touche', 'melee', 'fraicheur', 'moral'];
  const SITUATION = { plaquages: 'defense', penalites: 'discipline', touche: 'touche', melee: 'melee', fraicheur: 'fatigue', moral: 'moral' };
  // Fiche de match (match-notes.cjs, detail) : 1 adversaire, 12 plaquages manqués, 16 ballons perdus, 18 pénalités, 19-20 score.
  const FICHE = { adv: 1, manques: 12, pertes: 16, penalites: 18, pour: 19, contre: 20 };
  // Gravité : 0 au seuil orange, 1 au seuil rouge (mesure « mauvaise » croissante).
  const gravite = (x, o, r) => (x - o) / (r - o);
  const etatDe = g => g >= 1 ? 'rouge' : g >= 0 ? 'orange' : 'vert';
  const borne01 = x => Math.round(clampN(x, 0, 1) * 1000) / 1000;
  // Lignes de fiche de nos joueurs pour un match de la série (adversaire et score ; semaine la plus proche).
  function lignesDuMatch(s, r) {
    const out = [], parSemaine = new Map();
    for (const [id, rows] of Object.entries(s.matchNotes?.detail || {})) for (const row of Array.isArray(rows) ? rows : []) {
      if (!Array.isArray(row) || row[FICHE.adv] !== r.opp || row[FICHE.pour] !== r.us || row[FICHE.contre] !== r.them) continue;
      (parSemaine.get(row[0]) || parSemaine.set(row[0], []).get(row[0])).push([id, row]);
    }
    if (!parSemaine.size) return out;
    const semaine = Number.isFinite(r.week) ? r.week : null;
    const w = [...parSemaine.keys()].sort((a, b) => (semaine === null ? b - a : Math.abs(a - semaine) - Math.abs(b - semaine) || b - a))[0];
    return parSemaine.get(w);
  }
  function photoCrise(s, F, serie, n, cle) {
    const sx = TYPES.point_crise.seuils || {}, ind = [];
    const semaines = new Map((s.history || []).filter(h => h.fixtureId).map(h => [h.fixtureId, h.week]));
    const matchs = serie.map(r => ({ ...r, week: semaines.get(r.fixtureId) ?? null }));
    // Fiches : plaquages manqués de l'équipe par match, totaux par joueur.
    const fiches = matchs.map(r => lignesDuMatch(s, r)).filter(l => l.length);
    const parJoueur = new Map();
    for (const l of fiches) for (const [id, row] of l) {
      const j = parJoueur.get(id) || parJoueur.set(id, { manques: 0, pertes: 0, penalites: 0 }).get(id);
      j.manques += Number(row[FICHE.manques]) || 0; j.pertes += Number(row[FICHE.pertes]) || 0; j.penalites += Number(row[FICHE.penalites]) || 0;
    }
    if (fiches.length) {
      const moy = fiches.reduce((a, l) => a + l.reduce((b, [, row]) => b + (Number(row[FICHE.manques]) || 0), 0), 0) / fiches.length, t = sx.plaquages;
      const g = gravite(moy, t.orange, t.rouge);
      ind.push({ id: 'plaquages', g, affiche: String(Math.round(moy)), eux: null, ratio: borne01(moy / Math.max(t.echelle, moy)), repere: null });
    }
    // Statistiques du match, les deux côtés (pénalités, mêlée, touche).
    const avec = matchs.filter(r => r.stats && r.other), som = (k, cote) => avec.reduce((a, r) => a + (Number(r[cote][k]) || 0), 0);
    if (avec.length && avec.every(r => Number.isFinite(r.stats.penalties) && Number.isFinite(r.other.penalties))) {
      const nous = som('penalties', 'stats') / avec.length, eux = som('penalties', 'other') / avec.length, t = sx.penalites, e = Math.max(t.echelle, nous, eux);
      ind.push({ id: 'penalites', g: gravite(nous - eux, t.orange, t.rouge), affiche: virgule(nous), eux: virgule(eux), ratio: borne01(nous / e), repere: borne01(eux / e) });
    }
    for (const [id, gagne, total] of [['touche', 'lineoutsWon', 'lineouts'], ['melee', 'scrumsWon', 'scrums']]) {
      const a = som(total, 'stats'), b = som(total, 'other');
      if (!(a > 0 && b > 0)) continue;
      const nous = Math.round(som(gagne, 'stats') / a * 100), eux = Math.round(som(gagne, 'other') / b * 100), t = sx[id];
      ind.push({ id, g: gravite(eux - nous, t.orange, t.rouge), affiche: nous + ' %', eux: eux + ' %', ratio: borne01(nous / 100), repere: borne01(eux / 100) });
    }
    // Fraîcheur (condition moyenne des joueurs valides) et moral du groupe, aujourd'hui.
    const valides = F.players.filter(p => !(p.injury > 0) && Number.isFinite(Number(p.condition)));
    if (valides.length) {
      const c = Math.round(F.mean(valides.map(conditionOf))), t = sx.fraicheur;
      ind.push({ id: 'fraicheur', g: gravite(-c, -t.orange, -t.rouge), affiche: c + ' %', eux: null, ratio: borne01(c / 100), repere: null });
    }
    if (Number.isFinite(s.morale)) {
      const m = Math.round(s.morale), t = sx.moral;
      ind.push({ id: 'moral', g: gravite(-m, -t.orange, -t.rouge), affiche: String(m), eux: null, ratio: borne01(m / 100), repere: null });
    }
    ind.sort((a, b) => b.g - a.g || ORDRE_CRISE.indexOf(a.id) - ORDRE_CRISE.indexOf(b.id));
    for (const x of ind) { x.etat = etatDe(x.g); x.label = LABELS_CRISE[x.id]; }
    const probleme = x => x && x.etat !== 'vert', parId = id => ind.find(x => x.id === id);
    // Tous les problèmes, puis les chiffres au vert les plus proches du seuil, quatre lignes au moins si possible.
    const montres = [...ind.filter(probleme), ...ind.filter(x => !probleme(x))].slice(0, Math.max(4, ind.filter(probleme).length));
    const top = probleme(ind[0]) ? ind[0] : null;
    let situation = top ? SITUATION[top.id] : 'aucun';
    if (top && ['plaquages', 'penalites'].includes(top.id) && probleme(parId('plaquages')) && probleme(parId('penalites'))) situation = 'defense_discipline';
    if (top && ['touche', 'melee'].includes(top.id) && probleme(parId('touche')) && probleme(parId('melee'))) situation = 'conquete';
    const tete = parId('fraicheur')?.etat === 'vert' && parId('moral')?.etat === 'vert';
    const lignes = D.avisGabi?.crise?.[situation] || {};
    const gabi = pick(tete && lignes.tete ? lignes.tete : lignes.defaut, cle);
    // Le XV : le titulaire au chiffre le plus net pour le problème principal, remplacé seulement par un joueur au moins
    // de son niveau vu par le staff (même note que l'avis sur la feuille) ; sinon aucun échange.
    // Fraîcheur, moral ou rien de net : pas d'échange (aucun chiffre de joueur ne le justifie).
    const chiffre = { plaquages: 'manques', penalites: 'penalites', touche: 'pertes', melee: 'pertes' }[top?.id] || null;
    const xv = chiffre ? echangeCrise(s, F, parJoueur, chiffre, Math.max(1, fiches.length), sx.xv || {}) : null;
    const focus = ['defense', 'discipline', 'defense_discipline'].includes(situation) ? 'defence' : ['touche', 'melee', 'conquete'].includes(situation) ? 'conquete' : null;
    return { v: 1, cle, defaites: n, matchs: matchs.map(r => String(r.fixtureId || r.date)), probleme: situation, gabi,
      indicateurs: montres.map(x => ({ id: x.id, label: x.label, affiche: x.affiche, eux: x.eux, ratio: x.ratio, repere: x.repere, etat: x.etat })),
      xv, focus, plan: probleme(parId('penalites')) };
  }
  const MOTS_CHIFFRE = { manques: ['plaquage manqué', 'plaquages manqués'], pertes: ['ballon perdu', 'ballons perdus'], penalites: ['pénalité', 'pénalités'] };
  function echangeCrise(s, F, parJoueur, chiffre, nMatchs, regle) {
    const club = F.club, xv = (s.lineup || []).slice(0, 15), minimum = (regle[chiffre === 'manques' ? 'plaquages' : chiffre] ?? 2) * nMatchs;
    const titulaires = xv.map((id, slot) => ({ id, slot, p: F.byId.get(id), v: parJoueur.get(id)?.[chiffre] || 0 }))
      .filter(x => x.p && x.v >= minimum).sort((a, b) => b.v - a.v || String(a.id).localeCompare(String(b.id)));
    if (!titulaires.length || typeof slotEligible !== 'function' || typeof FAMILIES === 'undefined') return null;
    let juges = null;
    try { juges = typeof staffSheetJudges === 'function' ? staffSheetJudges(club) : null; } catch (e) { juges = null; }
    const note = (p, slot) => { try { return typeof staffSlotNote === 'function' ? staffSlotNote(juges, p, slot) : fitScore(p, FAMILIES[slot]); } catch (e) { return fitScore(p, FAMILIES[slot]); } };
    const libre = p => !(p.injury > 0) && !(p.suspension > 0) && (typeof clubMatchEligible !== 'function' || clubMatchEligible(p))
      && !(typeof CDWorldCareer.clubReleaseOn === 'function' && F.next && CDWorldCareer.clubReleaseOn(s, p.id, F.next.date));
    for (const t of titulaires) {
      const niveau = note(t.p, t.slot);
      const entrants = F.players.filter(p => !xv.includes(p.id) && libre(p) && slotEligible(p, t.slot) && (parJoueur.get(p.id)?.[chiffre] || 0) < t.v)
        .map(p => ({ p, n: note(p, t.slot) })).filter(x => x.n >= niveau - (regle.ecart ?? 2))
        .sort((a, b) => b.n - a.n || String(a.p.id).localeCompare(String(b.p.id)));
      if (!entrants.length) continue;
      const e = entrants[0].p, mots = MOTS_CHIFFRE[chiffre];
      return { sort: String(t.id), sortNom: nomCourt(t.p.name), entre: String(e.id), entreNom: nomCourt(e.name), slot: t.slot,
        chiffre: t.v + ' ' + mots[t.v > 1 ? 1 : 0] };
    }
    return null;
  }
  function pointCrise(s, st, F, d) {
    if (!TYPES.point_crise || s.live) return null;
    const n = F.streak('D'), last = F.season[F.season.length - 1];
    if (n < 3 || !last?.date || last.date < shift(d, -3) || last.date >= d) return null;
    const start = F.season[F.season.length - n], cle = 'point_crise:' + (start.fixtureId || start.date);
    if (st.sent[cle] || st.mails.some(m => m.type === 'point_crise' && m.crise?.cle === cle)) return null;
    const crise = photoCrise(s, F, F.season.slice(-Math.min(n, 6)), n, cle);
    const resume = crise.indicateurs.map(x => x.label + ' ' + x.affiche + (x.eux !== null ? ' (eux ' + x.eux + ')' : '')).join(' · ');
    st.sent[cle] = d;
    const nf = (TYPES.point_crise.formulations || []).length || 1;
    st.mails.push({ id: 'mail-' + (++st.seq), type: 'point_crise', date: d, f: hash(d + '|' + s.club + '|' + cle) % nf,
      vars: sanitize({ defaites: n, nombre: NOMBRES[n] || String(n), gabi: crise.gabi, resume }), player: null, status: 'info', choice: null, crise });
    return last.fixtureId || last.date;
  }
  // État de chaque levier aujourd'hui (lecture seule) : « fait », « delegue » (tâche confiée au staff), « indisponible »
  // (la commande serait refusée, ou un fait a changé depuis), sinon « libre » avec la commande existante à envoyer.
  function actionsCrise(s, c) {
    const club = s.clubs[s.club], joueur = id => club?.players?.find(p => p.id === id) || null, dl = s.manager?.delegation || {};
    const enMatch = !!s.live, fini = s.phase === 'ended', out = [];
    const ligne = (id, titre, texte, bouton, ecran, etat, motif, commande) => {
      if (etat === 'libre' && motif) etat = 'indisponible';
      out.push({ id, titre, texte, bouton: etat === 'delegue' ? 'Voir' : bouton, etat, motif: etat === 'indisponible' ? motif : '', commande: etat === 'libre' ? commande : null, ecran });
    };
    if (c.xv) {
      const x = c.xv, xv = (s.lineup || []).slice(0, 15), e = joueur(x.entre), o = joueur(x.sort), slot = xv.indexOf(x.sort);
      const delegue = dl.lineup === true || (typeof feuilleMode === 'function' && feuilleMode() === 'staff');
      const selection = e && typeof feuilleMode === 'function' && feuilleMode() !== 'historique' && typeof CDWorldCareer.clubReleaseOn === 'function' && CDWorldCareer.clubReleaseOn(s, e.id);
      const motif = !e ? x.entreNom + ' a quitté le club' : e.injury > 0 ? x.entreNom + ' est blessé' : e.suspension > 0 ? x.entreNom + ' est suspendu' : selection ? x.entreNom + ' est en sélection'
        : !o ? x.sortNom + ' a quitté le club' : slot < 0 ? x.sortNom + ' n’est plus dans le XV' : enMatch ? 'Match en cours' : fini ? 'Saison terminée' : '';
      ligne('xv', 'Le XV', x.entreNom + ' pour ' + x.sortNom + ' · ' + x.chiffre, 'Changer', 'Composition', xv.includes(x.entre) ? 'fait' : delegue ? 'delegue' : 'libre', motif,
        { name: 'set_lineup', payload: { slot, playerId: x.entre } });
    }
    if (c.focus) {
      const motif = s.trained ? 'Séance déjà faite' : enMatch ? 'Match en cours' : fini ? 'Saison terminée' : s.collectivePrepVersion !== 1 ? 'Thème de semaine indisponible' : '';
      ligne('entrainement', 'L’entraînement', (c.focus === 'defence' ? 'Défense' : 'Conquête') + ' · fatigue +4', 'Régler', 'Entraînement',
        s.collectiveFocus === c.focus ? 'fait' : dl.training === true || dl.seances === true ? 'delegue' : 'libre', motif, { name: 'set_collective_focus', payload: { focus: c.focus } });
    }
    if (c.plan) {
      const attaque = typeof TACTICS !== 'undefined' && Object.hasOwn(TACTICS, s.tactic) ? s.tactic : 'equilibre';
      ligne('plan', 'Le plan de jeu', 'Glissée prudente · moins de pénalités', 'Adopter', 'Tactique', s.defence === 'prudente' ? 'fait' : 'libre',
        enMatch ? 'Match en cours' : fini ? 'Saison terminée' : '', { name: 'set_tactics', payload: { attack: attaque, defense: 'prudente' } });
    }
    let g = null;
    try { g = nativeSystems.domain('conversationsGroupe')?.project() || null; } catch (e) { g = null; }
    const reunions = g?.reunions || [], r = reunions.find(x => x.sujet === 'repartir') || reunions[0] || null;
    const tenue = typeof v39Active === 'function' && typeof v39Week === 'function' && v39Active() && s.v39?.lastTalk === v39Week();
    const motif = s.live && !s.live.finished ? 'Match en cours' : g?.courante && !g.courante.fin ? 'Réunion déjà ouverte' : 'Pas de réunion possible cette semaine';
    ligne('vestiaire', 'Le vestiaire', 'Moral ' + Math.round(s.morale ?? 70) + ' · effet léger', 'Réunir', 'Vestiaire', tenue ? 'fait' : 'libre', r && !(s.live && !s.live.finished) ? '' : motif,
      r ? { name: 'conversation_groupe_ouvrir', payload: { context: g.context, invitation: r.invitation } } : null);
    return out;
  }
  // ------------------------------------------------------------------ une défaite laisse une histoire (19/12/2026)
  // Après une défaite marquante (derby perdu, défaite de trois points ou moins, défaite lourde, joueur blessé dans le match, deuxième
  // défaite de suite), UN fil d'histoire avance, une seule fois par défaite et au plus tous les `intervalle` jours : un mot de celui
  // qui parle (capitaine, jeune resté en jeu jusqu'au bout, service médical) tiré des faits du match, et un souvenir ajouté à la
  // mémoire du club (S.memoireClub.souvenirs). Rien sur une victoire ou un nul ; la 3e défaite de suite garde le point de crise
  // (le souvenir seul est alors écrit). Hors quotas, sans réponse, sans tirage. Journal d'avant `defaiteRecit` : rien d'écrit.
  const defaiteAncienne = () => globalThis.nativeAncienDefaiteRecit === true;
  // Plafond du jour (cadence.maxParJour) : le récit de défaite compte parmi les mails du jour, comme les lettres du conseil
  // (defis-conseil.cjs) ; ligne de journal sans marque « plafondRecit » : il passait en plus des autres (jusqu'à 4 le même jour).
  const plafondAncien = () => globalThis.nativeAncienPlafondRecit === true;
  // Décision de Léo (22/12/2026) : « on peut retirer la limite ». Une carrière créée depuis porte S.courrierSansLimite (posé à la
  // création seulement, worker.cjs ; marque « courrierSansLimite » sur la ligne new_career du journal) : plus aucun plafond de mails
  // par jour, ni pour la tournée, ni pour le récit de défaite, ni pour les lettres du conseil (defis-conseil.cjs). Version 2 (marque
  // « courrierSansPlafond », 23/12/2026 : « aucune lettre évincée ») : ni plafond par semaine, ni « un joueur n'écrit qu'une fois par jour »
  // (receive) ; seuls restent les délais de repos des types. Version 1 (carrières créées entre les deux) : ces deux règles restent, le
  // plafond par semaine pour les seuls courriers sans décision (aDecision). Carrière sans ce marqueur (commencée avant) : cadence.maxParJour, comme avant.
  const plafondJour = s => obj(s?.courrierSansLimite) ? Infinity : (C.maxParJour ?? 3);
  const mailsDuJour = (st, d) => st.mails.filter(m => m.date === d).length;
  function genreDefaite(F, r, blesse) {
    const ecart = r.them - r.us;
    if (F.derby(r.opp)) return 'rival';
    if (ecart <= (TYPES.defaite_recit.seuils?.suspense ?? 3)) return 'suspense';
    if (ecart >= (TYPES.defaite_recit.seuils?.lourde ?? 20)) return 'lourde';
    if (blesse) return 'blessure';
    if (F.streak('D') >= 2) return 'serie';
    return null;
  }
  // `soir` : le soir même du match (observe), une fois les fiches de nos joueurs écrites ; sinon les jours suivants (réception du jour).
  function recitDefaite(s, st, F, d, crise, soir = false) {
    const t = TYPES.defaite_recit;
    if (!t || F.streak('D') < 1 || (soir ? s.live && !s.live.finished : s.live)) return false;
    const r = F.season[F.season.length - 1];
    if (!r?.date || r.date < shift(d, -3) || (soir ? r.date !== d : r.date >= d) || !(r.us < r.them)) return false;
    const cle = 'defaite_recit:' + (r.fixtureId || r.date);
    if (st.sent[cle]) return false;
    // Joueurs de ce match (fiches de nos joueurs) : qui a joué, qui est touché, qui est jeune.
    if (soir && !lignesDuMatch(s, r).length) return false;
    const joues = lignesDuMatch(s, r).map(([id, row]) => ({ p: F.byId.get(id), minutes: Number(row[3]) || 0 })).filter(x => x.p && x.minutes > 0);
    const blesse = joues.filter(x => x.p.injury > 0).sort((a, b) => b.minutes - a.minutes || String(a.p.id).localeCompare(String(b.p.id)))[0]?.p || null;
    const genre = genreDefaite(F, r, !!blesse);
    if (!genre) return false;
    if (t.intervalle && st.memo.lastType?.defaite_recit && d < shift(st.memo.lastType.defaite_recit, t.intervalle)) return false;
    // Boîte déjà pleine ce jour : le récit attend la réception du lendemain (fenêtre de trois jours après le match).
    if (!crise && !plafondAncien() && mailsDuJour(st, d) >= plafondJour(s)) return false;
    const adversaire = F.name(r.opp), score = r.us + '-' + r.them, cap = captain(F);
    const jeune = genre === 'suspense' ? joues.filter(x => (Number(x.p.age) || 99) <= 22 && x.minutes >= 40).sort((a, b) => b.minutes - a.minutes || String(a.p.id).localeCompare(String(b.p.id)))[0]?.p || null : null;
    // Qui parle : le jeune resté jusqu'au bout, le service médical pour une blessure, sinon le capitaine (jamais un blessé qui parle d'un autre).
    const role = jeune ? 'jeune' : genre === 'blessure' ? 'staff' : cap ? 'capitaine' : 'staff';
    const auteur = role === 'jeune' ? jeune : role === 'capitaine' ? cap : null;
    const formes = (t.formulations || []).map((x, i) => ({ x, i })).filter(({ x }) => x.genre === genre && (x.role || role) === role);
    const choix = formes;
    if (!choix.length) return false;
    st.sent[cle] = d;
    (st.memo.lastType ??= {}).defaite_recit = d;
    const f = choix[hash(d + '|' + s.club + '|' + cle) % choix.length].i;
    const concerne = genre === 'blessure' ? blesse : auteur;
    const id = 'mail-' + (++st.seq);
    if (!crise) st.mails.push({ id, type: 'defaite_recit', date: d, f, player: concerne?.id ?? null, status: 'info', choice: null,
      vars: sanitize({ genre, role, auteur: auteur?.name || t.expediteurStaff || 'Le service médical', joueur: concerne?.name || '', adversaire, score, pour: r.us, contre: r.them, club: s.club, adv: r.opp }) });
    const memoire = nativeSystems.domain('memoireClub');
    if (memoire?.souvenir) memoire.souvenir(s, { saison: s.season, date: r.date, adversaire: r.opp, pour: r.us, contre: r.them, genre, joueur: concerne ? { id: String(concerne.id), nom: String(concerne.name || '').slice(0, 120) } : null, mail: crise ? '' : id });
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }
  // Le soir du match : le récit de la défaite arrive tout de suite (après-match et Réception). La 3e défaite de suite garde le point
  // de crise du lendemain : le souvenir seul est écrit. Sans effet avant la première réception ni sur les journaux d'avant.
  function annoncerRecit(s, commande) {
    if (defaiteAncienne() || commande === 'set_tactics' || !obj(s.clubMail) || !TYPES.defaite_recit || s.national?.role?.club === false) return false;
    const d = todayOf(s), st = s.clubMail;
    if (!date(d) || st.last === null) return false;
    const F = facts(s, d);
    return recitDefaite(s, st, F, d, F.streak('D') >= 3, true);
  }
  // Série de défaites en cours (saison) et son point de crise, s'il a été écrit : les répliques de Gabi s'y rangent.
  function criseEnCours(s) {
    const st = s.clubMail;
    if (!obj(st) || !Array.isArray(st.mails)) return null;
    const rows = (s.history || []).filter(r => Array.isArray(r.pair) && r.pair.includes(s.club) && Array.isArray(r.score) && (r.season ?? s.season) === s.season);
    let n = 0;
    for (let i = rows.length - 1; i >= 0; i--) { const k = rows[i].pair.indexOf(s.club); if (rows[i].score[k] < rows[i].score[1 - k]) n++; else break; }
    if (n < 3) return null;
    const start = rows[rows.length - n], cle = 'point_crise:' + (start.fixtureId || start.date);
    const m = st.mails.findLast(x => x.type === 'point_crise' && x.crise?.cle === cle);
    return m ? { mail: m.id, defaites: n, gabi: m.crise.gabi } : null;
  }

  // Cadres du club du manager sur le départ (même règle que Club › Histoire › Légendes), d'après la mémoire des joueurs
  // et les totaux de carrière pour le club.
  function partants(s) {
    const releve = nativeSystems.domain('memoireJoueurs')?.project();
    if (!releve) return { releve: null, liste: [] };
    const totaux = nativeSystems.domain('recordsClubReleve')?.project();
    const matchs = new Map(Object.entries(nativeClubMailAvantCarriere[String(releve.club)] || {}));
    if (totaux?.type === 'club' && totaux.club === releve.club) for (const [id, , joues] of totaux.totaux || [])
      matchs.set(id, !matchs.has(id) ? joues : matchs.get(id) === null ? null : matchs.get(id) + joues);
    return { releve, liste: nativeClubMailCadresPartants(releve, matchs, nativeClubMailCadre) };
  }
  // Dépôts directs (adieux, débuts, caps) : jamais deux fois de suite la même formulation, comme dans la tournée du jour. Le dernier
  // mail du type dans la boîte fait foi. Ligne de journal sans marque « formulationDepots » : formulation tirée sans regarder.
  const formulationSuivante = (st, type, f) => {
    const n = TYPES[type].formulations.length;
    return n > 1 && globalThis.nativeAncienFormulationDepots !== true && st.mails.findLast(m => m.type === type)?.f === f ? (f + 1) % n : f;
  };
  // Courrier « Les adieux de … » : une fois le dernier match à domicile de la saison joué, un par cadre qui part (la scène
  // existe alors). Hors quotas, sans tirage ; n'écrit que la boîte. Journal d'avant le marqueur adieuxCourrier : rien.
  function annoncerAdieux(s, commande) {
    if (globalThis.nativeAncienAdieux === true || commande === 'set_tactics' || !obj(s.clubMail) || !TYPES.adieux) return false;
    const memoire = nativeSystems.domain('memoireJoueurs'), d = todayOf(s), st = s.clubMail;
    if (!date(d) || s.national?.role?.club === false || memoire?.dernierDomicile?.(s)?.dernier !== true) return false;
    const { releve, liste } = partants(s);
    let ecrit = false;
    for (const [id, motif] of liste) {
      const key = 'adieux:' + s.season + ':' + id;
      if (st.sent[key] || st.mails.some(m => m.type === 'adieux' && m.player === id && m.vars.saison === s.season)) continue;
      const fiche = releve.fiches.find(f => f[0] === id);
      if (!fiche) continue;
      st.sent[key] = d;
      st.mails.push({ id: 'mail-' + (++st.seq), type: 'adieux', date: d, f: formulationSuivante(st, 'adieux', hash(key) % TYPES.adieux.formulations.length),
        vars: sanitize({ joueur: fiche[1], saison: s.season, motif: motif === 'retraite' ? 'Il raccroche les crampons.' : 'Son contrat s’achève.' }),
        player: id, status: 'info', choice: null });
      ecrit = true;
    }
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return ecrit;
  }
  // Courrier « Les débuts d'un jeune » (maquette B, 14/12/2026) : un jeune formé au club vit un premier moment (journal
  // `debuts` de la mémoire des joueurs : convocation, titularisation, essai). Un seul courrier par joueur et par match, le
  // plus fort des moments nouveaux ; hors quotas, sans tirage, n'écrit que la boîte. Journal d'avant `debutsJeune` : rien.
  const MOMENTS_DEBUT = { 1: 'Première convocation', 2: 'Première titularisation', 3: 'Premier essai' };
  function annoncerDebuts(s, commande) {
    if (globalThis.nativeAncienDebuts === true || commande === 'set_tactics' || !obj(s.clubMail) || !TYPES.debut_jeune) return false;
    const d = todayOf(s), st = s.clubMail;
    if (!date(d) || s.national?.role?.club === false) return false;
    const releve = nativeSystems.domain('memoireJoueurs')?.project();
    if (!releve?.debuts?.length) return false;
    // Moments pas encore annoncés, groupés par joueur et semaine du match.
    const groupes = new Map();
    for (const e of releve.debuts) {
      const [id, moment, saison, semaine] = e;
      if (saison !== s.season || st.sent['debut:' + id + ':' + moment]) continue;
      const k = id + '|' + semaine;
      (groupes.get(k) || groupes.set(k, []).get(k)).push(e);
    }
    let ecrit = false;
    for (const lignes of groupes.values()) {
      const e = lignes.reduce((a, b) => b[1] > a[1] ? b : a), fiche = releve.fiches.find(f => f[0] === e[0]);
      // Marqué annoncé seulement si le courrier est écrit : sans identité connue, l'annonce attend (jamais perdue).
      if (!fiche) continue;
      for (const x of lignes) st.sent['debut:' + x[0] + ':' + x[1]] = d;
      st.mails.push({ id: 'mail-' + (++st.seq), type: 'debut_jeune', date: d, f: formulationSuivante(st, 'debut_jeune', hash('debut:' + e[0] + ':' + e[1]) % TYPES.debut_jeune.formulations.length),
        vars: sanitize({ joueur: fiche[1], moment: MOMENTS_DEBUT[e[1]], genre: e[1], poste: fiche[2] ?? '', age: fiche[3] ?? '', club: s.club,
          detail: [e[1] === 3 && e[4] !== null ? e[4] + 'e minute' : null, e[5] + '-' + e[6], s.clubs?.[e[7]]?.name ? 'face à ' + s.clubs[e[7]].name : null].filter(Boolean).join(' · ') }),
        player: e[0], status: 'info', choice: null });
      ecrit = true;
    }
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return ecrit;
  }
  // Courrier « à savoir » d'un cap (chantier progrès visibles, 19/12/2026) : un joueur de NOTRE club franchit un palier de
  // lettre vers le haut (caps-joueurs.cjs). Rare : un seul courrier par quinzaine, le plus net (plus de crans, puis le plus
  // jeune) ; chaque cap (joueur + lettre atteinte) n'est jamais annoncé deux fois, même ceux qu'on a laissés de côté.
  // Hors quotas, sans tirage, n'écrit que la boîte. Journal d'avant `capsJoueur` : rien.
  const INTERVALLE_CAPS = 14;
  function annoncerCaps(s, commande) {
    if (globalThis.nativeAncienCaps === true || commande === 'set_tactics' || !obj(s.clubMail) || !TYPES.cap_joueur) return false;
    const d = todayOf(s), st = s.clubMail;
    if (!date(d) || s.national?.role?.club === false || typeof CDCapsJoueurs === 'undefined') return false;
    const nouveaux = Object.values(CDCapsJoueurs.pourClub(s, true)).filter(c => c.sens === 1 && !st.sent['cap:' + c.id + ':' + c.vers]);
    if (!nouveaux.length) return false;
    const joueurs = new Map((s.clubs?.[s.club]?.players || []).map(p => [p.id, p]));
    for (const c of nouveaux) st.sent['cap:' + c.id + ':' + c.vers] = d;
    const dernier = st.sent['cap:dernier'];
    if (dernier && (Date.parse(d + 'T00:00:00Z') - Date.parse(dernier + 'T00:00:00Z')) / 86400000 < INTERVALLE_CAPS) return true;
    const choisi = nouveaux.map(c => ({ c, p: joueurs.get(c.id) })).filter(x => x.p)
      .sort((a, b) => b.c.crans - a.c.crans || (a.p.age ?? 99) - (b.p.age ?? 99) || (a.c.id < b.c.id ? -1 : 1))[0];
    if (!choisi) return true;
    const { c, p } = choisi;
    st.sent['cap:dernier'] = d;
    st.mails.push({ id: 'mail-' + (++st.seq), type: 'cap_joueur', date: d, f: formulationSuivante(st, 'cap_joueur', hash('cap:' + c.id + ':' + c.vers) % TYPES.cap_joueur.formulations.length),
      vars: sanitize({ joueur: p.name, lettre: c.vers, poste: p.fam ?? p.pos ?? '', age: p.age ?? '' }), player: c.id, status: 'info', choice: null });
    const max = C.boite ?? 160;
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }
  // Un cadre prolongé après l'annonce ne fait plus ses adieux : son courrier de la saison n'est plus montré.
  function sansAdieuxAnnules(s, mails) {
    if (!mails.some(m => m.type === 'adieux' && m.vars.saison === s.season)) return mails;
    const restent = new Set(partants(s).liste.map(x => x[0]));
    return mails.filter(m => m.type !== 'adieux' || m.vars.saison !== s.season || restent.has(m.player));
  }

  function observe(commande) {
    if (typeof S === 'undefined' || !S || !world(S) || pending(S)) return false;
    // Avant le garde « saison terminée » : la finale est souvent le dernier match de la saison.
    const bilan = bilanChampionnat(S), adieux = annoncerAdieux(S, commande), debuts = annoncerDebuts(S, commande), caps = annoncerCaps(S, commande), recit = annoncerRecit(S, commande);
    if (S.phase === 'ended') return bilan || adieux || debuts || caps || recit;
    const d = todayOf(S);
    typeInjuries(S, d);
    if (!date(d) || S.clubMail?.last === d) return recit;
    // Nouveau jour : le médecin recale d'abord les disponibilités des joueurs en protocole commotion (tous les clubs),
    // puis le courrier du jour est reçu (la réception elle-même n'écrit que la boîte).
    if (!(S.live && !S.live.finished)) commotionApi()?.syncAt(S, d);
    settleDiscipline(S, d);
    receive(S, d);
    return true;
  }

  function migrerSignaturesLibres(s) {
    // Les premiers courriers de signature libre notaient l'absence de vendeur par -1.
    if (!Array.isArray(s?.clubMail?.mails)) return;
    for (const m of s.clubMail.mails) if (m?.type === 'affaire_signature_libre' && m.club === -1) delete m.club;
  }

  function validate(s) {
    check(!s || s.courrierSansLimite === undefined || (obj(s.courrierSansLimite) && [1, 2].includes(s.courrierSansLimite.version) && Object.keys(s.courrierSansLimite).length === 1), 'marqueur du courrier sans limite invalide');
    if (!s || s.clubMail === undefined) return true;
    const st = s.clubMail;
    check(obj(st) && st.version === 1 && int(st.seq, 0, 1e9) && (st.last === null || date(st.last)) && Array.isArray(st.mails) && st.mails.length <= (C.boite ?? 160) && obj(st.sent) && Array.isArray(st.suites) && obj(st.memo), 'boîte invalide');
    const ids = new Set();
    for (const m of st.mails) {
      check(obj(m) && /^mail-\d{1,9}$/.test(m.id) && !ids.has(m.id) && Number(m.id.slice(5)) <= st.seq && TYPES[m.type] !== undefined && date(m.date) && int(m.f, 0, 20) && obj(m.vars) && (m.player === null || text(m.player, 180)) && STATUS.includes(m.status), 'mail invalide');
      check(m.status === 'repondu' ? (TYPES[m.type].reponses || []).some(x => x.id === m.choice) : m.choice === null, 'réponse enregistrée invalide');
      check(m.verdict === undefined || text(m.verdict, 200), 'verdict invalide');
      check(m.contrats === undefined || (m.contrats === 1 && TYPES[m.type].declencheur === 'ds_contrats'), 'version du courrier invalide');
      check(m.delegue === undefined || (m.delegue === true && m.status === 'repondu'), 'délégation invalide');
      check(m.club === undefined || int(m.club, 0, 1e9) || text(m.club, 40), 'club du mail invalide');
      check(m.affaire === undefined || text(m.affaire, 80), 'affaire du mail invalide');
      check(m.bilan === undefined || (m.type === 'bilan_championnat' && obj(m.bilan) && Array.isArray(m.bilan.xv) && m.bilan.xv.length <= 15 && JSON.stringify(m.bilan).length <= 12000), 'bilan du championnat invalide');
      check(m.crise === undefined || (m.type === 'point_crise' && obj(m.crise) && text(m.crise.cle, 300) && int(m.crise.defaites, 3, 99) && text(m.crise.gabi, 200) && Array.isArray(m.crise.indicateurs) && m.crise.indicateurs.length <= 6
        && m.crise.indicateurs.every(x => obj(x) && LABELS_CRISE[x.id] !== undefined && text(x.affiche, 12) && (x.eux === null || text(x.eux, 12)) && Number.isFinite(x.ratio) && (x.repere === null || Number.isFinite(x.repere)) && ['rouge', 'orange', 'vert'].includes(x.etat))
        && (m.crise.xv === null || (obj(m.crise.xv) && text(m.crise.xv.sort, 180) && text(m.crise.xv.entre, 180) && int(m.crise.xv.slot, 0, 14))) && JSON.stringify(m.crise).length <= 4000), 'point de crise invalide');
      check(m.cartes === undefined || (m.type === 'depart_suivi' && Array.isArray(m.cartes) && m.cartes.length >= 1 && m.cartes.length <= MAX_CARTES_DEPART && m.cartes.every(c => obj(c) && text(c.id, 180) && text(c.name, 120) && text(c.pos, 40) && int(c.age, 0, 80) && (c.niveau === null || Number.isFinite(c.niveau)) && obj(c.look) && Object.keys(c.look).length <= 8 && Object.values(c.look).every(v => typeof v === 'number' ? Number.isFinite(v) : text(v, 300)))), 'cartes du courrier invalides');
      for (const [k, v] of Object.entries(m.vars)) {
        const multiline = (m.type === 'ds_staff' && k === 'resume') || (m.type === 'veille_derby' && k === 'rappel');
        check(typeof v === 'number' ? Number.isFinite(v) : text(v, 400, multiline), 'variable invalide');
      }
      ids.add(m.id);
    }
    for (const club of Object.values(s.clubs || {})) for (const p of club?.players || []) {
      check(p.injuryType === undefined || (text(p.injuryType, 40) && BL.types?.[p.injuryType] !== undefined), 'type de blessure invalide');
      check(p.injuryCause === undefined || CAUSES.includes(p.injuryCause), 'cause de blessure invalide');
      check(p.injuryOrigin === undefined || (obj(p.injuryOrigin) && CAUSES.includes(p.injuryOrigin.type) && (p.injuryOrigin.fixtureId === undefined || p.injuryOrigin.fixtureId === null || text(String(p.injuryOrigin.fixtureId), 120)) && (p.injuryOrigin.oppName === undefined || p.injuryOrigin.oppName === null || text(p.injuryOrigin.oppName, 120))), 'origine de blessure invalide');
      check(p.injuryDate === undefined || date(p.injuryDate), 'date de blessure invalide');
      check(p.injuryRelapse === undefined || int(p.injuryRelapse, 0, 100), 'risque de rechute invalide');
    }
    for (const su of st.suites) check(obj(su) && TYPES[su.type] !== undefined && date(su.date) && text(su.key, 200) && (su.player === null || su.player === undefined || text(su.player, 180)) && obj(su.vars), 'suite invalide');
    check(st.suites.filter(su => su.type !== 'verdict_appel').length <= MAX_SUITES_ORDINAIRES, 'boîte invalide');
    for (const [k, v] of Object.entries(st.sent)) check(text(k, 300) && date(v), 'mémoire invalide');
    const signatures = st.memo.signatures;
    check(signatures === undefined || Array.isArray(signatures) && signatures.every(k => text(k, 300) && /^affaire_signature(?:_libre)?:sig:/.test(k)), 'mémoire des signatures invalide');
    return true;
  }

  // Courrier déposé par un autre système le jour même (imprevus-carriere.cjs) ; `cle` : une seule fois. Lettres du conseil
  // (renvoi-manager.cjs) : `varie`, une formulation différente de la précédente ; `attente`, réponse attendue ; `club`, club cité.
  function deposer(s, type, cle, vars, { varie = false, attente = false, club = null } = {}) {
    if (!TYPES[type] || !world(s)) return false;
    const d = todayOf(s), st = ensure(s), key = type + ':' + cle;
    if (!date(d) || st.sent[key]) return false;
    st.sent[key] = d;
    const n = TYPES[type].formulations.length;
    let f = varie ? hash(d + '|' + s.club + '|' + key) % n : 0;
    if (varie) { if (n > 1 && st.memo.lastF[type] === f) f = (f + 1) % n; st.memo.lastF[type] = f; }
    st.mails.push({ id: 'mail-' + (++st.seq), type, date: d, f, vars: sanitize(vars), player: null, ...(club === null ? {} : { club }), status: attente ? 'nouveau' : 'info', choice: null });
    while (st.mails.length > (C.boite ?? 160)) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }

  // Convoité déjà prévenu cette saison ? null quand cette carrière ne reçoit pas de courrier (cadence hebdomadaire).
  function conviteAnnonce(s, id) {
    if (!world(s) || !obj(s.clubMail) || !date(s.clubMail.last)) return null;
    return !!s.clubMail.sent['jeune_convoite:' + id + ':' + s.season];
  }
  // Lettre du directeur du centre après le départ d'un jeune convoité (academy.cjs, bascule de saison).
  function deposerJeuneParti(s, cle, vars, club) {
    if (!TYPES.jeune_parti || !world(s)) return false;
    const d = (typeof CDPreseason !== 'undefined' ? CDPreseason.pending(s)?.today : null) || todayOf(s), st = ensure(s), key = 'jeune_parti:' + cle;
    if (!date(d) || st.sent[key]) return false;
    st.sent[key] = d;
    st.mails.push({ id: 'mail-' + (++st.seq), type: 'jeune_parti', date: d, f: hash(key) % TYPES.jeune_parti.formulations.length, vars: sanitize(vars), player: null, club, status: 'info', choice: null });
    while (st.mails.length > (C.boite ?? 160)) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }

  // Lettre du responsable du recrutement quand des joueurs suivis quittent le circuit (liste-suivi.cjs) : une seule lettre,
  // une carte par joueur (portrait, poste, âge, Niveau du staff relevés avant leur départ). Vrai si la lettre est écrite
  // ou déjà écrite ; faux sans date de courrier (les joueurs restent suivis jusqu'au relevé suivant) ; null quand cette
  // carrière n'a pas de courrier du club (cadence hebdomadaire d'avant) : le joueur sort alors sans lettre.
  function deposerDeparts(s, cartes) {
    if (!TYPES.depart_suivi || !world(s) || !Array.isArray(cartes) || !cartes.length) return null;
    // Jour vu par le joueur : en pré-saison, la date de la pré-saison (comme « Continuer » et le courrier du médecin), jamais le jour du calendrier du monde, qui est en avance.
    const d = (typeof CDPreseason !== 'undefined' ? CDPreseason.pending(s)?.today : null) || todayOf(s), st = ensure(s);
    if (!date(d)) return false;
    const liste = cartes.slice(0, MAX_CARTES_DEPART), key = 'depart_suivi:' + d + ':' + (hash(liste.map(c => c.id).join('|')) >>> 0);
    if (st.sent[key]) return true;
    st.sent[key] = d;
    st.mails.push({ id: 'mail-' + (++st.seq), type: 'depart_suivi', date: d, f: liste.length === 1 ? hash(key) % 2 : 2 + hash(key) % 2,
      vars: sanitize({ joueur: liste[0].name, n: liste.length }), player: null, status: 'info', choice: null,
      cartes: liste.map(c => ({ id: String(c.id), name: String(c.name ?? '').slice(0, 120), pos: String(c.pos ?? '').slice(0, 40), age: Number.isSafeInteger(c.age) && c.age >= 0 && c.age <= 80 ? c.age : 0,
        niveau: Number.isFinite(c.niveau) ? c.niveau : null, look: obj(c.look) ? Object.fromEntries(Object.entries(c.look).filter(([, v]) => typeof v === 'number' ? Number.isFinite(v) : typeof v === 'string' && v.length <= 300).slice(0, 8)) : {} })) });
    while (st.mails.length > (C.boite ?? 160)) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }
  // Cartes montrées par la lettre : le Niveau reste masqué en mode « fourchette », comme partout.
  const cartesDuMail = (s, m) => (m.cartes || []).map(c => ({ id: c.id, name: c.name, pos: c.pos, age: c.age, look: c.look,
    ...(c.niveau !== null && s.qualitesJoueurs?.mode !== 'fourchette' ? { niveauCalcule: { niveau: c.niveau } } : {}) }));

  // `recevoir(s, d)` : réception sur un état donné (tests : une réception n'écrit que la boîte).
  // Origine de la blessure, enregistrée sur le joueur AU MOMENT où elle survient (demande de Léo, 18/11/2026) :
  // le bulletin la lit là (causeText), sans dépendre du journal du club. Entraînement hebdomadaire (trainWeek) et
  // rencontre jouée (applyMatchInjuries : id de la rencontre, adversaire, lieu, score) ; la rechute se pose dans
  // typeInjuries. Seul le club géré est suivi ; les moteurs de match et d'entraînement ne sont pas modifiés.
  function matchOrigin(st, l, side) {
    const opp = l.pair[1 - side];
    const fx = (st.worldMode?.fixtures || []).find(f => f.homeId === l.pair[0] && f.awayId === l.pair[1] && f.week === st.round) || null;
    const named = st.clubs?.[opp]?.name || fx?.[side === 0 ? 'awayName' : 'homeName'] || null;
    return { type: 'match', fixtureId: fx?.id ?? null, opp, oppName: named, home: side === 0, neutral: !!fx?.neutral, us: Number(l.score?.[side]) || 0, them: Number(l.score?.[1 - side]) || 0, date: date(fx?.date) ? fx.date : null, season: st.season ?? null, round: st.round ?? null };
  }
  function installHooks() {
    const ownState = () => { const st = typeof S === 'undefined' ? null : S; return st && st.clubs?.[st.club]?.players ? st : null; };
    const healthy = st => new Map(st.clubs[st.club].players.map(p => [p.id, !(Number(p.injury) > 0)]));
    const recordNew = (st, before, origin) => { for (const p of st.clubs[st.club].players) if (Number(p.injury) > 0 && before.get(p.id) === true) p.injuryOrigin = { ...origin }; };
    if (typeof trainWeek === 'function' && !trainWeek.__injuryOrigin) {
      const prior = trainWeek, wrapped = function () {
        const st = ownState(), before = st && !st.trained ? healthy(st) : null;
        const result = prior.apply(this, arguments);
        if (before && st === ownState()) recordNew(st, before, { type: 'entrainement', season: st.season ?? null, round: st.round ?? null });
        return result;
      };
      Object.assign(wrapped, prior); wrapped.__injuryOrigin = true; trainWeek = wrapped;
    }
    if (typeof applyMatchInjuries === 'function' && !applyMatchInjuries.__injuryOrigin) {
      const prior = applyMatchInjuries, wrapped = function (l) {
        const st = ownState(), side = st && l && Array.isArray(l.pair) && !l.injuriesApplied ? l.pair.indexOf(st.club) : -1;
        const before = side >= 0 ? healthy(st) : null;
        const result = prior.apply(this, arguments);
        if (before && st === ownState()) recordNew(st, before, matchOrigin(st, l, side));
        return result;
      };
      Object.assign(wrapped, prior); wrapped.__injuryOrigin = true; applyMatchInjuries = wrapped;
    }
    if (typeof managerMobilityOnSeasonStart === 'function' && !managerMobilityOnSeasonStart.__courrierMutation) {
      const prior = managerMobilityOnSeasonStart, wrapped = function () {
        const st = typeof S === 'undefined' ? null : S, ancien = st?.club;
        const result = prior.apply(this, arguments);
        if (st && typeof S !== 'undefined' && S === st && st.club !== ancien) quitterClub(st, ancien);
        return result;
      };
      Object.assign(wrapped, prior); wrapped.__courrierMutation = true; managerMobilityOnSeasonStart = wrapped;
    }
    return true;
  }
  return { project, validate, execute, observe, deposer, quitter: s => quitterClub(s, s.club, true), conviteAnnonce, deposerJeuneParti, deposerDeparts, plafondJour, stops, recus, installHooks, migrerSignaturesLibres, recevoir: (s, d) => receive(s, d), bilan: s => bilanChampionnat(s), adjoint: (s, id, refus) => { const m = s?.clubMail?.mails?.find(x => x.id === id); return adjoint(s, m, r => !unavailable(s, m, r) && !refus?.(r))?.id ?? null; }, genre, blessures: { typer: typeInjuries, type: injuryKind, risque: relapseRisk, rechute: relapseChance, effets: effectText, cause: causeText } };
}

module.exports = { files, commands, factory, prelude, DATA };
