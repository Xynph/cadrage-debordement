'use strict';
// Records du club (écran Club > Histoire > Records, 07/12/2026) : relevé brut de la carrière, lu dans la VM.
// Contrat de l'écran : docs/records-club-contrat.md (champ `model.recordsClub`, assemblé côté worker par records-club.cjs
// avec les records d'avant carrière, records-historiques.json).
//
// Lecture seule : aucune écriture dans S, aucun tirage (rejeu identique). Sources :
//  - S.memoireClub (memoire-club.cjs) : une ligne par saison passée du club du manager (bilan, points, affluence, plus large
//    victoire, chiffres des joueurs pour le club) ;
//  - saison en cours : même relevé que la mémoire (memoireClub.releve), provisoire.
// Projection : clubLife.recordsClubReleve =
//  {type:"club", club, saison, termine, effectif:[[id, nom]],
//   totaux:[[id, nom, matchs, essais, points|null, premièreSaison, dernièreSaison]],
//   saisons:[{saison, enCours, matchs, victoires, pour, contre, affluenceMoyenne|null, affluenceMax|null,
//             largeVictoire:{pour, contre, adversaire}|null, points:[id, nom, valeur]|null, essais:[id, nom, valeur]|null}]}
//  | {type:"selection", nation, saison} (sélectionneur sans club : le jeu ne garde pas de chiffres de sélection)
//  | null (hors Monde ou sans carrière).
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 // Meilleur joueur d'une saison pour une colonne (essais 3, points 4) ; égalité : premier dans l'ordre de la ligne.
 function meilleur(joueurs,k){
  let m=null;
  for(const j of joueurs)if(Number.isSafeInteger(j[k])&&j[k]>0&&(!m||j[k]>m[2]))m=[j[0],j[1],j[k]];
  return m;
 }
 function saisonDe(l,enCours){
  const a=l.affluence,g=l.largeVictoire;
  return {saison:l.saison,enCours,matchs:l.bilan[0]+l.bilan[1]+l.bilan[2],victoires:l.bilan[0],pour:l.pour,contre:l.contre,
   affluenceMoyenne:a?Math.round(a.total/a.matchs):null,affluenceMax:a?a.max:null,
   largeVictoire:g?{pour:g.pour,contre:g.contre,adversaire:g.adversaire}:null,
   points:meilleur(l.joueurs,4),essais:meilleur(l.joueurs,3)};
 }
 function project(){
  const s=typeof S==='undefined'?null:S;
  if(!s||!monde(s))return null;
  if(s.national?.role?.club===false)return typeof s.national.role.nation==='string'?{type:'selection',nation:s.national.role.nation,saison:s.season}:null;
  if(!Number.isSafeInteger(s.club)||!s.clubs?.[s.club])return null;
  const lignes=obj(s.memoireClub)&&Array.isArray(s.memoireClub.saisons)?s.memoireClub.saisons.filter(l=>l.club===s.club&&l.saison<s.season):[];
  let courant=null;
  try{const d=nativeSystems.domain('memoireClub');courant=d&&typeof d.releve==='function'?d.releve(s):null;}catch(e){courant=null;}
  const toutes=[...lignes.map(l=>[l,false]),...(courant?[[courant,true]]:[])];
  // Totaux par joueur pour le club, saison en cours comprise ; points inconnus d'une seule saison : total inconnu.
  const totaux=new Map();
  for(const [l] of toutes)for(const j of l.joueurs){
   const t=totaux.get(j[0])||[j[0],j[1],0,0,0,l.saison,l.saison];
   if(j[1])t[1]=j[1];
   t[2]+=j[2];t[3]+=j[3];t[4]=t[4]===null||j[4]===null?null:t[4]+j[4];t[6]=l.saison;
   totaux.set(j[0],t);
  }
  const effectif=(s.clubs[s.club].players||[]).filter(p=>p&&p.id!=null).map(p=>[String(p.id),typeof p.name==='string'?p.name:'']);
  for(const [id,nom] of effectif)if(nom&&totaux.has(id))totaux.get(id)[1]=nom;
  return {type:'club',club:s.club,saison:s.season,termine:s.phase==='ended',effectif,totaux:[...totaux.values()],
   saisons:toutes.map(([l,enCours])=>saisonDe(l,enCours))};
 }
 return {project,validate(){return true;},execute(){throw Error('Aucune commande des records du club.');},installHooks(){return true;}};
}
module.exports={files,commands,factory};
