const fs=require('node:fs'),zlib=require('node:zlib');
const {ouvrir,jouerLeMatch}=require('../tests/helpers/carriere-monde.cjs');
const jeu=ouvrir({testVm:true,partieJoueur:true,seed:4242}),run=s=>jeu.bridge.vm.run(s);
let model=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:0,feuille:'staff',start:'premiers-clubs',varyCurrent:true,detailedLeagues:['elite','accession','nationale']}));
jeu.bridge.vm.reprendre(JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(process.argv[2]))));
model=jeu.regler(jeu.call('snapshot'));
const etat=()=>run("CDWorldCareer.calendarToday(S)+' centre '+S.development.academy.length+' jeunes appelés '+S.clubs[S.club].players.filter(p=>p.espoirLoan).length");
let echecs=0;
for(let i=0;i<30&&echecs<3;i++){model=jeu.regler(model);if(model.meta.calendarCadence?.matchReady&&model.next){model=jouerLeMatch(jeu,model);console.log('ESSAI match',etat());continue;}
const avant=etat();const r=jeu.brut('advance_day',{fromDate:model.meta.calendarToday});
console.log('ESSAI',i+1,avant,'->',etat(),r.ok?'ok':String(r.error).slice(0,400));if(r.ok){model=r.model;}else{echecs++;model=jeu.call('snapshot');}}
const s=jeu.brut('export',{});console.log('EXPORT',s.ok?'ok':String(s.error).slice(0,300));
if(echecs){run('S.development.academy.splice(-2);0');const r=jeu.brut('advance_day',{fromDate:jeu.call('snapshot').meta.calendarToday});console.log('DEUX PLACES LIBEREES',etat(),r.ok?'ok':String(r.error).slice(0,300));}
jeu.fermer();
