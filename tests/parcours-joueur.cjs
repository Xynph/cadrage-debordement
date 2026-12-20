'use strict';
// « Parcours du joueur » (fiche joueur, 19/12/2026) : frise assemblée sans rien inventer (parcours-joueur.cjs, pure) et faits
// gardés par la mémoire des joueurs (blessure, retour, prolongation, prêt ; journal d'avant = rien d'écrit).
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { build } = require('../native/engine/parcours-joueur.cjs');

test('Frise : ordre, faits réels seulement, fiche vide', () => {
  const releve = {
    mouvements: [[2, 1, 'a', 4, 0, 61, 'transfert', null], [1, 1, 'j', 0, 0, null, 'formation', null], [3, -1, 'z', 10, null, 70, 'vente', 5]],
    debuts: [['j', 1, 1, 3, null, 20, 10, 4, 52], ['j', 3, 1, 8, 63, 20, 10, 4, 54], ['j', 2, 1, 5, null, 12, 9, 2, 53]],
    faits: [['a', 1, 2, 12, 6], ['a', 2, 2, 18, 6], ['a', 3, 3, 2, 2029]],
    saisons: [[1, 20, [['a', 100, 60], ['j', 900, 55], ['x', 0, null]]], [2, 22, [['a', 1500, 63]]]],
    totaux: [['j', 1, 12, 3, 900]],
  };
  const f = build({ releve, memoire: { saisons: [{ saison: 1, capitaine: { id: 'a', nom: 'A' } }], courant: { saison: 2, capitaine: { id: 'j' } } }, titres: new Map([[1, 1], [2, 0]]) });
  // Ordre : saison, puis semaine (fait de saison entière en fin de saison).
  for (const l of Object.values(f)) for (let i = 1; i < l.length; i++) {
    const [p, q] = [l[i - 1], l[i]], w = x => (x < 0 ? 999 : x);
    assert.ok(p[0] < q[0] || p[0] === q[0] && w(p[1]) <= w(q[1]), 'ordre chronologique');
  }
  assert.deepEqual(f.j.filter(r => r[2] === 'debut').map(r => r[3]), [1, 2, 3], 'convocation, titularisation, essai dans l’ordre');
  assert.deepEqual(f.j.find(r => r[2] === 'bilan'), [1, -1, 'bilan', 12, 3, 900, null]);
  assert.deepEqual(f.a.filter(r => ['blessure', 'retour', 'prolongation'].includes(r[2])).map(r => r[2]), ['blessure', 'retour', 'prolongation']);
  // Titre seulement pour qui a joué la saison du titre ; capitaine de la saison.
  assert.ok(f.a.some(r => r[2] === 'titre' && r[0] === 1) && !f.a.some(r => r[2] === 'titre' && r[0] === 2));
  assert.ok(f.j.some(r => r[2] === 'titre' && r[0] === 1) && f.j.some(r => r[2] === 'capitaine' && r[0] === 2));
  // Aucun fait inventé : un joueur sans minute ni match n'a pas de bilan ; un joueur inconnu n'a pas de parcours.
  assert.ok(!f.x, 'sans minute : rien');
  assert.equal(f.nouveau, undefined, 'fiche vide');
  // Aucun Niveau dans la frise : ni à l'arrivée, ni aux débuts, ni au bilan.
  assert.ok(Object.values(f).flat().every(r => r[4] == null || r[2] === 'bilan' || r[2] === 'blessure' || r[2] === 'depart'), 'pas de Niveau');
  assert.ok(Object.values(f).flat().filter(r => r[2] === 'bilan').every(r => r[6] == null), 'bilan sans Niveau');
  assert.deepEqual(build({ releve: null }), {});
  assert.deepEqual(build({ releve: { mouvements: [], debuts: [], faits: [], saisons: [] } }), {});
});

test('Faits du parcours dans la mémoire des joueurs', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    const id = json('String(S.clubs[S.club].players[3].id)');
    const obs = () => run("nativeSystems.domain('memoireJoueurs').observe();''");
    const faits = () => json("nativeSystems.domain('memoireJoueurs').project().faits");
    obs();
    assert.deepEqual(faits(), [], 'premier relevé : aucun fait inventé');
    // Blessure puis retour.
    run(`S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)}).injury=5;''`);
    obs();
    run(`S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)}).injury=0;''`);
    obs();
    // Prolongation.
    run(`{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)});p.contractEnd=(p.contractEnd||S.season)+2;}''`);
    obs();
    let f = faits().filter(x => x[0] === id);
    assert.deepEqual(f.map(x => x[1]), [1, 2, 3], 'blessure, retour, prolongation');
    assert.equal(f[0][4], 5, 'semaines annoncées');
    // Le même état relevé deux fois n'ajoute rien.
    obs();
    assert.equal(faits().filter(x => x[0] === id).length, 3);
    run("nativeSystems.domain('memoireJoueurs').validate(S);''");
    // Journal d'avant : rien d'écrit.
    run("globalThis.nativeAncienParcours=true;''");
    run(`S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)}).injury=3;''`);
    obs();
    run("delete globalThis.nativeAncienParcours;''");
    assert.equal(faits().filter(x => x[0] === id).length, 3, 'ancien journal : rien');
    // Frise du moteur sur la projection réelle : ordre et ligne de ce joueur seulement.
    const releve = json("nativeSystems.domain('memoireJoueurs').project()");
    const p = build({ releve });
    assert.deepEqual((p[id] || []).map(r => r[2]), ['prolongation', 'blessure', 'retour']);
  } finally { jeu.fermer?.(); }
});
