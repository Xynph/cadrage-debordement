'use strict';
// Mots du bandeau du direct (native/engine/match-commentaire.cjs, 30/12/2026) sur de vrais matchs de carrière Monde :
// phrases vraies (score, moment, bonus recomptés ici depuis le journal, sans le module), stables quand le match avance,
// variées (une tournure ne revient pas dans un match tant que d'autres conviennent) ; enjeu seulement dans une fin serrée.
const { test, before } = require('node:test');
const assert = require('node:assert/strict');
const H = require('../native/engine/match-highlights.cjs');
const C = require('../native/engine/match-commentaire.cjs');
const direct = require('../native/engine/match-direct.cjs');
const { jouer } = require('./helpers/lois-completes-monde.cjs');

const BONUS = { offensif: { type: 'ecart', n: 3, victoire: true }, defensif: { ecart: 5 } };
const nom = id => 'Joueur ' + id;
const lire = (m, numero, camp = numero % 2) => {
  const lignes = H.normaliser(m.journal);
  return { lignes, camp, ...C.commenter(lignes, m.journal, { numero, sigles: m.abbr, camp, bonus: BONUS, nom }) };
};
let matchs;
before(async () => { matchs = await jouer(96, 2); });

test('Chaque phrase dit vrai : score avant et après, moment, doublé, triplé, bonus', () => {
  let vues = 0; const fautes = [], situations = {};
  matchs.forEach((m, k) => {
    const { lignes, phrases } = lire(m, k), essais = new Map(); let score = [0, 0], marques = [0, 0];
    for (const l of lignes) {
      const s = m.journal[l.i].scene || {}, avant = score, essaisAvant = marques;
      if (Array.isArray(s.score)) score = s.score; if (Array.isArray(s.tries)) marques = s.tries;
      if (s.kind === 'try' && s.actor != null) essais.set(String(s.actor), (essais.get(String(s.actor)) || 0) + 1);
      const p = phrases.get(l.i); if (!p) continue;
      vues++; const [famille, sit] = p.cle.split('.'), u = l.equipe, v = 1 - u, a = avant[u] - avant[v], b = score[u] - score[v], t = p.texte;
      situations[famille + '.' + sit] = (situations[famille + '.' + sit] || 0) + 1;
      const faux = raison => fautes.push(`${m.abbr.join('-')} ${l.minute}′ ${avant}→${score} « ${t} » : ${raison}`);
      if (/undefined|\bnull\b|NaN|\{|\}|(?<!\p{L})de [aeiouéè]/u.test(t.replace(/Joueur \S+/g, 'X'))) faux('texte mal rempli');
      // Faits de jeu : la distance et l'autre joueur sont ceux du journal, et l'équipe citée n'est jamais inversée.
      if (famille === 'routines') {
        const brut = String(m.journal[l.i].text);
        for (const [x] of t.replace(/Joueur \S+/g, '').matchAll(/\d+/g)) if (!m.abbr.some(z => z.includes(x)) && !new RegExp('\\b' + x + '\\b').test(brut)) faux('nombre absent du journal : ' + brut);
        for (const [x] of t.matchAll(/\p{Lu}[\p{Ll}’-]+ \p{Lu}[\p{Lu}’-]+(?: \p{Lu}[\p{Lu}’-]+)*/gu)) if (!brut.includes(x)) faux('joueur absent du journal : ' + brut);
        const gagnant = /(?:pour|mêlée pour) (\S+)\.$/.exec(brut);
        if (['vol', 'maulBloque'].includes(sit) && gagnant && gagnant[1] !== m.abbr[u]) faux('équipe inversée : ' + brut);
        if (['volTouche', 'volMelee', 'pousse', 'passeAvant', 'tropLong'].includes(sit) && !brut.startsWith(m.abbr[u] + ' ')) faux('équipe inversée : ' + brut);
      }
      if (!(famille === 'essais' || famille === 'buts')) continue;
      const base = sit.replace('Fin', '');
      const vrai = { ouvre: avant[0] + avant[1] === 0, devant: a <= 0 && b > 0, egal: a < 0 && b === 0, creuse: a > 0 && b > a, reduit: a < 0 && b < 0 && b > a }[base];
      if (vrai === false) faux('situation ' + sit);
      if (sit.endsWith('Fin') && l.minute < 75) faux('trop tôt');
      if (/devant|vire en tête|(?<!ra)mène\b|l’avantage/.test(t) && !/arrache l’égalité/.test(t) && !(b > 0)) faux('pas devant');
      if (/[ée]galité|égalise|partout|hauteur/.test(t) && b !== 0) faux('pas à égalité');
      const e = /(\d+) points?\b/.exec(t); if (e && !/3 points/.test(t) && +e[1] !== Math.abs(b)) faux('écart');
      const q = /à la (\d+)e minute/.exec(t); if (q && +q[1] !== l.minute) faux('minute');
      if (sit === 'double' && essais.get(String(s.actor)) !== 2 || sit === 'triple' && essais.get(String(s.actor)) !== 3) faux('compte d’essais');
      if (sit === 'bonus' && !(marques[u] - marques[v] >= 3 && b > 0 && !(essaisAvant[u] - essaisAvant[v] >= 3 && a > 0))) faux('bonus');
      if (sit === 'maul' && s.origin !== 'maul' || sit === 'melee' && s.origin !== 'scrum' || sit === 'course' && !(Math.abs(s.to.x - s.from.x) >= 34)) faux('origine');
      if (/repasse|reprend/.test(t)) { const mene = lignes.slice(0, l.i).some(x => x.scoreApres[u] > x.scoreApres[v]); if (!mene) faux('n’avait jamais mené'); }
    }
  });
  console.log('phrases ' + vues + ' ' + JSON.stringify(situations));
  assert.ok(vues > 1000, vues + ' phrases lues');
  assert.deepEqual(fautes.slice(0, 8), [], fautes.length + ' phrases fausses');
});

// Ce que chaque situation d'enjeu affirme, recompté en ajoutant une pénalité, un essai ou un essai transformé.
const D = (s, u, n) => s[u] - s[1 - u] + n;
const ENJEU = {
  egal: (s, u) => D(s, u, 0) === 0, m1: (s, u) => D(s, u, 0) < 0 && D(s, u, 3) > 0, m3: (s, u) => D(s, u, 3) === 0 && D(s, u, 5) > 0,
  m4: (s, u) => D(s, u, 3) < 0 && D(s, u, 5) > 0, m5: (s, u) => D(s, u, 5) === 0 && D(s, u, 7) > 0, m6: (s, u) => D(s, u, 6) === 0 && D(s, u, 5) < 0 && D(s, u, 7) === 1,
  m7: (s, u) => D(s, u, 7) === 0, p1: (s, u) => D(s, u, 0) > 0 && D(s, u, -3) < 0, p3: (s, u) => D(s, u, -3) === 0 && D(s, u, -5) < 0,
  p4: (s, u) => D(s, u, -3) > 0 && D(s, u, -5) < 0, p5: (s, u) => D(s, u, -5) === 0 && D(s, u, -7) < 0, p6: (s, u) => D(s, u, -5) > 0 && D(s, u, -7) < 0 && D(s, u, 3) > 7,
  p7: (s, u) => D(s, u, -7) === 0 && D(s, u, 3) > 7, menesSirene: (s, u) => D(s, u, 0) < 0, devantSirene: (s, u) => D(s, u, 0) > 0, egalSirene: (s, u) => D(s, u, 0) === 0,
};
test('Enjeu : une fin serrée sur trois au moins, toujours vrai au score du fait, jamais à la place d’un fait marquant', () => {
  const fautes = [], exemples = []; let fins = 0, enjeuxVus = 0, minutes = 0;
  matchs.forEach((m, k) => {
    for (const camp of [0, 1]) {
      const { lignes, enjeux, serres } = lire(m, k, camp);
      if (camp === 0) minutes += new Set([...serres].map(i => lignes[i].minute)).size;
      if (enjeux.size && camp === 0) fins++;
      let dernier = '';
      for (const l of lignes) {
        const p = enjeux.get(l.i), s = l.scoreApres;
        const serre = l.periode === 2 && l.minute >= 70 && Math.abs(s[0] - s[1]) <= 7 && l.kind !== 'end';
        if (serres.has(l.i) !== serre) fautes.push('fin serrée mal reconnue ' + l.minute + '′ ' + s);
        if (!p) continue;
        enjeuxVus++; const sit = p.cle.split('.')[1], ici = `${m.abbr.join('-')} (camp ${camp}) ${l.minute}′ ${s} « ${p.texte} »`;
        if (!serre || !C.ROUTINE.has(l.kind)) fautes.push(ici + ' : hors propos');
        if (/Sirene/.test(sit) !== l.minute >= 80) fautes.push(ici + ' : sirène');
        if (sit === 'bonus') { const e = l.essaisApres; if (!(s[camp] > s[1 - camp] && e[camp] - e[1 - camp] === 2)) fautes.push(ici + ' : bonus'); }
        else if (!ENJEU[sit](s, camp)) fautes.push(ici + ' : faux');
        const n = /(\d+) points?\b/.exec(p.texte); if (n && +n[1] !== Math.abs(s[0] - s[1])) fautes.push(ici + ' : écart');
        if (/undefined|NaN|\{/.test(p.texte)) fautes.push(ici + ' : mal rempli');
        if (p.texte !== dernier && exemples.length < 30 && camp === k % 2) exemples.push(ici);
        dernier = p.texte;
      }
    }
  });
  console.log(`fins serrées ${fins}/${matchs.length}, enjeux ${enjeuxVus}, minutes ralenties par match serré ${(minutes / Math.max(1, fins)).toFixed(1)}\n` + exemples.join('\n'));
  assert.ok(fins >= 24, fins + ' fins serrées');
  assert.deepEqual(fautes.slice(0, 8), [], fautes.length + ' enjeux faux');
});

test('Le match avance, les phrases déjà dites ne changent pas ; même partie, mêmes mots', () => {
  for (const [k, m] of matchs.slice(0, 12).entries()) {
    const tout = lire(m, k);
    for (const n of [40, 120, tout.lignes.length - 5]) {
      const debut = C.commenter(tout.lignes.slice(0, n), m.journal, { numero: k, sigles: m.abbr, camp: tout.camp, bonus: BONUS, nom });
      for (const cle of ['phrases', 'enjeux']) for (const [i, p] of debut[cle]) assert.deepEqual(p, tout[cle].get(i), `match ${k}, fait ${i}`);
    }
    assert.deepEqual([...lire(m, k).phrases], [...tout.phrases]);
  }
});

test('Variété : aucune tournure deux fois dans un match tant que d’autres conviennent, ni d’un match au suivant pour la même situation', () => {
  const texte = JSON.stringify(matchs.slice(0, 4).map(m => m.journal)), fautes = []; let avant = null, reprises = 0, communes = 0;
  matchs.forEach((m, k) => {
    const { phrases, enjeux } = lire(m, k), vues = new Map();
    for (const p of phrases.values()) { const [f, s, i] = p.cle.split('.'), cle = f + '.' + s; vues.set(cle, [...(vues.get(cle) || []), i]); }
    for (const p of new Set(enjeux.values())) { const [f, s, i] = p.cle.split('.'), cle = f + '.' + s; vues.set(cle, [...(vues.get(cle) || []), i]); }
    for (const [cle, l] of vues) {
      const [f, s] = cle.split('.'), mots = C.TOURNURES[f][s].mots, libres = mots.filter(x => !Array.isArray(x)).length;
      if (l.length <= libres && new Set(l).size !== l.length) fautes.push(`match ${k} ${cle} ${l}`);
      if (f !== 'routines' && avant?.has(cle)) { communes++; if (avant.get(cle).at(-1) === l[0]) reprises++; }
    }
    avant = vues;
  });
  assert.deepEqual(fautes.slice(0, 5), []);
  assert.ok(reprises <= communes * .02, `même tournure à la suite d’un match à l’autre : ${reprises}/${communes}`);
  for (const [f, sits] of Object.entries(C.TOURNURES)) for (const [s, { mots }] of Object.entries(sits)) {
    assert.ok(mots.length >= 4 && mots.some(x => !Array.isArray(x)), `${f}.${s} : quatre tournures au moins, une toujours vraie`);
    assert.equal(new Set(mots.map(String)).size, mots.length, `${f}.${s} : tournures distinctes`);
  }
  assert.equal(JSON.stringify(matchs.slice(0, 4).map(m => m.journal)), texte, 'le journal n’est pas touché');
});

test('Projection du direct : phrase du repère et du fil, enjeu du déroulé, texte du journal inchangé', () => {
  const m = matchs[0], lecteur = { scenes: l => l.map(() => ({ players: [], ball: { x: 1, y: 1 }, origin: { x: 1, y: 1 } })), transformation: () => null, profils: () => ({}),
    etat: () => ({ camp: 0, numero: 3, bonus: BONUS, rencontre: 'r', notes: { noms: Object.fromEntries(m.journal.filter(e => e.scene?.actor != null).map(e => [e.scene.actor, nom(e.scene.actor)])) } }) };
  const modele = events => ({ live: { events, teams: m.abbr.map(abbr => ({ abbr, name: abbr })), finished: false, score: m.score, stats: [], statsRows: [] }, next: { phase: 'league' } });
  const d = direct.project(modele(m.journal), 'aucun', lecteur);
  assert.equal(d.commentaireErreur, undefined);
  assert.ok(d.reperes.filter(r => r.nom).every(r => r.phrase && r.phrase.length < 90), 'chaque repère nommé a sa phrase');
  for (const l of d.fil) assert.equal(l.texte, m.journal[l.i].text);
});
