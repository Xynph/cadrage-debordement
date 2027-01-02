'use strict';
// La signature d'un joueur (ui/immersive08/signature_joueur.gd, demande de Léo du 02/01/2027) : Godot réel + worker réel,
// carrière Monde. Prolongation d'un cadre, joueur libre et premier contrat d'un jeune signés pour de vrai ; signature de
// routine, joker et vente sans scène ; un clic ou une touche coupe sans rien faire d'autre ; mises en scène qui changent ;
// plafonds ; animations réduites ; aucun texte coupé à 1280×720, 1440×900, 1920×1080 et 2560×1440.
// Images et film : CD_SIGNATURE_CAPTURES=<dossier> (affichage graphique).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

// Un achat entre clubs mené jusqu'au contrat avec l'agent (caisse, marché et groupe arrangés comme tests/godot-transferts-rival.cjs).
function acheter(jeu) {
  const run = s => jeu.bridge.vm.run(s);
  run("calInterclub=()=>({ouverte:true,reouverture:null,raison:'',note:''});S.budgetTransferts.enveloppe=8e6;club().cash=3e7");
  run("nativeAffairesReglages.concurrence.probaBase={club:0,contrat:0};(vedetteRefus=()=>'',true)");
  const [c] = JSON.parse(run(`JSON.stringify((()=>{const mk=nativeSystems.domain('interclubMarket');
    return mk.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee>=300000&&c.fee<=2e6).slice(0,1).map(c=>({id:c.id,sellerId:c.clubId,fee:c.fee}));})())`));
  assert.ok(c, 'un joueur achetable');
  let a = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.sellerId, fee: Math.ceil(c.fee * 1.3 / 10000) * 10000 }).meta.affaire;
  if (a.etape === 2) a = jeu.call('affaire_accepter_demande', { id: a.id }).meta.affaire;
  assert.equal(a.etape, 3, 'étape du contrat');
  return { affaire: a.id, joueur: c.id };
}

test('La signature d’un joueur : contrat, stylo, photo officielle', { skip: !godot && 'SDK Godot requis', timeout: 2400000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-signature-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, memoDomains: false });
    let achat;
    try { M.creer(jeu, 102); achat = acheter(jeu); jeu.call('save'); } finally { jeu.fermer(); }
    const captures = process.env.CD_SIGNATURE_CAPTURES || '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const args = [...(captures ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']),
      '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-signature-joueur.gd')];
    const xvfb = captures && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, {
      cwd: racine, encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_SIGNATURE_CAPTURES: captures, CD_SIGNATURE_ACHAT: achat.affaire, CD_SIGNATURE_RECRUE: achat.joueur },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-6000));
    const ligne = journal.split('\n').find(l => l.startsWith('SIGNATURE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('SIGNATURE '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.ok(rapport.checks >= 60, 'contrôles joués : ' + rapport.checks);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Signature d’un joueur (Godot) : ' + rapport.checks + ' contrôles');
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
