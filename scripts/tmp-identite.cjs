'use strict';
// Temporaire : empreinte de chaque section de S, saison par saison, règles d'attributs éteintes. node … graine sortie
const fs=require('node:fs'),{createHash}=require('node:crypto');const {ouvrir,jouerLeMatch}=require('../tests/helpers/carriere-monde.cjs'),{saisonSuivante}=require('../tests/helpers/carriere-reprise.cjs');
const [graine,sortie]=process.argv.slice(2);
const manager={genre:'h',prenom:'Bastien',nom:'Orvalle',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-h15'},passe:'pro',poste:5,diplome:'avance',rugby:'large',caractere:'franc',clubCoeur:20};
const jeu=ouvrir({testVm:true,hebdomadaire:true,rapide:true,projectionMinimale:true,seed:Number(graine),passeManager:true,diplomesManager:true,renvoiManager:true}),vm=t=>jeu.bridge.vm.run(t),h=t=>createHash('sha256').update(t).digest('hex').slice(0,16),out=[];
const J="for(const c of S.clubs)if(c.id!==S.club&&/^jlo/.test(CDWorldCareer.leagueId(S,c.id)||'')&&c.players.some(p=>p.injury)){const f=buildSheet(c);if([...f.lineup,...f.bench].filter(Boolean).length<23)for(const p of c.players)p.injury=0;}";
const releve=n=>{const e=JSON.parse(vm('JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k])])))'));for(const k in e)e[k]=h(e[k]??'');out.push({n,graine:jeu.bridge.vm.seed(),e});};
let model=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:29,detailedLeagues:[],manager}));releve('création');
for(let s=1;s<=2;s++){
 if(s>1){model=saisonSuivante(jeu);releve('ouverture '+s);}
 for(let i=0;i<4&&vm('S.phase')!=='ended';i++){model=jeu.regler(model);model=model.next?jouerLeMatch(jeu,model):jeu.regler(jeu.call('finish_round'));}
 releve('4 journées '+s);
 for(let g=0;g<60&&vm('S.phase')!=='ended';g++)vm(J+'S.live=null;finishRound();delete S.academyReport;save=()=>{};');
 releve('fin '+s);
}
fs.writeFileSync(sortie,JSON.stringify(out));jeu.fermer();
