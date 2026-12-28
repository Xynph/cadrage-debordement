'use strict';
// Mêlées et ballons portés posés exprès (banc des contacts, tools/match-filme/banc_contacts.gd), de l'arrivée des joueurs
// jusqu'à leur séparation : bras, épaules et bustes ne se traversent pas, et les gestes restent continus.
const {test}=require('node:test'),assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const path=require('node:path'),fs=require('node:fs'),os=require('node:os');
const racine=path.resolve(__dirname,'..');
// Cibles : 4 cm entre bras (restent une à trois images isolées par séquence, un bras freiné pour que la main ne saute pas),
// 8 cm entre bustes et têtes. Avant (28/12/2026) : plus de 200 images par ballon porté serré, jusqu'à 12 cm.
const CROISES_MAX=4,CROISES_PIRE_M=0.08;
// D'une image à l'autre (30 par seconde), plus grand déplacement d'une main et du corps écarté de sa place : au plus celui
// d'avant ces corrections pour la main (0,78 m) ; pour le corps, mêlée puis ballon porté (0,10 et 0,24 m avant).
const SAUT_MAIN_M=0.7,SAUT_CORPS_M={melee:0.17,maul:0.25};
function banc(cas,graine){
 const dossier=fs.mkdtempSync(path.join(os.tmpdir(),'cd-bras-lies-')),sortie=path.join(dossier,'bilan.json');
 try{
  const run=spawnSync(process.env.CD_GODOT_EXE,['--headless','--audio-driver','Dummy','--path',path.join(racine,'native/godot'),'--script',path.join(racine,'tools/match-filme/banc_contacts.gd'),'--','--cas',cas,'--graines',String(graine),'--sortie',sortie],{encoding:'utf8',windowsHide:true,timeout:90000});
  const journal=(run.stdout||'')+(run.stderr||'');console.log(journal);
  assert.equal(run.status,0,journal);assert.doesNotMatch(journal,/SCRIPT ERROR|Parse Error|ERROR:/);
  return JSON.parse(fs.readFileSync(sortie,'utf8'));
 }finally{fs.rmSync(dossier,{recursive:true,force:true});}
}
for(const [cas,graine,nom,images] of [['maul',2,'Ballon porté jusqu’aux replis d’après l’essai',25000],['melee',1,'Mêlée, de l’arrivée au paquet qui s’ouvre',10000]])
 test(nom+' : bras, épaules et bustes ne se traversent pas',{skip:!process.env.CD_GODOT_EXE&&'Godot SDK required'},()=>{
  const bilan=banc(cas,graine),phase=bilan.resume[cas],bras=phase.membres.bras_bras;
  assert.ok(phase.couples_images_proches>images,`phase jouée (${phase.couples_images_proches} couples-images)`);
  assert.ok(bras.au_dela_4_cm<=CROISES_MAX,`${bras.au_dela_4_cm} couples-images de bras croisés de plus de 4 cm (${CROISES_MAX} au plus) : ${JSON.stringify(bilan.bras_croises.slice(0,5))}`);
  assert.ok(bras.max_m<=CROISES_PIRE_M,`pire bras croisé ${bras.max_m} m (${CROISES_PIRE_M} au plus)`);
  assert.equal(phase.couples_franc_tronc_tete,0,`buste ou tête dans un autre de plus de 8 cm : ${phase.tronc_tete_max_m} m`);
  const [main,,corps,mesures]=bilan.continuite[cas];
  assert.ok(mesures>5000,`continuité mesurée (${mesures} mains)`);
  assert.ok(main<=SAUT_MAIN_M,`main déplacée de ${main} m en une image (${SAUT_MAIN_M} au plus)`);
  assert.ok(corps<=SAUT_CORPS_M[cas],`corps déplacé de ${corps} m en une image (${SAUT_CORPS_M[cas]} au plus)`);
 });
