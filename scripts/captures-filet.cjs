'use strict';
// Filet anti-blocage dans le vrai jeu : ce que le joueur lit quand une journée ou une décision ne peut pas être enregistrée, et
// ce qu'il peut faire ensuite. Vraie carrière Monde, vrai moteur lancé par Godot ; seule la faute est posée (forme d'un joueur
// à 250), par un préchargement du moteur : 1. une journée dont le tirage est refusé ; 2. une journée refusée quel que soit le
// tirage tant que la consigne d'attaque ne change pas, retour à la sauvegarde précédente compris ; 3. une décision fautive.
// Outil de captures et de contrôle à la demande : bash ci/en-ligne.sh --captures filet. Le moteur seul est gardé en CI par
// tests/filet-anti-blocage, filet-sans-perte et filet-autre-tirage.
// Captures en affichage graphique : CD_FILET_GRAPHICS=1 CD_FILET_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('../tests/helpers/carriere-monde.cjs');
const dilemmes = require('../native/engine/dilemmes-carriere.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const plus = (date, n) => new Date(Date.parse(date + 'T12:00:00Z') + n * 86400000).toISOString().slice(0, 10);

test('Filet anti-blocage : message lisible et partie jouable ensuite, dans le vrai jeu', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-captures-filet-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    let depart, ids, defense;
    try {
      const model = M.creer(jeu);
      depart = model.meta.calendarToday; defense = model.tactics.defense;
      ids = [model.tactics.attack, ...model.tactics.attacks.map(a => a.id).filter(id => id !== model.tactics.attack)];
      jeu.call('save');
    } finally { jeu.fermer(); }
    const FIN = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}';
    const source = dilemmes.factory.toString();
    assert.ok(source.includes(FIN), 'fin de commande retrouvée dans dilemmes-carriere.cjs');
    const faute = `const joueur=S?.clubs?.[S.club]?.players?.[0];
      if(nativeCommand==='set_tactics'&&nativePayload.attack===${JSON.stringify(ids[2])})joueur.condition=250;
      if(nativeCommand==='advance_day'){const jour=CDPreseason.pending(S)?.today??CDWorldCareer.calendarToday(S);
        if(jour===${JSON.stringify(plus(depart, 1))}){const t=Math.random();globalThis.tirageFautif??=t;if(t===globalThis.tirageFautif)joueur.condition=250;}
        if(jour===${JSON.stringify(plus(depart, 3))}&&S.tactic===${JSON.stringify(ids[0])})joueur.condition=250;}`;
    const precharge = path.join(profil, 'faute.cjs');
    fs.writeFileSync(precharge, 'require(' + JSON.stringify(require.resolve('../native/engine/dilemmes-carriere.cjs')) + ').factory=(' + source.replace(FIN, () => FIN.slice(0, -1) + faute + '}') + ');');
    const sortie = process.env.CD_FILET_OUTPUT || path.join(profil, 'captures');
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_FILET_GRAPHICS === '1';
    const fenetre = [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'captures-filet.gd')];
    const xvfb = graphique && process.platform !== 'win32' && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, { cwd: racine, encoding: 'utf8', timeout: 1100000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_HARNAIS_COURRIER_LU: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_FILET_OUTPUT: sortie,
        NODE_OPTIONS: ((process.env.NODE_OPTIONS || '') + ' --require "' + precharge.replaceAll('\\', '/') + '"').trim(), CD_FILET_ESSAI: JSON.stringify({ depart, ids, defense }) } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('FILET '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('FILET '.length));
    console.log('Filet anti-blocage (Godot) : ' + JSON.stringify(rapport, null, 1));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
