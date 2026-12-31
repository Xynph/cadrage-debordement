'use strict';
// Causeries et « Le mot de Gabi » : mêmes choix, mêmes effets, mots qui changent d'un match à l'autre (Léo, 30/12/2026).
//   a. données : assez de phrases par ton et par situation, courtes, repères connus ;
//   b. une saison de matchs : une phrase générale ne revient jamais avant huit matchs, les faits cités sont vrais ;
//   c. vraie carrière : identifiant, ton, intention et parole enregistrée sont ceux de la banque ; recharger redonne le même texte.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const V = require('../native/engine/causeries-variete.cjs');
const G = require('../native/engine/mot-gabi-variete.cjs');
const banque = require('../native/engine/scene-dialogues-bank.json').entries;
const T = V.TOURNURES, TONS = ['calm', 'demanding', 'warm', 'furious', 'protective', 'assertive'];
const SITUATIONS = { pre: ['home', 'away'], half: ['winning', 'losing', 'drawing'], post: ['win', 'loss', 'draw'] };

test('Données : huit phrases par ton et par situation (quatre à égalité), courtes, sans doublon', () => {
  const toutes = [];
  for (const [phase, situations] of Object.entries(SITUATIONS)) {
    assert.deepEqual(Object.keys(T[phase]), TONS, phase);
    for (const ton of TONS) {
      for (const s of situations) {
        const l = V.liste(phase, ton, s);
        assert.ok(l.length >= (/draw/.test(s) ? 4 : 8), `${phase} ${ton} ${s} : ${l.length}`);
        assert.equal(new Set(l).size, l.length); assert.ok(l.every(Boolean));
      }
      toutes.push(...Object.values(T[phase][ton]).flat());
    }
    for (const [cle, l] of Object.entries(T.faits[phase])) for (const [ton, t] of l) { assert.ok(TONS.includes(ton), cle); toutes.push(t); }
  }
  assert.equal(new Set(toutes).size, toutes.length, 'aucune phrase en double');
  for (const t of toutes) {
    assert.ok(t.length <= 84, t.length + ' : ' + t);
    assert.doesNotMatch(t, /fictif|généré|\bIA\b|pack|'|\bfurieux\b|\bdéçu\b/u, t); // le genre du manager n'est pas connu ici
    for (const [, r] of t.matchAll(/\{([^}]+)\}/g)) assert.ok('aesn'.includes(r) && r.length === 1, t);
  }
  for (const l of Object.values(G.TITRES)) { assert.ok(l.length >= 3 && new Set(l).size === l.length); for (const t of l) assert.ok(t.length <= 40, t); }
  for (const l of Object.values(G.DETAILS)) for (const t of l) assert.ok(t.length <= 60, t);
});

// Une saison : 26 matchs, domicile et extérieur, scores divers, séries comprises.
function saison() {
  const issues = 'VVVVDNDDDDVDVVLVDDNVVDVDDV', scores = { V: [24, 17], D: [13, 20], N: [15, 15], L: [45, 3] }, history = [], textes = [];
  [...issues].forEach((x, k) => {
    const adv = 1 + k % 13, dehors = k % 2, id = 'f' + k, [nous, eux] = scores[x], pair = dehors ? [adv, 0] : [0, adv];
    const base = { meta: { season: 1 }, club: { id: 0 }, history: [...history], league: [], next: { home: { id: pair[0], name: 'Club ' + pair[0] }, away: { id: pair[1], name: 'Club ' + pair[1] } } };
    const ctx = { season: 1, round: k + 1, club: 0, pair, competitionPhase: 'league', fixture: id, venue: dehors ? 'away' : 'home', userSide: dehors, result: null };
    const range = (a, b) => dehors ? [b, a] : [a, b], pause = [Math.floor(nous / 2), Math.floor(eux / 2)];
    const phases = [['pre', { ...ctx, score: [0, 0], scoreState: 'drawing' }], ['half', { ...ctx, score: range(...pause), scoreState: pause[0] > pause[1] ? 'winning' : pause[0] < pause[1] ? 'losing' : 'drawing' }],
      ['post', { ...ctx, score: range(nous, eux), scoreState: nous > eux ? 'winning' : nous < eux ? 'losing' : 'drawing', result: nous > eux ? 'win' : nous < eux ? 'loss' : 'draw' }]];
    for (const [phase, context] of phases) {
      const scene = { phase, context }, m = V.textes(base, scene);
      assert.deepEqual([...V.textes(structuredClone(base), structuredClone(scene))], [...m], 'même partie, mêmes mots');
      assert.equal(m.size, 6); assert.equal(new Set(m.values()).size, 6);
      textes.push({ k, phase, context, mots: m, faits: V.faits(base, scene), history: [...history] });
    }
    history.push({ season: 1, pair, score: range(nous, eux), fixtureId: id, phase: 'league' });
  });
  return textes;
}
test('Saison de 26 matchs : une phrase générale ne revient jamais avant huit matchs, un fait avant trois ; faits exacts', () => {
  const vus = new Map(), fautes = []; let n = 0;
  for (const { k, phase, context, mots, faits, history } of saison()) {
    const issue = r => { const i = r.pair.indexOf(0); return Math.sign(r.score[i] - r.score[1 - i]); };
    let serie = 0; while (serie < history.length && issue(history.at(-1 - serie)) === issue(history.at(-1))) serie++;
    const attendu = phase === 'pre' && serie >= 3 && issue(history.at(-1)) !== 0;
    assert.equal(faits.cles.some(c => c === 'serieV' || c === 'serieD'), phase === 'pre' ? attendu : faits.cles.some(c => c === 'serieV' || c === 'serieD'));
    for (const t of mots.values()) {
      n++;
      const cle = phase + t; const general = Object.values(T[phase]).some(l => Object.values(l).flat().includes(t)); // sinon : fait du match, chiffré
      if (vus.has(cle) && k - vus.get(cle) < (!general ? 3 : /draw/.test(phase === 'pre' ? '' : context.scoreState) ? 1 : 8)) fautes.push(`${phase} ${vus.get(cle)} puis ${k} : ${t}`);
      vus.set(cle, k);
      assert.doesNotMatch(t, /[{}]|undefined|NaN/, t);
      const u = context.userSide, d = context.score[u] - context.score[1 - u], pts = /(\d+) points?/.exec(t);
      if (pts) assert.equal(Number(pts[1]), Math.abs(d), t);
    }
  }
  const compte = new Map(); for (const { phase, mots } of saison()) for (const t of mots.values()) compte.set(phase + t, (compte.get(phase + t) || 0) + 1);
  console.log(`CAUSERIES ${n} phrases, ${compte.size} différentes, la plus répétée ${Math.max(...compte.values())} fois`);
  assert.deepEqual(fautes, []);
  assert.ok(compte.size >= n * .5, compte.size + ' / ' + n);
});

test('Faits : revanche, première victoire, large écart, match couperet, amical ordinaire', () => {
  const m = extra => ({ meta: { season: 1 }, club: { id: 0 }, league: [], history: [], next: { home: { id: 0, name: 'Nous' }, away: { id: 5, name: 'Les Ormes' } }, ...extra });
  const c = extra => ({ season: 1, round: 5, club: 0, pair: [0, 5], competitionPhase: 'league', fixture: 'x', venue: 'home', userSide: 0, score: [0, 0], scoreState: 'drawing', result: null, ...extra });
  const passe = [{ season: 1, pair: [5, 0], score: [20, 13], fixtureId: 'a', phase: 'league' }, { season: 1, pair: [0, 6], score: [10, 12], fixtureId: 'b', phase: 'league' }];
  const pre = V.faits(m({ history: passe }), { phase: 'pre', context: c() });
  assert.ok(pre.cles.includes('revanche')); assert.equal(pre.valeurs.s, '13-20'); assert.equal(pre.valeurs.a, 'Les Ormes');
  const post = V.faits(m({ history: passe }), { phase: 'post', context: c({ score: [40, 10], scoreState: 'winning', result: 'win' }) });
  assert.ok(post.cles.includes('premiereV') && post.cles.includes('largeV')); assert.equal(post.valeurs.e, '30 points');
  assert.ok(V.faits(m({}), { phase: 'pre', context: c({ competitionPhase: 'semi' }) }).cles.includes('finale'));
  assert.deepEqual(V.faits(m({}), { phase: 'pre', context: c({ fixture: 'amical-2026-08-08', round: 0 }) }).cles, [], 'un amical n’ouvre pas la saison');
});

// L'accord du manager (accords-manager.cjs) vaut pour toutes les tournures : une phrase où il parle de lui au masculin a sa
// forme féminine, et l'écran la montre à une manager. Les mots de Gabi n'ont pas d'accord : ils se disent aux deux.
test('Accord : aucune tournure ne parle d’une manager au masculin', () => {
  const { PHRASES } = require('../native/engine/accords-manager.cjs');
  const MASCULIN = 'compris|déçu|sûr|content|fier|seul|clair|furieux|prêt|certain|confiant|convaincu|serein|exigeant|patient|satisfait|heureux|surpris|inquiet|têtu|dur|franc|honoré|venu|arrivé|resté|fatigué|énervé|agacé|soulagé|conscient|persuadé|le premier|le dernier|un manager|un entraîneur';
  const parle = new RegExp("(?:\\bmoi |\\bje (?:suis|reste|serai|serais|me sens)(?: [^ .,;:!?]+)? |\\bj’étais )(?:" + MASCULIN + ')(?![\\p{L}])', 'iu');
  assert.match('Je suis très fier de vous.', parle); assert.match('Chacun, moi compris.', parle);
  const toutes = []; const lire = o => typeof o === 'string' ? toutes.push(o) : o && typeof o === 'object' && Object.values(o).forEach(lire);
  for (const cle of ['pre', 'half', 'post', 'faits']) lire(T[cle]);
  assert.ok(toutes.length > 400, String(toutes.length));
  assert.deepEqual(toutes.filter(t => parle.test(t) && !PHRASES[t]), []);
  const tutoie = new RegExp("(?:\\b(?:tu es|sois|reste|te voilà|tu seras)(?: [^ .,;:!?]+)? )(?:droit|" + MASCULIN + ')(?![\\p{L}])', 'iu');
  assert.match('Encore une. Reste droit, ils te regardent.', tutoie);
  const gabi = []; const lireGabi = o => typeof o === 'string' ? gabi.push(o) : o && typeof o === 'object' && Object.values(o).forEach(lireGabi);
  lireGabi(G.TITRES); lireGabi(G.DETAILS); lireGabi(G.FINS); lireGabi(require('../native/engine/ce-soir-textes.json'));
  assert.deepEqual(gabi.filter(t => tutoie.test(t)), []);
  // Chaque texte montré passe par l'accord : une manager lit la forme féminine, un manager le texte d'origine.
  let accordes = 0;
  for (const phase of ['pre', 'half', 'post']) for (let k = 0; k < 24; k++) {
    const context = { season: 1, round: 5, club: 0, pair: [0, 5], competitionPhase: 'league', fixture: 'x', venue: 'home', userSide: 0, score: [12, 9], scoreState: 'winning', result: 'win' };
    const scene = { phase, context, options: Object.keys(T[phase]).map(tone => ({ id: tone, tone, text: '' })), decision: null };
    const modele = () => ({ meta: { season: 1 }, club: { id: 0 }, league: [], history: Array.from({ length: k }, (_, i) => ({ season: 1, pair: [0, 6], score: [i % 2 ? 10 : 20, 15], fixtureId: 'h' + i, phase: 'league' })), clubLife: { matchTalks: { scene } } });
    const lus = V.varier(modele()).clubLife.matchTalks.scene.options.map(o => o.text);
    const elle = V.varier(modele(), l => l.map(t => PHRASES[t] ?? t)).clubLife.matchTalks.scene.options.map(o => o.text);
    assert.deepEqual(elle, lus.map(t => PHRASES[t] ?? t));
    accordes += elle.filter((t, i) => t !== lus[i]).length;
  }
  assert.ok(accordes > 0, 'une tournure accordée est montrée');
});

test('Vraie carrière Monde : la banque garde la parole, l’écran montre les mots du match', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu2 = M.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let m2 = M.jusquAuMatch(jeu2, M.creer(jeu2, 29));
    const g = m2.clubLife.avantMatch?.gabi;
    if (g) { assert.ok(g.phraseDite); assert.ok(g.cles.every(k => !G.TITRES[k.titre] || G.TITRES[k.titre].includes(k.titreDit)), JSON.stringify(g.cles)); }
    if (!m2.selection.valid) m2 = jeu2.call('auto_lineup');
    m2 = jeu2.call('begin_match');
    const s = m2.clubLife.matchTalks.scene;
    assert.equal(s.options.length, 6);
    for (const o of s.options) { const e = banque.find(x => x.id === o.id); assert.equal(e.tone, o.tone); assert.equal(e.intent, o.intent); }
    assert.deepEqual(new Map(s.options.map(o => [o.tone, o.text])), V.textes(m2, s));
    assert.deepEqual(jeu2.call('snapshot').clubLife.matchTalks.scene.options.map(o => o.text), s.options.map(o => o.text), 'même partie relue, mêmes mots');
    const o = s.options[2], apres = jeu2.call('match_talk_decide', { key: s.key, phase: s.phase, choiceId: o.id, audience: 'group', playerIds: [] });
    assert.equal(apres.clubLife.matchTalks.scene.decision.text, o.text, 'la parole relue est celle choisie');
    assert.equal(jeu2.bridge.vm.run('S.contextualMatch.current.phases[0].decision.text'), banque.find(x => x.id === o.id).text, 'la carrière garde le texte de la banque');
  } finally { jeu2.fermer(); }
});
