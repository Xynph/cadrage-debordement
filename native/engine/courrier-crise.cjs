'use strict';
// Courrier du club : point de crise et récit de défaite.
// Code déplacé tel quel de club-mail.cjs (découpage, étape 5) : injecté dans la machine virtuelle par le prelude de club-mail.cjs
// (`crise.toString()`), donc sans `require` ; tout ce qu'il lit vient de `outils` ou des globaux de la VM.

function crise(outils) {
  const { C, placeBoite, D, TYPES, captain, clampN, conditionOf, date, facts, hash, obj, pick, sanitize, shift, todayOf } = outils;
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
  const mailsDuJour = (st, d) => st.mails.filter(m => m.date === d && m.arrivee === undefined).length;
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
    const max = placeBoite(st);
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
  return { criseAncienne, defaiteAncienne, plafondAncien, plafondJour, pointCrise, recitDefaite, actionsCrise, criseEnCours, annoncerRecit, lignesDuMatch, LABELS_CRISE };
}

module.exports = { crise };
