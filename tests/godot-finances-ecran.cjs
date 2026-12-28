'use strict';
// Real main.tscn, worker and isolated profile. Mode Monde : vraie carrière world-champ (club 5), deux semaines jouées.
const assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
const M=require('./helpers/carriere-monde.cjs');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!godot||!fs.existsSync(godot)){console.log('SKIP godot-finances-ecran : SDK Godot absent.');process.exit(0);}
const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-finances-ecran-'));
const appData=path.join(directory,'AppData','Roaming'),localData=path.join(directory,'AppData','Local');fs.mkdirSync(appData,{recursive:true});fs.mkdirSync(localData,{recursive:true});
{const jeu=M.ouvrir({dataDir:fs.mkdtempSync(path.join(directory,'monde-')),mandatoryPress:false});
 try{
  let m=M.creer(jeu,5);
  for(let j=0;j<(process.env.CD_FINANCES_JOURNEES?0:14);j++){m=jeu.regler(m);m=jeu.call('advance_day',{fromDate:m.meta.calendarToday});}
  // Captures : CD_FINANCES_JOURNEES joue autant de matchs (journal et relevés de trésorerie remplis).
  if(process.env.CD_FINANCES_JOURNEES)m=M.jouer(jeu,m,Number(process.env.CD_FINANCES_JOURNEES));
  fs.writeFileSync(path.join(directory,'career.json'),jeu.call('export').meta.exportText);}finally{jeu.fermer();fs.rmSync(jeu.dataDir,{recursive:true,force:true});}}
// Seconde carrière (vue « Arrivées ») : de vraies signatures du 1er juillet, un pré-contrat et un achat différé.
{const jeu=M.ouvrir({testVm:true,dataDir:fs.mkdtempSync(path.join(directory,'arrivees-')),mandatoryPress:false});
 try{
  M.creer(jeu,102);
  jeu.bridge.vm.run('club().cash=Math.max(club().cash,9e6);(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,5e6);})()');
  const marche=()=>JSON.parse(jeu.bridge.vm.run("JSON.stringify(nativeSystems.domain('interclubMarket').project())"));
  const moinsCher=(liste,prix)=>liste.sort((a,b)=>prix(a)-prix(b)||(a.id<b.id?-1:1));
  const R=require('../native/engine/calendrier-mutations.json'),avant=R.preContrats.moisAvantFin;
  R.preContrats.moisAvantFin=12;
  try{
   let signes=0;
   for(const c of moinsCher(marche().candidates.filter(x=>x.preContract?.available),x=>x.preContract.premium)){
    if(jeu.brut('precontract_offer',{playerId:c.id,sellerId:c.clubId,salary:c.preContract.salary,years:1,confirmed:true}).ok&&++signes===2)break;
   }
   assert.equal(signes,2,'deux pré-contrats signés');
  }finally{R.preContrats.moisAvantFin=avant;}
  const m=marche();let achete=false;
  for(const c of moinsCher(m.candidates.filter(x=>x.available&&!x.preContract),x=>x.fee).slice(0,40)){
   const r=jeu.brut('interclub_transfer',{playerId:c.id,sellerId:c.clubId,fee:c.fee,salary:c.salary,sourceSalary:c.sourceSalary,contractEnd:c.contractEnd,context:m.context,confirmed:true});
   if(r.ok&&r.model.mutations.purchases.length){achete=true;break;}
  }
  assert.ok(achete,'un achat conclu, arrivée différée');
  fs.writeFileSync(path.join(directory,'arrivees.json'),jeu.call('export').meta.exportText);
 }finally{jeu.fermer();fs.rmSync(jeu.dataDir,{recursive:true,force:true});}}
const project=process.env.CD_FINANCES_PROJECT||path.resolve(__dirname,'../native/godot');
const result=spawnSync(godot,[...(process.env.CD_FINANCES_GRAPHICS==='1'?[]:['--headless']),'--audio-driver','Dummy','--max-fps','120','--log-file',path.join(directory,'runtime.log'),'--path',project,'--script',path.resolve(__dirname,'godot-finances-ecran.gd')],{env:{...process.env,APPDATA:appData,LOCALAPPDATA:localData,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(directory,'PrototypeGodot'),CD_FINANCES_ARTIFACTS:directory},encoding:'utf8',windowsHide:true,timeout:300000});
const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(directory,'godot.log'),output);console.log(output);console.log('Preuves Finances : '+directory);
if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
