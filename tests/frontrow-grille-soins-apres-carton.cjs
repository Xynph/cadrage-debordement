'use strict';
// Banc v1 : soins (saignement, HIA) d'un pilier après un carton de première ligne, comparés à la grille World Rugby
// « Impact d'un carton rouge de 20 minutes sur les mêlées simulées » (août 2025,
// https://passport.world.rugby/media/gfshsk2b/uc-scrums-2025-fr.png). Lignes = premier événement, colonnes = deuxième.
//  - « CR de 20m (après la période) » × « Blessure qui saigne » = 15 ; × « Blessure à la tête/HIA » = 15 ;
//    × « Blessure due à un contact » = 14 (contrôle de cohérence, déjà conforme).
//  - « Carton jaune » × « Blessure qui saigne » = 14 ; × « Blessure à la tête/HIA » = 14.
// Le soigné revient ensuite à son poste : 15 joueurs et mêlées de nouveau disputées.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const run = jeu.run;
  run(`beginMatch(); pauseMatch(); var AVANT_GRILLE = JSON.stringify(S.live);
    globalThis.grilleSoins = evs => {
      const l = S.live = JSON.parse(AVANT_GRILLE), side = l.userSide, sh = l.sheets[side], M = matchIncidents(), C = commotionProtocol();
      if (!bancRules(l)) throw Error('banc v1 attendu');
      l.incidentsVersion = 1; l.incidents = []; l.hiaVersion = 1; l.hia = []; const contexte = l.worldContext; delete l.worldContext;
      for (const id of sh.on) matchPlayer(l, side, id).condition = 100;
      const t = {};
      for (let m = 1; m <= 50; m++) {
        l.minute = m; sh.cards = sh.cards.filter(c => c.until > m); restoreRedReplacements(l, side); C.minute(l); M.minute(l);
        for (const [mm, k, s] of evs) if (mm === m) {
          const x = ['yellow', 'red20'].includes(k) ? giveMatchCard(l, side, sh.on[s], k) : k === 'hia' ? C.startHia(l, side, s, false) : M.start(l, side, s, k);
          if (!x) throw Error(k + ' refusé à la ' + m + 'e');
          delete l.incidentChoix;
        }
        prepareFrontRows(l);
        t[m] = activePlayers(l, side).length + (sh.front.uncontested ? 'u' : '');
      }
      l.worldContext = contexte; validateCareer(S);
      t.hia = l.hia.map(h => h.etat);
      return JSON.stringify(t);
    };`);
  const grille = evs => JSON.parse(run(`grilleSoins(${JSON.stringify(evs)})`));
  const cas = [
    ['rouge de 20 min, puis saignement du pilier entré', [[5, 'red20', 0], [30, 'saignement', 0]], { 4: '15', 5: '14', 25: '15', 30: '15u', 50: '15' }],
    ['rouge de 20 min, puis blessure du pilier entré', [[5, 'red20', 0], [30, 'blessure', 0]], { 25: '15', 30: '14u', 50: '14u' }],
    ['jaune, puis saignement du pilier entré', [[10, 'yellow', 0], [12, 'saignement', 0]], { 10: '14', 12: '14u', 19: '14u', 50: '15' }],
    ['jaune, puis HIA du pilier entré', [[10, 'yellow', 0], [12, 'hia', 0]], { 10: '14', 12: '14u', 19: '14u', 50: '15' }],
  ];
  const echecs = [];
  for (const [nom, evs, attendu] of cas) {
    const t = grille(evs), vu = Object.fromEntries(Object.keys(attendu).map(m => [m, t[m]]));
    try { assert.deepEqual(vu, attendu); } catch { echecs.push(`${nom} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(vu)}`); }
  }
  // HIA après le rouge de 20 minutes : évaluation concluante (retour du pilier) ou non (il ne revient pas, le
  // remplacement reste autorisé : 15 et mêlées simulées). Le tirage du moteur décide ; les deux issues sont vérifiées.
  const issues = {};
  // Évaluation de 12 minutes : commencée au plus tard à la 38e, elle est close à la 50e.
  for (let m = 30; m <= 38 && !(issues.retour && issues.definitif); m++) {
    const t = grille([[5, 'red20', 0], [m, 'hia', 0]]), issue = t.hia[0];
    if (issues[issue]) continue;
    issues[issue] = true;
    const attendu = { 5: '14', 25: '15', [m]: '15u', 50: issue === 'retour' ? '15' : issue === 'definitif' ? '15u' : 'issue ' + issue };
    const vu = Object.fromEntries(Object.keys(attendu).map(k => [k, t[k]]));
    try { assert.deepEqual(vu, attendu); } catch { echecs.push(`rouge de 20 min, puis HIA (${issue}) à la ${m}e : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(vu)}`); }
  }
  assert.ok(issues.retour, 'une HIA concluante au moins');
  assert.deepEqual(echecs, [], 'grille World Rugby d’août 2025');
  console.log('Soins après un carton de première ligne : effectifs de la grille World Rugby, puis retour à 15.');
} finally { jeu.close(); }
