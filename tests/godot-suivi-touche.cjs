'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

function preparer(sortie) {
 const jeu = ouvrir({seed:4242,testVm:true,rapide:true});
 try {
  let model = jusquAuMatch(jeu, creer(jeu,0));
  model = jeu.call('auto_lineup');
  if (!model.selection.valid) jeu.call('promote_cover',{confirmed:true});
  // Le calendrier et l'affiche sont réels. Cette graine fixe le déroulé du match seulement.
  // 65 depuis le 30/12/2026 (avant : 1) : les règles des 29 et 30/12 changent les adversaires ; touche à 5 sur 8.
  const seed = 65;
  const checkpoint = jeu.bridge.vm.etat();
  if (process.argv[2] === '--preparer') fs.writeFileSync(sortie+'.avant.json',jeu.call('export').meta.exportText);
  jeu.bridge.vm.reprendre({...checkpoint,seed});
  jeu.call('begin_match',{delegated:true});
  model = jeu.call('delegate');
  const live = model.live;
  assert.ok(live?.finished,'Le résultat doit encore être à valider.');
  const camp = live.pair.indexOf(model.club.id);
  const own = live.stats[camp];
  const opposant = live.stats[1-camp];
  assert.ok(own.lineoutThrows>=5 && own.lineoutsWon/own.lineoutThrows<.7,'Une touche à travailler.');
  assert.ok(own.lineouts>own.lineoutThrows && own.lineoutThrows!==opposant.lineoutThrows,'Touche interrompue et deux camps distincts.');
  // L’export du joueur reprend avant le coup d’envoi. La sonde sérialise ici le résultat réel
  // avec le formateur natif pour placer la recette exactement au coup de sifflet final.
  const exportText = jeu.bridge.vm.run('JSON.stringify(createSaveDocument())');
  assert.equal(jeu.bridge.vm.run('S.live.finished && !S.worldMode.resultConfirmed'),true);
  fs.writeFileSync(sortie,exportText);
  console.log('TOUCHE MATCH '+JSON.stringify({graine:seed,date:model.next.date,camp,score:live.score,
   clubs:live.teams.map(x=>x.name),lancers:live.stats.map(x=>[x.lineoutsWon,x.lineoutThrows,x.lineouts])}));
  // Même carrière au format d'avant le compteur, sans passer par un profil du joueur.
  const ancien = jeu.bridge.vm.run(`(()=>{const state=JSON.parse(JSON.stringify(S));
   for(const r of [state.live,state.lastReport,...state.history])for(const st of r?.stats||[])delete st.lineoutThrows;
   return JSON.stringify(createSaveDocument(state))})()`);
  const reprise = jeu.call('import',{text:ancien});
  assert.equal(reprise.live.finished,true);
  assert.deepEqual(reprise.live.score,live.score);
  assert.equal(reprise.live.stats[camp].lineoutThrows,undefined);
  console.log('TOUCHE ANCIENNE CARRIÈRE IMPORTÉE');
 } finally { jeu.fermer(); }
}

const godot = process.env.CD_GODOT_EXECUTABLE;
if (process.argv[2] === '--preparer') preparer(path.resolve(process.argv[3]));
else test('Débrief de la touche et atelier choisi dans une carrière Monde', {skip:!godot && 'SDK Godot requis',timeout:900000},()=>{
 const profile = fs.mkdtempSync(path.join(os.tmpdir(),'rl27-touche-godot-'));
 try {
  const exportPath = process.env.CD_TOUCHE_EXPORT || path.join(profile,'depart.json');
  if (!process.env.CD_TOUCHE_EXPORT) preparer(exportPath);
  const visuel = Boolean(process.env.CD_TOUCHE_PREUVES);
  const result = spawnSync(godot,[...(visuel ? ['--rendering-method','gl_compatibility'] : ['--headless']),
   '--audio-driver','Dummy','--max-fps','120','--path',path.resolve(__dirname,'../native/godot'),
   '--script',path.resolve(__dirname,'godot-suivi-touche.gd')],{
   env:{...process.env,CD_GODOT_EXECUTABLE:godot,CD_NODE_EXECUTABLE:process.env.CD_NODE_EXECUTABLE||process.execPath,
    CD_GODOT_SELF_TEST:'0',APPDATA:profile,LOCALAPPDATA:profile,CD_GODOT_DATA_DIR:profile,CD_TOUCHE_EXPORT:exportPath},
   encoding:'utf8',windowsHide:!visuel,timeout:840000
  });
  const output = (result.stdout||'')+(result.stderr||'');
  console.log(output.trim().split('\n').filter(line=>/TOUCHE|FAIL|ERROR/.test(line)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status,0,output.slice(-8000));
  assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error/);
  assert.match(output,/TOUCHE OK/);
 } finally { fs.rmSync(profile,{recursive:true,force:true}); }
});
