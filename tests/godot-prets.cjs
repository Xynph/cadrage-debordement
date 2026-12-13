'use strict';
// Effectif › Prêts (maquette B choisie par Léo, 08/12/2026) dans le vrai jeu : carrière Monde (club d'Élite) avec un
// prêt déjà parti depuis deux semaines ; onglet, glisser-déposer d'un joueur sur un club, suivi et rappel.
// CD_PRETS_CAPTURES=<dossier> (+ CD_PRETS_TAILLE=LxH) : captures de l'écran, du glisser et du suivi.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

function preparer(sortie) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  try {
    M.creer(jeu, 7);
    const feuille = jeu.call('prets_sheet').pretsSheet;
    // Prêt déjà en cours : un joueur et un club qui acceptent, de préférence avec clause de rappel.
    const choix = [];
    for (const [id, par] of Object.entries(feuille.reponses)) for (const [club, r] of Object.entries(par))
      if (!r.blocage && r.temps !== 'appoint') choix.push({ id, club: Number(club), r });
    choix.sort((a, b) => Number(b.r.rappel) - Number(a.r.rappel));
    const parti = choix.find(c => jeu.brut('pret_pro_conclure', { playerId: c.id, club: c.club }).ok);
    assert.ok(parti, 'un prêt de départ');
    for (let i = 0; i < 2; i++) jeu.regler(jeu.call('finish_round'));
    fs.writeFileSync(sortie, jeu.call('export').meta.exportText);
    return parti.id;
  } finally { jeu.fermer(); }
}

test('Effectif › Prêts : glisser un joueur sur un club (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-godot-'));
  const exportPath = path.join(profile, 'carriere.json');
  const parti = preparer(exportPath);
  const captures = process.env.CD_PRETS_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-prets.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_PRETS_EXPORT: exportPath, CD_PRETS_PARTI: parti },
    encoding: 'utf8', windowsHide: true, timeout: 400000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /PRETS|FAIL|ERROR|INFO/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /PRETS \d+ controles, 0 echec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  fs.rmSync(profile, { recursive: true, force: true });
});
