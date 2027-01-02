'use strict';
// Courrier du club : moments de joueurs (adieux, débuts d'un jeune, caps).
// Code déplacé tel quel de club-mail.cjs (découpage, étape 5) : injecté dans la machine virtuelle par le prelude de club-mail.cjs
// (`moments.toString()`), donc sans `require` ; tout ce qu'il lit vient de `outils` ou des globaux de la VM.

function moments(outils) {
  const { placeBoite, TYPES, date, hash, obj, sanitize, todayOf } = outils;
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
    const max = placeBoite(st);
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
    const max = placeBoite(st);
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
    const max = placeBoite(st);
    while (st.mails.length > max) { const i = st.mails.findIndex(m => m.status !== 'nouveau'); st.mails.splice(i < 0 ? 0 : i, 1); }
    return true;
  }
  // Un cadre prolongé après l'annonce ne fait plus ses adieux : son courrier de la saison n'est plus montré.
  function sansAdieuxAnnules(s, mails) {
    if (!mails.some(m => m.type === 'adieux' && m.vars.saison === s.season)) return mails;
    const restent = new Set(partants(s).liste.map(x => x[0]));
    return mails.filter(m => m.type !== 'adieux' || m.vars.saison !== s.season || restent.has(m.player));
  }
  return { annoncerAdieux, annoncerDebuts, annoncerCaps, sansAdieuxAnnules };
}

module.exports = { moments };
