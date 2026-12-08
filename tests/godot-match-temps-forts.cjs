'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
// Vraie interface + vrai moteur. Le match en temps forts est le mode de base : sans
// aucune variable, le match enchaîne temps fort → écran intermédiaire → temps fort.
// CD_MATCH_TEMPS_FORTS=0 rend le direct d'origine, sans régie.
// Mode Monde uniquement : tous les modes partent d'une vraie carrière world-champ arrêtée le jour de son
// premier match (feuille valide) ; le test lance begin_match après l'import (pas de reprise en plein match,
// décision du 16/11/2026), puis la causerie d'avant-match et la régie des temps forts.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const {createBridge}=require('../native/engine/worker.cjs'),{settleClubMeetings}=require('./helpers/club-meetings.cjs');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!godot||!fs.existsSync(godot)){console.log('SKIP godot-match-temps-forts : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).');process.exit(0);}
const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-match-temps-forts-'));
// Carrière world-champ réelle arrêtée le jour de son premier match ; le moteur projette `direct.journee` dès `begin_match`.
{
 const dataDir=fs.mkdtempSync(path.join(directory,'carriere-monde-'));
 const bridge=createBridge({dataDir,seed:7,now:1700000000000,dailyCalendar:true,mandatoryPress:true,internationalCareer:true});
 let id=0;const call=(command,payload={})=>{const r=bridge.handle({id:++id,command,payload});assert.equal(r.ok,true,command+' : '+r.error);return r.model;};
 let model=call('new_career',{mode:'world-champ',club:0});
 for(let day=0;day<150;day++){model=settleClubMeetings(model,call);if(model.meta.calendarCadence?.matchReady)break;model=call('advance_day',{fromDate:model.meta.calendarToday});}
 assert.equal(model.meta.calendarCadence?.matchReady,true,'jour du premier match atteint');
 model=settleClubMeetings(model,call);model=call('auto_lineup');if(!model.selection?.valid)call('promote_cover',{confirmed:true});
 const texte=call('export').meta.exportText;
 // live : modes de régie (actif, gestes, entracte…) ; causerie : parcours par défaut ; multiplex : journée en direct.
 for(const nom of ['live.json','causerie.json','multiplex.json'])fs.writeFileSync(path.join(directory,nom),texte);
 bridge.close?.();fs.rmSync(dataDir,{recursive:true,force:true});
}
function run(mode,dossier=mode){
 const data=path.join(directory,dossier,'PrototypeGodot');
 const env={...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:data,CD_MATCH_TEMPS_FORTS_ARTIFACTS:directory,CD_MATCH_TEMPS_FORTS_MODE:mode,CD_GODOT_SEED:'11',CD_TEST_VITESSE:process.env.CD_TEST_VITESSE||'8'}; // même graine, même match
 delete env.CD_MATCH_TEMPS_FORTS;delete env.CD_MATCH_TEMPS_FORTS_NIVEAU;delete env.CD_MATCH_TEMPS_FORTS_HORLOGE;delete env.CD_MATCH_TEMPS_FORTS_VITESSE;delete env.CD_MATCH_GESTES;
 // Repli explicite : le direct d'origine.
 if(mode==='inactif')env.CD_MATCH_TEMPS_FORTS='0';
 // Mode de base : aucune variable de mode. Horloge et vitesse ne servent qu'à la durée du test.
 if(mode==='defaut')Object.assign(env,{CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_MATCH_TEMPS_FORTS_VITESSE:'4',CD_GODOT_SEED:'7'});
 if(mode==='reprise')Object.assign(env,{CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_GODOT_SEED:'7'});
 if(mode==='actif')Object.assign(env,{CD_MATCH_TEMPS_FORTS:'1',CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_MATCH_TEMPS_FORTS_VITESSE:'4'});
 // Temps forts et gestes ensemble, à vitesse de jeu : vingt minutes de match sans que rien ne se fige.
 // Graine 8 : avec le calendrier alterné (autre adversaire en J1), la graine 7 ne donne que 3 temps forts en 22 minutes.
 if(mode==='gestes')Object.assign(env,{CD_MATCH_TEMPS_FORTS:'1',CD_MATCH_GESTES:'1',CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_GODOT_SEED:'8'});
 // Chorégraphe de temps forts (éteint par défaut) : l'essai en jeu courant de la 14e minute.
 if(mode==='choregraphie')Object.assign(env,{CD_MATCH_CHOREGRAPHE:'1',CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_MATCH_TEMPS_FORTS_VITESSE:'2',CD_GODOT_SEED:'7'});
 else delete env.CD_MATCH_CHOREGRAPHE;
 // Entracte entre deux temps forts, à sa durée par défaut et à vitesse réelle (horloge rapide pour la durée du test).
 delete env.CD_MATCH_TEMPS_FORTS_ENTRACTE;
 // « gestes » compte les temps forts de vingt minutes de match : entracte court (le test porte sur les gestes, pas sur l'entracte de 8 s).
 if(mode==='gestes')env.CD_MATCH_TEMPS_FORTS_ENTRACTE='2';
 if(mode==='entracte')Object.assign(env,{CD_MATCH_TEMPS_FORTS_HORLOGE:'rapide',CD_GODOT_SEED:'7'});
 // Terrain 2D : horloge normale, vitesse réelle, comme le joueur le voit.
 if(mode==='terrain2d')Object.assign(env,{CD_GODOT_SEED:'7'});
 // Journée en direct (carrière world-champ) : horloge rapide pour atteindre vite l'écran intermédiaire.
 if(mode==='multiplex'){Object.assign(env,{CD_MATCH_TEMPS_FORTS_HORLOGE:'rapide',CD_MATCH_TEMPS_FORTS_VITESSE:'4',CD_GODOT_SEED:'7'})}
 // CD_MATCH_TEMPS_FORTS_CAPTURES=<dossier> : rendu fenêtré (pas headless) et captures de l'écran intermédiaire.
 const fenetre=!!process.env.CD_MATCH_TEMPS_FORTS_CAPTURES;
 const result=spawnSync(godot,[...(fenetre?['--display-driver','x11','--rendering-method','gl_compatibility','--windowed']:['--headless']),'--audio-driver','Dummy','--max-fps',process.env.CD_FPS||'60','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-match-temps-forts.gd')],{env,encoding:'utf8',windowsHide:true,timeout:600000});
 const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(directory,'godot-'+mode+'.log'),output);console.log(output);
 if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
 return JSON.parse(fs.readFileSync(path.join(directory,'report-'+mode+'.json'),'utf8'));
}
// CD_MATCH_TEMPS_FORTS_MODES=defaut,reprise… ne rejoue que les modes cités (mise au point) ; « reprise » suit « gestes ».
const voulus=(process.env.CD_MATCH_TEMPS_FORTS_MODES||'').split(',').filter(Boolean),veut=mode=>!voulus.length||voulus.includes(mode);
const bilan=[],echecs=[];
// Chaque mode est joué même si un précédent échoue : un seul passage montre tous les échecs (rassemblés à la fin).
function etape(mode,corps){if(!veut(mode))return;try{corps();}catch(e){echecs.push(mode+' : '+String(e&&e.message||e).slice(0,4000));console.error('ECHEC mode '+mode);}}
etape('inactif',()=>{
 const sans=run('inactif');
 assert.deepEqual(sans.failures,[]);assert.ok(sans.checks>=4);bilan.push('repli '+sans.checks);
});
etape('actif',()=>{
 const avec=run('actif');
 assert.deepEqual(avec.failures,[]);assert.ok(avec.checks>=25,'contrôles : '+avec.checks);
 const ordre=avec.suivi.map(e=>e.evenement);
 const premier=ordre.indexOf('temps_fort'),entre=ordre.indexOf('intermediaire',premier+1),second=ordre.indexOf('temps_fort',entre+1);
 assert.ok(premier>=0&&entre>premier&&second>entre,'temps fort → écran intermédiaire → temps fort : '+ordre.join(', '));
 bilan.push('actif '+avec.checks+' ('+ordre.filter(e=>e==='temps_fort').length+' temps forts)');
});
etape('gestes',()=>{
 const gestes=run('gestes');
 assert.deepEqual(gestes.failures,[]);assert.ok(gestes.checks>=10,'contrôles avec les gestes : '+gestes.checks);
 assert.ok(gestes.suivi.filter(e=>e.evenement==='temps_fort').length>=4&&!gestes.suivi.some(e=>e.evenement==='echeance'),'temps forts et gestes : '+JSON.stringify(gestes.suivi.map(e=>e.evenement)));
 bilan.push('gestes '+gestes.checks);
});
etape('reprise',()=>{
 // Le match laissé en pause par le mode « gestes » : une nouvelle session rouvre la carrière AVANT le coup d'envoi
 // (aucune reprise en plein match depuis le 16/11/2026), le match est rejoué en temps forts au niveau enregistré.
 assert.ok(fs.existsSync(path.join(directory,'gestes','PrototypeGodot')),'« reprise » suit « gestes »');
 const reprise=run('reprise','gestes');
 assert.deepEqual(reprise.failures,[]);assert.ok(reprise.checks>=8,'contrôles à la reprise : '+reprise.checks);
 assert.ok(reprise.suivi.some(e=>e.evenement==='temps_fort')&&!reprise.suivi.some(e=>e.evenement==='reprise'),'match rejoué du coup d\'envoi, sans reprise en cours : '+JSON.stringify(reprise.suivi.map(e=>e.evenement)));
 bilan.push('reprise '+reprise.checks);
});
etape('defaut',()=>{
 const defaut=run('defaut');
 assert.deepEqual(defaut.failures,[]);assert.ok(defaut.checks>=35,'contrôles du parcours par défaut : '+defaut.checks);
 assert.ok(defaut.suivi.filter(e=>e.evenement==='temps_fort').length>=4,'temps forts du parcours par défaut : '+JSON.stringify(defaut.suivi.map(e=>e.evenement)));
 bilan.push('défaut '+defaut.checks);
});
etape('choregraphie',()=>{
 const chore=run('choregraphie');
 assert.deepEqual(chore.failures,[]);assert.ok(chore.checks>=9,'contrôles du chorégraphe : '+chore.checks);
 assert.ok(chore.suivi.some(e=>e.evenement==='choregraphie'&&e.duree_reelle>0),'pistes jouées : '+JSON.stringify(chore.suivi.map(e=>e.evenement)));
 bilan.push('chorégraphe '+chore.checks);
});
etape('terrain2d',()=>{
 // Terrain 2D de l'entracte : pastilles qui rejouent les faits du moteur, tableau de bord.
 const terrain=run('terrain2d');
 assert.deepEqual(terrain.failures,[]);assert.ok(terrain.checks>=25,'contrôles du terrain 2D : '+terrain.checks);
 bilan.push('terrain 2D '+terrain.checks);
});
etape('multiplex',()=>{
 // Journée en direct (classement et multiplex) : la carrière world-champ du jour de match (multiplex.json).
 const journee=run('multiplex');
 assert.deepEqual(journee.failures,[]);assert.ok(journee.checks>=60,'contrôles de la journée en direct : '+journee.checks);
 bilan.push('journée en direct '+journee.checks);
});
etape('entracte',()=>{
 const entracte=run('entracte');
 assert.deepEqual(entracte.failures,[]);assert.ok(entracte.checks>=12,'contrôles de l’entracte : '+entracte.checks);
 const ordre=entracte.suivi.map(e=>e.evenement);
 // Décision de Léo (12 novembre 2026) : plus de pause minimale, de retenue ni de « Passer ».
 // Les tiroirs Tactique et Banc ont laissé place à la fenêtre Équipe (18/11/2026) : sa pause pendant l'entracte, sans
 // temps fort qui parte, est contrôlée côté Godot (interval) ; plus d'événement « tiroir » dans le suivi.
 assert.ok(!ordre.includes('entracte_retenu')&&!ordre.includes('entracte_passe'),'entracte : '+ordre.join(', '));
 bilan.push('entracte '+entracte.checks);
});
console.log('Preuves temps forts : '+directory+' · contrôles : '+bilan.join(' · '));
assert.deepEqual(echecs,[],'modes en échec :\n'+echecs.join('\n\n'));
