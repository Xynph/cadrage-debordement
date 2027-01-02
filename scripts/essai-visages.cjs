'use strict';
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const sortie = path.resolve(process.env.CD_VJ_OUTPUT); fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-vj-')), dossier = path.join(profil, 'moments'); fs.mkdirSync(dossier); fs.mkdirSync(path.join(profil, 'jeu'));
for (const [nom, club, start, jours] of [['a', 100, 'premiers-clubs', 11], ['b', 29, 'veille', 16]]) {
  const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start }));
    const centre = () => JSON.parse(jeu.bridge.vm.run("JSON.stringify(nativeSystems.domain('clubMail').project().mails)")).some(x => x.type === 'arrivee_centre');
    for (let i = 0; i < jours && !centre(); i++) m = m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(jeu, m) : jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
    console.log('VJ', nom, process.env.CD_VISAGES_JEUNES, m.meta.calendarToday, 'lettre', centre(), 'marque', jeu.bridge.vm.run('S.visagesJeunes'), 'centre', jeu.bridge.vm.run('S.development.academy.map(p=>p.age).sort().join()'));
    fs.writeFileSync(path.join(dossier, nom + '.json'), jeu.call('export').meta.exportText);
  } catch (e) { console.log('VJ-ECHEC', nom, e.stack); process.exitCode = 1; } finally { jeu.fermer(); }
}
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'essai-visages.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_ARRIVEE_OUTPUT: sortie, CD_ARRIVEE_MOMENTS: dossier }, encoding: 'utf8', timeout: 1500000, maxBuffer: 1 << 28 });
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^VJ|FAIL|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 100).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
if (r.error || !/VJ FIN/.test(j) || /SCRIPT ERROR|FAIL/.test(j)) process.exitCode = 1;
