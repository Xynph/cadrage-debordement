'use strict';
// Attribution unique du match (audit du 22/12/2026, trouvaille 7) : le moteur nomme dans son journal le tireur de la
// transformation et le fautif (en-avant, pénalité, ballon perdu) ; la feuille et la note lisent ce même nom. Sans la
// marque « attributionMatch » (ancienne ligne de journal) : aucun champ ni version, attribution d'avant. Le carton va au
// fautif nommé : avec la marque, le match est le même jusqu'au premier carton (tests/fautes-par-poste.cjs pour la répartition).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { worldYouth } = require('./helpers/youth-world-harness.cjs');
const MS = require('../native/engine/match-stats.cjs');
const { moteur } = require('../native/engine/match-notes.cjs');

// Matchs du calendrier Monde joués par le vrai moteur, buteur désigné : un centre à domicile, l'arrière en face.
// Chaque match part du même état et du même tirage, avec ou sans la marque.
function simuler(nombre, ancien = false) {
  const t = worldYouth({ seed: 827381, club: 0 });
  if (ancien) t.run('globalThis.nativeAncienAttribution=true');
  const matchs = [], depart = t.checkpoint();
  for (let i = 0; i < nombre; i++) {
    t.restore(depart); t.setSeed((4242 + i * 7919) >>> 0);
    matchs.push(JSON.parse(t.run(`(()=>{const liste=CDWorldCareer.fixtures(S),f=liste[${i}%liste.length];const pair=[f.homeId,f.awayId];for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
     S.club=pair[0];const l=createRugbyMatch(pair,null,false);l.playerRolesVersion=1;l.playerRoles=[{buteur:l.sheets[0].on[12]},{buteur:l.sheets[1].on[14]}];
     const buteurs=[l.playerRoles[0].buteur,l.playerRoles[1].buteur];
     for(let n=0;!l.finished;n++){if(n>4000)throw Error('boucle');l.paused=false;advanceRugby(l)}
     const joueurs={};for(const ci of pair)for(const p of S.clubs[ci].players)joueurs[p.id]={skills:p.skills};
     return JSON.stringify({cle:'attribution:${i}',version:l.attributionVersion??null,events:l.events,score:l.score,stats:l.stats,buteurs,joueurs});})()`)));
  }
  return matchs;
}
const NOMBRE = 8;
const MATCHS = simuler(NOMBRE);
const scenes = m => m.events.map(e => e.scene).filter(Boolean);
const compter = (liste) => liste.reduce((o, id) => { if (id != null) o[id] = (o[id] || 0) + 1; return o; }, {});
const feuille = m => MS.feuilleStatistiques(m.events, { cle: m.cle, joueurs: m.joueurs });
const champ = (f, c) => Object.fromEntries(Object.entries(f.joueurs).filter(([, j]) => j[c]).map(([id, j]) => [id, j[c]]));
const notes = m => moteur().noter(m.events, {}).joueurs;
const champNotes = (n, c) => Object.fromEntries(Object.entries(n).filter(([, j]) => j[c]).map(([id, j]) => [id, j[c]]));

test('Transformations : créditées au buteur désigné qui les a tirées, y compris avant sa première pénalité', () => {
  let total = 0;
  for (const m of MATCHS) {
    const f = feuille(m), attendu = [];
    for (const s of scenes(m)) if (s.kind === 'try' && typeof s.conversion === 'boolean') {
      const designe = m.buteurs[s.team];
      attendu.push(s.on[s.team].includes(designe) ? designe : s.kicker);
    }
    total += attendu.length;
    assert.deepEqual(champ(f, 'transformationsTentees'), compter(attendu), m.cle);
  }
  assert.ok(total > 20, 'transformations observées : ' + total);
});

test('En-avant : la feuille et la note reprennent le joueur nommé par le récit', () => {
  let total = 0;
  for (const m of MATCHS) {
    const fautes = scenes(m).filter(s => s.kind === 'hand-fault'), attendu = compter(fautes.map(s => s.actor));
    total += fautes.length;
    assert.deepEqual(champ(feuille(m), 'enAvant'), attendu, m.cle);
    const pertes = compter([...fautes.map(s => s.actor), ...scenes(m).filter(s => s.kind === 'turnover').map(s => s.offender)]);
    const n = notes(m);
    for (const [id, x] of Object.entries(pertes)) assert.ok((n[id]?.pertes || 0) >= x, m.cle + ' note : perte de ' + id);
  }
  assert.ok(total > 20, 'en-avant observés : ' + total);
});

test('Pénalités concédées : un seul fautif pour la feuille et la note, le joueur averti quand il y a carton', () => {
  let total = 0, cartons = 0;
  for (const m of MATCHS) {
    const liste = scenes(m), penalites = liste.filter(s => s.kind === 'penalty');
    assert.ok(penalites.every(s => s.offender != null && s.on[1 - s.team].includes(s.offender)), m.cle + ' : fautif nommé, sur le terrain');
    const attendu = compter(penalites.map(s => s.offender));
    assert.deepEqual(champ(feuille(m), 'penalitesConcedees'), attendu, m.cle);
    assert.deepEqual(champNotes(notes(m), 'penalites'), attendu, m.cle + ' note');
    total += penalites.length;
    liste.forEach((s, i) => {
      if (s.kind !== 'card' || !s.incident) return;
      const avant = liste.slice(0, i).reverse().find(x => x.kind === 'penalty');
      if (avant && avant.on[1 - avant.team].includes(s.actor)) { cartons++; assert.equal(avant.offender, s.actor, m.cle + ' : carton et pénalité'); }
    });
  }
  assert.ok(total > 60 && cartons > 0, `pénalités ${total}, cartons ${cartons}`);
});

test('Sans la marque « attributionMatch » : aucun champ nouveau, même match jusqu’au premier carton', () => {
  const anciens = simuler(NOMBRE, true);
  const nu = events => JSON.parse(JSON.stringify(events, (k, v) => k === 'kicker' || k === 'offender' ? undefined : v));
  anciens.forEach((a, i) => {
    assert.equal(a.version, null);
    assert.equal(MATCHS[i].version, 1);
    assert.equal(JSON.stringify(a.events).match(/"(kicker|offender)"/), null);
    // Le joueur averti n'est plus tiré au hasard : après un carton, la suite du match n'est plus la même.
    const carton = a.events.findIndex(e => e.type === 'card'), fin = carton < 0 ? a.events.length : carton;
    assert.equal(MATCHS[i].events.findIndex(e => e.type === 'card'), carton, a.cle + ' : premier carton au même fait');
    assert.deepEqual(a.events.slice(0, fin), nu(MATCHS[i].events.slice(0, fin)), a.cle + ' : déroulé identique jusqu’au premier carton');
    if (carton < 0) assert.deepEqual([a.events.length, a.score, a.stats], [MATCHS[i].events.length, MATCHS[i].score, MATCHS[i].stats]);
  });
});
