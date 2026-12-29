'use strict';
// Vestiaire › Cette semaine, « Le tableau du groupe » : carrière Monde réelle (deux matchs joués (blessés réels), humeurs
// variées posées dans le moteur), lignes et filtres, aucune flèche d'effet (avis de l'adjoint), Discuter, menu ⋯, une
// décision prise ; rien de coupé à 1280, 1920, 2560.
// CD_VESTIAIRE_CAPTURES=<dossier> : rendu réel (à lancer sur un bureau caché) et captures aux trois tailles.
// CD_VESTIAIRE_EXPORT=<chemin> : garde (ou reprend) la carrière préparée.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('./helpers/carriere-monde.cjs');

const sdk = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!sdk) { console.log('SKIP godot-vestiaire-semaine : SDK Godot requis.'); process.exit(0); }

function preparer(sortie) {
  const jeu = M.ouvrir({ testVm: true });
  try {
    let model = M.jouer(jeu, M.creer(jeu, 102), 2);
    model = jeu.regler(model);
    jeu.bridge.vm.run(`(()=>{const ps=S.clubs[S.club].players.filter(p=>p.satisfaction);
      const scores=[86,72,41,67,83,70,58,38,74,81,63,69,66,60,49,79,68,57,52,90,77,64];
      ps.forEach((p,i)=>{p.satisfaction.score=scores[i%scores.length];});})()`);
    // Un courrier « il demande à te voir » encore à recevoir : selon le déroulé tiré, les lettres de temps de jeu des premières
    // semaines ont déjà expiré (statut « classé ») ; on en rouvre une, comme si elle venait d'arriver.
    jeu.bridge.vm.run(`(()=>{const ml=S.clubMail.mails;if(!ml.some(m=>m.status==='nouveau'&&m.type==='temps_de_jeu')){const m=ml.find(m=>m.type==='temps_de_jeu'&&m.status==='classe');if(m)m.status='nouveau';}})()`);
    // Depuis le 28/12/2026 (marque pertinenceCourrier), un joueur ne réclame du temps de jeu qu'après 5 ou 8 matchs sans jouer :
    // aucune lettre après deux matchs. On pose alors celle qu'enverrait le jeu à un joueur valide.
    jeu.bridge.vm.run(`(()=>{const st=S.clubMail;if(st.mails.some(m=>m.status==='nouveau'&&m.type==='temps_de_jeu'))return;
      const p=S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction&&!S.lineup.includes(p.id)&&!S.reserves.includes(p.id)).sort((a,b)=>a.id<b.id?-1:1)[0];
      st.mails.push({id:'mail-'+(++st.seq),type:'temps_de_jeu',date:st.last,f:0,vars:{joueur:p.name,poste:p.pos,age:p.age,note:p.rating,minutes:0,minutes_s:'s'},player:p.id,status:'nouveau',choice:null});})()`);
    assert.ok(jeu.call('snapshot').clubLife.conversations.courriers.length > 0, 'un courrier de joueur en attente dans la carrière préparée');
    fs.writeFileSync(sortie, jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
}

const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-vestiaire-semaine-'));
const carriere = process.env.CD_VESTIAIRE_EXPORT || path.join(profil, 'carriere.json');
if (!fs.existsSync(carriere)) preparer(carriere);
const captures = process.env.CD_VESTIAIRE_CAPTURES || '';
if (captures) fs.mkdirSync(captures, { recursive: true });
const result = spawnSync(sdk, [
  ...(captures ? ['--rendering-driver', 'opengl3'] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-vestiaire-semaine.gd'),
], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0',
    CD_GODOT_DATA_DIR: path.join(profil, 'donnees'), CD_VESTIAIRE_EXPORT: carriere, CD_VESTIAIRE_CAPTURES: captures },
  encoding: 'utf8', windowsHide: true, timeout: 480000,
});
const log = (result.stdout || '') + (result.stderr || '');
console.log(log.trim().split('\n').filter(l => /VESTIAIRE|FAIL|ERROR|SCRIPT|at:|GDScript/.test(l)).slice(0, 80).join('\n'));
if (result.error) throw result.error;
assert.equal(result.status, 0, log.slice(-6000));
assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
assert.match(log, /VESTIAIRE_SEMAINE checks=\d+ failures=0/);
fs.rmSync(profil, { recursive: true, force: true });
