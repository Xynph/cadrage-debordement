'use strict';
// Limite du nombre d'images d'un pack : elle ajoute exactement les photos d'enceintes déclarées dans la
// rubrique lieux (au plus une par enceinte du registre) ; les autres packs gardent la même limite.
// La frontière est sondée avec une liste d'images factices : sous la limite, le refus vient d'une image
// (contrôle suivant) ; au-delà, il vient de la liste elle-même.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const media=require('../native/engine/media-packs.cjs'),venueIds=require('../native/engine/venue-identities.cjs');
const tempBase=process.env.CD_TEST_ROOT&&fs.existsSync(process.env.CD_TEST_ROOT)?process.env.CD_TEST_ROOT:os.tmpdir();
const root=fs.mkdtempSync(path.join(tempBase,'cd-limite-images-'));let seq=0;
function archive(manifest){
 const data=Buffer.from(JSON.stringify(manifest)),n=Buffer.from('pack.json'),l=Buffer.alloc(30),c=Buffer.alloc(46),crc=media.crc32(data),end=Buffer.alloc(22);
 l.writeUInt32LE(0x04034b50);l.writeUInt16LE(20,4);l.writeUInt16LE(0x800,6);l.writeUInt32LE(crc,14);l.writeUInt32LE(data.length,18);l.writeUInt32LE(data.length,22);l.writeUInt16LE(n.length,26);
 c.writeUInt32LE(0x02014b50);c.writeUInt16LE(20,4);c.writeUInt16LE(20,6);c.writeUInt16LE(0x800,8);c.writeUInt32LE(crc,16);c.writeUInt32LE(data.length,20);c.writeUInt32LE(data.length,24);c.writeUInt16LE(n.length,28);
 end.writeUInt32LE(0x06054b50);end.writeUInt16LE(1,8);end.writeUInt16LE(1,10);end.writeUInt32LE(c.length+n.length,12);end.writeUInt32LE(l.length+n.length+data.length,16);
 const file=path.join(root,'pack-'+(++seq)+'.zip');fs.writeFileSync(file,Buffer.concat([l,n,data,c,n,end]));return file;
}
const ext=require('../native/engine/world-pacific-registry.cjs'),engineJson=f=>require('../native/engine/'+f);
const champ=ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(ext.extendWorldRegistry(structuredClone(engineJson('world-registry.json')),engineJson('world-pacific-extension.json')),engineJson('world-japan-extension.json')),engineJson('world-nationale-extension.json')),engineJson('world-champ-extension.json'));
const cat=venueIds.catalogue({schema:'rl27-venue-identities-v1',venues:{'venue:test-un':'Enceinte Test Base Un','venue:test-deux':'Enceinte Test Base Deux','venue:test-trois':'Enceinte Test Base Trois'}});
const v4={schema:'cd-identity-pack-v4',id:'limite-test',name:'Pack de test',version:'1',databaseId:champ.id,rightsStatus:'test-local',clubs:[],players:[],staff:[],competitions:[]};
const photo={asset:'absente',credit:'Vue du stade'};
const trop=(manifest,count)=>{
 let message='';
 try{media.analyse(archive({...manifest,assets:Array(count).fill(0)}),champ,undefined,cat);}catch(e){message=e.message;}
 // Sans aucune image le pack est accepté ; avec des images factices, un refus de pack et rien d'autre.
 assert.ok(message.startsWith('Fichier refusé : ')||(!message&&count===0),'refus de pack attendu avec '+count+' image(s) : '+message);
 return message==='Fichier refusé : listes invalides.';
};
const limite=manifest=>{let bas=0,haut=100000;assert.ok(!trop(manifest,bas)&&trop(manifest,haut));while(haut-bas>1){const m=(bas+haut)>>1;if(trop(manifest,m))haut=m;else bas=m;}return bas;};
try{
 const base=limite(v4);
 const lieux=list=>({...v4,venues:list});
 const un={id:'venue:test-un',photo},deux={id:'venue:test-deux',photo},trois={id:'venue:test-trois',photo};
 // Frontière exacte : autant d'images en plus que de photos d'enceintes déclarées, pas une de plus.
 for(const [rubrique,enPlus]of [[[un],1],[[un,deux],2],[[un,deux,trois],3]]){
  assert.ok(!trop(lieux(rubrique),base+enPlus),enPlus+' photo(s) d’enceinte : la limite les compte');
  assert.ok(trop(lieux(rubrique),base+enPlus+1),enPlus+' photo(s) d’enceinte : une de trop refusée');
 }
 // Noms seuls, ou entrée sans photo : limite inchangée.
 assert.equal(limite(lieux([{id:'venue:test-un',name:'Enceinte Test'}])),base,'noms seuls');
 assert.equal(limite(lieux([un,{id:'venue:test-deux',name:'Enceinte Test'}])),base+1,'une photo, un nom seul');
 // Au plus une par enceinte du registre, même si la rubrique en déclare davantage.
 assert.equal(limite(lieux([un,deux,trois,un,deux,trois,un])),base+3,'bornée au nombre d’enceintes');
 // Rubrique mal formée : aucune marge.
 for(const venues of [{},'x',null,[null,'x',3]])assert.equal(limite(lieux(venues)),base,'rubrique invalide : aucune marge');
 // Packs sans atlas (v2) : aucune marge, les photos d'enceintes n'y sont pas admises.
 const v2={...v4,schema:'cd-identity-pack-v2'};delete v2.competitions;
 assert.equal(limite({...v2,venues:[un,deux]}),limite(v2),'pack sans atlas inchangé');
 console.log('venue-pack-limite-images PASS (limite sans lieux : '+base+')');
}finally{fs.rmSync(root,{recursive:true,force:true});}
