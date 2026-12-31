'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;
test('Analyses : vraie application, activation, rencontre, lecture et reprise',{skip:!godot&&'SDK Godot requis'},()=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-analytics-app-')),source=process.env.CD_DEEPEN_ANALYTICS_SOURCE||path.resolve(__dirname,'../native/godot'),project=path.join(root,'app/native/godot'),engine=path.join(root,'app/native/engine');
 assert.ok(fs.existsSync(path.join(source,'assets/clubs.json')),'Projet stagé requis : build-godot-prototype.py --stage-only');fs.mkdirSync(project,{recursive:true});
 for(const entry of fs.readdirSync(source,{withFileTypes:true})){if(entry.name==='.godot')continue;const from=path.join(source,entry.name),to=path.join(project,entry.name);if(entry.isFile())fs.copyFileSync(from,to);else if(['ui','guide','audio'].includes(entry.name))fs.cpSync(from,to,{recursive:true});else fs.symlinkSync(from,to,'junction');}
 // Ressources déjà importées du projet reprises (comme godot-immersive-reception.cjs) : l'import ci-dessous reste contrôlé, il ne
 // retraite que ce qui diffère au lieu des 355 Mo du projet (plus de 90 s sur une machine lente).
 if(fs.existsSync(path.join(source,'.godot')))fs.cpSync(path.join(source,'.godot'),path.join(project,'.godot'),{recursive:true});
 fs.cpSync(path.resolve(source,'../engine'),engine,{recursive:true});fs.symlinkSync(path.resolve(source,'../../dist'),path.join(root,'app/dist'),'junction');
 fs.copyFileSync(path.resolve(__dirname,'../native/engine/player-match-history.cjs'),path.join(engine,'player-match-history.cjs'));
 fs.copyFileSync(path.resolve(__dirname,'../native/godot/ui/performance_analysis_view.gd'),path.join(project,'ui/performance_analysis_view.gd'));
 const manifest=path.join(engine,'native-systems.cjs'),text=fs.readFileSync(manifest,'utf8');if(!text.includes("require('./player-match-history.cjs')"))fs.writeFileSync(manifest,text.replace('const domains={',"const domains={playerMatchHistory:require('./player-match-history.cjs'),"));
 fs.copyFileSync(path.join(__dirname,'deepen-analytics-real-ui.gd'),path.join(project,'analytics-test.gd'));
 // Le harnais copié résout son préchargement relatif à côté de lui (calendrier quotidien, rendez-vous du club).
 fs.mkdirSync(path.join(project,'helpers'),{recursive:true});fs.copyFileSync(path.join(__dirname,'helpers/contextual_flow.gd'),path.join(project,'helpers/contextual_flow.gd'));
 const env={...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:path.join(root,'profile'),CD_ANALYTICS_APP_ARTIFACTS:root,XDG_DATA_HOME:path.join(root,'xdg/data'),XDG_CONFIG_HOME:path.join(root,'xdg/config'),XDG_CACHE_HOME:path.join(root,'xdg/cache')};for(const k of ['XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME'])fs.mkdirSync(env[k],{recursive:true});
 const imported=spawnSync(godot,['--headless','--editor','--path',project,'--import','--quit'],{env,encoding:'utf8',timeout:90000});const importLog=(imported.stdout||'')+(imported.stderr||'');fs.writeFileSync(path.join(root,'import.log'),importLog);assert.equal(imported.status,0,imported.error?.message||importLog);assert.doesNotMatch(require('./helpers/godot-import-log.cjs').importLogErrors(importLog),/SCRIPT ERROR|Parse Error|ERROR:/);
 const run=spawnSync(godot,['--headless','--audio-driver','Dummy','--max-fps','120','--path',project,'--script',path.join(project,'analytics-test.gd')],{env,encoding:'utf8',timeout:240000}),log=(run.stdout||'')+(run.stderr||'');fs.writeFileSync(path.join(root,'runtime.log'),log);console.log(log);console.log('Preuves analyses vraie application : '+root);if(run.error)throw run.error;assert.equal(run.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);const report=JSON.parse(fs.readFileSync(path.join(root,'report.json'),'utf8'));assert.deepEqual(report.failures,[]);assert.ok(report.checks>=25);
});
