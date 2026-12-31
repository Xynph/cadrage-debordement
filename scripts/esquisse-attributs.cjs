'use strict';
// ESQUISSE JETABLE (étape 1, docs/attributs-staff-manager-20261231.md) : calcul proposé des 19 attributs, lu par les images et par la
// mesure ci-dessous ; aucun fichier du jeu ne le charge. Retirée quand le vrai module arrive.
//   node scripts/esquisse-attributs.cjs                 mesure sur le registre du Monde
//   node scripts/esquisse-attributs.cjs table           tableau métiers → importance en Markdown
//   node scripts/esquisse-attributs.cjs calcul <fichier.json>   {staff:[{id, level, age, roleLabel, role, conversion}], manager:{...}}
const completion=require('../native/engine/staff-completion.cjs');
const ATTR=[['attaque','Attaque','terrain'],['defense','Défense','terrain'],['conquete','Conquête','terrain'],['pied','Jeu au pied','terrain'],['technique','Technique','terrain'],['physique','Physique','terrain'],['tactique','Tactique','terrain'],['jeunes','Travail avec les jeunes','terrain'],
 ['determination','Détermination','mental'],['discipline','Discipline','mental'],['adaptation','Adaptation','mental'],['motivation','Motivation','mental'],['gestion','Gestion des hommes','mental'],
 ['niveau','Juger le niveau','oeil'],['potentiel','Juger le potentiel','oeil'],['jugeStaff','Juger le staff','oeil'],['nego','Négociation','oeil'],
 ['soins','Soins','specialite'],['analyse','Analyse','specialite']];
const FONCTIONS=['manager','assistant','forwards','backs','defence','fitnessLead','conditioning','rehab','doctor','physio','analyst','scout','formation','teamManager','equipment'];
const COURT={manager:'Manager',assistant:'Adjoint',forwards:'Avants',backs:'Arrières',defence:'Défense',fitnessLead:'Resp. prépa',conditioning:'Prépa',rehab:'Réathlé.',doctor:'Médecin',physio:'Kiné',analyst:'Analyste',scout:'Recruteur',formation:'Formation',teamManager:'Team manager',equipment:'Intendant'};
//               man ass av  arr def rpp pp  rea med kin ana rec for tm  int
const IMP={
 attaque:       [3,  3,  1,  4,  1,  0,  0,  0,  0,  0,  2,  1,  2,  0,  0],
 defense:       [3,  3,  2,  1,  4,  0,  0,  0,  0,  0,  2,  1,  2,  0,  0],
 conquete:      [3,  2,  4,  0,  1,  0,  0,  0,  0,  0,  1,  1,  1,  0,  0],
 pied:          [1,  1,  0,  3,  0,  0,  0,  0,  0,  0,  1,  0,  1,  0,  0],
 technique:     [2,  2,  3,  3,  2,  0,  0,  1,  0,  0,  0,  1,  3,  0,  0],
 physique:      [1,  1,  2,  1,  2,  4,  4,  3,  1,  2,  0,  0,  1,  0,  0],
 tactique:      [4,  4,  2,  3,  3,  0,  0,  0,  0,  0,  4,  2,  1,  0,  0],
 jeunes:        [2,  2,  1,  1,  1,  1,  2,  1,  0,  0,  0,  2,  4,  0,  0],
 determination: [3,  2,  2,  2,  2,  2,  2,  2,  2,  2,  2,  2,  2,  2,  2],
 discipline:    [3,  3,  2,  1,  3,  3,  3,  3,  2,  2,  2,  1,  2,  3,  4],
 adaptation:    [2,  2,  1,  1,  1,  1,  1,  1,  1,  1,  1,  3,  1,  3,  3],
 motivation:    [4,  3,  3,  2,  3,  2,  2,  2,  1,  1,  0,  0,  2,  1,  1],
 gestion:       [4,  4,  2,  2,  2,  3,  2,  3,  3,  3,  1,  1,  3,  4,  2],
 niveau:        [4,  3,  3,  3,  3,  0,  0,  0,  0,  0,  3,  4,  3,  0,  0],
 potentiel:     [3,  2,  1,  1,  1,  0,  0,  0,  0,  0,  1,  4,  4,  0,  0],
 jugeStaff:     [3,  2,  1,  1,  1,  2,  0,  1,  3,  1,  0,  2,  1,  2,  0],
 nego:          [3,  1,  0,  0,  0,  0,  0,  0,  0,  0,  0,  3,  1,  4,  3],
 soins:         [0,  0,  0,  0,  0,  2,  1,  4,  4,  4,  0,  0,  0,  0,  0],
 analyse:       [0,  2,  1,  1,  2,  3,  3,  2,  2,  1,  4,  2,  1,  1,  0]};
const imp=(f,a)=>IMP[a][FONCTIONS.indexOf(f)];
const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}h^=h>>>13;h=Math.imul(h,1540483477);return (h^h>>>15)>>>0;};
const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
const PENTE=[-5.5,-3.5,-1.5,0,1],TIRAGE=4.5;
// Âge : le jeune bouge et s'adapte, l'ancien connaît les hommes ; la moyenne des attributs du métier, elle, ne bouge pas.
const AGE={physique:-.6,adaptation:-.6,gestion:.5,niveau:.4,potentiel:.4,jugeStaff:.5,determination:-.2};
// Ancien joueur : ce que son poste lui a appris (familles du jeu, 1 pilier … 9 arrière ; 0 : première ligne).
const JOUEUR={0:{conquete:2},1:{conquete:2},2:{conquete:2},3:{conquete:2,defense:1},4:{defense:2,physique:1},5:{tactique:1,pied:2,technique:1},6:{pied:2,tactique:2},7:{defense:1,attaque:2},8:{attaque:2,physique:1},9:{attaque:1,pied:1}};
function fonctionsDe(p){
 const caps=completion.capabilities(p.roleLabel||p.role);if(caps.length)return caps.includes('assistant')&&caps.length>1&&/adjoint|assistant/i.test(p.roleLabel||'')?[caps.find(c=>c!=='assistant'&&caps.length<4)||'assistant']:caps.length>=4?['assistant']:caps.slice(0,1);
 return [{coach:'assistant',assistant:'assistant',fitness:'conditioning',medical:'physio',analyst:'analyst',scout:'scout',formation:'formation'}[p.role]||'equipment'];
}
function attributs(p){
 const f=fonctionsDe(p)[0],N=p.level/5,a=borne(((p.age??45)-45)/10,-1.5,1.5),brut={};
 for(const [k] of ATTR){
  const d=(hash(p.id+'|a|'+k)%10001+hash(p.id+'|b|'+k)%10001)/10000-1;
  brut[k]=PENTE[imp(f,k)]+d*TIRAGE+(AGE[k]||0)*a+(p.conversion?(JOUEUR[p.conversion.family]?.[k]||0):0);
 }
 const cles=ATTR.map(x=>x[0]).filter(k=>imp(f,k)>=3),poids=cles.reduce((n,k)=>n+imp(f,k),0),centre=cles.reduce((n,k)=>n+brut[k]*imp(f,k),0)/poids;
 const v=Object.fromEntries(ATTR.map(([k])=>[k,borne(Math.round(N+brut[k]-centre),1,20)]));
 return {fonction:f,cles:cles.sort((x,y)=>imp(f,y)-imp(f,x)),v,N};
}
// ---------------------------------------------------------------- manager : somme nulle pour chaque choix, sauf le diplôme
const M={
 // Soins et Analyse n'ont aucun effet pour un manager : hors du total, jamais une contrepartie.
 passe:{international:{motivation:3,determination:2,technique:2,attaque:1,jugeStaff:-3,nego:-2,jeunes:-2,potentiel:-1},
  pro:{tactique:2,technique:2,defense:1,attaque:1,conquete:1,nego:-3,jugeStaff:-2,jeunes:-2},
  amateur:{adaptation:3,gestion:2,determination:2,motivation:1,technique:-3,potentiel:-3,physique:-2},
  formateur:{jeunes:4,potentiel:3,technique:1,discipline:1,nego:-3,motivation:-2,conquete:-2,adaptation:-2},
  preparateur:{physique:4,discipline:2,determination:1,soins:3,attaque:-2,pied:-2,nego:-2,niveau:-1},
  analyste:{tactique:3,niveau:2,potentiel:1,analyse:4,motivation:-3,gestion:-2,physique:-1}},
 poste:{1:{conquete:2,attaque:-1,pied:-1},2:{conquete:2,pied:-2},3:{conquete:2,pied:-1,attaque:-1},4:{defense:2,pied:-2},5:{tactique:1,pied:1,conquete:-2},6:{pied:2,tactique:1,conquete:-3},7:{attaque:1,defense:1,conquete:-2},8:{attaque:2,conquete:-2},9:{pied:2,conquete:-2}},
 rugby:{conquete:{conquete:2,attaque:-1,pied:-1},large:{attaque:2,conquete:-1,pied:-1},occupation:{pied:2,attaque:-2},equilibre:{}},
 caractere:{calme:{gestion:2,motivation:-1,determination:-1},passionne:{motivation:2,discipline:-2},methodique:{discipline:2,adaptation:-2},franc:{determination:1,niveau:1,nego:-2}},
 diplome:{initial:0,confirme:7,avance:14,elite:21},plafond:{initial:14,confirme:16,avance:18,elite:20}};
const ORDRE_DIPLOME=['tactique','niveau','gestion','discipline','technique','jugeStaff','nego'];
function manager(e){
 const v=Object.fromEntries(ATTR.map(([k])=>[k,9])),choix={};
 for(const t of [M.passe[e.passe],['international','pro','amateur'].includes(e.passe)?M.poste[e.poste]:null,M.rugby[e.rugby],M.caractere[e.caractere]])for(const [k,n] of Object.entries(t||{})){v[k]+=n;choix[k]=(choix[k]||0)+n;}
 for(let i=0;i<M.diplome[e.diplome];i++)v[ORDRE_DIPLOME[i%7]]++;
 return {v,choix,total:Object.entries(v).reduce((a,[k,b])=>a+(['soins','analyse'].includes(k)?0:b),0),plafond:M.plafond[e.diplome]};
}
module.exports={ATTR,FONCTIONS,IMP,imp,attributs,manager,M,fonctionsDe};
if(require.main!==module)return;
const [mode,arg]=process.argv.slice(2);
if(mode==='table'){
 console.log('| Attribut | '+FONCTIONS.map(f=>COURT[f]).join(' | ')+' |\n| --- |'+FONCTIONS.map(()=>' :-: |').join(''));
 for(const [k,n] of ATTR)console.log('| '+n+' | '+IMP[k].map(x=>x>=3?'**'+x+'**':x).join(' | ')+' |');
}else if(mode==='calcul'){
 const x=JSON.parse(require('node:fs').readFileSync(arg,'utf8'));console.log('ATTRIBUTS '+JSON.stringify({attr:ATTR,staff:(x.staff||[]).map(p=>({id:p.id,...attributs(p),imp:Object.fromEntries(ATTR.map(([k])=>[k,imp(attributs(p).fonction,k)]))})),manager:x.manager?manager(x.manager):null,imp:Object.fromEntries(ATTR.map(([k])=>[k,imp('manager',k)]))}));
}else{
 const staff=require('../native/engine/staff.cjs'),h2=x=>completion.hash(x);
 const reg=staff.forDatabase('rugby-world-2026-11-09-champ-v5').registry;
 const gens=reg.clubs.flatMap(c=>c.members).filter(p=>!p.historical).map(p=>({...p,roleLabel:p.role,role:completion.role(p.role),level:p.level??45+h2(p.id+':level')%31,age:p.age??45}));
 const moy=l=>l.reduce((a,b)=>a+b,0)/l.length,r1=x=>Math.round(x*100)/100;
 const res=gens.map(p=>({p,a:attributs(p)}));
 console.log('Membres :',gens.length,'· clubs :',reg.clubs.length,'· niveau moyen :',r1(moy(gens.map(p=>p.level))));
 for(const f of FONCTIONS.slice(1)){
  const l=res.filter(x=>x.a.fonction===f);if(!l.length)continue;
  const poids=k=>imp(f,k),cles=l[0].a.cles,som=cles.reduce((n,k)=>n+poids(k),0);
  const ecart=l.map(x=>cles.reduce((n,k)=>n+x.a.v[k]*poids(k),0)/som-x.a.N);
  const autres=ATTR.map(a=>a[0]).filter(k=>!cles.includes(k));
  console.log(COURT[f].padEnd(13),String(l.length).padStart(4),'écart métier/niveau moy',String(r1(moy(ecart))).padStart(6),'max',r1(Math.max(...ecart.map(Math.abs))),'· métier',r1(moy(l.flatMap(x=>cles.map(k=>x.a.v[k])))),'· ailleurs',r1(moy(l.flatMap(x=>autres.map(k=>x.a.v[k])))),'·',cles.join(', '));
 }
 const tous=res.flatMap(x=>Object.values(x.a.v));console.log('Valeurs : min',Math.min(...tous),'max',Math.max(...tous),'· part de 18 et plus',r1(100*tous.filter(v=>v>=18).length/tous.length)+' %','· part de 3 et moins',r1(100*tous.filter(v=>v<=3).length/tous.length)+' %');
 // Même métier, même niveau : écart moyen entre deux collègues sur leurs attributs clés.
 let n=0,som=0,id=0;const g={};for(const x of res)(g[x.a.fonction+x.p.level]??=[]).push(x);
 for(const l of Object.values(g))for(let i=1;i<l.length;i++){const d=l[i].a.cles.map(k=>Math.abs(l[i].a.v[k]-l[i-1].a.v[k]));n++;som+=moy(d);if(ATTR.every(([k])=>l[i].a.v[k]===l[i-1].a.v[k]))id++;}
 console.log('Paires même métier et même niveau :',n,'· écart moyen par attribut clé',r1(som/n),'· profils identiques',id);
 const av=res.filter(x=>x.a.fonction==='forwards');for(const l of Object.values(g).filter(l=>l[0].a.fonction==='forwards'&&l.length>1).slice(0,2))for(const x of l.slice(0,2))console.log(' avants niveau',x.p.level,'âge',x.p.age,x.a.cles.map(k=>k+' '+x.a.v[k]).join(', '));
 // Manager : même total pour tous les choix à diplôme égal.
 for(const d of Object.keys(M.diplome)){const t=new Set(),vals=[];for(const passe of Object.keys(M.passe))for(const poste of [1,2,3,4,5,6,7,8,9])for(const rugby of Object.keys(M.rugby))for(const caractere of Object.keys(M.caractere)){const m=manager({passe,poste,rugby,caractere,diplome:d});t.add(m.total);vals.push(...Object.values(m.v));}
  console.log('Manager',d,'total',[...t].join('/'),'· de',Math.min(...vals),'à',Math.max(...vals),'· plafond',M.plafond[d]);}
}
