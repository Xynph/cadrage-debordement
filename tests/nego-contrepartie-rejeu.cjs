'use strict';
// Négociation : pas de baisse de salaire sans contrepartie, suite de tests/nego-contrepartie.cjs. Petit club (102, mode Monde) :
// une ligne de journal d'avant la marque « contrepartieSalaire » garde l'ancienne règle.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { verifier } = require('./helpers/nego-contrepartie.cjs');
const options = { timeout: 900000 };

// Moteur d'avant : la négociation se joue sans la règle, puis la marque est ôtée des lignes écrites. Même carrière ensuite
// (petit club) : règle d'avant et nouvelle comparées.
test('Petit club : ancienne ligne de journal rejouée avec l’ancienne règle ; sans contrepartie presque rien', options, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const E = require('./helpers/effets-simules.cjs'), J = require('../native/engine/action-journal.cjs');
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nego-contrepartie-')), partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe');
  const reglages = { mandatoryPress: false, savePolicy: 'mois' }, lire = j => j.bridge.vm.run('JSON.stringify(S.negoDonnant)');
  let jeu = E.ouvrir(partie, reglages), fin;
  try {
    const m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    jeu.call('save');
    jeu.bridge.vm.run('globalThis.nativeAncienContrepartieSalaire=true');
    // Un dossier où insister suffisait.
    let e = null;
    for (const p of m.squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)) {
      const cle = 'renew:' + p.id;
      if (!jeu.brut('nego_ouvrir', { playerId: p.id, kind: 'renew' }).ok) continue;
      jeu.brut('nego_echange', { cle, donne: [], demande: { salaire: 100 } });
      e = JSON.parse(lire(jeu)).dossiers[cle].echanges[0];
      if (e?.issue === 'accepte') break;
    }
    assert.equal(e?.issue, 'accepte', 'règle d’avant : insister suffisait');
    fin = lire(jeu);
    E.couper(partie, coupe);
    verifier(jeu, 'petit club');
  } finally { jeu.bridge.close(); }
  try {
    const f = path.join(E.profil(coupe), J.FILE), l = E.lignes(coupe), nego = l.filter(x => x.c?.startsWith('nego_'));
    assert.ok(nego.length >= 2 && nego.every(x => x.contrepartieSalaire === true), 'marque écrite');
    fs.writeFileSync(f, l.map(({ contrepartieSalaire, ...reste }) => JSON.stringify(reste)).join('\n') + '\n');
    jeu = E.ouvrir(coupe, reglages);
    try { assert.equal(jeu.call('snapshot').meta.autosave.notice?.alert, false); assert.equal(lire(jeu), fin, 'même négociation après reprise'); } finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
