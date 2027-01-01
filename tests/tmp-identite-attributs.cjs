'use strict';
// TEMPORAIRE : même carrière que main au bit près, taille et durée des réponses.
const {execFileSync}=require('node:child_process'),path=require('node:path'),fs=require('node:fs'),crypto=require('node:crypto');
if(process.argv[2]){
 const M=require(path.join(process.argv[2],'tests/helpers/carriere-monde.cjs')),flou=process.argv[3]==='fourchette',out=[];
 const jeu=M.ouvrir({hebdomadaire:true,testVm:true,partieJoueur:true});
 const h=()=>crypto.createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex').slice(0,16);
 const mesure=q=>{const t=[];let n=0;for(let i=0;i<5;i++){const a=process.hrtime.bigint();n=JSON.stringify(jeu.call('snapshot')).length;t.push(Number(process.hrtime.bigint()-a)/1e6);}t.sort((a,b)=>a-b);console.log('MESURE',q,'octets',n,'ms',t[2].toFixed(0));};
 let m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:102,...(flou?{qualites:'fourchette'}:{})}));out.push(h());mesure('creation');
 for(let i=0;i<4;i++){m=M.jouer(jeu,jeu.regler(jeu.call('snapshot')),1)||m;out.push(h());}
 mesure('4 matchs');console.log('EMPREINTE',out.join(' '));jeu.fermer();process.exit(0);
}
const ici=path.resolve(__dirname,'..'),base='/tmp/base-main';
execFileSync('git',['fetch','--depth=1','https://github.com/Xynph/cadrage-debordement.git','45247d924f'.length?process.env.BASE_SHA||'main':'main'],{cwd:ici,stdio:'inherit'});
if(!fs.existsSync(base))execFileSync('git',['worktree','add','--detach',base,'FETCH_HEAD'],{cwd:ici,stdio:'inherit'});
let ko=0;for(const mode of ['precises','fourchette']){const r=[base,ici].map(d=>execFileSync(process.execPath,[__filename,d,mode],{encoding:'utf8',maxBuffer:1<<28}));
 const e=r.map(x=>x.match(/EMPREINTE (.*)/)[1]);console.log(mode,e[0]===e[1]?'IDENTIQUE':'DIFFERENT',e[1]);r.forEach((x,i)=>console.log(['main','branche'][i],mode,x.match(/MESURE.*/g).join(' | ')));if(e[0]!==e[1])ko=1;}
process.exit(ko);
