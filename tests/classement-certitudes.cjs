'use strict';
// Certitudes de classement (native/engine/classement-certitudes.cjs) : cas écrits à la main, barème relu sur les
// règles du moteur, puis vérification par force brute sur de petits championnats : tous les résultats possibles des
// matchs restants sont joués, et une certitude annoncée ne doit JAMAIS pouvoir être fausse.
const test = require('node:test');
const assert = require('node:assert/strict');
const { factory } = require('../native/engine/world-competitions.cjs');
const K = require('../native/engine/classement-certitudes.cjs');
const C = factory();

const bareme = id => K.baremeDe(C, id);
const lignes = pts => pts.map((points, i) => ({ clubId: i + 1, points }));
const par = res => Object.fromEntries(res.map(r => [r.clubId, r]));

// Issues réelles d'un match (points du domicile, du déplacement) : on sonde le vrai barème du moteur
// (C.matchBonus) sur une grille de scores et d'essais, sans recopier de seuil.
function issuesReelles(competitionId) {
  const out = new Set();
  for (let a = 0; a <= 30; a++) for (let b = 0; b <= 30; b++) for (let ta = 0; ta <= 5; ta++) for (let tb = 0; tb <= 5; tb++) {
    const bon = C.matchBonus(competitionId, [a, b], [ta, tb]), r = C.rules(competitionId);
    const pts = side => (a === b ? r.draw : (side === 0 ? a > b : b > a) ? r.win : r.loss) + (bon[side].bo ? 1 : 0) + (bon[side].bd ? 1 : 0);
    out.add(pts(0) + ',' + pts(1));
  }
  return [...out].map(s => s.split(',').map(Number));
}

test('barème : min et max d\'un match lus sur les règles du moteur, pour chaque championnat', () => {
  for (const id of ['elite', 'accession', 'prem', 'urc']) {
    const sonde = issuesReelles(id).flat(), b = K.bornesMatch(bareme(id));
    assert.equal(b.max, Math.max(...sonde), id + ' : maximum d\'un match');
    assert.equal(b.min, Math.min(...sonde), id + ' : minimum d\'un match');
  }
  assert.deepEqual(K.bornesMatch(bareme('elite')), { min: 0, max: 5 });
  assert.deepEqual(K.bornesMatch({ victoire: 3, nul: 1, defaite: 0 }), { min: 0, max: 3 }, 'sans bonus : la victoire seule');
});

test('Top 14 à la main : qualifié certain, éliminé certain, incertain, avec deux journées restantes', () => {
  // 14 clubs classés dans l'ordre ; 2 journées restantes : au plus 10 points chacun.
  const pts = [80, 79, 70, 60, 50, 40, 30, 20, 19, 18, 17, 16, 15, 5];
  const matchs = [];
  for (let i = 1; i <= 13; i += 2) matchs.push({ homeId: i, awayId: i + 1 });
  for (const [a, b] of [[1, 3], [2, 4], [5, 7], [6, 8], [9, 11], [10, 12], [13, 14]]) matchs.push({ homeId: a, awayId: b });
  const r = par(K.evaluer({ classement: lignes(pts), restants: matchs, bareme: bareme('elite'), zones: K.zonesDe('elite') }));
  // Le meneur (80, ptsMin 80) : sûrement devant les 11 derniers (leur maximum est < 80 jusqu'au 4e, 70 + 10 = 80 non strict).
  assert.deepEqual([r[1].rangMin, r[1].rangMax], [1, 3]);
  assert.equal(r[1].statut, 'qualifie'); assert.equal(r[1].cible, 'phase-finale');
  assert.equal(r[1].zones['demi-directe'], 'ouvert', 'rang 3 encore possible : pas de demi-finale directe acquise');
  // Le 4e (60) : au pire 5e (le 5e peut le rejoindre à 60, jamais le dépasser strictement) : phase finale et Europe acquises.
  assert.deepEqual([r[4].rangMin, r[4].rangMax], [3, 5]);
  assert.equal(r[4].zones['phase-finale'], 'acquis'); assert.equal(r[4].zones.europe, 'acquis');
  // Le 8e (20, max 30) : six clubs sont sûrement devant (≥ 40 points), la phase finale est perdue ; maintien encore ouvert.
  assert.equal(r[8].zones['phase-finale'], 'perdu'); assert.equal(r[8].statut, 'elimine'); assert.equal(r[8].zones.maintien, 'ouvert');
  // Le 7e (30, max 40) : peut encore finir 6e (égalité à 40 avec le 6e) : incertain.
  assert.equal(r[7].zones['phase-finale'], 'ouvert'); assert.equal(r[7].statut, 'maintenu', 'maintenu certain (rang ≤ 12), phase finale encore ouverte');
  // Le dernier (5, max 15) : douze clubs ont au moins 16 points ; le 13e (15) peut le rejoindre : rang 13 ou 14.
  assert.deepEqual([r[14].rangMin, r[14].rangMax], [13, 14]);
  assert.equal(r[14].statut, 'elimine', 'le 13e rang joue le barrage : pas encore « relégué » d\'office');
  for (const x of Object.values(r)) assert.ok(x.rangMin <= x.rangMax);
});

test('cas simples : un seul match restant', () => {
  // 4 clubs, tout le monde a joué, rien à jouer : le classement est acquis (sauf égalités, jamais tranchées).
  const fin = K.evaluer({ classement: lignes([20, 15, 10, 5]), restants: [], bareme: bareme('elite'),
    zones: [{ id: 'haut', nature: 'qualification', entree: 2, sortie: 2, principale: true }, { id: 'bas', nature: 'maintien', entree: 3, sortie: 3 }] });
  assert.deepEqual(fin.map(x => x.statut), ['qualifie', 'qualifie', 'plus-de-course', 'relegue']);
  assert.deepEqual(fin.map(x => [x.rangMin, x.rangMax]), [[1, 1], [2, 2], [3, 3], [4, 4]]);
  // Égalité de points : jamais tranchée, donc rien d'acquis ni de perdu pour la place disputée.
  const egal = K.evaluer({ classement: lignes([10, 10, 5, 0]), restants: [], bareme: bareme('elite'),
    zones: [{ id: 'haut', nature: 'qualification', entree: 1, sortie: 1, principale: true }] });
  assert.equal(egal[0].zones.haut, 'ouvert'); assert.equal(egal[1].zones.haut, 'ouvert');
  assert.equal(egal[2].zones.haut, 'perdu');
});

test('la marge de 5 points par match restant : 6 points d\'avance avec un match, 5 sans', () => {
  const zones = [{ id: 'haut', nature: 'qualification', entree: 1, sortie: 1, principale: true }];
  const a = par(K.evaluer({ classement: lignes([16, 10]), restants: [{ homeId: 1, awayId: 2 }], bareme: bareme('elite'), zones }));
  // Le 1 finit au pire à 16, le 2 au mieux à 15 : 1er assuré, le 2e hors de la 1re place.
  assert.equal(a[1].zones.haut, 'acquis'); assert.equal(a[2].zones.haut, 'perdu');
  const b = par(K.evaluer({ classement: lignes([15, 10]), restants: [{ homeId: 1, awayId: 2 }], bareme: bareme('elite'), zones }));
  assert.equal(b[1].zones.haut, 'ouvert', 'à égalité possible (15 contre 15) : jamais de certitude');
});

test('Europe : acquis seulement aux rangs sûrs, jamais « perdu » (les tenants d\'un titre européen peuvent entrer de loin)', () => {
  assert.deepEqual(K.zonesDe('elite').find(x => x.id === 'europe'), { id: 'europe', nature: 'qualification', entree: 6, sortie: 14, principale: false });
  assert.deepEqual(K.zonesDe('prem').find(x => x.id === 'europe'), { id: 'europe', nature: 'qualification', entree: 6, sortie: 10, principale: false });
  assert.deepEqual(K.zonesDe('urc').find(x => x.id === 'europe'), { id: 'europe', nature: 'qualification', entree: 5, sortie: 16, principale: false });
  const pts = [50, 45, 40, 35, 30, 25, 20, 15, 10, 5, 3, 2, 1, 0];
  const r = par(K.evaluer({ classement: lignes(pts), restants: [], bareme: bareme('elite'), zones: K.zonesDe('elite') }));
  assert.equal(r[6].zones.europe, 'acquis'); assert.equal(r[7].zones.europe, 'ouvert'); assert.equal(r[9].zones.europe, 'ouvert');
  assert.equal(r[14].zones.europe, 'ouvert', 'même dernier : un tenant européen peut être qualifié');
  assert.equal(r[14].statut, 'relegue', 'dernier : maintien perdu (au-delà du 13e rang, barrage)');
  assert.equal(r[13].zones.maintien, 'ouvert', 'le 13e joue le barrage : ni maintenu ni relégué d\'office');
  assert.equal(r[12].zones.maintien, 'acquis'); assert.equal(r[12].statut, 'maintenu');
});

// Contrôle par énumération avec la VRAIE fonction qualifyEurope : tous les choix de tenants (Champions, Challenge,
// champion URC, champion et finaliste PREM) ; ce qui est annoncé acquis doit être qualifié dans tous, et un rang
// jamais annoncé « perdu » ; les rangs sûrs sont exactement ceux du module.
test('Europe : zonesDe contre qualifyEurope sur tous les choix de tenants', () => {
  const L = { elite: 14, prem: 10, urc: 16, accession: 16 }, clubs = [], tab = {};
  let id = 1;
  for (const l of Object.keys(L)) { tab[l] = []; for (let i = 0; i < L[l]; i++) { clubs.push({ id, leagueId: l }); tab[l].push(id++); } }
  clubs.push({ id: 900, leagueId: 'guest' }, { id: 901, leagueId: 'guest' });
  const cand = [undefined, ...tab.elite, ...tab.prem, ...tab.urc];
  const sures = { elite: new Set(tab.elite.map((_, i) => i + 1)), prem: new Set(tab.prem.map((_, i) => i + 1)), urc: new Set(tab.urc.map((_, i) => i + 1)) };
  const vues = { elite: new Set(), prem: new Set(), urc: new Set() };
  let configs = 0;
  for (const ch of cand) for (const cc of cand) for (const uc of [undefined, ...tab.urc.slice(0, 8)]) for (const pf of [undefined, ...tab.prem.slice(0, 4)]) {
    const titles = {};
    if (ch) titles.champions = ch; if (cc) titles.challenge = cc; if (uc) titles.urc = uc; if (pf) titles.prem = pf;
    let r; try { r = C.qualifyEurope({ tables: tab, clubs, season: 2027, titles, invitations: [900, 901] }); } catch (e) { continue; }
    configs++;
    for (const l of ['elite', 'prem', 'urc']) {
      const sel = new Set(r.byLeague[l]);
      tab[l].forEach((c, i) => { if (!sel.has(c)) sures[l].delete(i + 1); else vues[l].add(i + 1); });
    }
  }
  assert.ok(configs > 1000);
  for (const l of ['elite', 'prem', 'urc']) {
    const z = K.zonesDe(l).find(x => x.id === 'europe'), n = L[l];
    // « acquis » (rang ≤ entree) : qualifié dans tous les choix de tenants.
    for (let rang = 1; rang <= z.entree; rang++) assert.ok(sures[l].has(rang), `${l} : le rang ${rang} annoncé acquis peut être éliminé`);
    // « perdu » (rang > sortie) : jamais possible si un tenant peut s'y qualifier.
    for (let rang = z.sortie + 1; rang <= n; rang++) assert.ok(!vues[l].has(rang), `${l} : le rang ${rang} annoncé perdu peut se qualifier`);
    // Et les bornes sont serrées (aucune certitude réelle de plus ni de moins qu'annoncé).
    assert.equal(Math.max(...sures[l]), z.entree, l + ' : dernier rang toujours qualifié');
    assert.equal(Math.max(...vues[l]), z.sortie, l + ' : dernier rang pouvant se qualifier');
  }
});

test('Europe : le 9e du Top 14, de la PREM (10 clubs) et de l\'URC n\'est jamais « perdu » ; le 6e de l\'URC jamais « acquis »', () => {
  for (const [id, n] of [['elite', 14], ['prem', 10], ['urc', 16]]) {
    const pts = Array.from({ length: n }, (_, i) => 100 - 5 * i);
    const r = par(K.evaluer({ classement: lignes(pts), restants: [], bareme: bareme(id), zones: K.zonesDe(id) }));
    for (let rang = 1; rang <= n; rang++) assert.notEqual(r[rang].zones.europe, 'perdu', `${id} : rang ${rang} annoncé perdu`);
    if (n >= 9) assert.equal(r[9].zones.europe, 'ouvert');
    if (id === 'urc') { assert.equal(r[6].zones.europe, 'ouvert'); assert.equal(r[5].zones.europe, 'acquis'); }
  }
});

test('entrées invalides refusées', () => {
  assert.throws(() => K.evaluer({ classement: [], restants: [], bareme: bareme('elite') }));
  assert.throws(() => K.evaluer({ classement: lignes([1, 2]), restants: [{ homeId: 1, awayId: 9 }], bareme: bareme('elite') }));
  assert.throws(() => K.evaluer({ classement: lignes([1, 2]), restants: [{ homeId: 1, awayId: 1 }], bareme: bareme('elite') }));
  assert.throws(() => K.evaluer({ classement: [{ clubId: 1, points: 1 }, { clubId: 1, points: 2 }], bareme: bareme('elite') }));
  assert.throws(() => K.evaluer({ classement: lignes([1, 2]), bareme: bareme('elite'), zones: [{ id: 'x', nature: 'qualification', entree: 5, sortie: 5 }] }));
});

test('un retrait de points encore possible ne peut qu\'affaiblir les certitudes', () => {
  const zones = [{ id: 'haut', nature: 'qualification', entree: 1, sortie: 1, principale: true }];
  const base = { classement: lignes([16, 10]), restants: [{ homeId: 1, awayId: 2 }], bareme: bareme('elite'), zones };
  assert.equal(par(K.evaluer(base))[1].zones.haut, 'acquis');
  assert.equal(par(K.evaluer({ ...base, retraitsPossibles: { 1: 2 } }))[1].zones.haut, 'ouvert');
});

// ---------------------------------------------------------------------------------------------------------------
// Force brute : tous les résultats possibles, sur de petits championnats.
function prng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

// Vecteurs de points finaux atteignables (déduits des issues réelles), puis rang le meilleur et le pire de chaque club
// (égalité à l'avantage pour le meilleur rang, contre le club pour le pire rang : même convention que le module).
function verite(points, restants, issues) {
  const n = points.length, F = 64; // base de codage d'un vecteur (points finaux < 64)
  let vecteurs = new Set([points.reduce((acc, p, i) => acc + p * F ** i, 0)]);
  for (const m of restants) {
    const suivant = new Set(), a = m.homeId - 1, b = m.awayId - 1;
    for (const v of vecteurs) for (const [pa, pb] of issues) suivant.add(v + pa * F ** a + pb * F ** b);
    vecteurs = suivant;
    if (vecteurs.size > 4e5) return null; // scénario trop gros pour la force brute : écarté (compté)
  }
  const best = Array(n).fill(Infinity), worst = Array(n).fill(0);
  for (const v of vecteurs) {
    const p = []; let x = v; for (let i = 0; i < n; i++) { p.push(x % F); x = Math.floor(x / F); }
    for (let i = 0; i < n; i++) {
      let devant = 0, egalOuDevant = 0;
      for (let j = 0; j < n; j++) if (j !== i) { if (p[j] > p[i]) devant++; if (p[j] >= p[i]) egalOuDevant++; }
      best[i] = Math.min(best[i], 1 + devant); worst[i] = Math.max(worst[i], 1 + egalOuDevant);
    }
  }
  return { best, worst, nVecteurs: vecteurs.size };
}

function scenario(rand, n, journees) {
  const joue = Math.floor(rand() * 8) + 1; // journées déjà jouées : points de départ plausibles
  const points = Array.from({ length: n }, () => Math.floor(rand() * 5 * joue));
  const restants = [];
  for (let j = 0; j < journees; j++) {
    const ordre = [...Array(n).keys()].map(i => i + 1).sort(() => rand() - 0.5);
    for (let i = 0; i + 1 < ordre.length; i += 2) restants.push(rand() < 0.5 ? { homeId: ordre[i], awayId: ordre[i + 1] } : { homeId: ordre[i + 1], awayId: ordre[i] });
  }
  return { points, restants };
}

// Issues réduites (extrêmes réels : victoire 5-0, 4-2, 4-0, nuls 2-2 et 3-3 et leurs miroirs) pour 5 et 6 clubs : le
// jeu complet d'issues réelles (4 clubs) y donnerait des milliards de combinaisons.
const reduites = issues => issues.filter(([a, b]) => [[5, 0], [4, 2], [4, 0], [2, 2], [3, 3]].some(([x, y]) => (a === x && b === y) || (a === y && b === x)));
for (const [id, graines, taille] of [['elite', 100, [[4, 5], [4, 4], [5, 3], [6, 3], [5, 4], [6, 4]]], ['prem', 100, [[4, 5], [4, 4], [5, 3], [6, 3], [5, 4], [6, 4]]]]) {
  test(`force brute (${id}) : jamais une certitude fausse, et combien de certitudes évidentes sont trouvées`, () => {
    const issues = issuesReelles(id), b = bareme(id), rand = prng(20261214 + id.length);
    let ecartes = 0, analyses = 0, vraiesAcquises = 0, trouveesAcquises = 0, vraiesPerdues = 0, trouveesPerdues = 0, vraiesTot = 0, trouveesTot = 0;
    for (let s = 0; s < graines; s++) {
      const [n, journees] = taille[s % taille.length];
      const { points, restants } = scenario(rand, n, journees);
      const t = verite(points, restants, n >= 5 ? reduites(issues) : issues);
      if (!t) { ecartes++; continue; }
      // Zones tirées au sort, y compris asymétriques (entrée ≠ sortie).
      const k = 1 + Math.floor(rand() * (n - 1)), ecart = Math.floor(rand() * 2);
      const zones = [{ id: 'haut', nature: 'qualification', entree: k, sortie: Math.min(n, k + ecart), principale: true }, { id: 'bas', nature: 'maintien', entree: Math.max(0, n - 2), sortie: Math.max(n - 2, n - 1) }];
      const res = K.evaluer({ classement: lignes(points), restants, bareme: b, zones });
      res.forEach((r, i) => {
        analyses++;
        // 1. L'intervalle de rang annoncé contient tous les rangs possibles.
        assert.ok(r.rangMin <= t.best[i] && r.rangMax >= t.worst[i], `${id} #${s} club ${i + 1} : [${r.rangMin},${r.rangMax}] ne couvre pas [${t.best[i]},${t.worst[i]}]`);
        for (const z of zones) {
          // 2. « acquis » ⇒ vrai dans tous les résultats ; « perdu » ⇒ faux dans tous.
          if (r.zones[z.id] === 'acquis') assert.ok(t.worst[i] <= z.entree, `${id} #${s} club ${i + 1} : ${z.id} annoncé acquis à tort`);
          if (r.zones[z.id] === 'perdu') assert.ok(t.best[i] > z.sortie, `${id} #${s} club ${i + 1} : ${z.id} annoncé perdu à tort`);
          const vraiA = t.worst[i] <= z.entree, vraiP = t.best[i] > z.sortie;
          vraiesAcquises += vraiA; trouveesAcquises += vraiA && r.zones[z.id] === 'acquis';
          vraiesPerdues += vraiP; trouveesPerdues += vraiP && r.zones[z.id] === 'perdu';
        }
        // 3. Le statut résumé suit la même règle.
        if (r.statut === 'relegue') assert.ok(t.best[i] > zones[1].sortie);
        if (r.statut === 'qualifie') assert.ok(t.worst[i] <= zones[0].entree);
        if (r.statut === 'maintenu') assert.ok(t.worst[i] <= zones[1].entree);
        if (r.statut === 'elimine') assert.ok(t.best[i] > zones[0].sortie);
      });
      vraiesTot = vraiesAcquises + vraiesPerdues; trouveesTot = trouveesAcquises + trouveesPerdues;
    }
    const pc = (a, b2) => b2 ? Math.round(100 * a / b2) + ' %' : 'n/a';
    console.log(`[force brute ${id}] ${graines} championnats, ${analyses} clubs : certitudes réelles trouvées ${trouveesTot}/${vraiesTot} (${pc(trouveesTot, vraiesTot)}) — acquises ${trouveesAcquises}/${vraiesAcquises}, perdues ${trouveesPerdues}/${vraiesPerdues} ; fausses annoncées : 0 ; scénarios écartés (trop gros) : ${ecartes}`);
    assert.ok(vraiesTot > 0);
  });
}

// --- Branchement à l'écran Classements : zones du moteur → mots affichés ----------------------------------------------
const zonesMoteur = require('../native/engine/world-standings-zones.json').competitions;
const zonesDe = (id, n) => K.zonesDepuisCarte(zonesMoteur[id].zones, n);

test('zones de l\'écran : phase finale et maintien lus sur la carte du moteur, Europe et montée jamais annoncées', () => {
  assert.deepEqual(zonesDe('elite', 14), [{ id: 'phase-finale', nature: 'qualification', entree: 6, sortie: 6, principale: true }, { id: 'maintien', nature: 'maintien', entree: 12, sortie: 13 }]);
  assert.deepEqual(zonesDe('accession', 16).map(z => [z.id, z.entree, z.sortie]), [['phase-finale', 6, 6], ['maintien', 14, 15]]);
  assert.deepEqual(zonesDe('prem', 10).map(z => [z.id, z.entree, z.sortie]), [['phase-finale', 4, 4]], 'PREM : pas de relégation');
  assert.deepEqual(zonesDe('urc', 16).map(z => [z.id, z.entree, z.sortie]), [['phase-finale', 8, 8]]);
  assert.deepEqual(zonesDe('jlo-d2', 8), [], 'montée : rien annoncé');
});

test('mots affichés : jamais « Éliminé », « Maintenu » avant « Non qualifié », rien sans certitude', () => {
  assert.equal(K.etiquette({ 'phase-finale': 'perdu', maintien: 'acquis' }), 'Maintenu');
  assert.equal(K.etiquette({ 'phase-finale': 'perdu', maintien: 'ouvert' }), 'Non qualifié');
  assert.equal(K.etiquette({ 'phase-finale': 'perdu' }), 'Non qualifié');
  assert.equal(K.etiquette({ 'phase-finale': 'ouvert', maintien: 'perdu' }), 'Relégué');
  assert.equal(K.etiquette({ 'phase-finale': 'acquis', maintien: 'acquis' }), 'Qualifié');
  assert.equal(K.etiquette({ 'phase-finale': 'ouvert', maintien: 'ouvert' }), null);
  assert.equal(K.etiquette({}), null);
});

test('classement terminé : le rang final est lu, sauf égalité à départager (alors seules les bornes comptent)', () => {
  const l = (rang, points, egaliteOuverte = false) => ({ clubId: rang, points, rang, egaliteOuverte });
  const zones = zonesDe('elite', 14);
  const table = Array.from({ length: 14 }, (_, i) => l(i + 1, 80 - i));
  const mots = K.pourClassement({ lignes: table, restants: [], zones });
  assert.equal(mots.get(1), 'Qualifié'); assert.equal(mots.get(6), 'Qualifié'); assert.equal(mots.get(7), 'Maintenu');
  assert.equal(mots.get(12), 'Maintenu'); assert.equal(mots.get(13), 'Non qualifié'); assert.equal(mots.get(14), 'Relégué');
  const egalite = table.map(x => ({ ...x, points: x.rang === 6 || x.rang === 7 ? 74 : x.points, egaliteOuverte: x.rang === 6 || x.rang === 7 }));
  const sans = K.pourClassement({ lignes: egalite, restants: [], zones });
  assert.equal(sans.get(6), 'Maintenu', 'égalité 6e/7e non tranchée : pas « Qualifié », seul le maintien est acquis'); assert.equal(sans.get(7), 'Maintenu');
  assert.equal(sans.get(1), 'Qualifié');
});

test('entrée douteuse : aucun mot, jamais d\'exception (points négatifs après retrait)', () => {
  const mots = K.pourClassement({ lignes: [{ clubId: 1, points: -2, rang: 1 }, { clubId: 2, points: 0, rang: 2 }], restants: [{ homeId: 1, awayId: 2 }], zones: zonesDe('prem', 10) });
  assert.equal(mots.size, 0);
});

for (const [id, n, journees] of [['elite', 5, 3], ['accession', 6, 3], ['prem', 5, 4]]) {
  test(`force brute des mots affichés (${id}) : « Qualifié », « Maintenu », « Non qualifié », « Relégué » jamais faux`, () => {
    const issues = issuesReelles(id), rand = prng(1214 + n);
    // Zones réduites à la taille du petit championnat, même forme que la carte (phase finale, maintien, relégation).
    const zones = [{ id: 'phase-finale', nature: 'qualification', entree: 2, sortie: 2, principale: true }, { id: 'maintien', nature: 'maintien', entree: n - 2, sortie: n - 1 }];
    let annonces = 0;
    for (let s = 0; s < 60; s++) {
      const { points, restants } = scenario(rand, n, journees);
      const t = verite(points, restants, n >= 5 ? reduites(issues) : issues);
      if (!t) continue;
      const mots = K.pourClassement({ lignes: points.map((p, i) => ({ clubId: i + 1, points: p, rang: i + 1, egaliteOuverte: false })), restants, zones });
      for (const [clubId, mot] of mots) {
        const i = clubId - 1; annonces++;
        if (mot === 'Qualifié') assert.ok(t.worst[i] <= 2, 'Qualifié faux');
        if (mot === 'Non qualifié') assert.ok(t.best[i] > 2, 'Non qualifié faux');
        if (mot === 'Maintenu') assert.ok(t.worst[i] <= n - 2, 'Maintenu faux');
        if (mot === 'Relégué') assert.ok(t.best[i] > n - 1, 'Relégué faux');
      }
    }
    assert.ok(annonces > 0, 'au moins une certitude trouvée');
  });
}
