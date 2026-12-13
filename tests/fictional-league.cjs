'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {context}=require('./harness.cjs');
const catalog=require('../world-data/r1/fr-2026-2027.json');
const demo=context(),run=demo.run;
const decode=b=>JSON.parse(Buffer.from(b,'base64').toString('utf8'));
const LEGACY_CLUB_NAMES=decode('WyJTdGFkZSBUb3Vsb3VzYWluIiwiVW5pb24gQm9yZGVhdXgtQsOoZ2xlcyIsIlN0YWRlIFJvY2hlbGFpcyIsIlJDIFRvdWxvbiIsIlNlY3Rpb24gUGFsb2lzZSIsIkF2aXJvbiBCYXlvbm5haXMiLCJBU00gQ2xlcm1vbnQiLCJMT1UgUnVnYnkiLCJNb250cGVsbGllciBIw6lyYXVsdCBSdWdieSIsIkNhc3RyZXMgT2x5bXBpcXVlIiwiUmFjaW5nIDkyIiwiU3RhZGUgRnJhbsOnYWlzIFBhcmlzIiwiVVNBIFBlcnBpZ25hbiIsIlJDIFZhbm5lcyJd');
const LEGACY_CLUB_ABBR=decode('WyJTVCIsIlVCQiIsIlNSIiwiUkNUIiwiU1AiLCJBQiIsIkFTTSIsIkxPVSIsIk1IUiIsIkNPIiwiUjkyIiwiU0ZQIiwiVVNBUCIsIlJDViJd');
const names=JSON.parse(run('JSON.stringify(CLUBS.map(c=>c[0]))'));
assert.equal(names.length,14);
assert.equal(new Set(names).size,14);
assert.deepEqual(names,catalog.clubs.slice(0,14).map(c=>c.name));
assert.ok(names.every(n=>!LEGACY_CLUB_NAMES.includes(n)));
assert.ok(!demo.app.innerHTML.includes(LEGACY_CLUB_NAMES[0]));
run('mainMenuNewCareer()');run("mainMenuChooseMode('fiction')");assert.ok(demo.app.innerHTML.includes('Stade des Brumes'));
run('start(0)');
assert.equal(run('club().name'),names[0]);
assert.equal(run('S.clubs.length'),14);
assert.ok(run('!!parseSaveDocument(JSON.stringify(createSaveDocument()))'));
// Une sauvegarde historique garde son nom sérialisé, même si les nouveaux clubs changent.
// Identités historiques : le jeu n'en garde que les condensats (LEGACY_CLUB_DIGESTS, dist/saves.js).
run('S.clubs.forEach((c,i)=>{c.name='+JSON.stringify(LEGACY_CLUB_NAMES)+'[i];c.abbr='+JSON.stringify(LEGACY_CLUB_ABBR)+'[i]})');
const historical=run('JSON.stringify(createSaveDocument())');
assert.equal(run('parseSaveDocument('+JSON.stringify(historical)+').state.clubs[0].name'),
 LEGACY_CLUB_NAMES[0],'ancienne sauvegarde non renommée');
run("S.clubs[0].name='Identité inconnue'");
assert.throws(()=>run('createSaveDocument()'),/incohérentes/,'sauvegarde hostile rejetée');
const game=fs.readFileSync(__dirname+'/../dist/game.js','utf8');
assert.ok(!game.includes('Clubs réels'));
assert.ok(!game.includes('top14.lnr.fr'));
console.log(JSON.stringify({passed:true,clubs:14,checks:['14 clubs fictifs','catalogue R1 cohérent','nouvelle carrière','ancienne carrière inchangée','JSON valide','accueil original']}));
