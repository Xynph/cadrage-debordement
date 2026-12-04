'use strict';
// Plusieurs carrières enregistrées : rangement, réouverture, suppression confirmée, ancienne sauvegarde unique conservée.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const slots = require('../native/engine/career-slots.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-carrieres-'));
try {
  // 1. Fichiers seuls : clés de carrière (dont la reprise avant match) rangées et rendues à l'identique.
  const dir = path.join(temp, 'unitaire', 'PrototypeGodot');
  fs.mkdirSync(dir, { recursive: true });
  const career = JSON.stringify({ club: 0, season: 2026, round: 3, clubs: [{ name: 'Club A' }] });
  const store = { 'bdt-v1': career, 'bdt-matchday-pending': '{"avant":"match"}', 'bdt-reglages': 'x' };
  fs.writeFileSync(path.join(dir, 'donnees.json'), JSON.stringify({ protocol: 1, seed: 7, clock: 1000, store }));
  fs.writeFileSync(path.join(dir, 'donnees-precedentes.json'), 'precedent-A');
  // Ancienne sauvegarde unique : c'est la carrière ouverte, rien à convertir.
  assert.equal(slots.active(dir).club, 'Club A');
  assert.deepEqual(slots.list(dir), []);
  const id = slots.stash(dir);
  let profile = JSON.parse(fs.readFileSync(path.join(dir, 'donnees.json'), 'utf8'));
  assert.deepEqual(profile.store, { 'bdt-reglages': 'x' }, 'réglages gardés, carrière rangée');
  assert.equal(fs.existsSync(path.join(dir, 'donnees-precedentes.json')), false);
  assert.equal(slots.active(dir), null);
  assert.deepEqual(slots.list(dir).map(e => [e.id, e.club, e.season, e.round]), [[id, 'Club A', 2026, 3]]);
  profile.seed = 99; profile.store['bdt-reglages'] = 'y';
  fs.writeFileSync(path.join(dir, 'donnees.json'), JSON.stringify(profile));
  slots.restore(dir, id);
  profile = JSON.parse(fs.readFileSync(path.join(dir, 'donnees.json'), 'utf8'));
  assert.deepEqual(profile.store, { ...store, 'bdt-reglages': 'y' }, 'carrière et reprise avant match rendues, réglages actuels gardés');
  const idRouvre = slots.stash(dir);
  const expected = { protocol: 1, seed: 7, clock: 1000, store: { ...store, 'bdt-reglages': 'y' } };
  // Mesure d'un profil dont le réglage de remplissage porterait le JSON à exactement 64 Mio.
  const stat = fs.statSync;
  fs.statSync = (file, ...options) => {
    const result = stat(file, ...options);
    if (path.basename(file).startsWith('donnees.json.tmp-')) {
      result.size += LIMITS.profile - Buffer.byteLength(JSON.stringify(expected));
    }
    return result;
  };
  try { assert.equal(slots.restore(dir, idRouvre), idRouvre, 'un ancien profil à la limite s’ouvre'); }
  finally { fs.statSync = stat; }
  profile = JSON.parse(fs.readFileSync(path.join(dir, 'donnees.json'), 'utf8'));
  assert.deepEqual(profile.store, expected.store, 'carrière et reprise avant match rendues, réglages actuels gardés');
  assert.equal(profile.seed, 7);
  assert.equal(fs.readFileSync(path.join(dir, 'donnees-precedentes.json'), 'utf8'), 'precedent-A');
  assert.deepEqual(slots.list(dir), []);
  const id2 = slots.stash(dir);
  assert.throws(() => slots.remove(dir, id2, false), /confirmation/);
  assert.throws(() => slots.remove(dir, '../x', true), /identifiant/);
  slots.remove(dir, id2, true);
  assert.deepEqual(slots.list(dir), []);

  // 2. Moteur réel (protocole stdio de Godot) : deux carrières Monde, bascule, suppression.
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
      await ask('snapshot');
      let r = await ask('new_career', { mode: 'world-champ', club: 0 });
      assert.equal(r.ok, true, r.error);
      r = await ask('career_slots', { action: 'list' });
      assert.equal(r.ok, true, r.error);
      const first = r.careerSlots.active.club;
      assert.ok(first && first !== 'Carrière', 'nom du club de la carrière ouverte');
      r = await ask('career_slots', { action: 'new' });
      assert.equal(r.ok, true, r.error);
      assert.equal(r.careerSlots.active, null, 'nouvelle carrière : aucune carrière ouverte');
      assert.equal(r.careerSlots.saved.length, 1);
      r = await ask('new_career', { mode: 'world-champ', club: 1 });
      assert.equal(r.ok, true, r.error);
      r = await ask('career_slots', { action: 'list' });
      const second = r.careerSlots.active.club;
      assert.notEqual(second, first);
      const firstId = r.careerSlots.saved[0].id;
      assert.equal(r.careerSlots.saved[0].club, first);
      r = await ask('career_slots', { action: 'open', id: firstId });
      assert.equal(r.ok, true, r.error);
      assert.ok(r.model, 'modèle complet après réouverture');
      assert.equal(r.careerSlots.active.club, first);
      assert.deepEqual(r.careerSlots.saved.map(e => e.club), [second]);
      assert.notEqual(r.model.meta.careerReloadUnchanged, true, 'la bascule depuis une autre carrière réinitialise la mémoire de Continuer');
      r = await ask('career_slots', { action: 'delete', id: r.careerSlots.saved[0].id });
      assert.equal(r.ok, false, 'suppression sans confirmation refusée');
      r = await ask('career_slots', { action: 'delete', id: r.careerSlots.saved[0].id, confirmed: true });
      assert.equal(r.ok, true, r.error);
      assert.deepEqual(r.careerSlots.saved, []);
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

      const patched = await ask('snapshot', {}, -1);
      assert.equal(patched.patch.full, true);
      const incr = await ask('snapshot', {}, patched.patch.rev);
      assert.equal(incr.patch.full, false);
      const variation = r.model.meta.careerVariation;
      const exportee = await ask('export');
      assert.equal(exportee.ok, true, exportee.error);
      const copie = await ask('import', { text: exportee.model.meta.exportText });
      assert.equal(copie.ok, true, copie.error);
      assert.deepEqual(copie.model.meta.careerVariation, variation, 'même graine dans la copie importée');
      await stopWorker();
      worker = startWorker();
      const reprise = await ask('snapshot');
      assert.equal(reprise.ok, true, reprise.error);
      assert.deepEqual(reprise.model.meta.careerVariation, variation);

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
      console.log('career-slots : ok');
    } catch (error) { console.error(error); process.exitCode = 1; worker.kill(); }
    finally { fs.rmSync(temp, { recursive: true, force: true }); }
  })();
} catch (error) { fs.rmSync(temp, { recursive: true, force: true }); throw error; }
