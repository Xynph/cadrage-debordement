'use strict';
// Jauges plafond salarial et JIFF de la barre haute dans le vrai jeu Godot (carrière Monde, world-champ) :
// Toulouse (club 0, Top 14, deux règles) puis un club sans règle (barre inchangée). Présence, valeurs, fenêtre des
// trois saisons, Composition (« avant › après », « AVEC CE XV »), loupe et Ctrl K, « APRÈS SIGNATURE », pastilles JIFF
// du rapport du recruteur, aucun débordement de la barre à 1280×720, 1920×1080 et 2560×1440.
// Captures : CD_JAUGES_CAPTURES=1 (rendu graphique), dans CD_JAUGES_OUTPUT.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

// Une journée déléguée pour le club à règles : les statuts JIFF naissent à la première clôture de semaine.
function preparer(profil, choisirClub, journees) {
  const bridge = createBridge({ dataDir: profil, seed: 607655, now: 1794178800000, testVm: true });
  let id = 0, model;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); model = r.model; return model; };
  try {
    call('new_career', { mode: 'world-champ', club: 0 });
    const club = choisirClub(bridge);
    if (club !== 0) call('new_career', { mode: 'world-champ', club });
    for (let j = 0, garde = 0; j < journees && garde < 20; garde++) {
      model = settleClubMeetings(model, call) || model;
      if (model.next) {
        if (!model.selection.valid) call('auto_lineup');
        model = skipMatchTalk(call('begin_match'), call);
        call('delegate'); j++;
        model = skipMatchTalk(model, call);
        model = settleClubMeetings(model, call) || model;
      }
      const r = bridge.handle({ id: ++id, command: 'finish_round', payload: {} });
      if (r.ok) model = r.model;
    }
    call('save');
    return model;
  } finally { bridge.close(); }
}

const sansRegle = bridge => {
  const ligues = JSON.parse(bridge.vm.run('JSON.stringify(Object.fromEntries(Object.entries(S.worldMode.leagues).map(([k,v])=>[k,v.members])))'));
  const cle = Object.keys(ligues).find(k => !['elite', 'accession', 'prem', 'nationale'].includes(k));
  assert.ok(cle, 'un championnat sans plafond ni quota : ' + Object.keys(ligues));
  return ligues[cle][0];
};

function lancer(profil, scenario, sortie) {
  const captures = process.env.CD_JAUGES_CAPTURES === '1';
  const affichage = process.platform === 'linux' ? 'x11' : process.platform === 'darwin' ? 'macos' : 'windows';
  const args = [...(captures ? ['--display-driver', affichage, '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-jauges-reglement.gd')];
  const r = spawnSync(godot, args, { cwd: racine, encoding: 'utf8', timeout: 600000, windowsHide: true, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_JAUGES_SCENARIO: scenario, CD_JAUGES_OUTPUT: sortie, CD_JAUGES_CAPTURE: captures ? '1' : '0' } });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
  console.log(journal.split('\n').filter(l => /JAUGES|FAIL|ERROR/.test(l)).join('\n'));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-6000));
  assert.equal(r.status, 0, journal.slice(-6000));
  assert.match(journal, /JAUGES \d+ contrôles, 0 échec/);
}

test('Jauges plafond et JIFF dans la barre (Godot, Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const sortie = process.env.CD_JAUGES_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-jauges-ui-'));
  fs.mkdirSync(sortie, { recursive: true });
  const avec = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-jauges-avec-'));
  const sans = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-jauges-sans-'));
  try {
    const a = preparer(avec, () => 0, 1);
    assert.ok(a.clubLife.jauges?.quota && a.clubLife.jauges.seasons[0].cap, 'Toulouse : les deux règles');
    const b = preparer(sans, sansRegle, 0);
    assert.equal(b.clubLife.jauges, undefined, 'club sans règle : aucune jauge servie');
    lancer(avec, 'regles', sortie);
    lancer(sans, 'sans', sortie);
  } finally {
    fs.rmSync(avec, { recursive: true, force: true });
    fs.rmSync(sans, { recursive: true, force: true });
    if (!process.env.CD_JAUGES_OUTPUT) fs.rmSync(sortie, { recursive: true, force: true });
  }
});
