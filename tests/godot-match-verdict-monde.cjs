'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { projectionVerdict } = require('./match-verdict-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE;
if (!godot) { console.log('SKIP godot-match-verdict-monde.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-verdict-bilan-'));
try {
  const fichier = path.join(dossier, 'match.json');
  fs.writeFileSync(fichier, JSON.stringify(projectionVerdict()));
  const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path',
    path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-match-verdict-monde.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_MATCH_TEST_VERDICT: fichier },
    encoding: 'utf8', windowsHide: true, timeout: 150000,
  });
  if (result.error) throw result.error;
  const output = result.stdout + result.stderr;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  assert.match(output, /Verdict du bilan Godot PASS/);
  console.log('Verdict du bilan Godot PASS');
} finally { fs.rmSync(dossier, { recursive: true, force: true }); }
