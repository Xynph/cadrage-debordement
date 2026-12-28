'use strict';
// Sauvegarde principale abîmée ou disparue, précédente intacte, dans le vrai jeu (Godot sans fenêtre) : l'accueil propose
// « Reprendre la sauvegarde du JJ/MM à H h MM », et le clic ramène la carrière. Le moteur seul est couvert par
// tests/sauvegarde-secours.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const couper = principal => {
  const entier = fs.readFileSync(principal);
  fs.writeFileSync(principal, entier.subarray(0, entier.length >> 1));
};
for (const [cas, constat, perdre] of [
  ['abimee', 'Sauvegarde abîmée.', couper],
  ['disparue', 'Sauvegarde introuvable.', principal => fs.unlinkSync(principal)],
]) test('Godot : sauvegarde ' + (cas === 'abimee' ? 'abîmée' : cas) + ', la précédente est proposée à l’accueil puis reprise', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot absent : définir CD_GODOT_EXECUTABLE pour ce contrôle.',
}, () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'cd-godot-sauvegarde-precedente-'));
  let garde = false;
  try {
    // Carrière Monde aux options du vrai jeu (calendrier journalier), sauvegardée deux fois, puis fichier principal coupé ou ôté.
    const jeu = ouvrir({ dataDir, journal: true });
    const dir = jeu.call('new_career', { mode: 'world-champ', club: 102 }).meta.dataDir;
    const club = jeu.call('save').club.name;
    jeu.bridge.close();
    const principal = path.join(dir, 'donnees.json');
    assert.ok(fs.existsSync(path.join(dir, 'donnees-precedentes.json')), 'sauvegarde précédente écrite');
    perdre(principal);

    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [...(process.env.CD_SECOURS_CAPTURES ? [] : ['--headless']), '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-sauvegarde-precedente.gd')], {
      cwd: path.resolve(__dirname, '..'),
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: dataDir, CD_TEST_CLUB_ATTENDU: club, CD_TEST_CONSTAT: constat, CD_SECOURS_NOM: cas },
      encoding: 'utf8', timeout: 150000, windowsHide: true,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log('exit=' + result.status + '\n' + output.trim());
    if (result.error) console.error(result.error);
    garde = result.status !== 0 || /SCRIPT ERROR|Parse Error|ERROR:/.test(output);
    if (garde) { fs.writeFileSync(path.join(dataDir, 'godot.log'), output); console.log('Profil conservé : ' + dataDir); }
    assert.equal(result.status, 0, 'Godot : reprise de la sauvegarde précédente échouée');
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/, 'aucune erreur de script');
    assert.match(output, /^LIEN Reprendre la sauvegarde du /m);
    // La sauvegarde principale est de nouveau lisible sur le disque.
    assert.doesNotThrow(() => JSON.parse(fs.readFileSync(principal, 'utf8')), 'sauvegarde principale relisible');
  } finally {
    if (!garde) fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

// Carrière bloquée sans autre issue (décision de Léo, 25/12/2026) : faute posée dans le moteur lancé par Godot (forme d'un joueur à
// 250 un jour donné, quel que soit le tirage). Moteur seul : tests/retour-sauvegarde-precedente.cjs.
test('Godot : journée toujours refusée, retour à la sauvegarde précédente depuis la fenêtre', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot absent : définir CD_GODOT_EXECUTABLE pour ce contrôle.',
}, () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'cd-godot-retour-precedente-'));
  try {
    const jeu = ouvrir({ dataDir, journal: true, mandatoryPress: false });
    let depart;
    try {
      depart = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 })).meta.calendarToday;
      jeu.call('save');
      jeu.regler(jeu.call('advance_day', { fromDate: depart }));
      jeu.call('save');
    } finally { jeu.bridge.close(); }
    const bloque = new Date(Date.parse(depart + 'T12:00:00Z') + 2 * 86400000).toISOString().slice(0, 10);
    const module = require.resolve('../native/engine/dilemmes-carriere.cjs'), FIN = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}';
    const source = require(module).factory.toString();
    assert.ok(source.includes(FIN), 'fin de commande retrouvée dans dilemmes-carriere.cjs');
    const faute = `if(nativeCommand==='advance_day'&&(CDPreseason.pending(S)?.today??CDWorldCareer.calendarToday(S))===${JSON.stringify(bloque)})S.clubs[S.club].players[0].condition=250;`;
    const precharge = path.join(dataDir, 'faute.cjs');
    fs.writeFileSync(precharge, 'require(' + JSON.stringify(module) + ').factory=(' + source.replace(FIN, () => FIN.slice(0, -1) + faute + '}') + ');');
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-sauvegarde-precedente.gd')], {
      cwd: path.resolve(__dirname, '..'),
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: dataDir, CD_TEST_RETOUR: '1', CD_HARNAIS_COURRIER_LU: '1',
        NODE_OPTIONS: ((process.env.NODE_OPTIONS || '') + ' --require "' + precharge.replaceAll('\\', '/') + '"').trim() },
      encoding: 'utf8', timeout: 240000, windowsHide: true,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log('exit=' + result.status + '\n' + output.trim());
    assert.equal(result.status, 0, 'Godot : retour à la sauvegarde précédente échoué');
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/, 'aucune erreur de script');
    assert.match(output, /^RETOUR .*reviens à ta sauvegarde précédente, au /m);
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
});
