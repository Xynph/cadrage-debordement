'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { preparerBureaux, lancerGodot } = require('./godot-career-final-fixes.cjs');

const executable = process.env.CD_GODOT_EXECUTABLE;
test('Actual Godot office and neutral venue views consume native fixtures', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  assert.ok(executable, 'SDK Godot requis : CD_GODOT_EXECUTABLE absent');
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-final-fixes-office-'));
  const fixtureFile = path.join(root, 'fixtures.json');
  fs.writeFileSync(fixtureFile, JSON.stringify({ offices: preparerBureaux() }));
  lancerGodot(executable, root, fixtureFile, 'office');
});
