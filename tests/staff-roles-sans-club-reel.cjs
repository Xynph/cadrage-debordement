'use strict';
// Aucun registre publié ne porte d'intitulé de fonction propre à une organisation réelle : ils sont remplacés dans les
// données (data/names/fonctions-staffs-v1.json). Les intitulés écartés sont reconnus par leur empreinte (sha256 tronqué),
// jamais écrits ici. Les anciennes sauvegardes, qui les ont recopiés, ne les affichent pas non plus (fiches, candidats,
// marché, emploi, avis, phrases) ; parcours complet : staff-intitules-anterieurs.cjs.
const assert=require('node:assert/strict'),crypto=require('node:crypto'),fs=require('node:fs'),path=require('node:path');
const staff=require('../native/engine/staff.cjs');
const hash=r=>crypto.createHash('sha256').update(r).digest('hex').slice(0,16);
const ECARTES=new Set(['b30cf94a96508d9d','719d8d6a0d3ef5b7','1b3be261049c4b6c','0469affa13a1f0e9','9d7e901a071e5ff5','0fe5f39c51e25f19','9ac0a6ee97221859','8cc7feb3343ae0bf','86c113ba56933a4f','8e9d49ca3d9f1471','aa287da9b4dfe91e','06d1ac97e7aedcad','8c0194b50b898dcb']);
const dossier=path.resolve(__dirname,'../native/engine');
const registres=fs.readdirSync(dossier).filter(f=>/staff.*(registry|extension)\.json$/.test(f));
assert.equal(registres.length,6,'les six registres de staff');
for(const fichier of registres)for(const p of require(path.join(dossier,fichier)).clubs.flatMap(c=>c.members))assert.ok(!ECARTES.has(hash(p.role)),fichier+' : intitulé écarté pour '+p.id);
const equipe=staff.project({meta:{mode:'world',database:{id:undefined},catalogue:[{id:34,name:'Club 34'}]}}).staff.teams.find(t=>t.id===34);
assert.ok(equipe,'équipe du club 34 présentée');
const affiches=equipe.members.map(m=>m.roleLabel??m.role);
for(const attendu of ['Defence and Transition Coach','Head of the Academy','Skills and Transition Coach','Head Coach','Attack Coach'])assert.ok(affiches.includes(attendu),attendu);
// Ancienne sauvegarde : intitulés lus dans l'historique git, ou fictifs sans historique.
const {anciens,fonctions,enregistre,restes}=require('./helpers/intitules-anterieurs.cjs');
const gens=()=>[...anciens].map(([id,r])=>({id,name:'X',roleLabel:enregistre(r)}));
const carriere={meta:{mode:'world'},clubLife:{staffCareer:{active:true,teams:[{id:34,members:gens()}],candidates:gens(),market:gens()},staffEmployment:{own:gens(),candidates:gens()}},staff:{teams:[{id:34,members:gens()}]},
 tactics:{roles:{avis:Object.fromEntries(gens().map((p,i)=>[i,{name:p.name,roleLabel:p.roleLabel}]))}}};
staff.applyCareerPresentation(carriere);
const listes=[carriere.clubLife.staffCareer.teams[0].members,carriere.clubLife.staffCareer.candidates,carriere.clubLife.staffCareer.market,carriere.clubLife.staffEmployment.own,carriere.clubLife.staffEmployment.candidates,carriere.staff.teams[0].members,Object.values(carriere.tactics.roles.avis)];
const attendus=[...fonctions.keys()].map(id=>enregistre(fonctions.get(id)).replace('  et  ',' & ')).sort();
for(const liste of listes){assert.deepEqual(restes(liste),[],'aucun intitulé d’origine en carrière de staff');assert.deepEqual(liste.map(p=>p.roleLabel.replace('  et  ',' & ')).sort(),attendus);}
// Recopiés dans des phrases (courrier, conseil en match), sans toucher à l'export de la carrière.
const phrases=[...anciens.values()].map(r=>({courrier:'Arrivés au club : X ('+enregistre(r)+').',conseil:'Ton '+enregistre(r).toLowerCase()+', X, le voit.'}));
const reponse=staff.presenterAnciens({model:{meta:{exportText:[...anciens.values()][0]},phrases}});
assert.deepEqual(restes(reponse),[],'aucun intitulé d’origine dans les phrases');
assert.equal(reponse.model.meta.exportText,[...anciens.values()][0],'export intact');
const [premier]=[...anciens.keys()];
assert.equal(reponse.model.phrases[0].courrier,'Arrivés au club : X ('+fonctions.get(premier)+').');
assert.equal(reponse.model.phrases[0].conseil,'Ton '+fonctions.get(premier).toLowerCase()+', X, le voit.');
console.log('staff-roles-sans-club-reel PASS');
