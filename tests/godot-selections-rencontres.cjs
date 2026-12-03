'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE;

test('Sélections, Rencontres : groupes, vainqueur et t.a.b., match à venir, nos matchs, filtres, fenêtre, ouverture sans ligne coupée', {
  skip: !godot && 'SDK Godot requis',
}, () => {
  const output = (process.env.CD_RENCONTRES_UI_OUTPUT || '').trim() || fs.mkdtempSync(path.join(os.tmpdir(), 'oval-rencontres-ui-'));
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'oval-rencontres-profile-'));
  fs.mkdirSync(output, { recursive: true });
  const graphics = (process.env.CD_RENCONTRES_UI_GRAPHICS || '').trim() === '1';
  const dimensions = (process.env.QA_RESOLUTION || '1920x1080').trim();
  assert.match(dimensions, /^(1280x720|1920x1080|2560x1440)$/);
  const display = graphics
    ? [...(process.platform === 'linux' ? ['--display-driver', 'x11'] : []), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', dimensions]
    : ['--headless'];
  const result = spawnSync(godot, [
    ...display, '--audio-driver', 'Dummy', '--max-fps', '60', '--path', 'native/godot',
    '--log-file', path.join(output, 'engine.log'),
    '--script', path.resolve(__dirname, 'godot-selections-rencontres.gd'),
  ], {
    cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 240000,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1',
      CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profile,
      QA_RESOLUTION: dimensions, QA_OUTPUT: output },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(output, 'godot.log'), log);
  console.log(log.trim());
  console.log('Preuves Rencontres : ' + output);
  fs.rmSync(profile, { recursive: true, force: true });
  if (result.error) throw result.error;
  assert.equal(result.status, 0, log);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(output, 'report.json'), 'utf8')).failures, []);
});
