'use strict';
// Choix du manager pendant le jaune d'un pilier (banc v1, décision du directeur du 04/12/2026, option A) :
// le staff rappelle le joueur désigné (sorti pour l'entrée du spécialiste) pour couvrir un blessé. Si le manager
// choisit un autre entrant, le désigné retourne sur le banc et reste désigné : l'équipe revient à 15 à la fin du jaune,
// comme avec le choix du staff.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const r = JSON.parse(jeu.run(`JSON.stringify((() => {
    beginMatch(); pauseMatch();
    const base = JSON.stringify(S.live), side = S.live.userSide;
    const joueurs = S.clubs[S.live.pair[side]].players, blessures = new Map(joueurs.map(p => [p.id, p.injury]));
    const remettre = () => { for (const p of joueurs) p.injury = blessures.get(p.id); };
    const preparer = () => {
      const l = S.live = JSON.parse(base), sh = l.sheets[side];
      l.incidentsVersion = 1; l.incidents = [];
      l.minute = 10; if (!giveMatchCard(l, side, sh.on[0])) throw Error('jaune refusé');
      prepareFrontRows(l); l.minute = 12;
      return { l, sh, garde: sh.front.held.find(h => h.mode === 'cover') };
    };
    // Blessure à un poste où le staff choisit le désigné, un autre remplaçant restant proposé au manager.
    const blessure = choix => {
      let { l, sh, garde } = preparer();
      if (!garde) throw Error('aucun joueur désigné');
      const D = garde.id, poste = garde.slot;
      for (let slot = 3; slot < 15; slot++) for (const X of [...sh.bench]) {
        ({ l, sh } = preparer());
        if (slot === poste || X === D || !slotEligible(matchPlayer(l, side, D), slot) || !slotEligible(matchPlayer(l, side, X), slot)) continue;
        for (const id of sh.bench) if (id !== D && id !== X && slotEligible(matchPlayer(l, side, id), slot)) matchPlayer(l, side, id).injury = 1;
        const x = matchIncidents().start(l, side, slot, 'blessure');
        const st = l.incidentChoix ? matchIncidents().choiceState(l) : null;
        remettre();
        if (!(x && x.repl === D && st && st.options.includes(X))) continue;
        matchIncidents().execute('match_incident_choice', { cle: l.incidentChoix.cle, id: choix === 'staff' ? D : X });
        validateCareer(S);
        for (let m = 13; m <= 20; m++) { l.minute = m; sh.cards = sh.cards.filter(c => c.until > m); resolveFrontExpiries(l, side); }
        validateCareer(S);
        return { banc: l.bancVersion ?? 0, actifs: activePlayers(l, side).length, posteDesigne: sh.on[poste] === D };
      }
      throw Error('le staff ne rappelle pas le désigné');
    };
    return { staff: blessure('staff'), autre: blessure('autre') };
  })())`));
  assert.equal(r.staff.banc, 1, 'rencontre du banc v1');
  assert.equal(r.staff.actifs, 15, 'choix du staff : retour à quinze');
  assert.deepEqual(r.autre, { banc: 1, actifs: 15, posteDesigne: true }, 'autre entrant : le désigné reprend sa place, retour à quinze');
  console.log('Choix du manager pendant le jaune du pilier : le désigné reste désigné, retour à quinze.');
} finally { jeu.close(); }
