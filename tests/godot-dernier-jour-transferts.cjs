'use strict';
// Dernier jour des transferts dans le vrai jeu (maquette C, choix de Léo du 08/12/2026) : carrière Monde (club 102) créée
// avec le marqueur `dernierJourTransferts` et menée au 30 juin par le vrai moteur (offres de dernière minute, rumeurs,
// courrier « Dernier jour des transferts »). Le vrai Godot vérifie par des clics : bouton rouge « ACTION À FAIRE » → courrier
// → « Voir le dernier jour » → page « Dernière minute » ; filtres du fil ; Accepter et Refuser (sale_answer) ; page entière
// sans défilement en 1280×720, 1920×1080 et 2560×1440 ; « Continuer » passe minuit (clôture : « TRANSFERTS · CLOS »).
// Captures en affichage graphique : CD_DJ_GRAPHICS=1 CD_DJ_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Dernier jour des transferts : courrier, page « Dernière minute », accepter, refuser, filtres, clôture', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-dernier-jour-'));
  try {
    let attendu;
    const jeu = M.ouvrir({ dataDir: profil, testVm: true, mandatoryPress: false, internationalCareer: false, dernierJourTransferts: true });
    try {
      jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
      preparerFin(jeu, { derniereSemaine: true });
      jeu.regler(jeu.call('snapshot'));
      const L = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')') ?? 'null');
      let m;
      for (let i = 0; i < 12 && L('CDWorldCareer.calendarToday(S)') < '2027-06-30'; i++) {
        const r = jeu.brut('advance_day', { fromDate: L('CDWorldCareer.calendarToday(S)') });
        assert.ok(r.ok, r.error);
        m = jeu.regler(r.model);
      }
      m = jeu.regler(jeu.call('save'));
      const d = m.mutations.dernierJour;
      assert.equal(d.etat, 'dernier-jour');
      assert.ok(d.offres.length >= 2, 'deux offres de dernière minute : ' + d.offres.length);
      const mail = m.clubLife.clubMail.mails.find(x => x.type === 'transferts_dernier_jour');
      assert.ok(mail && mail.status === 'nouveau', 'courrier du dernier jour en attente');
      attendu = { today: m.meta.calendarToday, mail: mail.id, offres: d.offres.map(o => o.offerId), fil: d.fil.length };
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_DJ_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-dernier-jour-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_DJ_GRAPHICS === '1';
    const args = [...(graphique ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--fixed-fps', '60', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-dernier-jour-transferts.gd')];
    const commande = graphique && !process.env.DISPLAY && process.platform !== 'win32' ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 600000, windowsHide: true, maxBuffer: 16 * 1024 * 1024,
      env: { ...process.env, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '777', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_DJ_OUTPUT: sortie, CD_DJ_ATTENDU: JSON.stringify(attendu) } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('DERNIER_JOUR '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('DERNIER_JOUR '.length));
    console.log('Dernier jour (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    assert.ok(rapport.controles >= 40, 'contrôles : ' + rapport.controles);
    assert.equal(r.status, 0, journal.slice(-3000));
    if (graphique) for (const t of ['1280', '1920', '2560']) assert.ok(fs.existsSync(path.join(sortie, `dernier-jour-${t}.png`)), 'capture ' + t);
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
