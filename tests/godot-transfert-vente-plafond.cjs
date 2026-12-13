'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const projet = path.resolve(__dirname, '../native/godot');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('La zone de relance en vente prévoit la pastille « Plafond »', () => {
  const source = fs.readFileSync(path.join(projet, 'ui/immersive08/transfert_vente.gd'), 'utf8');
  const actions = source.split(/^static func /m).find(fonction => fonction.startsWith('_actions('));
  assert.ok(actions && /"Plafond"/.test(actions), '« Demander plus » ne présente aucune pastille Plafond');
});

test('Monde : le modèle distingue un palier autorisé, un plafond atteint et une offre déjà relancée', async t => {
  const jeu = ouvrir({ testVm: true });
  let offres;
  try {
    creer(jeu);
    offres = jeu.bridge.vm.run(`JSON.stringify((() => {
      const p = club().players.find(p => p.contractEnd > S.season && !venteGarde(p) && !calRaisonRetraite(p));
      p.salary = 2000;
      p.contractEnd = S.season + 1;
      const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0);
      const o = { id: 'vente-plafond', playerId: p.id, buyer: acheteur.id, fee: 94000, expires: S.economy.week + 1 };
      S.economy.offers = [o];
      const mixte = venteVue().offers[0];
      o.fee = calIndemnite(p, 1e9);
      const auPlafond = venteVue().offers[0];
      o.countered = 5;
      return [mixte, auPlafond, venteVue().offers[0]];
    })())`);
  } finally { jeu.fermer(); }

  assert.deepEqual(JSON.parse(offres).map(({ counter }) => [counter.available, counter.availablePercents]), [
    [true, [5, 10]], [true, []], [false, []],
  ]);

  await t.test('Godot : seules les relances bloquées par le plafond portent la pastille', { skip: !godot && 'SDK Godot requis' }, () => {
    const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', projet,
      '--script', path.join(__dirname, 'godot-transfert-vente-plafond.gd')], {
      encoding: 'utf8', windowsHide: true,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_VENTE_PLAFOND_OFFRES: offres },
    });
    if (resultat.error) throw resultat.error;
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.equal(resultat.status, 0, journal);
    assert.match(journal, /VENTE PLAFOND OK/);
  });
});
