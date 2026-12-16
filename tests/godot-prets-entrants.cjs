'use strict';
// Recrutement › Prêts (proposition A choisie le 16/12/2026) dans le vrai jeu : carrière Monde (club d’Élite) avec un
// troisième ligne blessé ; onglet, liste, demande refusée, demande acceptée, puis l’emprunté dans l’Effectif et sa fiche.
// Les OUI et les NON viennent du moteur ; l'essai Node cherche seulement à qui les demander (après l'export).
// CD_PRETS_ENTRANTS_CAPTURES=<dossier> (+ CD_PRETS_ENTRANTS_TAILLE=LxH) : captures.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');

// Le blessé : un troisième ligne que le staff note C+ (Léon Sow), pour voir MIEUX, PAREIL et MOINS BIEN d'un même écran.
function preparer(sortie) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  try {
    M.creer(jeu, 7);
    // Un blessé écrit hors moteur (le moteur n'a pas de commande pour blesser), puis rechargé par une sauvegarde signée,
    // comme dans helpers/support-ui-prepare.cjs ; son point médical est ensuite réglé par les commandes du jeu.
    const doc = JSON.parse(jeu.call('export').meta.exportText), blesse = 'lnr:12477';
    doc.state.clubs[7].players.find(p => p.id === blesse).injury = 8;
    signerExport(doc, jeu.bridge.vm);
    let model = jeu.call('import', { text: JSON.stringify(doc) });
    const soins = model.clubLife.clubSupport;
    model = jeu.regler(jeu.call('medical_protocol', { context: soins.context, id: blesse, protocol: 'standard' }));
    assert.equal(model.clubLife.clubMeetings.scene, null, 'aucun rendez-vous en attente');
    const depart = jeu.call('export').meta.exportText;
    fs.writeFileSync(sortie, depart);
    const candidats = jeu.call('prets_entrants_sheet').pretsEntrantsSheet.candidats;
    assert.ok(candidats.every(c => c.rang >= 3), 'ni titulaire ni première doublure dans la liste');
    const demander = c => {
      // Chaque demande part de la même partie : un accord trouvé en cherchant ne doit pas fausser la suite.
      jeu.call('import', { text: depart });
      const r = jeu.brut('pret_entrant_demander', { playerId: c.id, part: 75, duree: 8 });
      assert.equal(r.ok, true, r.error);
      return r.model.meta.pretEntrant;
    };
    let non = null, oui = null;
    // Seulement ceux que le plafond salarial laisse demander à 75 % (les autres n'ont pas de bouton).
    const payables = candidats.filter(c => c.parts.find(p => p.part === 75).blocage === null);
    for (const c of payables.filter(c => c.rang >= 3)) { if (!demander(c).accepte) { non = c; break; } }
    for (const c of payables.filter(c => c.rang >= 3 && c.age <= 23)) { if (demander(c).accepte) { oui = c; break; } }
    console.log('INFO payables', payables.length, 'sur', candidats.length);
    assert.ok(non && oui, 'un refus et un accord au poste du blessé');
    // Un second accord après le premier, pour la demande faite au clavier.
    jeu.call('import', { text: depart });
    assert.equal(jeu.call('pret_entrant_demander', { playerId: oui.id, part: 75, duree: 8 }).meta.pretEntrant.accepte, true);
    const oui2 = payables.find(c => c.id !== oui.id && c.id !== non.id && c.age <= 23
      && jeu.brut('pret_entrant_demander', { playerId: c.id, part: 75, duree: 8 }).model?.meta.pretEntrant.accepte);
    assert.ok(oui2, 'un second accord au poste du blessé');
    return { non: non.id, oui: oui.id, oui2: oui2.id };
  } finally { jeu.fermer(); }
}

test('Recrutement › Prêts : demander, NON puis OUI, l’emprunté dans l’Effectif (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-entrants-godot-'));
  const exportPath = path.join(profile, 'carriere.json');
  const choix = preparer(exportPath);
  const captures = process.env.CD_PRETS_ENTRANTS_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_PRETS_ENTRANTS_TAILLE || '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-prets-entrants.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_PRETS_EXPORT: exportPath, CD_PRETS_NON: choix.non, CD_PRETS_OUI: choix.oui, CD_PRETS_OUI2: choix.oui2 },
    encoding: 'utf8', windowsHide: true, timeout: 420000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /PRETS|FAIL|ERROR|INFO/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /PRETS ENTRANTS \d+ controles, 0 echec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  fs.rmSync(profile, { recursive: true, force: true });
});
