'use strict';
// TEMPORAIRE : mesure avant / après (retiré avant la fin de la PR).
const { spawn, execSync } = require('node:child_process');
const path = require('node:path'), fs = require('node:fs'), os = require('node:os');
const { test } = require('node:test');
const racine = path.resolve(__dirname, '..');
const lancer = (args, cwd) => new Promise(ok => { const p = spawn(process.execPath, args, { cwd, env: { ...process.env, NODE_OPTIONS: '--max-old-space-size=2600' } }); let s = ''; p.stdout.on('data', d => s += d); p.stderr.on('data', d => s += d); p.on('close', () => ok(s)); });
test('mesure', async () => {
  const quoi = fs.readFileSync(path.join(__dirname, 'mesure-courrier-temp.txt'), 'utf8').trim().split('\n');
  const avant = path.join(os.tmpdir(), 'avant');
  if (quoi.some(q => q.startsWith('avant'))) {
    const sh = c => execSync(c, { cwd: racine, stdio: 'inherit', shell: '/bin/bash' });
    sh('git fetch -q --depth 1 origin 955ad4fbb67d6eb2b0ff940b0b8e5cbc84d4664f 2>/dev/null || git fetch -q --depth 1 origin main; mkdir -p ' + avant + '; cp -r . ' + avant + '/');
    sh('cd ' + avant + ' && rm -f native/godot/ui/immersive08/reception_matin.gd && git checkout -q FETCH_HEAD -- native dist && git log -1 --format=%h FETCH_HEAD && git diff --stat FETCH_HEAD -- native dist | tail -1');
  }
  const file = [...quoi];
  await Promise.all([1, 2, 3, 4].map(async () => { while (file.length) {
    const q = file.shift(), [ou, script, ...args] = q.split(' '), base = ou === 'avant' ? avant : racine;
    console.log('#### ' + q + '\n' + await lancer([path.join(base, script), ...args], base));
  } }));
});
