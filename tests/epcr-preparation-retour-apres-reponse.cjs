'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { creer, ouvrir } = require('./helpers/carriere-monde.cjs');

const source = name => fs.readFileSync(path.join(__dirname, '../native/godot', name), 'utf8');
const fonction = (source, nom) => {
  const corps = source.match(new RegExp(`^(?:static )?func ${nom}\\([\\s\\S]*?(?=^(?:static )?func |(?![\\s\\S]))`, 'm'));
  assert.ok(corps, nom);
  return corps[0];
};

// Le moteur produit un vrai verdict Monde. Les assertions portent ensuite sur
// le raccordement des fonctions Godot, sans simuler leurs effets en JavaScript.
test('Europe Monde : Précédent relit le verdict arrivé pendant la navigation', () => {
  const jeu = ouvrir({ hebdomadaire: true });
  try {
    const modele = creer(jeu, 0);
    const { competitionId, season, supported } = modele.epcrPreparation;
    assert.equal(season, '2026/27');
    assert.equal(supported, true);
    const registeredIds = [...modele.lineup, ...modele.reserves];
    const verdict = jeu.call('epcr_preview', { competitionId, registeredIds }).epcrPreparation;
    assert.deepEqual(verdict.registeredIds, registeredIds);
    assert.equal(verdict.registration.status, 'unknown');

    const page = source('ui/immersive08/europe_canvas.gd');
    const memoire = source('ui/management_state.gd');
    const navigation = source('ui/navigation_controller.gd');
    assert.equal(/etat\.(?:pending|requested)\b/.test(page), false,
      'une attente copiée avec le brouillon peut revenir après la réponse');
    assert.match(fonction(memoire, 'reading_snapshot'), /result\.ui\.europe = app\.management_ui\.europe/);
    assert.match(fonction(navigation, '_travel'), /U\.apply_reading\(app, entry\.reading\)[\s\S]*?app\._navigate\(entry\.route, false, true\)/);
    assert.match(fonction(memoire, 'apply_reading'), /app\.management_ui\.europe = reading\.ui\.europe/);

    const construire = fonction(page, '_construire');
    assert.match(fonction(page, '_verify'), /app\.set_meta\(REQUETE, \{"brouillon": etat, "ids": requested_ids\}\)/);
    assert.match(construire, /pending = is_same\(requete\.get\("brouillon"\), etat\)/);
    assert.match(construire, /verify\.disabled = not preview\.get\("supported", false\)[\s\S]*?if pending:/);
    assert.match(construire, /if pending:[\s\S]*?verify\.disabled = true[\s\S]*?elif bool\(etat\.get\("rapport", false\)\): _show_report\(\)/);
    const reponse = fonction(page, 'recevoir_modele');
    assert.match(reponse, /owner_app\.remove_meta\(REQUETE\)/);
    assert.match(reponse, /donnees: Dictionary = requete\.brouillon[\s\S]*?data\.get\("registeredIds", \[\]\) == requete\.ids:[\s\S]*?donnees\.preview = data\.duplicate\(true\)[\s\S]*?donnees\.rapport = true/);
    const moteur = source('main_moteur.gd');
    assert.match(fonction(moteur, 'receive'), /response_ok and received_command == "epcr_preview": Immersive\.EuropePage\.recevoir_modele\(value, m\)[\s\S]*?if response_ok: _send_queued_action\(m\)/);
    assert.match(fonction(moteur, '_send_queued_action'), /m\._command\(next\.command/);
    assert.match(fonction(moteur, 'failed'), /m\.last_command == "epcr_preview": Immersive\.EuropePage\.recevoir_echec\(message, m\)/);
    const echec = fonction(page, 'recevoir_echec');
    assert.match(echec, /owner_app\.remove_meta\(REQUETE\)[\s\S]*?donnees\.rapport = false[\s\S]*?donnees\.result = message/);
  } finally {
    jeu.fermer();
  }
});
