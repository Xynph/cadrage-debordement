'use strict';
// Direct du match de la sélection dirigée (double poste, 11/12/2026, contrat « bulle ») : installé tel quel dans la VM
// (CDSelectionDirect, native-systems.cjs). Le moteur de match ne sait jouer que deux clubs de S.clubs ; le direct de la
// sélection vit donc dans une « bulle » : copie profonde de S prise au coup d'envoi, où les joueurs des deux feuilles sont
// déplacés de leurs clubs vers deux clubs ajoutés en fin de S.clubs (renforts du vivier synthétisés d'un joueur réel de
// même famille), S.club / S.lineup / S.reserves basculés sur la sélection dirigée. Le worker n'entre dans la bulle
// (`entrer` / `sortir`, S basculé) qu'autour des commandes du direct : S réel n'est jamais touché avant la clôture, la
// sauvegarde ne contient jamais la bulle (fermer le jeu = reprise avant le coup d'envoi).
// Clôture (`clore`) : notes du match (homme du match, essais) et effets du match (applyMatchInjuries) calculés dans la
// bulle, puis joueurs réels des deux feuilles recopiés depuis leurs copies (aucun autre effet de la bulle ne sort).
function fabrique() {
  let bulle = null;
  const copie = x => JSON.parse(JSON.stringify(x));
  // Rencontre de la bulle (world-career.cjs : context, matchRoster, createClubMatch) ; jamais dans S réel.
  const rencontre = s => s && s.selectionDirect ? s.selectionDirect.fixture : null;
  // Renfort du vivier (note, famille, âge seulement) : copie d'un joueur réel de même famille, de note la plus proche.
  function renfort(r, joueurs) {
    const memes = joueurs.filter(p => p.fam === r.fam && !(p.injury > 0));
    const base = (memes.length ? memes : joueurs).reduce((best, p) => !best || Math.abs((p.rating || 0) - r.rating) < Math.abs((best.rating || 0) - r.rating) ? p : best, null);
    const p = copie(base);
    for (const k of ['injuryOrigin', 'commotion', 'espoirLoan', 'loan', 'suspension', 'injuryDate']) delete p[k];
    return Object.assign(p, { id: r.id, name: r.name, age: r.age, rating: r.rating, pos: r.pos || p.pos, fam: r.fam || p.fam,
      condition: 100, injury: 0, suspension: 0, nationCode: r.nation, renfortSelection: true });
  }
  // Bulle : `d` (international-native.cjs, directFeuilles) = {fixture, nation, sides:[{nation,name,abbr,color,flagCode,lineup,reserves,renforts}]}
  // (sides[0] = l'équipe qui reçoit).
  function construire(d) {
    const etat = copie(S), n = etat.clubs.length;
    const parId = new Map();
    for (const c of etat.clubs) for (const p of c.players) parId.set(p.id, { c, p });
    const tous = etat.clubs.flatMap(c => c.players);
    const clubs = d.sides.map((side, k) => {
      const players = [];
      for (const id of [...side.lineup, ...side.reserves]) {
        if (!id) continue;
        const x = parId.get(id);
        if (x) { x.c.players = x.c.players.filter(p => p.id !== id); players.push(x.p); continue; }
        const r = (side.renforts || []).find(q => q.id === id);
        if (r) players.push(renfort(r, tous));
      }
      return { id: n + k, name: side.name, abbr: side.abbr, color: side.color, nation: side.nation, flagCode: side.flagCode ?? null,
        base: 70, cash: 0, goal: '', stadium: '', stadiumCapacity: 0, points: 0, played: 0, won: 0, drawn: 0, lost: 0, pf: 0, pa: 0,
        bonus: 0, form: [], morale: 70, players };
    });
    // Joueurs réels des feuilles au coup d'envoi : la clôture ne recopie que ce que le match a changé (clore, recopier).
    const avant = Object.fromEntries(clubs.flatMap(c => c.players).filter(p => !p.renfortSelection).map(p => [p.id, copie(p)]));
    etat.clubs.push(...clubs);
    const pair = [n, n + 1], mien = d.sides.findIndex(side => side.nation === d.nation);
    const fixture = { ...d.fixture, homeId: n, awayId: n + 1, pair };
    etat.selectionDirect = { fixture, nation: d.nation, sides: d.sides.map(({ renforts, ...side }) => side) };
    etat.club = n + mien;
    etat.lineup = d.sides[mien].lineup.slice(0, 15);
    etat.reserves = d.sides[mien].reserves.slice(0, 8);
    etat.live = null;
    if (etat.worldMode) delete etat.worldMode.resultConfirmed;
    // Aucune causerie pour la sélection : la scène du match du club (jour double officiel, son direct fini reste dans S
    // jusqu'à la fin de semaine) ne suit pas la bulle (match-talks.cjs comparerait son contexte au direct de la sélection).
    if (etat.contextualMatch) etat.contextualMatch.current = null;
    const reel = S;
    S = etat;
    try {
      const l = createRugbyMatch(pair);
      S.live = l;
      if (typeof initPilotage === 'function') initPilotage(l);
      playback(l).cursor = 0;
      if (!restartRules(l)) addEvent(l, 'Coup d’envoi.');
    } finally { S = reel; }
    return { etat, fixture, avant };
  }
  // Recopie sur le joueur réel `p` de ce que le match a changé sur sa copie `x` depuis le coup d'envoi (`a`), champ par champ
  // (un niveau d'objet de plus : dev, …) ; un champ que le match n'a pas touché garde la valeur réelle, même changée pendant
  // le direct par une commande encore permise (contrat, prolongation…).
  const meme = (u, v) => JSON.stringify(u) === JSON.stringify(v);
  const objet = v => !!v && typeof v === 'object' && !Array.isArray(v);
  function recopier(p, x, a) {
    for (const k of new Set([...Object.keys(a), ...Object.keys(x)])) {
      if (meme(a[k], x[k])) continue;
      if (!Object.hasOwn(x, k)) { delete p[k]; continue; }
      if (objet(x[k]) && objet(a[k]) && objet(p[k])) {
        for (const s of new Set([...Object.keys(a[k]), ...Object.keys(x[k])])) {
          if (meme(a[k][s], x[k][s])) continue;
          if (Object.hasOwn(x[k], s)) p[k][s] = copie(x[k][s]); else delete p[k][s];
        }
        continue;
      }
      p[k] = copie(x[k]);
    }
  }
  let enregistrement = null;
  function entrer() {
    if (!bulle) throw Error('Aucun match de sélection en cours.');
    if (bulle.reel) throw Error('Bulle de sélection déjà ouverte.');
    bulle.reel = S;
    // Aucune écriture de la bulle : la sauvegarde ne voit que S réel.
    enregistrement = globalThis.save;
    globalThis.save = function () {};
    S = bulle.etat;
  }
  function sortir() {
    if (!bulle || !bulle.reel) return;
    bulle.etat = S;
    S = bulle.reel;
    bulle.reel = null;
    globalThis.save = enregistrement;
    enregistrement = null;
  }
  function dans(fn) { entrer(); try { return fn(); } finally { sortir(); } }
  function ouvrir(d) {
    if (bulle) throw Error('Un match de sélection est déjà en cours.');
    bulle = { ...construire(d), reel: null };
    return true;
  }
  // Entrée et sortie d'une bulle neuve sans match joué (tests/selection-direct.cjs) : S réel rendu à l'identique,
  // tirages rendus (nativeRandomPreview).
  function essai() {
    const d = nativeSelectionFeuilles();
    const garde = bulle;
    const faire = () => { bulle = { ...construire(d), reel: null }; try { dans(() => S.live && S.live.minute); } finally { bulle = garde; } };
    if (typeof nativeRandomPreview === 'function') nativeRandomPreview(faire); else faire();
    return true;
  }
  // Bloc `live` du modèle, calculé dans la bulle (model.cjs, vueDirect) : équipes = sélections.
  const resume = c => ({ id: c.id, name: c.name, abbr: c.abbr, color: c.color, flagCode: c.flagCode ?? null, nation: c.nation });
  function vue() {
    if (!bulle) return null;
    return dans(() => ({ ...nativeBaseModel({ directSeul: { summary: resume, fixture: S.selectionDirect.fixture } }), camp: S.live.userSide }));
  }
  // Effectif de la sélection dirigée pendant le direct (mêmes champs que international.squad).
  function effectif() {
    if (!bulle) return [];
    const e = bulle.etat;
    return e.clubs[e.club].players.map(p => ({ id: p.id, name: p.name, pos: p.pos, fam: p.fam, age: p.age, rating: p.rating,
      condition: p.condition, injury: p.injury || 0, nationalReserve: !!p.renfortSelection }));
  }
  function etat() {
    if (!bulle) return null;
    const l = bulle.etat.live;
    return { fixture: copie(bulle.etat.selectionDirect.fixture), minute: l.minute, finished: !!l.finished, score: l.score.slice() };
  }
  // Clôture, 1er temps : résultat, feuilles, joueurs entrés et compte rendu ; effets du match recopiés sur les vrais joueurs.
  // La bulle reste ouverte jusqu'à `fermer` (le worker la garde si l'écriture de la carrière échoue).
  function clore() {
    if (!bulle) throw Error('Aucun match de sélection en cours.');
    const sortie = dans(() => {
      const l = S.live, info = S.selectionDirect;
      if (!l || !l.finished) throw Error('Termine le match avant de valider le résultat.');
      let notes = null;
      try { notes = typeof CDMatchNotes !== 'undefined' && typeof CDMatchNotes.noterMatch === 'function' ? CDMatchNotes.noterMatch(l) : null; } catch (_) { notes = null; }
      const nom = id => { for (const ci of l.pair) { const p = S.clubs[ci].players.find(q => q.id === id); if (p) return p.name; } return null; };
      const essais = [];
      if (notes && notes.joueurs) for (const [id, j] of Object.entries(notes.joueurs)) if (j.essais > 0) essais.push([j.cote, nom(id), j.essais]);
      const sides = {};
      l.pair.forEach((ci, side) => {
        // Feuille du coup d'envoi (titulaires, puis remplaçants nommés) ; joueurs entrés = remplaçants qui ont joué
        // (international-callups.cjs : tout titulaire a joué, tout joueur entré est sur la feuille, aucune place vide).
        const sh = l.sheets[side], lineup = sh.initial.filter(Boolean);
        const entres = sh.used.filter(id => id && !lineup.includes(id) && (sh.minutes[id] || 0) > 0);
        const reserves = [...new Set([...entres, ...(Array.isArray(sh.nominated) ? sh.nominated : []), ...sh.bench])]
          .filter(id => id && !lineup.includes(id)).slice(0, 8);
        sides[info.sides[side].nation] = { lineup, reserves, playedIds: [...lineup, ...entres.filter(id => reserves.includes(id))] };
      });
      // Cartons réels du direct, par sélection (suspensions.cjs, lire) : discipline appliquée à la clôture sur S réel.
      const cartons = {};
      l.pair.forEach((ci, side) => { cartons[info.sides[side].nation] = typeof CDDiscipline !== 'undefined' ? CDDiscipline.lire({ sheets: [l.sheets[side]] }) : []; });
      // Effets d'un vrai match dans la bulle (blessures, commotion, fatigue, minutes) ; les matchs de club ne comptent pas.
      const joueurs = l.pair.flatMap(ci => S.clubs[ci].players).filter(p => !p.renfortSelection);
      const matchs = joueurs.map(p => [p, p.dev ? p.dev.appearances : undefined]);
      applyMatchInjuries(l);
      for (const [p, n] of matchs) if (p.dev && n !== undefined) p.dev.appearances = n;
      const homme = notes && notes.hommeDuMatch != null ? nom(notes.hommeDuMatch) : null;
      return { fixtureId: info.fixture.fixtureId, score: l.score.slice(), tries: l.tries.slice(), nations: info.sides.map(s => s.nation),
        noms: info.sides.map(s => s.name), sides, essais, homme, cartons, joueurs: copie(joueurs) };
    });
    // Effets sur les vrais joueurs : ce que le match a changé sur leur copie depuis le coup d'envoi, et rien d'autre.
    const parId = new Map(sortie.joueurs.map(p => [p.id, p]));
    for (const c of S.clubs) for (const p of c.players) {
      const x = parId.get(p.id); if (!x) continue;
      recopier(p, x, (bulle.avant && bulle.avant[p.id]) || {});
    }
    delete sortie.joueurs;
    return sortie;
  }
  function fermer() { if (bulle && bulle.reel) sortir(); bulle = null; enregistrement = null; }
  return Object.freeze({ rencontre, actif: () => !!bulle, ouvert: () => !!bulle && !!bulle.reel, ouvrir, entrer, sortir, dans, essai, vue, effectif, etat, clore, fermer });
}
module.exports = { fabrique };
