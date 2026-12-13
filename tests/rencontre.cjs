'use strict';
// Page d'une rencontre (Compétitions > un match, 07/12/2026) : lecture moteur `match_sheet` (avant-match.cjs
// `rencontre`) sur une carrière Monde (club 102, cadence de la semaine). Rencontre à venir de notre club, rencontre
// jouée entre deux autres clubs, face-à-face conservé après l'intersaison (anomalie : il ne lisait que `S.history`,
// vidé à chaque nouvelle saison), lecture seule (ni état ni graine changés), connaissance des joueurs respectée.
const test = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
test.after(() => jeu.fermer());
const run = source => jeu.bridge.vm.run(source);
const etat = source => JSON.parse(run('JSON.stringify(' + source + ')'));
const lire = id => jeu.call('match_sheet', { fixture: id }).matchSheet;

let model = M.creer(jeu, 102);
model = M.jusquAuMatch(jeu, model);
const premiere = { id: etat('CDWorldCareer.userFixture(S).id'), lu: null };
premiere.lu = lire(premiere.id);
model = M.jouer(jeu, model, 3);
model = M.jusquAuMatch(jeu, model);

test('Première journée : rien de joué, aucun chiffre inventé', () => {
  const r = premiere.lu;
  assert.equal(r.fixtureId, premiere.id);
  assert.equal(r.joue, false);
  assert.equal(r.stats, null);
  assert.deepEqual(r.forme, [[], []]);
  assert.equal(r.faceAFace.joues, 0);
  assert.deepEqual(r.faceAFace.derniers, []);
  assert.ok(typeof r.arbitre === 'string' && r.arbitre, 'arbitre désigné pour notre prochain match');
  for (const camp of r.joueurs) for (const j of camp.joueurs) assert.equal(j.chiffre, null);
});

test('Match à venir : joueurs à suivre des deux clubs, niveau et potentiel sous la connaissance du manager', () => {
  const id = etat('CDWorldCareer.userFixture(S).id'), r = lire(id), own = etat('S.club');
  assert.equal(r.joue, false);
  assert.equal(r.pov, own);
  assert.equal(r.joueurs.length, 2);
  r.joueurs.forEach((camp, i) => {
    assert.ok(camp.joueurs.length >= 1 && camp.joueurs.length <= 3);
    const effectif = etat('S.clubs[' + r.pair[i] + '].players.map(p=>String(p.id))');
    for (const j of camp.joueurs) {
      assert.ok(effectif.includes(String(j.id)), j.name + ' est de ce club');
      assert.equal(j.joueur.potential, null, 'potentiel jamais publié');
      if (r.pair[i] !== own) assert.equal(j.joueur.rating, null, 'Niveau d’un adversaire non observé caché');
    }
  });
});

test('Entre deux autres clubs, rencontre jouée : score et statistiques de l’historique, vues par le club qui recevait', () => {
  const r0 = etat('S.history.find(r=>!r.pair.includes(S.club)&&Array.isArray(r.stats))');
  const r = lire(r0.fixtureId);
  assert.equal(r.joue, true);
  assert.deepEqual(r.pair, r0.pair);
  assert.equal(r.pov, r0.pair[0]);
  assert.equal(r.joueurs, null);
  assert.equal(r.meteo, r0.weather ?? null);
  assert.ok(typeof r.stade === 'string' && r.stade, 'stade du calendrier : un résultat de l’historique ne le porte pas');
  const lignes = Object.fromEntries(r.stats.map(l => [l[0], l.slice(1)]));
  assert.deepEqual(lignes.essais.slice(0, 2), r0.tries);
  assert.deepEqual(lignes.melees, [r0.stats[0].scrumsWon, r0.stats[1].scrumsWon, r0.stats[0].scrums, r0.stats[1].scrums]);
  assert.deepEqual(lignes.penalites.slice(0, 2), [r0.stats[0].penalties, r0.stats[1].penalties]);
  if (lignes.possession) assert.equal(lignes.possession[0] + lignes.possession[1], 100);
  assert.ok(r.faceAFace.joues >= 1);
  assert.equal(r.faceAFace.derniers[0].fixtureId, r0.fixtureId);
});

test('Lecture seule : ni la carrière ni la graine ne bougent, rencontre inconnue sans erreur', () => {
  const id = etat('CDWorldCareer.userFixture(S).id');
  const avant = run('JSON.stringify(S)'), graine = run('Math.random.toString()');
  lire(id);
  lire(etat('S.history[0].fixtureId'));
  assert.equal(lire('rencontre:inconnue').inconnue, true);
  assert.equal(run('JSON.stringify(S)'), avant);
  assert.equal(run('Math.random.toString()'), graine);
  assert.equal(jeu.brut('match_sheet', { fixture: 12 }).ok, false);
});

// En dernier : l'état est modifié comme le fait l'intersaison (world-career.cjs newSeason), puis rendu.
test('Après l’intersaison : le face-à-face garde les duels des saisons passées', () => {
  const duel = etat('S.history.find(r=>r.pair.includes(S.club))');
  const own = etat('S.club'), adv = duel.pair.find(id => id !== own);
  const lecture = () => etat('nativeSystems.domain("avantMatch").confrontations(S,' + own + ',' + adv + ')');
  const avant = lecture();
  assert.ok(avant.joues >= 1);
  run('globalThis.__avant=JSON.stringify({s:S.season,h:S.history,c:S.clubSheet});S.season++;nativeSystems.domain("clubSheet").archiverConfrontations(S);S.history=[];');
  try {
    const apres = lecture();
    assert.equal(apres.joues, avant.joues, 'bilan conservé');
    assert.deepEqual([apres.victoires, apres.nuls, apres.defaites], [avant.victoires, avant.nuls, avant.defaites]);
    assert.deepEqual(apres.derniers.map(d => [d.fixtureId, d.pour, d.contre, d.issue]), avant.derniers.map(d => [d.fixtureId, d.pour, d.contre, d.issue]));
    assert.equal(apres.derniers[0].saison, 1);
  } finally {
    run('{const x=JSON.parse(__avant);S.season=x.s;S.history=x.h;S.clubSheet=x.c;}');
  }
});
