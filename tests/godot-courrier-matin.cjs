'use strict';
// Page « courrier du matin » et note d'arrivée de Gabi (ui/immersive08/reception_matin.gd) dans le vrai jeu, avec les vraies
// lettres du moteur : une carrière Monde menée côté Node à la veille du premier match à domicile (météo, pelouse), puis une
// carrière neuve ; trois tailles d'écran. CD_MATIN_CAPTURES=<dossier> : captures <matin|arrivee>-<720p|1080p|1440p>.png.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

// « Continuer » en rythme Complet ; `dejaLu` : l'interface confirme que tout le courrier est lu (main_moteur.gd).
const continuer = (jeu, m, dejaLu) => jeu.call('advance_until_event', { fromDate: m.meta.calendarToday, stops: { rythme: 'complet', courrier: true, ...(dejaLu ? { dejaLu: true } : {}) } });
// Lendemain de match, tout est lu : aucun message du jour ne redemande un appui sur place, et le temps repart.
function dejaLus(jeu, m, prevus) {
  const jour = m.meta.calendarToday, surPlace = [];
  for (let i = 0; i < 25 && m.meta.calendarToday === jour; i++) {
    m = continuer(jeu, jeu.regler(m), true);
    if (m.meta.calendarToday === jour) surPlace.push(m.meta.advanceUntilEvent.stop.kind);
  }
  assert.ok(m.meta.calendarToday > jour && !surPlace.includes('message') && surPlace.length < prevus, JSON.stringify({ prevus, surPlace }));
  console.log('MATIN Complet, arrêts sur place le ' + jour + ' : ' + prevus + ' prévus, ' + surPlace.length + ' montrés');
  return m;
}

function preparer(profil) {
  const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, partieJoueur: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const pret = () => jeu.bridge.vm.run(`(()=>{const d=CDWorldCareer.calendarToday(S),t=(S.clubMail?.mails||[]).filter(x=>x.date===d).map(x=>x.type);return t.includes('pelouse')&&t.includes('meteo')})()`);
    let joue = false, prevus = 0;
    for (let i = 0; i < 40 && !pret(); i++) {
      if (m.meta.calendarCadence?.matchReady) { m = M.jouerLeMatch(jeu, m); joue = true; }
      else if (joue && prevus < 6) { m = continuer(jeu, m, false); prevus = m.meta.advanceUntilEvent.queued; if (prevus >= 6) m = dejaLus(jeu, m, prevus); }
      else m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
      m = jeu.regler(m);
    }
    assert.ok(prevus >= 6, 'lendemain de match chargé en rythme Complet : ' + prevus);
    assert.ok(pret(), 'veille d’un match à domicile atteinte');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Courrier du matin et note d’arrivée : une page, lisible aux trois tailles', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-matin-'));
  try {
    preparer(profil);
    const captures = process.env.CD_MATIN_CAPTURES ? path.resolve(process.env.CD_MATIN_CAPTURES) : '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-courrier-matin.gd')], {
      encoding: 'utf8', windowsHide: true, timeout: 420000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SEED: '4242', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '0', CD_MATIN_CAPTURES: captures },
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /^MATIN|FAIL/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/, sortie.slice(-5000));
    assert.match(sortie, /MATIN \d+ controles, 0 echec/, sortie.slice(-5000));
    assert.equal(r.status, 0);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
