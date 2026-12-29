'use strict';
// Match du manager rejoué en réglages appariés (audit du 28/12/2026, match P3 et P4) : même feuille, même coup d'envoi,
// mêmes graines, seul change qui mène le match.
//   passif  : « Je dirige » sans rien toucher (causeries passées, aucune consigne)
//   delegue : match confié au staff (causeries, consignes et banc du staff)
//   ia      : la même affiche jouée entre deux clubs de l'ordinateur (référence : aucun handicap du manager)
// La boucle du match tourne dans le moteur, sans les commandes de l'interface : environ 0,25 s par match au lieu de 8 s.
// Usage : node scripts/mesure-direct-passif.cjs [--club 102] [--graine 4242] [--journee 1] [--coups 2] [--reprises 24]
//         [--bras passif,delegue,ia] [--focus aucune]
const H = require('../tests/helpers/carriere-monde.cjs');

function poser() {
  globalThis.mdpGraine = n => {
    let a = n >>> 0;
    Math.random = () => {
      a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  };
  const niveau = (l, s) => teamLevel(activePlayers(l, s));
  const ordinateur = () => {
    const l0 = S.live, u = l0.userSide, f = S.worldMode.fixtures.find(x => x.id === l0.worldContext.id);
    S.live = null;
    const l = createRugbyMatch([...l0.pair], null, true);
    l.worldContext ??= l0.worldContext;
    initPilotageIA(l, f);
    for (let n = 0; !l.finished; n++) {
      if (n > 600) throw Error('match sans fin');
      l.paused = false;
      advanceRugby(l);
    }
    return [l.score[u], l.score[1 - u]];
  };
  globalThis.mdpJouer = bras => {
    if (bras === 'ia') return ordinateur();
    const causeries = nativeSystems.domain('matchTalks'), staff = nativeSystems.domain('matchDelegation');
    const parler = () => {
      const r = S.contextualMatch?.current, p = r?.phases.find(x => !x.closed);
      if (!p) return;
      if (bras === 'delegue') {
        causeries.setDelegating(true);
        try { causeries.observe('delegate'); } finally { causeries.setDelegating(false); }
      } else causeries.execute('match_talk_continue', { key: r.key, phase: p.phase, skip: true });
    };
    staff.setActive(bras === 'delegue');
    try {
      for (let n = 0; !S.live.finished; n++) {
        if (n > 2000) throw Error('match sans fin');
        parler();
        if (S.live.paused) continueMatch(); else tick();
      }
    } finally { staff.setActive(false); }
    const u = S.live.userSide;
    return [S.live.score[u], S.live.score[1 - u]];
  };
  globalThis.mdpAffiche = () => {
    const l = S.live, u = l.userSide;
    return { domicile: u === 0, niveaux: [niveau(l, u), niveau(l, 1 - u)] };
  };
}

function mesurer({ club = 102, graine = 4242, journee = 1, coups = 2, reprises = 24, bras = ['passif', 'delegue', 'ia'], focus = null } = {}) {
  const jeu = H.ouvrir({ testVm: true, rapide: true, partieJoueur: true, seed: graine });
  const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
  try {
    let m = H.creer(jeu, club);
    if (!m.selection.valid) m = jeu.call('auto_lineup');
    if (journee > 1) m = H.jouer(jeu, m, journee - 1);
    m = H.jusquAuMatch(jeu, m);
    if (!m.selection.valid) jeu.call('auto_lineup');
    if (focus) run('S.collectiveFocus=' + JSON.stringify(focus));
    run('(' + poser + ')()');
    run('globalThis.mdpAvant=JSON.stringify(S)');
    const lignes = [];
    for (let k = 0; k < coups; k++) {
      run(`S=JSON.parse(mdpAvant);mdpGraine(${graine * 1000 + k * 7 + journee})`);
      jeu.call('begin_match');
      run('globalThis.mdpCoup=JSON.stringify(S)');
      const affiche = lire('mdpAffiche()');
      for (let n = 0; n < reprises; n++) {
        const ligne = { club, graine, journee, coup: k, reprise: n, ...affiche, ecarts: {} };
        for (const b of bras) {
          run(`S=JSON.parse(mdpCoup);mdpGraine(${graine * 7919 + k * 1009 + n * 13 + journee})`);
          const [nous, eux] = lire(`mdpJouer(${JSON.stringify(b)})`);
          ligne.ecarts[b] = nous - eux;
        }
        lignes.push(ligne);
      }
    }
    return lignes;
  } finally { jeu.fermer(); }
}

const moyenne = a => a.reduce((n, x) => n + x, 0) / a.length;
const erreur = a => { const m = moyenne(a); return Math.sqrt(moyenne(a.map(x => (x - m) ** 2)) / Math.max(1, a.length - 1)); };
function bilan(lignes, reference = 'passif') {
  return Object.fromEntries(Object.keys(lignes[0].ecarts).map(b => {
    const e = lignes.map(x => x.ecarts[b]), d = lignes.map(x => x.ecarts[b] - x.ecarts[reference]);
    return [b, { matchs: e.length, ecart: moyenne(e), erreur: erreur(e), victoires: moyenne(e.map(x => x > 0 ? 1 : x === 0 ? .5 : 0)),
      deroutes: moyenne(e.map(x => x <= -24 ? 1 : 0)), apparie: moyenne(d), erreurApparie: erreur(d) }];
  }));
}

module.exports = { mesurer, bilan };
if (require.main === module) {
  const lu = nom => { const i = process.argv.indexOf('--' + nom); return i < 0 ? undefined : process.argv[i + 1]; };
  const nombre = nom => lu(nom) === undefined ? undefined : Number(lu(nom));
  const lignes = mesurer({ club: nombre('club'), graine: nombre('graine'), journee: nombre('journee'), coups: nombre('coups'),
    reprises: nombre('reprises'), bras: lu('bras')?.split(','), focus: lu('focus') });
  console.log(JSON.stringify({ domicile: lignes[0].domicile, niveaux: lignes[0].niveaux.map(x => +x.toFixed(1)) }));
  for (const [b, r] of Object.entries(bilan(lignes)))
    console.log(`${b.padEnd(8)} ${r.matchs} matchs · écart ${r.ecart.toFixed(1)} ± ${r.erreur.toFixed(1)} · victoires ${(100 * r.victoires).toFixed(0)} % · défaites de 24+ ${(100 * r.deroutes).toFixed(0)} % · face à passif ${r.apparie.toFixed(1)} ± ${r.erreurApparie.toFixed(1)}`);
}
