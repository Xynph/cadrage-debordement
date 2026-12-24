'use strict';
// Fautes réparties par poste (marque « attributionMatch », docs/fautes-par-poste-20261222.md) : le fautif d'une pénalité
// est choisi selon son maillot et la cause de la faute, et le carton éventuel est pour lui. Mesure sur 200 matchs du
// calendrier Monde, chacun joué deux fois depuis le même état et le même tirage : avec la marque, et sans (règle de main).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { worldYouth } = require('./helpers/youth-world-harness.cjs');

const NOMBRE = 200;
function simuler(ancien) {
  const t = worldYouth({ seed: 827381, club: 0 });
  if (ancien) t.run('globalThis.nativeAncienAttribution=true');
  // Seule la marque attributionMatch est comparée ici ; le récit de perteNommee (24/12/2026) a son test : feuille-exacte.cjs.
  t.run('globalThis.nativeAncienPerteNommee=true');
  const depart = t.checkpoint(), matchs = [];
  for (let i = 0; i < NOMBRE; i++) {
    t.restore(depart); t.setSeed((90001 + i * 7919) >>> 0);
    matchs.push(JSON.parse(t.run(`(()=>{const liste=CDWorldCareer.fixtures(S),f=liste[${i}%liste.length];const pair=[f.homeId,f.awayId];for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
     S.club=pair[0];const l=createRugbyMatch(pair,null,false);
     for(let n=0;!l.finished;n++){if(n>4000)throw Error('boucle');l.paused=false;advanceRugby(l)}
     const r=CDMatchNotes.noterMatch(l),c=CDMatchNotes.contexte(l);
     // [maillot occupé (0 à 14), titulaire, note, pénalités concédées de la feuille]
     const joueurs=Object.entries(r.joueurs).map(([id,n])=>[c.postes[id]??-1,l.sheets[n.cote].initial.map(String).includes(String(id))?1:0,n.note,n.penalites]);
     const nu=e=>JSON.stringify(e,(k,v)=>k==='kicker'||k==='offender'?undefined:v);
     const carton=l.events.findIndex(e=>e.type==='card');
     // Pénalités [cause, détail, maillot du fautif nommé ou -1, maillot du joueur averti ou -1]
     const penalites=[];let derniere=null,scene=null;
     for(const e of l.events){const s=e.scene;if(!s)continue;
      if(s.kind==='penalty'){scene=s;derniere=[s.cause||'',s.detail||'',s.offender!=null?s.on[1-s.team].indexOf(s.offender):-1,-1,s.offender!=null&&!s.on[1-s.team].includes(s.offender)?1:0];penalites.push(derniere)}
      if(s.kind==='card'&&s.incident&&derniere&&scene&&s.team===1-scene.team&&derniere[3]<0)derniere[3]=scene.on[s.team].indexOf(s.actor);
     }
     return JSON.stringify({version:l.attributionVersion??null,score:l.score,sifflees:l.stats[0].penalties+l.stats[1].penalties,jaunes:l.stats[0].yellows+l.stats[1].yellows,
      joueurs,penalites,carton,avant:nu(carton<0?l.events:l.events.slice(0,carton)).length+':'+hacher(nu(carton<0?l.events:l.events.slice(0,carton)))});
     function hacher(s){let x=2166136261;for(let k=0;k<s.length;k++){x^=s.charCodeAt(k);x=Math.imul(x,16777619)}return x>>>0}})()`)));
  }
  return matchs;
}
const MARQUE = simuler(false), MAIN = simuler(true);
const somme = liste => liste.reduce((a, b) => a + b, 0);
const AVANTS = new Set(['scrum', 'maul']);

test('Chaque pénalité a un fautif sur le terrain, et aucun maillot ne concède plus de 15 % des pénalités', () => {
  const parMaillot = Array(15).fill(0); let total = 0;
  for (const m of MARQUE) {
    assert.equal(m.version, 1);
    for (const [, , maillot, , absent] of m.penalites) {
      assert.ok(maillot >= 0 && maillot < 15 && !absent, 'fautif nommé, sur le terrain');
      parMaillot[maillot]++; total++;
    }
  }
  assert.ok(total > 3000, 'pénalités observées : ' + total);
  const parts = parMaillot.map(n => 100 * n / total);
  parts.forEach((p, i) => assert.ok(p <= 15, `maillot ${i + 1} : ${p.toFixed(1)} % des pénalités`));
  // Ordres de grandeur du rugby professionnel : les avants concèdent environ 70 % des pénalités ; troisièmes lignes
  // et piliers en tête ; demis, ailiers et arrière loin derrière.
  const avants = somme(parts.slice(0, 8));
  assert.ok(avants >= 62 && avants <= 80, `part des avants : ${avants.toFixed(1)} %`);
  for (const discret of [8, 9, 10, 13, 14]) for (const expose of [0, 2, 5, 6])
    assert.ok(parts[discret] < parts[expose], `maillot ${discret + 1} (${parts[discret].toFixed(1)} %) sous le maillot ${expose + 1} (${parts[expose].toFixed(1)} %)`);
  // La feuille compte les mêmes pénalités, pour les mêmes joueurs.
  const feuille = Array(15).fill(0);
  for (const m of MARQUE) for (const [maillot, , , n] of m.joueurs) if (maillot >= 0 && maillot < 15) feuille[maillot] += n;
  assert.equal(somme(feuille), total, 'pénalités de la feuille');
});

test('Faute de mêlée, de touche ou de ballon porté : le fautif est un avant ; le carton va au fautif de l’action', () => {
  let conquete = 0, cartons = 0, cartonsMelee = 0;
  for (const m of MARQUE) for (const [cause, , maillot, averti] of m.penalites) {
    if (AVANTS.has(cause)) { conquete++; assert.ok(maillot < 8, `${cause} : fautif maillot ${maillot + 1}`); }
    if (averti >= 0) {
      cartons++; assert.equal(averti, maillot, 'joueur averti = fautif');
      if (cause === 'scrum') { cartonsMelee++; assert.ok(averti < 8, 'carton de mêlée à un avant'); }
    }
  }
  assert.ok(conquete > 400 && cartons > 150 && cartonsMelee > 10, `conquête ${conquete}, cartons ${cartons}, dont mêlée ${cartonsMelee}`);
});

test('Pas plus de titulaires à quatre pénalités ou plus dans un match que sans la marque', () => {
  const lourds = matchs => somme(matchs.map(m => m.joueurs.filter(([, titulaire, , n]) => titulaire && n >= 4).length));
  const pire = matchs => Math.max(...matchs.flatMap(m => m.joueurs.map(j => j[3])));
  assert.ok(lourds(MARQUE) <= lourds(MAIN), `titulaires-matchs à 4 pénalités ou plus : ${lourds(MARQUE)} (sans la marque : ${lourds(MAIN)})`);
  assert.ok(pire(MARQUE) <= pire(MAIN), `plus grand nombre de pénalités d'un joueur : ${pire(MARQUE)} (sans la marque : ${pire(MAIN)})`);
});

test('Même match que sans la marque jusqu’au premier carton ; scores, pénalités et cartons au même niveau', () => {
  let sansCarton = 0;
  MARQUE.forEach((m, i) => {
    const a = MAIN[i];
    assert.equal(a.version, null);
    assert.equal(m.carton, a.carton, `match ${i} : premier carton au même fait`);
    assert.equal(m.avant, a.avant, `match ${i} : déroulé identique jusqu'au premier carton`);
    // Aucun carton : rien ne distingue les deux matchs, hors le nom des fautifs.
    if (a.carton < 0) { sansCarton++; assert.deepEqual([m.score, m.sifflees, m.jaunes], [a.score, a.sifflees, a.jaunes], `match ${i}`); }
  });
  assert.ok(sansCarton >= 20, 'matchs sans carton : ' + sansCarton);
  // Après un carton, le joueur exclu n'est plus le même (le fautif, et non un joueur au hasard) : la suite du match
  // diffère, sans déplacer les moyennes.
  const moyenne = (matchs, f) => somme(matchs.map(f)) / matchs.length;
  const ecart = f => Math.abs(moyenne(MARQUE, f) / moyenne(MAIN, f) - 1);
  assert.ok(ecart(m => m.score[0] + m.score[1]) < 0.03, 'points par match');
  assert.ok(ecart(m => m.sifflees) < 0.03, 'pénalités par match');
  assert.ok(ecart(m => m.jaunes) < 0.08, 'cartons jaunes par match');
});

test('Notes : la moyenne de chaque maillot reste celle d’avant', () => {
  const moyennes = matchs => Array.from({ length: 15 }, (_, p) => { const n = matchs.flatMap(m => m.joueurs.filter(j => j[0] === p).map(j => j[2])); return somme(n) / n.length; });
  const marque = moyennes(MARQUE), main = moyennes(MAIN);
  // 200 matchs : l'écart type de la moyenne d'un maillot est d'environ 0,05 ; l'étalonnage à moins de 0,05 est mesuré
  // sur 2 000 matchs (docs/fautes-par-poste-20261222.md).
  // Maillot 6 à part : en direct, l'ancienne déduction le notait trop bas ; il est étalonné sur les matchs de carrière
  // (docs/fautes-par-poste-20261222.md, reprise du 24/12/2026) et remonte ici vers les autres, sans les dépasser.
  marque.forEach((n, p) => { if (p !== 5) assert.ok(Math.abs(n - main[p]) <= 0.12, `maillot ${p + 1} : ${n.toFixed(2)} contre ${main[p].toFixed(2)}`); });
  const autres = somme(marque.filter((_, p) => p !== 5)) / 14;
  assert.ok(marque[5] >= main[5] && marque[5] <= autres + 0.12, `maillot 6 : ${marque[5].toFixed(2)}, avant ${main[5].toFixed(2)}, autres maillots ${autres.toFixed(2)}`);
});
