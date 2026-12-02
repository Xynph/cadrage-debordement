'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..');
test('fontes et modele natifs sont accompagnes de leurs licences',()=>{
 for(const font of ['DMSans','BarlowCondensed-SemiBold']){
  const bytes=fs.readFileSync(path.join(root,'native/godot/fonts',font+'.ttf'));
  assert.ok(bytes.length>50000);assert.equal(bytes.readUInt32BE(0),0x00010000);
 }
 for(const license of ['DMSans-OFL.txt','BarlowCondensed-OFL.txt']){
  assert.match(fs.readFileSync(path.join(root,'native/godot/fonts',license),'utf8'),/SIL OPEN FONT LICENSE/);
 }
 assert.match(fs.readFileSync(path.join(root,'dist/match3d/assets/QUATERNIUS-CC0-v22.md'),'utf8'),/CC0/);
});
