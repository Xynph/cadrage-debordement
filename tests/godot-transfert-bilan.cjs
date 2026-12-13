'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const captures = process.env.CD_BILAN_CAPTURES;
const racine = path.resolve(__dirname, '..');

function dossierSigne(jeu, model) {
 const candidat = model.market.find(p => {
  const rep = jeu.brut('affaire_devis_contrat', { playerId: p.id });
  return rep.ok && !rep.model.meta.devis.refus.length;
 });
 assert.ok(candidat, 'recrue libre du marché');
 const demande = { playerId: candidat.id };
 const devis = jeu.call('affaire_devis_contrat', demande).meta.devis;
 const offre = jeu.call('affaire_contrat', { ...demande, ...devis.agent.demande }).meta.affaire;
 return jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
}

test('Godot Monde : ouvrir et replier le bilan dans le dossier conclu', { skip: !godot && 'SDK Godot requis' }, () => {
 const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-godot-bilan-recrue-'));
 try {
  const jeu = ouvrir({ dataDir: profil, testVm: true, hebdomadaire: true });
  let a, bilan;
  try {
   a = dossierSigne(jeu, creer(jeu));
   const id = JSON.stringify(a.playerId);
   jusquAuMatch(jeu, jeu.call('snapshot'));
   jeu.bridge.vm.run(`(()=>{const p=player(${id});p.injury=0;S.trained=true;S.manager.delegation.matchLineup=false;
    const slot=POS.findIndex((_,i)=>slotEligible(p,i));const choix=POS.map((_,i)=>i===slot?p.id:null);
    const f=buildSheet(club(),choix);S.lineup=f.lineup;S.reserves=f.bench;})()`);
   const model = jouerLeMatch(jeu, jeu.call('snapshot'));
   bilan = model.clubLife.affairesTransferts.affaires.find(x => x.id === a.id).bilan;
   assert.ok(bilan.minutes > 0 && bilan.faitsMatchs > 0);
   jeu.call('save');
  } finally { jeu.fermer(); }
  const tailles = (process.env.CD_BILAN_RESOLUTIONS || (captures ? '1280x720,1920x1080,2560x1440' : '1280x720,1920x1080')).split(',');
  for (const taille of tailles) {
   const affichage = captures ? ['--windowed', '--resolution', taille, '--rendering-method', 'gl_compatibility'] : ['--headless'];
   const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-transfert-bilan.gd')], {
    cwd: racine, encoding: 'utf8', timeout: 180000,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath,
     CD_GODOT_DATA_DIR: profil, CD_BILAN_TAILLE: taille, CD_BILAN_ATTENDU: JSON.stringify({ id: a.id, bilan }) },
   });
   const journal = (r.stdout || '') + (r.stderr || '');
   if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-5000));
   assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-5000));
   assert.match(journal, /BILAN TRANSFERT OK/, journal.slice(-5000));
   assert.equal(r.status, 0, journal.slice(-5000));
   console.log('Godot Monde · ' + taille + ' · ' + journal.split('\n').find(l => l.startsWith('BILAN TRANSFERT OK')));
  }
 } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
