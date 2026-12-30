'use strict';
// Lettre du président avant la fin (30/12/2026), par les vraies commandes : la saison avance jusqu'à la cinquième journée de la
// fin, « Jour suivant » apporte la lettre ; la sauvegarde rechargée donne la même suite. Puis la dernière semaine se joue : club
// resté à sa place, il est renvoyé comme annoncé ; club redressé à la place demandée par la lettre, il reste.
// Les journées d'avant et d'après sont posées (tests/helpers/fin-de-saison-monde.cjs), le club joué perd tout : 16e sur 16.
const {test,before,after}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const M=require('./helpers/carriere-monde.cjs');
const {preparerFin}=require('./helpers/fin-de-saison-monde.cjs');
const CLUB=18;
let jeu,veille,apres,lettreRecue;
const vm=code=>jeu.bridge.vm.run(code),lire=code=>JSON.parse(vm('JSON.stringify(('+code+')??null)'));
// Chaque chargement laisse une copie de sécurité ; leur quota (8) n'est pas le sujet.
const importer=text=>{fs.rmSync(path.join(jeu.dataDir,'PrototypeGodot','Copies-securite'),{recursive:true,force:true});return jeu.regler(jeu.call('import',{text}));};
const exporter=()=>jeu.call('export').meta.exportText;
// Un jour de plus, comme le manager : le match du jour d'abord, s'il y en a un.
const jour=()=>{const m=jeu.regler(jeu.call('snapshot'));return m.meta.calendarCadence?.matchReady&&m.next?M.jouerLeMatch(jeu,m):jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));};
const lettres=()=>lire("S.clubMail.mails.filter(m=>m.type==='renvoi_fin_saison')");
// Semaines posées : les sélections ne les ont pas suivies, le chargement les remet à la date du jour.
const poser=options=>{preparerFin(jeu,{dernierClub:CLUB,...options});vm('delete S.national');importer(exporter());};
before(()=>{
 jeu=M.ouvrir({testVm:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true});
 jeu.regler(jeu.call('new_career',{mode:'world-champ',club:CLUB,start:'veille',detailedLeagues:[]}));
 // Semaine du lundi où il reste cinq journées de championnat au club.
 const w=lire(`S.worldMode.fixtures.filter(f=>f.phase==='league'&&(f.homeId===${CLUB}||f.awayId===${CLUB})).map(f=>f.week).sort((a,b)=>a-b).slice(-6)[0]+1`);
 poser({jusqua:w-1});
 // Quatre places de retard sur la 16e place : le président visait la 12e.
 // 45 de confiance avant le bilan du lundi, qui la remonte un peu : elle reste sous 56.
 vm("S.trust=45;S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=12;0");
 veille=exporter();
});
after(()=>jeu?.fermer());

function jusquALaLettre(){
 let m;
 for(let j=0;j<10&&!lettres().length;j++)m=jour();
 return m;
}
test('« Jour suivant » : la lettre arrive à cinq journées de la fin, avec les bons chiffres, et retient « Continuer »',{timeout:900000},()=>{
 const m=jusquALaLettre(),[l,...autres]=lettres();
 assert.ok(l,'lettre reçue');assert.deepEqual(autres,[]);
 assert.equal(vm(`S.worldMode.fixtures.filter(f=>f.phase==='league'&&f.week>=S.worldMode.week&&(f.homeId===${CLUB}||f.awayId===${CLUB})).length`),5);
 assert.deepEqual([l.vars.classement,l.vars.objectif,l.vars.placeMini,l.vars.journees],['16e sur 16','la 12e place','la 15e place','5 journées']);
 const vue=m.clubLife.clubMail.mails.find(x=>x.id===l.id);
 assert.match(vue.corps,/16e sur 16/);assert.match(vue.corps,/la 15e place/);assert.match(vue.corps,/5 journées/);
 assert.equal(vm('S.renvoi.etape'),'serein');assert.ok(vm('S.trust')<56,'confiance '+vm('S.trust'));
 lettreRecue=l;apres=exporter();
});
test('sauvegarde rechargée : même lettre depuis la veille, et la carrière rechargée après la lettre n’en a toujours qu’une',{timeout:900000},()=>{
 importer(veille);jusquALaLettre();
 assert.deepEqual(lettres().map(l=>[l.date,l.f,l.vars]),[[lettreRecue.date,lettreRecue.f,lettreRecue.vars]]);
 importer(apres);jour();
 assert.deepEqual(lettres().map(l=>l.id),[lettreRecue.id]);
});
// Dernière semaine posée, puis le dernier jour par « Jour suivant » : verdict du conseil.
function finir(preparer=()=>{}){
 importer(apres);
 poser({derniereSemaine:true});
 preparer();
 let m;
 for(let j=0;j<9&&vm('S.phase')!=='ended';j++)m=jour();
 assert.equal(vm('S.phase'),'ended');
 return m;
}
test('club resté là : renvoyé, comme la lettre l’annonçait',{timeout:900000},()=>{
 const m=finir();
 assert.ok(vm('S.trust')<40,'confiance après le verdict : '+vm('S.trust'));assert.equal(vm('S.national.role.club'),false);
 assert.equal(m.clubLife.clubMail.mails.filter(x=>x.type==='renvoi_saison').length,1);
 assert.equal(lettres().length,1);
});
test('club redressé à la place demandée par la lettre : gardé',{timeout:900000},()=>{
 // Finir 15e sur 16 avec un objectif de 12e : trois places de retard.
 finir(()=>vm("S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=13;0"));
 assert.equal(vm('S.national.role.club'),true);
 assert.equal(vm("S.clubMail.mails.filter(m=>m.type==='renvoi_saison').length"),0);
});
