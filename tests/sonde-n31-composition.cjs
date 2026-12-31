'use strict';
const {test}=require('node:test'),{spawnSync,execFileSync}=require('node:child_process'),path=require('node:path'),fs=require('node:fs'),os=require('node:os');const avant=require('./helpers/n31-avant.cjs');
const godot=process.env.CD_GODOT_EXECUTABLE;
test('sonde composition',()=>{const A=avant(),B=path.resolve(__dirname,'..');
 for(let k=0;k<2;k++)for(const [r,n] of [[A,'AVANT'],[B,'APRES']])console.log('CREER',n,spawnSync(process.execPath,[path.join(__dirname,'helpers/n31-creer.cjs'),r],{encoding:'utf8'}).stdout);
 // Projet importé de B, code (.gd) de A par-dessus.
 const P=path.join(os.tmpdir(),'n31-projet');fs.mkdirSync(path.join(P,'native'),{recursive:true});
 execFileSync('cp',['-a',path.join(B,'native/godot'),path.join(P,'native/godot')]);execFileSync('bash',['-c',`cd "${A}/native/godot" && find . -name '*.gd' | cpio -pdmu --quiet "${P}/native/godot"`]);
 fs.symlinkSync(path.join(A,'native/engine'),path.join(P,'native/engine'));fs.symlinkSync(path.join(A,'dist'),path.join(P,'dist'));
 const lancer=(proj,n,pre)=>{const d=fs.mkdtempSync(path.join(os.tmpdir(),'n31-p-'));const r=spawnSync(godot,['--headless','--audio-driver','Dummy','--path',proj,'--script',path.join(__dirname,'helpers/n31-composition.gd')],{encoding:'utf8',timeout:200000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(d,'p'),CD_N31_PRE:pre?'1':'0',CD_N31_LISTE:path.join(os.tmpdir(),'n31-'+n)}});
  console.log('==',n,pre?'(scripts déjà chargés)':'');console.log(((r.stdout||'')+(r.stderr||'')).split('\n').filter(l=>/N31|CD_PRECH|FAIL|SCRIPT|Error/.test(l)).join('\n'))};
 for(let k=0;k<2;k++){lancer(path.join(P,'native/godot'),'AVANT',false);lancer(path.join(B,'native/godot'),'APRES',false);}
 lancer(path.join(P,'native/godot'),'AVANT',true);lancer(path.join(B,'native/godot'),'APRES',true);});
