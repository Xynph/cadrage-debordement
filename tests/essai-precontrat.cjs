'use strict';
// Essai jetable (branche -cap) : carrière Monde jouée jour par jour jusqu'en janvier, puis un pré-contrat signé d'un clic dans le vrai Godot.
const assert = require('node:assert/strict'); const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('../tests/helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-precontrat-')), sortie = process.env.CD_SIGNATURE_CAPTURES;
fs.mkdirSync(sortie, { recursive: true });
const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, memoDomains: false });
let choix;
try {
  let m = M.creer(jeu, 102);
  for (let k = 0; k < 400 && m.meta.calendarToday < '2027-01-04'; k++) {
    m = jeu.regler(m);
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
  }
  m = jeu.regler(m);
  console.log('PRE date', m.meta.calendarToday, 'journée', m.meta.week);
  const l = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(nativeSystems.domain('interclubMarket').project().candidates.filter(c=>c.preContract&&c.preContract.available).map(c=>({id:c.id,clubId:c.clubId,nom:c.name,s:c.preContract.salary})).sort((a,b)=>b.s-a.s))`));
  console.log('PRE possibles', l.length, JSON.stringify(l.slice(0, 3)));
  assert.ok(l.length, 'un pré-contrat possible'); choix = l[0];
  jeu.call('save');
} finally { jeu.fermer(); }
const r = spawnSync('xvfb-run', ['-a', '-s', '-screen 0 1920x1080x24', godot, '--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'essai-precontrat.gd')],
  { cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 600000, maxBuffer: 1 << 26, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, PRE_ID: choix.id } });
const j = (r.stdout || '') + (r.stderr || ''); console.log(j.split('\n').filter(x => /PRE|FAIL|SCRIPT ERROR|res:\/\//.test(x)).slice(0, 40).join('\n'));
assert.doesNotMatch(j, /SCRIPT ERROR|PRE FAIL/); assert.match(j, /PRE OK/);
