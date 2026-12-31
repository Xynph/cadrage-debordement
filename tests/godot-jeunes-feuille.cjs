'use strict';
// Feuille incomplète dans le vrai jeu : « Faire monter les jeunes » d'abord, les renforts payants en second choix quand
// ils sont nettement meilleurs. Captures (bureau caché) : CD_ESPOIR_CAPTURE=<préfixe>.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { spawnSync } = require('node:child_process');
const Monde = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_ESPOIR_CAPTURE || '';

test('Feuille incomplète : les jeunes du centre d’abord, les renforts ensuite', { skip: !godot && 'SDK Godot requis' }, () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-jeunes-feuille-'));
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff' }));
    m = Monde.jusquAuMatch(jeu, m);
    const lire = e => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + e + ')'));
    // Vingt et un joueurs disponibles : les places 22 et 23 restent vides.
    lire(`(() => {
      const par = [...club().players].sort((a, b) => b.rating - a.rating), garder = new Set();
      for (const i of [0, 1, 2]) par.filter(p => p.pos === POS[i]).slice(0, 2).forEach(p => garder.add(p.id));
      for (const p of par) if (garder.size < 21) garder.add(p.id);
      for (const p of club().players) { p.injury = 0; p.suspension = garder.has(p.id) ? 0 : 12; }
      return 1;
    })()`);
    jeu.call('auto_lineup');
    const depart = jeu.call('export').meta.exportText;
    // Premier cas : aucun libre au-dessus des jeunes.
    lire('(() => { for (const p of [...S.economy.freeAgents, ...S.market]) p.rating = Math.min(p.rating, 40); return 1; })()');
    m = jeu.regler(jeu.call('auto_lineup'));
    const [premier] = m.selection.coverage.jeunes;
    fs.writeFileSync(path.join(root, 'seuls.json'), jeu.call('export').meta.exportText);
    // Vrai cas : les libres retrouvent leur note. S'il n'y a alors aucun renfort, un libre qui joue au poste est relevé.
    jeu.call('import', { text: depart });
    if (!jeu.call('snapshot').selection.coverage.complement.contracts.length) {
      lire(`(() => {
        const ROLES = [1, 2, 3, 4, 4, 6, 6, 8, 9, 10, 11, 12, 12, 11, 15], role = ROLES[nativePositionAptitudes.positionNumber(${premier.slot}) - 1];
        const p = S.economy.freeAgents.find(x => { const a = nativePositionAptitudes.project(x); return [a.primaryPosition, ...a.primaryPositions, ...a.secondaryPositions].some(n => ROLES[n - 1] === role)
          && !x.injury && !(x.suspension > 0) && !CDWorldCareer.clubReleaseOn(S, x.id) && x.age < 30; });
        for (const x of [p, ...S.market.filter(q => q.id === p.id)]) { x.rating = ${premier.niveau} + 12; x.salary = 900; }
        return 1;
      })()`);
      console.log('MIEUX : libre relevé');
    } else console.log('MIEUX : renfort trouvé sans rien changer aux libres');
    const contrats = jeu.call('snapshot').selection.coverage.complement.contracts;
    assert.ok(contrats.length, 'un renfort nettement meilleur');
    console.log(JSON.stringify(contrats.map(c => [c.slot, c.poste, c.niveau, c.remplaceNom])));
    fs.writeFileSync(path.join(root, 'mieux.json'), jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
  if (captures) fs.mkdirSync(path.dirname(captures + 'x'), { recursive: true });
  const result = spawnSync(godot, [...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-jeunes-feuille.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 420000,
    env: { ...process.env, APPDATA: path.join(root, 'appdata'), CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'), CD_JEUNES_DOSSIER: root },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.rmSync(root, { recursive: true, force: true });
  if (result.error) { console.log(log); throw result.error; }
  assert.equal(result.status, 0, log);
  assert.match(log, /JEUNES_FEUILLE \d+ controles, 0 echec/, log);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/, log);
});
