'use strict';
// Qualités cachées (décision de Léo, 01/01/2027 ; player-knowledge.cjs, marque de création qualitesCachees) : un joueur jamais observé ne
// montre aucune qualité, nulle part, jusqu'à l'observation. Affichage seul : même carrière au bit près. Carrière d'avant : rien ne change.
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const M=require('./helpers/carriere-monde.cjs');
const QUALITES=['attributes','attributesV2','attributesV2Range','skills','nativeAttributesV1','releve','fleches','positionRatings','positionNotes','roleRatings','_familyNotes','niveauCalcule'];
const ouvrir=(regle,extra={})=>M.ouvrir({hebdomadaire:true,testVm:true,qualitesCachees:regle,...extra});
const etat=jeu=>jeu.bridge.vm.run("JSON.stringify({...S,qualitesCachees:undefined})");
const vide=v=>v===null||v===undefined||typeof v==='object'&&!Object.keys(v).length;
// Tous les objets d'un modèle, avec la connaissance du joueur qui les porte.
function parcourir(valeur,voir,savoir=null,chemin=''){
 if(Array.isArray(valeur))return valeur.forEach((v,i)=>parcourir(v,voir,savoir,chemin+'['+i+']'));
 if(!valeur||typeof valeur!=='object')return;
 const k=valeur.knowledge&&typeof valeur.knowledge==='object'?valeur.knowledge:savoir;voir(valeur,k,chemin);
 for(const [cle,v] of Object.entries(valeur))if(cle!=='knowledge')parcourir(v,voir,k,chemin+'.'+cle);
}
function fuites(model){
 const trouvees=[];let caches=0;
 parcourir(model,(o,k,chemin)=>{if(!k||k.owned!==false||k.stage!=='unobserved')return;
  if(o.knowledge){caches++;if(k.exact||k.qualitesLargeur)trouvees.push(chemin+'.knowledge');}
  for(const q of QUALITES)if(!vide(o[q]))trouvees.push(chemin+'.'+q);});
 return {trouvees,caches};
}
const sansQualites=model=>JSON.stringify(model,(k,v)=>k==='knowledge'||k==='dataDir'||QUALITES.includes(k)?undefined:v);
// Chemins où deux modèles diffèrent (dix au plus, pour le message d'échec).
function ecarts(a,b,chemin='',vus=[]){
 if(a===b||vus.length>=10)return vus;
 if(!a||!b||typeof a!=='object'||typeof b!=='object'){vus.push(chemin+' : '+String(JSON.stringify(a)).slice(0,90)+' / '+String(JSON.stringify(b)).slice(0,90));return vus;}
 for(const k of new Set([...Object.keys(a),...Object.keys(b)]))ecarts(a[k],b[k],chemin+'.'+k,vus);
 return vus;
}
const ailleurs=(jeu,n=1)=>JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{const l=Object.values(S.worldMode.leagues).filter(x=>!x.members.includes(S.club));return l.map(x=>x.members[0]).slice(0,${n})})())`));

test('carrière d’avant intacte, carrière nouvelle identique et sans fuite, observation révélatrice',{timeout:900000},()=>{
 const avant=ouvrir(false),neuf=ouvrir(true);
 try{
  let a=M.creer(avant),b=M.creer(neuf);
  assert.equal(avant.bridge.vm.run('S.qualitesCachees===undefined'),true,'sans la règle : aucun état');
  assert.deepEqual(JSON.parse(neuf.bridge.vm.run('JSON.stringify(S.qualitesCachees)')),{version:1});
  const memes=quand=>assert.equal(etat(avant)===etat(neuf),true,'même carrière au bit près : '+quand);
  memes('création');
  const clubs=ailleurs(neuf,2);
  const lectures=[['snapshot',{}],...clubs.map(club=>['club_sheet',{club}]),['base_joueurs',{}],['prets_entrants_sheet',{}]];
  const comparer=quand=>{for(const [commande,charge] of lectures){
   const x=avant.call(commande,charge),y=neuf.call(commande,charge);
   // Rien d'autre que les qualités ne change à l'écran : ni liste, ni ordre, ni prix, ni texte.
   assert.deepEqual(ecarts(JSON.parse(sansQualites(x)),JSON.parse(sansQualites(y))),[],quand+' · '+commande+' : seules les qualités changent');
   const f=fuites(y);assert.ok(f.caches>20,commande+' : des joueurs jamais observés');assert.deepEqual(f.trouvees.slice(0,5),[],quand+' · '+commande+' : aucune fuite');
   assert.ok(!JSON.stringify(x).includes('qualitesCachees'),'carrière d’avant : aucune marque à l’écran');
   if(commande==='club_sheet')for(const p of x.clubSheet.squad){assert.equal(p.knowledge.exact,true);assert.equal(Object.keys(p.attributesV2).length,36,'carrière d’avant : qualités visibles');}
   if(commande==='club_sheet')for(const p of y.clubSheet.squad)assert.equal(p.knowledge.qualitesCachees,true,'« ? » à l’écran');
   assert.ok(y.squad.every(p=>p.knowledge.owned&&Object.keys(p.attributesV2).length===36),'nos joueurs : comme avant');}};
  comparer('création');
  // Semaines jouées : match compris, mêmes tirages, mêmes transferts.
  for(const jeu of [avant,neuf])M.jouer(jeu,jeu.regler(jeu.call('snapshot')),1);
  memes('premier match joué');comparer('après un match');
  // Une qualité changée chez deux joueurs jamais observés (niveau inchangé) ne se voit nulle part ; témoin : la carrière d'avant la montre.
  const cible=neuf.call('club_sheet',{club:clubs[0]}).clubSheet.squad.find(p=>p.knowledge.stage==='unobserved').id,libre=neuf.call('snapshot').market.find(p=>p.knowledge.stage==='unobserved').id;
  const lire=jeu=>lectures.map(([c,p])=>JSON.stringify(jeu.call(c,p)));
  const troubler=jeu=>jeu.bridge.vm.run(`(()=>{let n=0;const vus=new Set();for(const p of [...S.clubs[${clubs[0]}].players,...S.market,...S.economy.freeAgents])if([${JSON.stringify(cible)},${JSON.stringify(libre)}].includes(p.id)&&!vus.has(p)){vus.add(p);
    if(p.attributesV2){p.attributesV2={...p.attributesV2,tackling:p.attributesV2.tackling>60?p.attributesV2.tackling-17:p.attributesV2.tackling+17};n++;}
    else if(p.nativeAttributesV1){const t=Number(p.nativeAttributesV1.slice(6,8));p.nativeAttributesV1=p.nativeAttributesV1.slice(0,6)+(t>60?t-17:t+17)+p.nativeAttributesV1.slice(8);n++;}}return n})()`);
  for(const [jeu,cachee] of [[avant,false],[neuf,true]]){const x=lire(jeu);assert.ok(troubler(jeu)>=2);const y=lire(jeu);
   if(cachee)assert.deepEqual(lectures.filter((_,i)=>x[i]!==y[i]).map(l=>l[0]),[],'qualité changée : invisible partout');
   else assert.ok(x[1]!==y[1],'témoin : la carrière d’avant montre la qualité changée');}
  // Observé (rapport de mission) : tout ce que le jeu montre déjà à ce stade.
  for(const jeu of [avant,neuf])jeu.bridge.vm.run(`S.manager.reports.unshift({playerId:${JSON.stringify(cible)},mission:'mission-test',note:60,potential:70,season:S.season,week:S.round})`);
  const vu=[avant,neuf].map(jeu=>jeu.call('club_sheet',{club:clubs[0]}).clubSheet.squad.find(p=>p.id===cible));
  assert.equal(vu[1].knowledge.stage,'observed');assert.equal(vu[1].knowledge.exact,true);assert.equal(Object.keys(vu[1].attributesV2).length,36);assert.deepEqual(vu[1],vu[0],'observé : comme avant');
 }finally{avant.fermer();neuf.fermer();}
});

test('option « En fourchette » : même comportement, seul le « ? » est annoncé',{timeout:400000},()=>{
 const jeu=ouvrir(true);
 try{
  const m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:102,qualites:'fourchette'})),f=jeu.call('club_sheet',{club:ailleurs(jeu)[0]});
  assert.deepEqual(fuites(m).trouvees.slice(0,5),[]);assert.deepEqual(fuites(f).trouvees.slice(0,5),[]);
  assert.ok(m.squad.every(p=>p.knowledge.qualitesLargeur===9&&p.attributesV2Range),'nos joueurs en fourchette, comme avant');
 }finally{jeu.fermer();}
});

test('sauvegarde : la règle suit la carrière, jamais ajoutée à une carrière d’avant',{timeout:800000},()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-qualites-')),copie=dir+'-copie',journal={deferredCommits:true,journal:true,savePolicy:'mois'};let jeu;
 try{
  const tout=()=>jeu.bridge.vm.run('JSON.stringify({...S,calendarMail:null})');
  jeu=ouvrir(true,{dataDir:dir,...journal});M.creer(jeu);jeu.call('save');jeu.regler(jeu.call('train',{mode:'normal'}));const fin=tout();
  assert.ok(fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8').includes('"train"'),'action au journal');
  fs.cpSync(dir,copie,{recursive:true});fs.rmSync(path.join(copie,'PrototypeGodot','profil.lock'),{force:true});
  // Rouverte par un moteur dont l'option est éteinte : la règle est portée par la carrière, même suite après rejeu.
  jeu.bridge.close();jeu=ouvrir(false,{dataDir:copie,...journal});assert.equal(tout()===fin,true,'même carrière après rejeu');
  assert.equal(jeu.bridge.vm.run('JSON.stringify(S.qualitesCachees)'),'{"version":1}');assert.deepEqual(fuites(jeu.call('snapshot')).trouvees.slice(0,5),[]);
  jeu.bridge.close();fs.rmSync(copie,{recursive:true,force:true});fs.mkdirSync(copie);
  jeu=ouvrir(false,{dataDir:copie,...journal});M.creer(jeu);jeu.call('save');jeu.bridge.close();
  jeu=ouvrir(true,{dataDir:copie,...journal});assert.equal(jeu.bridge.vm.run('S.qualitesCachees===undefined'),true,'carrière d’avant : jamais ajoutée');
 }finally{try{jeu?.bridge.close();}catch(e){}for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
