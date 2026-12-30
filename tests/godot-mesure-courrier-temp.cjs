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
    execSync('git fetch -q --depth 1 origin 2a75b6bbf6 || git fetch -q origin main; git worktree add -q --detach ' + avant + ' ' + 'FETCH_HEAD', { cwd: racine, stdio: 'inherit', shell: '/bin/bash' });
    for (const f of ['scripts/mesure-appuis-courrier.gd', 'scripts/mesure-appuis-courrier.cjs']) fs.copyFileSync(path.join(racine, f), path.join(avant, f));
    if (fs.existsSync(path.join(racine, 'native/godot/.godot'))) fs.cpSync(path.join(racine, 'native/godot/.godot'), path.join(avant, 'native/godot/.godot'), { recursive: true });
  }
  await Promise.all(quoi.map(async q => {
    const [ou, script, ...args] = q.split(' '), base = ou === 'avant' ? avant : racine;
    console.log('#### ' + q + '\n' + await lancer([path.join(base, script), ...args], base));
  }));
});
