'use strict';
// Le moral du vestiaire suit les résultats (option B, décision de Léo du 26/12/2026, marque de journal `moralResultats`),
// carrière Monde : chaque lundi, retour d'un quart vers les cinq derniers matchs, pour tous les clubs ; les mots du manager
// s'usent ; pas de chute sans match ; remontée possible ; une phrase dit pourquoi ; une ligne de journal d'avant garde l'ancien calcul.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ testVm: true, rapide: true, hebdomadaire: true, seed: 7 });
after(() => jeu.fermer());
const json = code => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
let model = M.creer(jeu, 29);

// Joue une suite de semaines sur une copie de la carrière : V, D, N ou « - » (aucun match). `mots` : points gagnés chaque
// semaine en plus du match (causerie, conférence…). `force` : force de l'adversaire comparée à la nôtre. `moi` : club suivi.
function serie(suite, { depart = 75, mots = 0, force = 0, marge = 15, domicile = i => i % 2 === 0, ia = false, ancien = false } = {}) {
  return json(`(() => {
    const vrai = S; S = nativeJsonCopy(vrai); globalThis.nativeAncienMoralResultats = ${ancien};
    try {
      const moi = ${ia} ? (S.club === 0 ? 1 : 0) : S.club, autre = S.clubs.findIndex((c, i) => i !== moi && i !== S.club), out = [], dom = ${JSON.stringify([...suite].map((_, i) => domicile(i)))};
      const M = nativeSystems.domain('moralVestiaire');
      S.history = []; const tri = S.clubs[moi].players.map(p => p.rating).sort((a, b) => b - a); S.clubs[autre].players.sort((a, b) => b.rating - a.rating).forEach((p, i) => { p.rating = (tri[i] ?? tri.at(-1)) + (${force}); });
      if (moi === S.club) S.morale = ${depart}; else S.clubs[moi].morale = ${depart};
      ${JSON.stringify([...suite])}.forEach((x, i) => {
        const res = [];
        if (x !== '-') {
          const m = x === 'V' ? ${marge} : x === 'D' ? -${marge} : 0, r = { pair: dom[i] ? [moi, autre] : [autre, moi], score: dom[i] ? [20 + m, 20] : [20, 20 + m], season: S.season, neutral: false };
          S.history.push(r); updateOppositionMorale(r); res.push(r);
          if (moi === S.club) CDFranceCareer.recordOwnOutcome(r);
        }
        if (moi === S.club) S.morale = Math.min(98, S.morale + ${mots});
        M.lundi(res); out.push(moi === S.club ? S.morale : S.clubs[moi].morale);
      });
      return { moral: out, cause: M.cause() };
    } finally { S = vrai; delete globalThis.nativeAncienMoralResultats; }
  })()`);
}
const fin = (s, o) => serie(s, o).moral.at(-1);

// `mots: 3.5` : ce que presse, causeries et vie de groupe rapportent par semaine de match dans une vraie saison
// (docs/moral-vestiaire-20261226.md).
test('repères : environ 80 pour un club moyen, 67 après une mauvaise série, 95 quand tout gagne', () => {
  const moyen = serie('VDVDVDVDVDVDVDVD', { mots: 3.5 }).moral.slice(-6), m = moyen.reduce((a, b) => a + b, 0) / 6;
  assert.ok(m >= 77 && m <= 84, 'club moyen : ' + moyen);
  const bas = fin('VDVDVDVDDDDDDD', { mots: 3.5 });
  assert.ok(bas >= 62 && bas <= 71, 'mauvaise série : ' + bas);
  const haut = fin('VVVVVVVVVVVV', { mots: 3.5 });
  assert.ok(haut >= 91, 'tout gagné : ' + haut);
});

test('les mots du manager comptent en entier puis s’usent en quelques semaines', () => {
  const sans = serie('VDVDVD', { depart: 75 }).moral, avec = serie('VDVDVD', { depart: 87 }).moral, reste = avec.map((v, i) => v - sans[i]);
  assert.ok(reste[0] >= 8, 'encore là la première semaine : ' + reste);
  assert.ok(reste[5] >= 0 && reste[5] <= 4, 'usés en six semaines : ' + reste);
});

test('avant-saison et trêve : jamais de chute sans match, une remontée possible', () => {
  assert.deepEqual(serie('----', { depart: 90 }).moral, [90, 90, 90, 90]);
  assert.ok(fin('----', { depart: 50 }) > 60);
  const treve = serie('DDDD----', { depart: 80 }).moral;
  assert.ok(treve[7] >= treve[3], 'trêve après des défaites : ' + treve);
});

test('pas de spirale : après dix défaites, quatre victoires remettent le groupe debout', () => {
  const creux = fin('DDDDDDDDDD'), remonte = fin('DDDDDDDDDDVVVV');
  assert.ok(creux >= 50, 'plancher : ' + creux);
  assert.ok(remonte - creux >= 12, creux + ' → ' + remonte);
});

test('le résultat attendu compte : perdre de peu chez le favori pèse moins qu’une déroute à sa portée', () => {
  const favori = serie('VDVDD', { force: 12, marge: 5, domicile: () => false }), portee = serie('VDVDD', { force: -12, marge: 20, domicile: () => true });
  assert.ok(favori.moral.at(-1) - portee.moral.at(-1) >= 3, favori.moral + ' / ' + portee.moral);
});

test('clubs gérés par l’ordinateur : même règle, au point près', () => {
  for (const s of ['VDVDVD', 'DDDDDD', 'VVVVVV', 'DD--VV']) assert.deepEqual(serie(s, { ia: true }).moral, serie(s).moral, s);
});

test('une phrase courte dit pourquoi, sans chiffre', () => {
  assert.deepEqual(serie('VVDDD').cause, { texte: 'Trois défaites de suite pèsent sur le groupe.', sens: -1 });
  assert.equal(serie('DVV').cause.texte, 'Deux victoires de suite portent le groupe.');
  assert.equal(serie('--').cause.sens, 0);
  for (const s of ['V', 'D', 'N', 'VD', 'DV', 'VDVDV', 'DDDDD', 'NNNNN']) for (const force of [-15, 0, 15]) for (const marge of [3, 25]) {
    const c = serie(s, { force, marge }).cause;
    assert.ok(c.texte.length <= 75 && !/\d|\{|undefined/.test(c.texte), JSON.stringify(c));
  }
});

test('ligne de journal d’avant : ancien calcul', () => {
  assert.deepEqual(serie('VDN', { ancien: true }).moral, [81, 76, 77]);
  assert.deepEqual(serie('VDN', { ancien: true, ia: true }).moral, [79, 74, 75]);
  assert.equal(serie('V', { ancien: true }).cause, null);
});

test('vraie carrière : la clôture de la semaine applique la règle et l’écran reçoit la phrase', { timeout: 600000 }, () => {
  jeu.bridge.vm.run('globalThis.__lundis=[];{const d=nativeSystems.domain("moralVestiaire"),o=d.lundi;d.lundi=r=>{const a=S.morale,ok=o(r);__lundis.push([a,S.morale,ok,r.length]);return ok;};}0');
  model = M.jouer(jeu, model, 3);
  const e = json(`(()=>{const h=S.groupHistory.at(-1);return {moral:S.morale,releve:h.morale,matchs:S.history.filter(r=>r.pair.includes(S.club)).length,clubs:S.clubs.map(c=>c.morale??75),cause:nativeSystems.domain('relationships').project().moraleCause};})()`);
  assert.equal(e.matchs, 3);
  const lundis = json('__lundis');
  assert.ok(lundis.length >= 3 && lundis.every(l => l[2] === true) && lundis.some(l => l[0] !== l[1]), 'retour du lundi : ' + JSON.stringify(lundis));
  assert.equal(e.releve, e.moral, 'relevé hebdomadaire pris après le retour du lundi');
  assert.ok(e.cause.texte.length > 10);
  assert.ok(Math.max(...e.clubs) <= 98 && Math.min(...e.clubs) >= 50);
});
