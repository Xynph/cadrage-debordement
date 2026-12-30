'use strict';
// Courrier du club : mémoire longue (marque `memoireLongue`, 30/12/2026). Deux parts :
//  - noterMoments : les beaux moments du club, gardés au moment où ils arrivent dans S.memoireClub.moments (memoire-club.cjs) :
//    titre, record du club, première sélection d'un joueur, victoire marquante (derby, large, arrachée). La montée est notée au
//    passage de saison (memoire-club.cjs). Aucun courrier, aucun tirage ;
//  - souvenirLong : le fait que raconte la lettre « Il y a un an / deux / trois / cinq ans ». Programme de la saison refait
//    chaque jour à partir de la seule mémoire : les plus beaux faits d'abord, bien espacés, jamais deux fois le même.
//    Rareté (club-mail.json, souvenir.rarete) : `saison` lettres par saison, dont `unAn` au plus sur la saison passée et
//    `ordinaires` au plus sur une arrivée, un départ ou une première convocation. Variété : une seule lettre par sorte de fait et par
//    saison, une sorte racontée la saison passée après les autres, un seul fait de deux, trois ou cinq ans chacun (`match` au plus sur un match), et une tournure ne revient que lorsque les autres de sa sorte ont toutes servi.
// Injecté dans la machine virtuelle par le prelude de club-mail.cjs, comme courrier-crise.cjs : aucun `require` ici.
function souvenirs(outils) {
  const { TYPES, date, facts, hash, obj, semaineMonde, shift, todayOf, lignesDuMatch, MOMENTS_SOUVENIR, MOTIFS_DEPART } = outils;
  const longueAncienne = () => globalThis.nativeAncienMemoireLongue === true;
  const EUROPE = ['champions', 'challenge'], ESSAIS = 5, MINUTES = 3, POINTS = 17;
  const TEMPS = { 1: 'Il y a un an', 2: 'Il y a deux ans', 3: 'Il y a trois ans', 5: 'Il y a cinq ans' };
  const POIDS = { titre: 12, montee: 11, record: 10, selection: 9, derby: 8, large: 7, arrachee: 7 };
  const MATCHS = ['derby', 'large', 'arrachee', 'victoire', 'record_equipe'];
  const memoire = () => nativeSystems.domain('memoireClub');
  const nomCompetition = id => nativeClubMailCompetitions[id] || '';
  const nation = code => typeof nativeFacts !== 'undefined' && nativeFacts.nations?.[code]?.[0] || '';

  // ------------------------------------------------------------------ relevé des beaux moments
  function noterMoments(s, commande) {
    if (longueAncienne() || commande === 'set_tactics' || !obj(s.clubMail) || s.clubMail.last === null || s.national?.role?.club === false) return false;
    const d = todayOf(s), m = memoire();
    if (!date(d) || !m?.moment) return false;
    // Dans cet ordre : la finale gagnée appartient au titre, elle ne fait pas une seconde histoire.
    const titre = noterTitres(s, d, m), match = noterVictoire(s, d, m), cape = noterSelections(s, d, m);
    return titre || match || cape;
  }
  function noterTitres(s, d, m) {
    let ecrit = false;
    const w = s.worldMode || {}, sacres = Object.entries(w.leagues || {}).concat(EUROPE.map(id => [id, w.europe?.[id]])).filter(([, l]) => l?.champion === s.club);
    for (const [id] of sacres) {
      const matchs = (s.history || []).filter(r => r.competitionId === id && r.season === s.season && Array.isArray(r.pair) && r.pair.includes(s.club) && date(r.date));
      const finale = matchs.find(r => r.phase === 'final'), dernier = finale || matchs.at(-1);
      const i = finale ? finale.pair.indexOf(s.club) : 0;
      ecrit = m.moment(s, { saison: s.season, semaine: dernier?.week ?? semaineMonde(s), date: dernier?.date ?? d, genre: 'titre', info: id,
        adversaire: finale ? finale.pair[1 - i] : null, pour: finale ? finale.score[i] : null, contre: finale ? finale.score[1 - i] : null }) || ecrit;
    }
    return ecrit;
  }
  function noterVictoire(s, d, m) {
    const recent = r => date(r?.date) && r.date >= shift(d, -3) && r.date <= d && r.pair?.includes(s.club);
    if (!(s.live?.finished && s.live.pair?.includes(s.club)) && !(s.history || []).some(recent)) return false;
    const F = facts(s, d), r = F.season[F.season.length - 1];
    if (!r || !date(r.date) || r.date < shift(d, -3) || r.date > d) return false;
    const fait = { saison: s.season, semaine: (s.history || []).find(h => h.fixtureId && h.fixtureId === r.fixtureId)?.week ?? semaineMonde(s), date: r.date, adversaire: r.opp };
    let ecrit = noterRecordsJoueurs(s, r, fait, m);
    if (!(r.us > r.them)) return ecrit;
    const seuils = TYPES.souvenir.seuils || {}, ecart = r.us - r.them;
    const record = ecart >= (seuils.large ?? 20) ? portee(s, F, r, ecart) : null;
    const genre = record ? 'record' : F.derby(r.opp) ? 'derby' : ecart >= (seuils.large ?? 20) ? 'large' : ecart <= (seuils.arrachee ?? 3) ? 'arrachee' : null;
    if (genre) ecrit = m.moment(s, { ...fait, genre, info: record || '', pour: r.us, contre: r.them }) || ecrit;
    return ecrit;
  }
  // Record de la plus large victoire : « club » s'il bat le record vérifié d'avant la carrière ; « toi » s'il bat toutes les
  // saisons du manager au club (il faut alors les connaître toutes, et au moins une saison close) ; null sinon.
  function portee(s, F, r, ecart) {
    const lignes = (s.memoireClub?.saisons || []).filter(l => l.club === s.club && l.saison < s.season);
    const arrivee = [...(s.managerMobility?.history || [])].reverse().find(h => h?.toClub === s.club)?.arrivalSeason ?? 1;
    if (F.season.some(x => x.date !== r.date && x.us - x.them >= ecart) || lignes.some(l => l.largeVictoire && l.largeVictoire.pour - l.largeVictoire.contre >= ecart)) return null;
    const verifie = nativeClubMailRecords[s.club]?.victoire;
    if (Number.isSafeInteger(verifie) && ecart > verifie) return 'club';
    return s.season > arrivee && lignes.filter(l => l.saison >= arrivee).length === s.season - arrivee ? 'toi' : null;
  }
  // Records de joueur vérifiés d'avant la carrière (matchs, essais, points pour le club), le jour où un autre joueur les dépasse.
  // Mêmes chiffres que Club › Histoire › Records (records-club.cjs) : total d'avant connu + total de la carrière.
  function noterRecordsJoueurs(s, r, fait, m) {
    const records = nativeClubMailRecords[s.club]?.joueurs;
    if (!records) return false;
    const lignes = lignesDuMatch(s, r).filter(([, l]) => Number(l[MINUTES]) > 0);
    const totaux = lignes.length ? nativeSystems.domain('recordsClubReleve')?.project() : null;
    if (totaux?.type !== 'club') return false;
    let ecrit = false;
    for (const [k, col, lire] of [['matchs', 2, () => 1], ['essais', 3, l => Number(l[ESSAIS]) || 0], ['points', 4, l => Number(l[POINTS]) || 0]]) {
      const rec = records[k];
      if (!rec) continue;
      for (const [id, ligne] of lignes) {
        const t = totaux.totaux.find(x => x[0] === id), apport = lire(ligne);
        if (!t || t[col] === null || !apport || id === rec.id) continue;
        const total = (rec.avant?.[id] ?? 0) + t[col];
        if (total > rec.valeur && total - apport <= rec.valeur) ecrit = m.moment(s, { ...fait, genre: 'record', info: k, pour: total, contre: null, joueur: { id, nom: t[1] } }) || ecrit;
      }
    }
    return ecrit;
  }
  // Première sélection : un joueur du club vient de jouer son tout premier match avec son pays. Compte d'avant inconnu : rien.
  function noterSelections(s, d, m) {
    const c = s.national?.career, recentes = (c?.appearances || []).filter(a => a.date >= shift(d, -14) && a.date <= d);
    if (!recentes.length) return false;
    let ecrit = false;
    const siens = new Map([...(s.clubs?.[s.club]?.players || []), ...(s.development?.academy || [])].map(p => [String(p.id), p]));
    for (const a of recentes) for (const brut of a.playedIds) {
      const id = String(brut), p = siens.get(id);
      if (!p || !nation(a.nation)) continue;
      const avant = typeof nativeFacts !== 'undefined' ? nativeFacts.source(id) || {} : {};
      if (avant.seniorCaps > 0 || !Number.isSafeInteger(avant.seniorCaps) && avant.seniorNation) continue;
      if (c.appearances.some(x => x.date < a.date && x.playedIds.includes(brut))) continue;
      if (Object.values(c.archivedCaps || {}).some(b => Object.values(b || {}).some(x => x?.[id] > 0))) continue;
      ecrit = m.moment(s, { saison: s.season, semaine: semaineMonde(s), date: a.date, genre: 'selection', info: String(a.nation), adversaire: null, pour: null, contre: null, joueur: { id, nom: String(p.name || '').slice(0, 120) } }) || ecrit;
    }
    return ecrit;
  }

  // ------------------------------------------------------------------ la lettre
  function souvenirLong(F, t, st) {
    const s = F.s, w = semaineMonde(s), R = t.rarete || {}, fenetre = t.fenetre ?? 2;
    const ecrites = st.memo.souvenirsSaison?.saison === s.season ? st.memo.souvenirsSaison.faits : [];
    if (s.season < 2 || ecrites.length >= (R.saison ?? 4)) return [];
    // Une sorte déjà racontée la saison passée laisse la main aux autres.
    const memo = st.memo.souvenirsSaison, hier = !memo ? [] : memo.saison === s.season ? memo.avant : memo.saison === s.season - 1 ? memo.faits.map(f => f[3]) : [];
    const poids = c => c.prio - (hier.includes(c.vars.sorte) ? 4 : 0);
    const vus = new Set(st.memo.souvenirs || []);
    const libres = faitsAnciens(F, t).filter(c => !vus.has(c.key) && !st.sent['souvenir:' + c.key] && c.vars.semaine >= w - fenetre)
      .sort((a, b) => poids(b) - poids(a) || b.vars.ans - a.vars.ans || (a.key < b.key ? -1 : 1));
    // Programme de la saison : chaque fait prend sa place s'il en reste une, assez loin des autres lettres et d'une autre sorte.
    const pris = ecrites.map(([ans, semaine, ordinaire, sorte]) => ({ ans, semaine, ordinaire, sorte }));
    for (const c of libres) {
      const place = { ans: c.vars.ans, semaine: c.vars.semaine, ordinaire: c.prio < 4 ? 1 : 0, sorte: c.vars.sorte };
      if (pris.length >= (R.saison ?? 4)) break;
      if (place.ans === 1 && pris.filter(x => x.ans === 1).length >= (R.unAn ?? 2)) continue;
      if (place.ans > 1 && pris.some(x => x.ans === place.ans)) continue;
      if (place.ordinaire && pris.filter(x => x.ordinaire).length >= (R.ordinaires ?? 1)) continue;
      if (pris.some(x => x.sorte === place.sorte) || MATCHS.includes(place.sorte) && pris.filter(x => MATCHS.includes(x.sorte)).length >= (R.match ?? 2)) continue;
      if (pris.some(x => Math.abs(x.semaine - place.semaine) < (R.ecart ?? 6))) continue;
      pris.push(place);
      if (Math.abs(place.semaine - w) > fenetre) continue;
      const servis = tournuresServies(t, st, place.sorte);
      const choix = (t.longues?.[place.sorte] || []).map((x, i) => i).filter(i => !servis.includes(i));
      if (!choix.length) return [];
      return [{ key: c.key, ...(c.player ? { player: c.player } : {}), vars: { ...c.vars, tour: choix[hash(s.club + '|' + c.key) % choix.length] }, place: [place.ans, w, place.ordinaire, place.sorte] }];
    }
    return [];
  }
  // Tournures d'une sorte à ne pas reprendre : toutes celles déjà servies, ou la dernière seule quand elles ont toutes servi.
  function tournuresServies(t, st, sorte) {
    const servis = st.memo.souvenirsTextes?.[sorte] || [];
    return servis.length >= (t.longues?.[sorte] || []).length ? servis.slice(-1) : servis;
  }
  // Lettre partie : fait jamais redit, place prise dans la saison, tournure servie.
  function retenirSouvenir(s, t, st, c) {
    const memo = st.memo.souvenirsSaison, ici = memo?.saison === s.season;
    st.memo.souvenirsSaison = { saison: s.season, avant: ici ? memo.avant : memo?.saison === s.season - 1 ? memo.faits.map(f => f[3]) : [], faits: [...(ici ? memo.faits : []), c.place] };
    st.memo.souvenirsTextes = { ...(st.memo.souvenirsTextes || {}), [c.vars.sorte]: [...tournuresServies(t, st, c.vars.sorte), c.vars.tour] };
  }
  // Tous les faits gardés d'il y a 1, 2, 3 et 5 ans, avec leur semaine.
  function faitsAnciens(F, t) {
    const s = F.s, out = [], releve = nativeSystems.domain('memoireJoueurs')?.project() || {};
    const fiches = new Map((releve.fiches || []).map(f => [f[0], f])), partis = new Map((releve.partis || []).map(p => [p[0], p]));
    const present = id => F.byId.has(id) || (s.development?.academy || []).some(p => String(p.id) === id) || (releve.pretes || []).includes(id);
    // Ce que le joueur est devenu : dit seulement quand le jeu le sait.
    const devenir = id => {
      const p = partis.get(id);
      if (present(id) || !p) return '';
      return p[2] ? 'Il a raccroché depuis.' : p[1] === -1 ? 'Il est sans club aujourd’hui.' : F.name(p[1]) ? 'Aujourd’hui, son club s’appelle ' + F.name(p[1]) + '.' : '';
    };
    for (const ans of [1, 2, 3, 5]) {
      const an = s.season - ans;
      if (an < 1) continue;
      const base = { ans, temps: TEMPS[ans], temps_bas: TEMPS[ans].charAt(0).toLowerCase() + TEMPS[ans].slice(1), saison: an };
      const moments = (s.memoireClub?.moments || []).filter(x => x.saison === an && x.club === s.club);
      for (const x of moments) {
        const match = ['derby', 'large', 'arrachee'].includes(x.genre), adversaire = x.adversaire === null ? '' : F.name(x.adversaire), score = x.pour !== null && x.contre !== null ? x.pour + '-' + x.contre : '';
        if (match && !adversaire) continue;
        const vars = { ...base, semaine: x.semaine, genre: match ? 'marquante' : x.genre, sorte: x.genre === 'record' ? x.joueur ? 'record_joueur' : 'record_equipe' : x.genre, info: x.info,
          adversaire, adv: x.adversaire ?? -1, score, pour: x.pour ?? -1, contre: x.contre ?? -1, joueur: x.joueur?.nom || '', detail: '', lien: x.joueur && present(x.joueur.id) ? 'parcours' : 'histoire' };
        const finale = score && adversaire ? 'En finale : ' + score + ' contre ' + adversaire + '.' : '';
        if (x.genre === 'titre' || x.genre === 'montee') {
          vars.competition = nomCompetition(x.info); vars.detail = (x.champion ? 'Avec le titre en prime. ' : '') + finale;
          if (!vars.competition) continue;
        } else if (x.genre === 'selection') { vars.nation = nation(x.info); vars.detail = devenir(x.joueur.id); if (!vars.nation) continue; }
        else if (x.genre === 'record' && x.joueur) { vars.valeur = x.pour + ' ' + x.info; vars.detail = devenir(x.joueur.id); }
        else if (x.genre === 'record') vars.detail = x.info === 'club' ? 'La plus large victoire de l’histoire du club, ce jour-là.' : 'Ta plus large victoire au club, ce jour-là.';
        out.push({ prio: POIDS[x.genre], key: 'm:' + (x.genre === 'selection' ? 'selection:' + x.joueur.id : x.genre + ':' + x.date + ':' + x.info), ...(x.joueur ? { player: x.joueur.id } : {}), vars });
      }
      const g = (s.memoireClub?.saisons || []).find(l => l.saison === an && l.club === s.club)?.largeVictoire;
      if (g && F.name(g.adversaire) && !moments.some(x => x.semaine === g.semaine && x.adversaire === g.adversaire))
        out.push({ prio: 5, key: 'v:' + an, vars: { ...base, genre: 'victoire', sorte: 'victoire', lien: 'histoire', adversaire: F.name(g.adversaire), score: g.pour + '-' + g.contre, adv: g.adversaire, pour: g.pour, contre: g.contre, semaine: g.semaine } });
      for (const [id, moment, saison, semaine, minute, pour, contre, adv, niveau] of releve.debuts || []) {
        const f = fiches.get(id);
        if (saison !== an || !f || !MOMENTS_SOUVENIR[moment]) continue;
        const detail = [moment === 3 && minute !== null ? minute + 'e minute' : null, pour + '-' + contre, F.name(adv) ? 'face à ' + F.name(adv) : null].filter(Boolean).join(' · ');
        out.push({ prio: [0, 3, 4, 6][moment], key: 'd:' + id + ':' + moment, player: id, vars: { ...base, genre: 'debut', sorte: 'debut', lien: present(id) ? 'parcours' : 'histoire', joueur: f[1], moment: MOMENTS_SOUVENIR[moment], moment_bas: MOMENTS_SOUVENIR[moment].toLowerCase(), detail, devenir: devenir(id), moment_id: moment, minute: minute ?? -1, pour, contre, adv, adversaire: F.name(adv) || '', niveau: niveau ?? -1, semaine } });
      }
      const minutes = new Map((releve.saisons || []).filter(l => l[0] === an).flatMap(l => l[2]).map(j => [j[0], j[1]]));
      for (const [saison, sens, id, semaine, , , motif] of releve.mouvements || []) {
        const f = fiches.get(id);
        if (saison !== an || !f) continue;
        if (sens === 1 && motif === 'transfert' && F.byId.has(id)) out.push({ prio: 2, key: 'a:' + id, player: id, vars: { ...base, genre: 'arrivee', sorte: 'arrivee', lien: 'parcours', joueur: f[1], semaine } });
        else if (sens === -1 && MOTIFS_DEPART[motif] && !present(id) && (minutes.get(id) || 0) >= (t.minutesCadre ?? 600))
          out.push({ prio: 1, key: 'p:' + id, player: id, vars: { ...base, genre: 'depart', sorte: 'depart', lien: 'histoire', joueur: f[1], motif: MOTIFS_DEPART[motif], semaine } });
      }
    }
    return out.filter(c => Number.isSafeInteger(c.vars.semaine));
  }
  return { longueAncienne, noterMoments, souvenirLong, retenirSouvenir };
}
module.exports = { souvenirs };
