'use strict';
// Mémoire de Continuer (careerReloadUnchanged) : remise à zéro à la restauration d'une autre graine.
// Suite à part de career-slots.cjs (délai de 180 s par suite en CI) ; bascule et réimport : suite sans -graine.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { once } = require('node:events');

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-memoire-graine-'));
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
    // Mise en place : une carrière Monde, copie importée puis moteur relancé (comme career-slots.cjs).
    await ask('snapshot');
    let r = await ask('new_career', { mode: 'world-champ', club: 0 });
    assert.equal(r.ok, true, r.error);
    r = await ask('career_slots', { action: 'list' });
    assert.equal(r.ok, true, r.error);
    const first = r.careerSlots.active.club;
    assert.ok(first && first !== 'Carrière', 'nom du club de la carrière ouverte');
    const exportee = await ask('export');
    assert.equal(exportee.ok, true, exportee.error);
    const copie = await ask('import', { text: exportee.model.meta.exportText });
    assert.equal(copie.ok, true, copie.error);
    await stopWorker();
    worker = startWorker();
    const reprise = await ask('snapshot');
    assert.equal(reprise.ok, true, reprise.error);

    // Copie de sécurité de la même carrière mais d'une autre graine : la suite de la partie change, la mémoire de Continuer aussi.
    const connues = new Set((reprise.model.meta.profileSafety?.entries || []).map(e => e.id));
    const nouvelle = model => (model.meta.profileSafety?.entries || []).find(e => !connues.has(e.id) && (connues.add(e.id), true));
    const texteA = (await ask('export')).model.meta.exportText;
    r = await ask('import', { text: texteA });
    assert.equal(r.ok, true, r.error);
    const copieA = nouvelle(r.model);
    assert.ok(copieA, 'copie de sécurité avant le réimport');
    // Une autre carrière ouverte, puis l'export de A importé par-dessus : l'import garde la graine courante.
    r = await ask('career_slots', { action: 'new' });
    assert.equal(r.ok, true, r.error);
    r = await ask('new_career', { mode: 'world-champ', club: 1 });
    assert.equal(r.ok, true, r.error);
    // B avance (rendez-vous du jour acquittés, entraînement) : sa graine s'éloigne de celle de A.
    for (let n = 0; r.model.clubLife?.clubMeetings?.scene && n < 20; n++) {
      const scene = r.model.clubLife.clubMeetings.scene;
      if (!scene.completed) { assert.ok(scene.ackAllowed, 'rendez-vous acquittable attendu'); r = await ask('club_meeting_ack', { meetingId: scene.id }); assert.equal(r.ok, true, r.error); }
      r = await ask('club_meeting_continue', { meetingId: scene.id });
      assert.equal(r.ok, true, r.error);
    }
    r = await ask('train', { mode: 'intense' });
    assert.equal(r.ok, true, r.error);
    r = await ask('import', { text: texteA });
    assert.equal(r.ok, true, r.error);
    assert.equal(club(r), first);
    const copieB = nouvelle(r.model);
    assert.ok(copieB, 'copie de sécurité avant l’import par-dessus B');
    assert.ok(r.model.meta.profileSafety.entries.some(e => e.id === copieA.id), 'la copie de A reste proposée');
    assert.notEqual(copieB.seed, copieA.seed, 'précondition : la graine courante n’est plus celle de A');
    r = await ask('restore_checkpoint', { id: copieA.id, confirmed: true });
    assert.equal(r.ok, true, r.error);
    assert.notEqual(r.model.meta.careerReloadUnchanged, true, 'restauration d’une autre graine : la mémoire de Continuer repart de zéro');
    await stopWorker();
    console.log('career-slots-memoire-continuer-graine : ok');
  } catch (error) { console.error(error); process.exitCode = 1; worker.kill(); }
  finally { fs.rmSync(temp, { recursive: true, force: true }); }
})();
