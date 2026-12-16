'use strict';
// Relecture du 16/12/2026 : l'avis de Gabi était sous la pliure de la lettre. De vrais courriers de repos et de gêne du
// moteur (carrière Monde), affichés dans la Réception (godot-lettre-avis-gabi.gd). Captures : CD_LETTRE_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const JOUR = 86400000;

// Titulaires tenus fatigués, courrier reçu jour après jour : la plus longue lettre de chaque type qui porte un avis.
function courriers() {
  const jeu = Monde.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    Monde.creer(jeu);
    const vm = code => jeu.bridge.vm.run(code), depart = vm('CDWorldCareer.calendarToday(S)'), trouves = {};
    for (let k = 1; k <= 98; k++) {
      vm(`(()=>{const c=S.clubs[S.club];S.lineup.slice(0,15).forEach((id,i)=>{const p=c.players.find(x=>x.id===id);if(!p)return;
        p.injury=0;p.condition=45+(i*3+${k})%17;p.physicalLoad={version:1,fatigue:30+(i*7+${k})%40,plan:'collective'};});
        nativeSystems.domain('clubMail').recevoir(S,'${new Date(Date.parse(depart + 'T00:00:00Z') + k * JOUR).toISOString().slice(0, 10)}');})()`);
      for (const m of jeu.call('snapshot').clubLife.clubMail.mails)
        if ((m.type === 'surcharge' || m.type === 'gene') && m.motGabi && !(trouves[m.type]?.corps.length >= m.corps.length)) trouves[m.type] = m;
    }
    return Object.values(trouves);
  } finally { jeu.fermer(); }
}

test('Lettre de repos : l’avis de Gabi se voit sans défiler', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-lettre-'));
  try {
    const fichier = path.join(profil, 'courriers.json'), liste = courriers();
    assert.equal(liste.length, 2, 'un courrier de repos et un de gêne');
    fs.writeFileSync(fichier, JSON.stringify(liste));
    const captures = process.env.CD_LETTRE_CAPTURES || '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-lettre-avis-gabi.gd')], {
      encoding: 'utf8', windowsHide: true, timeout: 420000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(profil, 'data'), CD_LETTRE_MAILS: fichier },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /^(FAIL|LETTRE)/.test(l)).join('\n'));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    assert.match(journal, /LETTRE_GABI \d+ controles, 0 echec/, journal.slice(-4000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
