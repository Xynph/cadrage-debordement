'use strict';
// Les intitulés de fonction du registre qui citent un vrai club sont remplacés à l'affichage (staff.cjs), sans toucher aux
// données : les anciennes sauvegardes et le rejeu gardent le texte d'origine. Le test lit le registre brut (inchangé) et la
// présentation.
const assert=require('node:assert/strict'),crypto=require('node:crypto');
const staff=require('../native/engine/staff.cjs');
const hash=r=>crypto.createHash('sha256').update(r).digest('hex').slice(0,16);
const ORIGINES=['b30cf94a96508d9d','719d8d6a0d3ef5b7','1b3be261049c4b6c','0469affa13a1f0e9','9d7e901a071e5ff5'];
const brut=staff.worldRegistry.clubs.find(c=>c.id===34).members.map(m=>m.role);
assert.equal(brut.filter(r=>ORIGINES.includes(hash(r))).length,5,'le registre brut garde les cinq intitulés d\'origine (données intactes)');
const modele={meta:{mode:'world',database:{id:undefined},catalogue:[{id:34,name:'Club 34'}]}};
const equipe=staff.project(modele).staff.teams.find(t=>t.id===34);
assert.ok(equipe,'équipe du club 34 présentée');
const affiches=equipe.members.map(m=>m.roleLabel??m.role);
assert.deepEqual(affiches.filter(r=>ORIGINES.includes(hash(r))),[],'aucun intitulé d\'origine affiché');
for(const attendu of ['Defence and Transition Coach','Head of the Academy','Skills and Transition Coach','Head Coach','Attack Coach'])assert.ok(affiches.includes(attendu),attendu);
assert.ok(affiches.length>=brut.length,'aucun membre perdu');
assert.equal(staff.worldRegistry.clubs.find(c=>c.id===34).members.map(m=>m.role).filter(r=>ORIGINES.includes(hash(r))).length,5,'la présentation ne modifie pas le registre');
// Carrière de staff active : équipes, candidats, marché et emploi (sans identité de rôle, comme dans le jeu de base).
const gens=()=>staff.worldRegistry.clubs.find(c=>c.id===34).members.map(m=>({id:m.id,name:m.name,roleLabel:m.role}));
const modeleCarriere={meta:{mode:'world'},clubLife:{staffCareer:{active:true,teams:[{id:34,members:gens()}],candidates:gens(),market:gens()},staffEmployment:{own:gens(),candidates:gens()}},staff:{teams:[{id:34,members:gens()}]}};
staff.applyCareerPresentation(modeleCarriere);
const listes=[modeleCarriere.clubLife.staffCareer.teams[0].members,modeleCarriere.clubLife.staffCareer.candidates,modeleCarriere.clubLife.staffCareer.market,modeleCarriere.clubLife.staffEmployment.own,modeleCarriere.clubLife.staffEmployment.candidates,modeleCarriere.staff.teams[0].members];
for(const l of listes){assert.deepEqual(l.filter(m=>ORIGINES.includes(hash(m.roleLabel))),[],'aucun intitulé d origine en carrière de staff');assert.ok(l.some(m=>m.roleLabel==='Head Coach'));assert.equal(l.length,brut.length);}
console.log('staff-roles-sans-club-reel PASS');
