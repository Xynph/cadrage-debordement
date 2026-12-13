'use strict';
// Mémoire de Continuer (careerReloadUnchanged) : remise à zéro après une bascule de carrière, gardée au réimport à
// l'identique. Suite à part de career-slots.cjs (délai de 180 s par suite en CI) ; autre graine : suite -graine.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { once } = require('node:events');

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-memoire-continuer-'));
let buffer = '', waiting = null, next = 0;
function startWorker() {
  const child = spawn(process.execPath, ['--max-old-space-size=2048', path.join(__dirname, '../native/engine/worker.cjs'), '--data-dir', path.join(temp, 'moteur')], { stdio: ['pipe', 'pipe', 'inherit'], windowsHide: true, env: { ...process.env, CD_GODOT_SEED: '1' } });
  child.stdout.setEncoding('utf8');
  child.stdout.on('data', chunk => { buffer += chunk; let end; while ((end = buffer.indexOf('\n')) >= 0) { const line = buffer.slice(0, end); buffer = buffer.slice(end + 1); const done = waiting; waiting = null; done(JSON.parse(line)); } });
  return child;
}
let worker = startWorker();
const ask = (command, payload = {}, base) => new Promise(resolve => { waiting = resolve; worker.stdin.write(JSON.stringify({ id: ++next, command, payload, base }) + '\n'); });
const club = response => response.model?.club?.name ?? response.model?.meta?.clubName ?? null;
async function stopWorker() {
  const exited = once(worker, 'exit');
  assert.equal((await ask('shutdown')).ok, true);
  assert.deepEqual(await exited, [0, null]);
}
(async () => {
  try {
    // Mise en place : deux carrières Monde, retour à la première, la seconde supprimée.
    await ask('snapshot');
    let r = await ask('new_career', { mode: 'world-champ', club: 0 });
    assert.equal(r.ok, true, r.error);
    r = await ask('career_slots', { action: 'list' });
    assert.equal(r.ok, true, r.error);
    const first = r.careerSlots.active.club;
    assert.ok(first && first !== 'Carrière', 'nom du club de la carrière ouverte');
    r = await ask('career_slots', { action: 'new' });
    assert.equal(r.ok, true, r.error);
    r = await ask('new_career', { mode: 'world-champ', club: 1 });
    assert.equal(r.ok, true, r.error);
    r = await ask('career_slots', { action: 'list' });
    assert.notEqual(r.careerSlots.active.club, first);
    r = await ask('career_slots', { action: 'open', id: r.careerSlots.saved[0].id });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.careerSlots.active.club, first);
    assert.notEqual(r.model.meta.careerReloadUnchanged, true, 'la bascule depuis une autre carrière réinitialise la mémoire de Continuer');
    r = await ask('career_slots', { action: 'delete', id: r.careerSlots.saved[0].id, confirmed: true });
    assert.equal(r.ok, true, r.error);
    r = await ask('snapshot');
    assert.equal(r.ok, true, r.error);

    // Nouvelle carrière annulée à l'accueil : aucun new_career n'est envoyé avant le réimport.
    r = await ask('export');
    assert.equal(r.ok, true, r.error);
    const text = r.model.meta.exportText;
    assert.ok(typeof text === 'string' && text.length > 0, 'fichier de carrière exporté');
    r = await ask('career_slots', { action: 'new' });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.careerSlots.active, null);
    assert.deepEqual(r.careerSlots.saved.map(e => e.club), [first]);
    r = await ask('import', { text });
    assert.equal(r.ok, true, r.error);
    assert.equal(club(r), first);
    assert.equal(r.model.meta.careerReloadUnchanged, true, 'réimport à l’identique après annulation : conserver la mémoire de Continuer');

    await stopWorker();
    console.log('career-slots-memoire-continuer : ok');
  } catch (error) { console.error(error); process.exitCode = 1; worker.kill(); }
  finally { fs.rmSync(temp, { recursive: true, force: true }); }
})();
