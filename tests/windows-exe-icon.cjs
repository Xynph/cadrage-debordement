'use strict';
// Barre des tâches Windows : l'EXE exporté doit porter l'icône sous le nom que le moteur charge.
const assert = require('node:assert');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const python = process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3');
const run = spawnSync(python, [path.join(__dirname, 'windows-exe-icon.py')],
  { encoding: 'utf8', timeout: 60000, env: { ...process.env, PYTHONDONTWRITEBYTECODE: '1' } });
assert.strictEqual(run.status, 0, run.stderr || String(run.error));
console.log('windows-exe-icon : OK');
