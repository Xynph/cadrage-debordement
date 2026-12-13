'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le cumul d’une sauvegarde de la base reste lisible quand ses scores sont sortis de la fenêtre', t => {
  const { base, reprise } = require('./fixtures/confrontations-base-monde.json');
  assert.equal(base, 'e1a6d6e49');
  assert.equal(reprise.fenetre, 140);
  assert.deepEqual(reprise.events, []);
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, reprise.club);
  // Extrait de la sauvegarde S2 exportée et relue avec le moteur de la base.
  // Ces champs sont ceux que la fiche consulte pour ce rival, sans archive récente créée ici.
  jeu.bridge.vm.run(`(() => {
    const r = ${JSON.stringify(reprise)};
    S.season = r.season;
    S.history = r.history;
    if (r.clubSheet === null) delete S.clubSheet;
    else S.clubSheet = r.clubSheet;
    S.interclubWorld = CDInterclubWorld.state(S);
    S.interclubWorld.pairs = Object.fromEntries([r.pair]);
    S.interclubWorld.events = r.events;
    S = JSON.parse(JSON.stringify(S));
  })()`);
  const fiche = jeu.call('club_sheet', { club: reprise.rival }).clubSheet.headToHead;
  const paire = reprise.pair[1];
  assert.deepEqual([fiche.played, fiche.won, fiche.drawn, fiche.lost], [paire.games, paire.winsA, paire.draws, paire.winsB]);
  assert.deepEqual(fiche.last, []);

  const ui = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/club_sheet_canvas.gd'), 'utf8');
  const panneau = ui.match(/func _rivalry_panel\(\)[\s\S]*?(?=\nfunc )/u)[0];
  assert.match(panneau, /var last: Array = h2h\.get\("last", \[\]\)\s+if last\.is_empty\(\):\s+D\.text\([^\n]*"Aucun résultat"/u,
    'le cumul sans score utilise le libellé déjà affiché dans la fiche pour des résultats indisponibles');
});
