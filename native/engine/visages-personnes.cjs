'use strict';
// Un visage par personne, du choix du club au reste de la carrière (02/01/2027), nouvelles carrières seulement.
//  - Joueurs : l'effectif de départ reçoit ses visages seul, avant le centre de formation et les joueurs de complément, qui
//    dépendent de la graine. L'aperçu du choix du club (club-preview.cjs) fait le même calcul : mêmes visages que la carrière.
//  - Président, directeur sportif, autres sièges du conseil et staff : S.visagesPersonnes garde le visage de chacun, posé une fois.
//    Dans un club, celui qui arrive prend un visage libre ; personne déjà là ne change. Identité, âge et contrat ne bougent pas.
// Sans aléa ni horloge. Actif seulement avec `S.visagesUnis===1`, posé à la création (marque `visagesUnis` du journal) : les
// carrières d'avant gardent leurs visages.
const portraits=require('./portraits.cjs');
const visagesClubs=require('./visages-clubs.cjs'),visagesJeunes=require('./visages-jeunes.cjs');
const VERSION=1,AGES={pres:61,ds:52},COMPLEMENT='depth-';
const actif=s=>!!s&&s.visagesUnis===VERSION;

// ---- Joueurs : effectif de départ --------------------------------------------------------------------------------------
// `joueurs` : l'effectif tel que le catalogue le donne (sans complément) ; écrit `appearanceId` sur chacun. Même résultat quel
// que soit l'ordre de la liste. Les adultes laissent autant que possible les portraits jeunes au centre.
function effectif(joueurs,looks,{jeunes=true}={}){
 const players=joueurs.slice().sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0);
 const s={visagesClub:visagesClubs.VERSION,visagesJeunes:jeunes?visagesJeunes.VERSION:0,club:0,clubs:[{id:0,players}]};
 return visagesJeunes.assurer(s,looks)+visagesClubs.assurer(s,looks,jeunes);
}
function depart(s,looks){
 if(!actif(s))return 0;
 let n=0;
 for(const c of s.clubs||[])n+=effectif((c.players||[]).filter(p=>!String(p.id).startsWith(COMPLEMENT)),looks,{jeunes:visagesJeunes.actif(s)});
 return n;
}

// ---- Dirigeants et staff -----------------------------------------------------------------------------------------------
// Image dessinée (planche et case), la même clé que l'interface (regen_portrait.gd).
function cle(p){const d=portraits.describe(p);return d.bankVersion===2?(d.origin==='staff'&&d.cell%10>=4?'B':d.origin==='staff'?'A':'P')+(d.origin==='staff'?d.assetCell:d.cell):(d.origin==='staff'?'A':'P')+d.cell;}
// Visages d'une personne, du sien au plus éloigné : 0 = celui de son identifiant, puis la grande banque à sa tranche d'âge, puis les
// tranches voisines. `champs` : identifiant, banque et âge d'apparence à poser.
const ESSAIS=280,PROCHES=121,ECARTS=[0,-10,10,-20,20,-30,30];
function champs(p,k){
 if(!k)return {};
 const n=k-1,age=Number.isInteger(p.appearanceAge)?p.appearanceAge:Number.isInteger(p.age)?p.age:50;
 return {appearanceBankVersion:2,...(n?{appearanceId:(p.appearanceId||p.sourcePlayerId||p.id)+':v'+n}:{}),appearanceAge:age+ECARTS[Math.floor(n/40)]};
}
const vu=(p,k)=>({...p,...champs(p,k)});
const dirigeant=(id,role)=>({id,age:AGES[role],portraitRole:'staff'});
// Siège du conseil (trésorier, communication, formation) : même base que board_discussion.gd.
const siege=p=>({id:'board:'+p.id,age:p.age,appearanceAge:p.age,portraitRole:'staff',appearanceBankVersion:2});
const membre=p=>({id:p.id,role:'staff',appearanceId:p.appearanceId,appearanceAge:p.appearanceAge,age:p.age,
 ...(p.sourcePlayerId?{sourcePlayerId:p.sourcePlayerId}:{}),...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion})});
function direction(s,clubId){
 const d=s.clubDirections?.clubs?.[clubId];
 return [dirigeant(d?.president?.id||'pres-'+clubId,'pres'),dirigeant(d?.director?.id||'ds-'+clubId,'ds')];
}
// S.visagesPersonnes : pages d'un même registre { id: rang du visage }, rangées par empreinte (une sauvegarde borne la taille d'un objet).
const PAGES=16,page=id=>portraits.hash(id)%PAGES;
const registre=s=>new Map((s.visagesPersonnes||[]).flatMap(p=>Object.entries(p)));
// Partis pour de bon (ni en poste, ni libres, ni dans l'historique gardé) : oubliés. Les dirigeants, rares, restent.
function oublier(s,gens){
 const vivants=new Set([...gens,...(s.staffCareer?.history||[])].map(p=>p.id));
 for(const p of s.visagesPersonnes)for(const id of Object.keys(p))if(!vivants.has(id)&&!/^(pres-|ds-|board:)/.test(id))delete p[id];
}
// `conseil` : les cinq sièges du club joué (club-directions.cjs boardPeople). Renvoie le nombre de visages posés.
function assurer(s,conseil=()=>[]){
 if(!actif(s))return 0;
 s.visagesPersonnes??=Array.from({length:PAGES},()=>({}));
 const table=registre(s),poser=(id,k)=>{table.set(id,k);s.visagesPersonnes[page(id)][id]=k;},gens=(s.staffCareer?.people||[]).flat().filter(Boolean),equipes=new Map();
 for(const p of gens){const c=p.clubId??null;if(!equipes.has(c))equipes.set(c,[]);equipes.get(c).push(p);}
 const nouveau=p=>!table.has(p.id);
 let poses=0,nous=null;
 // `interdits` : d'abord refusés, puis tolérés s'il ne reste rien à l'âge de la personne.
 const groupe=(liste,interdits)=>{
  const pris=new Set(liste.filter(p=>!nouveau(p)).map(p=>cle(vu(p,table.get(p.id)))));
  // Un ancien joueur garde son visage de joueur.
  for(const p of liste.filter(nouveau).sort((a,b)=>(b.sourcePlayerId?1:0)-(a.sourcePlayerId?1:0))){
   let choix=p.sourcePlayerId?0:-1;
   for(let k=0;choix<0&&interdits&&k<PROCHES;k++){const c=cle(vu(p,k));if(!pris.has(c)&&!interdits.has(c))choix=k;}
   for(let k=0;choix<0&&k<=ESSAIS;k++)if(!pris.has(cle(vu(p,k))))choix=k;
   poser(p.id,Math.max(0,choix));pris.add(cle(vu(p,table.get(p.id))));poses++;
  }
  return pris;
 };
 const autres=()=>nous??=new Set([...direction(s,s.club),...sieges,...(equipes.get(s.club)||[]).map(membre)].map(p=>cle(vu(p,table.get(p.id)))));
 const sieges=s.clubs?.[s.club]?conseil().filter(p=>p.key!=='pres'&&p.key!=='ds').map(siege):[];
 if(s.clubs?.[s.club])groupe([...direction(s,s.club),...sieges,...(equipes.get(s.club)||[]).map(membre)],null);
 for(const c of s.clubs||[]){
  if(c.id===s.club)continue;
  const liste=[...direction(s,c.id),...(equipes.get(c.id)||[]).map(membre)];
  if(liste.some(nouveau))groupe(liste,autres());
 }
 // Libres : chacun évite les visages du club joué, pour garder le sien s'il y signe.
 for(const p of (equipes.get(null)||[]).map(membre))if(nouveau(p))groupe([p],autres());
 if(poses)oublier(s,gens);
 return poses;
}

// ---- Lecture ------------------------------------------------------------------------------------------------------------
// Pose sur les lignes du modèle le visage gardé de chaque membre du staff. Calculé sur la carrière, jamais sur la ligne (qui peut
// déjà le porter) ; parti du jeu (historique) : sur ce que la ligne a gardé de lui.
function projeter(s,listes){
 const table=registre(s),connus=new Map();
 for(const p of (s.staffCareer?.people||[]).flat())if(p&&table.get(p.id))connus.set(p.id,champs(p,table.get(p.id)));
 for(const liste of listes)for(const p of liste||[]){
  if(!p||!table.get(p.id))continue;
  if(!connus.has(p.id))connus.set(p.id,champs(p,table.get(p.id)));
  Object.assign(p,connus.get(p.id));
 }
}
// Dirigeants : id → apparence, pour le club joué (`cle` : pres, ds, tres…) et pour les autres clubs quand elle n'est pas celle de
// leur identifiant. Une carrière d'avant rend le visage qu'elle montrait déjà.
function dirigeants(s,conseil=()=>[]){
 const table=actif(s)?registre(s):new Map(),out={};
 const poser=(p,cle)=>{out[p.id]={...vu(p,table.get(p.id)||0),...(cle?{cle}:{})};};
 for(const c of s.clubs||[])direction(s,c.id).forEach((p,i)=>{if(c.id===s.club||table.get(p.id))poser(p,c.id===s.club?['pres','ds'][i]:null);});
 if(actif(s)&&s.clubs?.[s.club])for(const p of conseil())if(p.key!=='pres'&&p.key!=='ds')poser(siege(p),p.key);
 return out;
}
module.exports={VERSION,registre,AGES,actif,effectif,depart,assurer,projeter,dirigeants,dirigeant,siege,membre,direction,champs,vu,cle};
