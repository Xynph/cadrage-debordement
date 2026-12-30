'use strict';
// Succès de carrière (19/12/2026) : liste de faits visibles de la carrière du manager, regroupés en 5 groupes
// (parcours, jeunes, matchs, club, recrutement). Exécuté dans la VM du jeu, injecté comme nativeSeasonRecap (worker.cjs),
// appelé par la commande de lecture `succes_carriere` (model.succes).
//
// Règles de Léo : aucun succès caché (la liste et les seuils sont toujours visibles), ni compteur de temps de jeu ou de
// connexion, ni série quotidienne, ni urgence, ni réseau. Chaque succès se déclenche sur un fait de la carrière.
// Fonction PURE en lecture seule : rien n'est écrit dans S, aucun tirage, aucun appel extérieur. « Une seule fois » :
// l'état est DÉRIVÉ des faits déjà persistés (rien n'est mémorisé à part), donc stable et sans effet sur une carrière
// existante. Un succès reste acquis tant que ses faits sont gardés (archives du Monde : 15 saisons détaillées puis relevé
// compact ; mémoire du club : 200 saisons ; objectifs de la direction : 15 dernières saisons).
//
// Sources dans S (aucune n'est créée ici) :
//  - S.worldMode.yearbook et .annualResults : champions, finalistes, classements, montées ; saison jouée par le club
//    de la mémoire du club (S.memoireClub), à défaut S.club ;
//  - S.memoireClub (memoire-club.cjs) : bilan, points, plus large victoire, affluence, capitaine, joueurs de chaque saison ;
//  - S.history : rencontres de la saison en cours (monotones : seulement des cumuls) ;
//  - S.memoireJoueurs (memoire-joueurs.cjs) : arrivées et départs (formation, transfert, libre, vente), débuts des jeunes,
//    totaux des joueurs formés au club ;
//  - S.nativeBoardReports (club-strategy.cjs) : objectifs de la direction tenus.
// Non persistés donc absents : séries de victoires, sélections nationales, trésorerie passée.
module.exports=function nativeSuccesCarriereFactory(){
 // ---------------------------------------------------------------------------------------------------------------
 // Table de données : un succès = un fait mesuré (`mesure`) et un seuil. `unite` : [singulier, pluriel] du fait chiffré.
 // ---------------------------------------------------------------------------------------------------------------
 const GROUPES=[
  {id:'parcours',titre:'Parcours'},
  {id:'jeunes',titre:'Jeunes'},
  {id:'matchs',titre:'Matchs'},
  {id:'club',titre:'Club'},
  {id:'recrutement',titre:'Recrutement'}
 ];
 const REGLES={
  europe:['champions','challenge'],       // coupes d'Europe (compétitions de l'archive qui ne sont pas des championnats)
  divisionDeux:['accession','jlo-d2','champ','nationale'],    // deuxièmes divisions : un titre y compte, pas un podium de première division
  minMatchsSaison:10                      // saison « sans défaite » ou « à trois quarts » : au moins dix matchs
 };
 const SUCCES=[
  // Parcours
  {id:'premier_titre',groupe:'parcours',titre:'Premier titre',mesure:'titres',seuil:1,unite:['titre','titres']},
  {id:'trois_titres',groupe:'parcours',titre:'Trois titres',mesure:'titres',seuil:3,unite:['titre','titres']},
  {id:'titres_consecutifs',groupe:'parcours',titre:'Champion deux saisons de suite',mesure:'consecutifs',seuil:2,unite:['titre de championnat d’affilée','titres de championnat d’affilée']},
  {id:'coupe_europe',groupe:'parcours',titre:'Sacré en Europe',mesure:'titresEurope',seuil:1,unite:['titre européen','titres européens']},
  {id:'finale_europe',groupe:'parcours',titre:'Finale européenne',mesure:'finalesEurope',seuil:1,unite:['finale européenne','finales européennes']},
  {id:'double',groupe:'parcours',titre:'Doublé',mesure:'doubles',seuil:1,unite:['doublé','doublés']},
  {id:'montee',groupe:'parcours',titre:'Montée',mesure:'montees',seuil:1,unite:['montée','montées']},
  {id:'dix_saisons',groupe:'parcours',titre:'Dix saisons sur le banc',mesure:'saisons',seuil:10,unite:['saison','saisons']},
  {id:'deux_pays',groupe:'parcours',titre:'Deux pays',mesure:'pays',seuil:2,unite:['pays','pays']},
  {id:'podium',groupe:'parcours',titre:'Sur le podium',mesure:'podiums',seuil:1,unite:['podium','podiums']},
  // Jeunes
  {id:'premier_forme',groupe:'jeunes',titre:'Premier joueur formé',mesure:'formes',seuil:1,unite:['joueur formé','joueurs formés']},
  {id:'cinq_formes',groupe:'jeunes',titre:'Cinq joueurs formés',mesure:'formes',seuil:5,unite:['joueur formé','joueurs formés']},
  {id:'dix_formes',groupe:'jeunes',titre:'Dix joueurs formés',mesure:'formes',seuil:10,unite:['joueur formé','joueurs formés']},
  {id:'premiere_convocation',groupe:'jeunes',titre:'Première convocation d’un jeune',mesure:'debuts1',seuil:1,unite:['jeune convoqué','jeunes convoqués']},
  {id:'premiere_titularisation',groupe:'jeunes',titre:'Un jeune titulaire',mesure:'debuts2',seuil:1,unite:['jeune titularisé','jeunes titularisés']},
  {id:'trois_jeunes_titulaires',groupe:'jeunes',titre:'Trois jeunes titulaires',mesure:'debuts2',seuil:3,unite:['jeune titularisé','jeunes titularisés']},
  {id:'premier_essai_jeune',groupe:'jeunes',titre:'Premier essai d’un jeune',mesure:'debuts3',seuil:1,unite:['jeune ayant marqué','jeunes ayant marqué']},
  {id:'jeune_trente_matchs',groupe:'jeunes',titre:'Trente matchs pour un jeune du club',mesure:'matchsFormes',seuil:30,unite:['match pour un joueur formé','matchs pour un joueur formé']},
  {id:'jeunes_dix_essais',groupe:'jeunes',titre:'Dix essais de jeunes du club',mesure:'essaisFormes',seuil:10,unite:['essai de joueurs formés','essais de joueurs formés']},
  // Matchs
  {id:'premiere_victoire',groupe:'matchs',titre:'Première victoire',mesure:'victoires',seuil:1,unite:['victoire','victoires']},
  {id:'dix_victoires',groupe:'matchs',titre:'Dix victoires',mesure:'victoires',seuil:10,unite:['victoire','victoires']},
  {id:'cinquante_victoires',groupe:'matchs',titre:'Cinquante victoires',mesure:'victoires',seuil:50,unite:['victoire','victoires']},
  {id:'cent_victoires',groupe:'matchs',titre:'Cent victoires',mesure:'victoires',seuil:100,unite:['victoire','victoires']},
  {id:'saison_sans_defaite',groupe:'matchs',titre:'Saison sans défaite',mesure:'sansDefaite',seuil:1,unite:['saison sans défaite','saisons sans défaite']},
  {id:'grande_saison',groupe:'matchs',titre:'Trois victoires sur quatre',mesure:'grandeSaison',seuil:1,unite:['saison à 75 % de victoires','saisons à 75 % de victoires']},
  {id:'large_victoire',groupe:'matchs',titre:'Large victoire',mesure:'marge',seuil:30,unite:['point d’écart au mieux','points d’écart au mieux']},
  {id:'festival',groupe:'matchs',titre:'Festival offensif',mesure:'pointsMatch',seuil:50,unite:['point dans une grande victoire','points dans une grande victoire']},
  {id:'mille_points',groupe:'matchs',titre:'Mille points marqués',mesure:'pointsTotal',seuil:1000,unite:['point marqué','points marqués']},
  {id:'cent_essais',groupe:'matchs',titre:'Cent essais',mesure:'essaisTotal',seuil:100,unite:['essai','essais']},
  // Club
  {id:'fidele_cinquante',groupe:'club',titre:'Cinquante matchs pour un joueur',mesure:'matchsJoueur',seuil:50,unite:['match pour un même joueur','matchs pour un même joueur']},
  {id:'fidele_quatre_saisons',groupe:'club',titre:'Quatre saisons au club',mesure:'saisonsJoueur',seuil:4,unite:['saison pour un même joueur','saisons pour un même joueur']},
  {id:'capitaine_stable',groupe:'club',titre:'Un capitaine, trois saisons',mesure:'capitaineStable',seuil:3,unite:['saison avec le même capitaine','saisons avec le même capitaine']},
  {id:'objectifs_tenus',groupe:'club',titre:'Objectifs de la direction tenus',mesure:'objectifs',seuil:1,unite:['saison aux objectifs tenus','saisons aux objectifs tenus']},
  {id:'objectifs_trois',groupe:'club',titre:'Trois saisons d’objectifs tenus',mesure:'objectifs',seuil:3,unite:['saison aux objectifs tenus','saisons aux objectifs tenus']},
  {id:'stade_garni',groupe:'club',titre:'Stade garni',mesure:'affluence',seuil:10000,unite:['spectateur au mieux','spectateurs au mieux']},
  {id:'realisateur',groupe:'club',titre:'Cent points pour un joueur',mesure:'pointsJoueur',seuil:100,unite:['point pour un même joueur','points pour un même joueur']},
  // Recrutement
  {id:'premiere_recrue',groupe:'recrutement',titre:'Première recrue',mesure:'recrues',seuil:1,unite:['recrue','recrues']},
  {id:'cinq_recrues',groupe:'recrutement',titre:'Cinq recrues',mesure:'recrues',seuil:5,unite:['recrue','recrues']},
  {id:'signature_libre',groupe:'recrutement',titre:'Signature libre',mesure:'libres',seuil:1,unite:['signature libre','signatures libres']},
  {id:'premiere_vente',groupe:'recrutement',titre:'Première vente',mesure:'ventes',seuil:1,unite:['vente','ventes']},
  {id:'gros_transfert',groupe:'recrutement',titre:'Gros transfert',mesure:'grosTransfert',seuil:300000,unite:['€ d’indemnité au plus haut','€ d’indemnité au plus haut'],montant:true},
  {id:'belle_vente',groupe:'recrutement',titre:'Belle vente',mesure:'belleVente',seuil:300000,unite:['€ de vente au plus haut','€ de vente au plus haut'],montant:true},
  {id:'plus_value',groupe:'recrutement',titre:'Plus-value',mesure:'plusValues',seuil:1,unite:['plus-value','plus-values']},
  {id:'vente_formation',groupe:'recrutement',titre:'Un jeune du club vendu',mesure:'ventesFormes',seuil:1,unite:['joueur formé vendu','joueurs formés vendus']}
 ];

 // ---------------------------------------------------------------------------------------------------------------
 const arr=x=>Array.isArray(x)?x:[];
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const ent=x=>Number.isFinite(x)?x:0;
 const mem=(a,b)=>a!=null&&b!=null&&Number(a)===Number(b);
 // Cumul de valeurs par saison : n = total, saison = première saison où le total atteint le seuil.
 function cumul(paires,seuil){
  const t=paires.filter(p=>p[1]>0).sort((a,b)=>a[0]-b[0]);
  let n=0,saison=null;
  for(const [s,v] of t){n+=v;if(saison===null&&n>=seuil)saison=s;}
  return {n,saison};
 }
 // Maximum : n = plus grande valeur, saison = première saison où une valeur atteint le seuil.
 function maxi(paires,seuil){
  let n=0,saison=null;
  for(const [s,v] of [...paires].sort((a,b)=>a[0]-b[0])){
   if(v>n)n=v;
   if(v>=seuil&&(saison===null||s<saison))saison=s;
  }
  return {n,saison};
 }
 const compte=(saisons,seuil)=>cumul(saisons.map(s=>[s,1]),seuil);
 const parCle=(paires)=>{const m=new Map();for(const [k,s,v] of paires){const l=m.get(k)||[];l.push([s,v]);m.set(k,l);}return m;};
 // Meilleur cumul d'une même clé (joueur) : n = plus grand total, saison = première saison où l'un d'eux atteint le seuil.
 function cumulParCle(triplets,seuil){
  let n=0,saison=null;
  for(const lignes of parCle(triplets).values()){const r=cumul(lignes,seuil);if(r.n>n)n=r.n;if(r.saison!==null&&(saison===null||r.saison<saison))saison=r.saison;}
  return {n,saison};
 }

 // Saisons du club lues dans S : lignes de la mémoire du club + saison en cours (rencontres de S.history).
 function lignesClub(s){
  const out=[];
  const m=s.memoireClub;
  for(const l of obj(m)?arr(m.saisons):[]){
   if(!obj(l)||!Number.isSafeInteger(l.saison)||!Array.isArray(l.bilan))continue;
   const g=obj(l.largeVictoire)?l.largeVictoire:null,a=obj(l.affluence)?l.affluence:null;
   out.push({saison:l.saison,club:l.club,ferme:true,v:ent(l.bilan[0]),n:ent(l.bilan[1]),d:ent(l.bilan[2]),pour:ent(l.pour),contre:ent(l.contre),
    gagne:g?{pour:ent(g.pour),contre:ent(g.contre)}:null,affluenceMax:a?ent(a.max):0,capitaine:obj(l.capitaine)&&l.capitaine.id!=null?String(l.capitaine.id):null,
    joueurs:arr(l.joueurs).filter(j=>Array.isArray(j)&&j[0]!=null).map(j=>({id:String(j[0]),matchs:ent(j[2]),essais:ent(j[3]),points:Number.isFinite(j[4])?j[4]:null}))});
  }
  const saison=s.season;
  if(Number.isSafeInteger(saison)&&Number.isSafeInteger(s.club)&&!out.some(l=>l.saison===saison)&&s.national?.role?.club!==false){
   let v=0,n=0,d=0,pour=0,contre=0,gagne=null,max=0,total=0;
   for(const r of arr(s.history)){
    if(!obj(r)||(r.season!==undefined&&r.season!==saison))continue;
    const i=Array.isArray(r.pair)?r.pair.indexOf(s.club):-1;
    if(i<0||!Array.isArray(r.score))continue;
    const a=ent(Number(r.score[i])),b=ent(Number(r.score[1-i]));
    pour+=a;contre+=b;total++;
    if(a>b){v++;if(!gagne||a-b>gagne.pour-gagne.contre)gagne={pour:a,contre:b};}else if(a===b)n++;else d++;
    if(i===0&&r.neutral!==true&&Number.isFinite(r.affluence))max=Math.max(max,r.affluence);
   }
   if(total)out.push({saison,club:s.club,ferme:s.phase==='ended',v,n,d,pour,contre,gagne,affluenceMax:max,capitaine:null,joueurs:[]});
  }
  return out.sort((a,b)=>a.saison-b.saison||ent(a.club)-ent(b.club));
 }

 // Saisons archivées du Monde (détaillées puis relevé compact), club du manager de chaque saison.
 function archives(s){
  const w=obj(s.worldMode)?s.worldMode:{};
  const brut=[...arr(w.annualResults),...arr(w.yearbook)].filter(y=>obj(y)&&Number.isSafeInteger(y.season));
  const vus=new Set(),out=[];
  for(const y of brut){if(vus.has(y.season))continue;vus.add(y.season);out.push(y);}
  return out.sort((a,b)=>a.season-b.season);
 }
 function parcours(s,lignes){
  const E=REGLES.europe,dessous=REGLES.divisionDeux;
  const res={titres:[],titresEurope:[],finalesEurope:[],doubles:[],montees:[],podiums:[],championnats:[]};
  for(const y of archives(s)){
   const clubs=lignes.filter(l=>l.saison===y.season&&l.club!=null).map(l=>l.club);
   if(!clubs.length&&Number.isSafeInteger(s.club))clubs.push(s.club);
   const moi=id=>clubs.some(c=>mem(c,id));
   const ch=y.champions,lig=Array.isArray(ch)?ch.filter(x=>obj(x)).map(x=>[x.leagueId,x.clubId]):obj(ch)?Object.entries(ch):[];
   let titreChamp=0,titreEurope=0;
   for(const [id,club] of lig){
    const eur=E.includes(id)?(obj(y.europe)&&obj(y.europe[id])&&y.europe[id].champion!==undefined?y.europe[id].champion:club):club;
    if(!moi(eur))continue;
    if(E.includes(id))titreEurope++;else titreChamp++;
   }
   // Une coupe d'Europe absente de `champions` (archive détaillée) : lue dans `europe`.
   for(const id of E)if(!lig.some(x=>x[0]===id)&&obj(y.europe)&&obj(y.europe[id])&&moi(y.europe[id].champion))titreEurope++;
   for(let i=0;i<titreChamp+titreEurope;i++)res.titres.push(y.season);
   for(let i=0;i<titreEurope;i++)res.titresEurope.push(y.season);
   if(titreChamp>0)res.championnats.push(y.season);
   if(titreChamp>0&&titreEurope>0)res.doubles.push(y.season);
   let finale=titreEurope>0;
   for(const id of E){
    const f=obj(y.europe)&&obj(y.europe[id])&&y.europe[id].finalist!==undefined?y.europe[id].finalist:obj(y.finalists)?y.finalists[id]:null;
    if(moi(f))finale=true;
   }
   if(finale)res.finalesEurope.push(y.season);
   if(obj(y.movement)&&arr(y.movement.promoted).some(moi))res.montees.push(y.season);
   const st=obj(y.standings)?y.standings:{};
   if(Object.entries(st).some(([id,t])=>!E.includes(id)&&!dessous.includes(id)&&Array.isArray(t)&&t.slice(0,3).some(moi)))res.podiums.push(y.season);
  }
  return res;
 }
 // Plus longue suite de saisons consécutives (numéros qui se suivent) ; saison = celle où la suite atteint le seuil.
 function suite(saisons,seuil){
  const t=[...new Set(saisons)].sort((a,b)=>a-b);
  let n=0,courante=0,saison=null,precedent=null;
  for(const x of t){
   courante=precedent!==null&&x===precedent+1?courante+1:1;precedent=x;
   if(courante>n)n=courante;
   if(courante>=seuil&&saison===null)saison=x;
  }
  return {n,saison};
 }

 // Mouvements et débuts de la mémoire des joueurs.
 function joueurs(s){
  const m=obj(s.memoireJoueurs)?s.memoireJoueurs:{};
  const mouv=arr(m.mouvements).filter(x=>Array.isArray(x)&&x.length>=8&&Number.isSafeInteger(x[0])).map(x=>({saison:x[0],sens:x[2],id:String(x[3]),montant:Number.isFinite(x[5])?x[5]:null,motif:x[7]}));
  const debuts=arr(m.debuts).filter(x=>Array.isArray(x)&&Number.isSafeInteger(x[2])).map(x=>({id:String(x[0]),moment:x[1],saison:x[2]}));
  const totaux=[];
  for(const [id,l] of Object.entries(obj(m.totaux)?m.totaux:{}))for(const t of arr(l))if(Array.isArray(t)&&Number.isSafeInteger(t[0]))totaux.push({id,saison:t[0],matchs:ent(t[1]),essais:ent(t[2])});
  return {mouv,debuts,totaux};
 }
 // Première apparition de chaque identifiant : [id, saison].
 function premiers(liste){
  const m=new Map();
  for(const x of liste)if(!m.has(x.id)||x.saison<m.get(x.id))m.set(x.id,x.saison);
  return [...m.values()];
 }

 // Pays de chaque club (registre du Monde), vide hors du jeu.
 function paysDesClubs(s){
  try{return new Map(CDWorldCareer.edition(s).registry.clubs.filter(c=>c.country).map(c=>[c.id,c.country]));}catch(e){return new Map();}
 }
 function faits(s){
  const lignes=lignesClub(s),P=parcours(s,lignes),J=joueurs(s);
  const arrivees=J.mouv.filter(x=>x.sens===1),departs=J.mouv.filter(x=>x.sens===-1);
  const achats=arrivees.filter(x=>x.motif==='transfert'||x.motif==='libre');
  const ventes=departs.filter(x=>x.motif==='vente');
  const formes=arrivees.filter(x=>x.motif==='formation');
  const formesIds=new Set(formes.map(x=>x.id));
  // Plus-value : vendu plus cher qu'acheté (montants connus des deux côtés).
  const plusValues=[];
  for(const v of ventes){
   if(v.montant===null)continue;
   const a=achats.find(x=>x.id===v.id&&x.montant!==null&&x.saison<=v.saison);
   if(a&&v.montant>a.montant)plusValues.push(v.saison);
  }
  const fermes=lignes.filter(l=>l.ferme);
  const joue=l=>l.v+l.n+l.d;
  const objectifs=[];
  for(const r of arr(s.nativeBoardReports)){
   if(!obj(r)||!Number.isSafeInteger(r.season))continue;
   const vus=arr(r.objectives).filter(o=>o&&(o.status==='met'||o.status==='missed'));
   if(vus.length&&vus.every(o=>o.status==='met'))objectifs.push(r.season);
  }
  // Capitaine : mêmes lignes d'un même club, saisons qui se suivent.
  const capSaisons=new Map();
  for(const l of lignes)if(l.capitaine!==null)capSaisons.set(l.club+':'+l.capitaine,[...(capSaisons.get(l.club+':'+l.capitaine)||[]),l.saison]);
  return {paysDe:paysDesClubs(s),lignes,P,J,achats,ventes,formes,plusValues,fermes,joue,objectifs,capSaisons,formesIds,arrivees};
 }

 const MESURES={
  titres:(F,k)=>compte(F.P.titres,k),
  consecutifs:(F,k)=>suite(F.P.championnats,k),
  titresEurope:(F,k)=>compte(F.P.titresEurope,k),
  finalesEurope:(F,k)=>compte(F.P.finalesEurope,k),
  doubles:(F,k)=>compte(F.P.doubles,k),
  montees:(F,k)=>compte(F.P.montees,k),
  podiums:(F,k)=>compte(F.P.podiums,k),
  saisons:(F,k)=>compte([...new Set(F.fermes.map(l=>l.saison))],k),
  pays:(F,k)=>compte(premiers(F.fermes.map(l=>({id:F.paysDe.get(l.club),saison:l.saison})).filter(x=>x.id)),k),
  formes:(F,k)=>compte(premiers(F.formes),k),
  debuts1:(F,k)=>compte(premiers(F.J.debuts.filter(d=>d.moment===1)),k),
  debuts2:(F,k)=>compte(premiers(F.J.debuts.filter(d=>d.moment===2)),k),
  debuts3:(F,k)=>compte(premiers(F.J.debuts.filter(d=>d.moment===3)),k),
  matchsFormes:(F,k)=>cumulParCle(F.J.totaux.map(t=>[t.id,t.saison,t.matchs]),k),
  essaisFormes:(F,k)=>cumul(F.J.totaux.map(t=>[t.saison,t.essais]),k),
  victoires:(F,k)=>cumul(F.lignes.map(l=>[l.saison,l.v]),k),
  sansDefaite:(F,k)=>compte(F.fermes.filter(l=>F.joue(l)>=REGLES.minMatchsSaison&&l.d===0).map(l=>l.saison),k),
  grandeSaison:(F,k)=>compte(F.fermes.filter(l=>F.joue(l)>=REGLES.minMatchsSaison&&l.v*4>=F.joue(l)*3).map(l=>l.saison),k),
  marge:(F,k)=>maxi(F.lignes.filter(l=>l.gagne).map(l=>[l.saison,l.gagne.pour-l.gagne.contre]),k),
  pointsMatch:(F,k)=>maxi(F.lignes.filter(l=>l.gagne).map(l=>[l.saison,l.gagne.pour]),k),
  pointsTotal:(F,k)=>cumul(F.lignes.map(l=>[l.saison,l.pour]),k),
  essaisTotal:(F,k)=>cumul(F.fermes.map(l=>[l.saison,l.joueurs.reduce((a,j)=>a+j.essais,0)]),k),
  matchsJoueur:(F,k)=>cumulParCle(F.fermes.flatMap(l=>l.joueurs.map(j=>[l.club+':'+j.id,l.saison,j.matchs])),k),
  saisonsJoueur:(F,k)=>cumulParCle(F.fermes.flatMap(l=>l.joueurs.map(j=>[l.club+':'+j.id,l.saison,1])),k),
  pointsJoueur:(F,k)=>cumulParCle(F.fermes.flatMap(l=>l.joueurs.filter(j=>j.points!==null).map(j=>[l.club+':'+j.id,l.saison,j.points])),k),
  capitaineStable:(F,k)=>{
   let n=0,saison=null;
   for(const t of F.capSaisons.values()){const r=suite(t,k);if(r.n>n)n=r.n;if(r.saison!==null&&(saison===null||r.saison<saison))saison=r.saison;}
   return {n,saison};
  },
  objectifs:(F,k)=>compte(F.objectifs,k),
  affluence:(F,k)=>maxi(F.lignes.map(l=>[l.saison,l.affluenceMax]),k),
  recrues:(F,k)=>compte(F.achats.map(x=>x.saison),k),
  libres:(F,k)=>compte(F.achats.filter(x=>x.motif==='libre').map(x=>x.saison),k),
  ventes:(F,k)=>compte(F.ventes.map(x=>x.saison),k),
  grosTransfert:(F,k)=>maxi(F.achats.filter(x=>x.montant!==null).map(x=>[x.saison,x.montant]),k),
  belleVente:(F,k)=>maxi(F.ventes.filter(x=>x.montant!==null).map(x=>[x.saison,x.montant]),k),
  plusValues:(F,k)=>compte(F.plusValues,k),
  ventesFormes:(F,k)=>compte(F.ventes.filter(x=>F.formesIds.has(x.id)).map(x=>x.saison),k)
 };

 // 12 345 678 avec espaces fines insécables (pas de dépendance à la langue du système).
 const nombre=n=>String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g,'\u202f');
 function fait(r,n,obtenu){
  const f=r.montant?nombre:String;
  const u=r.unite[n>1?1:0];
  return obtenu?`${f(n)} ${u}`:`${f(Math.min(n,r.seuil))} / ${f(r.seuil)} ${r.unite[r.seuil>1?1:0]}`;
 }

 // Liste des succès pour l'état s (par défaut S). Ne lève jamais : un état illisible donne des succès non obtenus.
 function liste(s){
  if(s===undefined)s=typeof S==='undefined'?null:S;
  let F=null;
  try{F=obj(s)?faits(s):null;}catch(e){F=null;}
  return SUCCES.map(r=>{
   let m={n:0,saison:null};
   try{if(F)m=MESURES[r.mesure](F,r.seuil);}catch(e){m={n:0,saison:null};}
   const obtenu=m.n>=r.seuil;
   return {id:r.id,groupe:r.groupe,titre:r.titre,fait:fait(r,m.n,obtenu),obtenu,saison:obtenu&&Number.isSafeInteger(m.saison)?m.saison:null,steam:'ACH_'+r.id.toUpperCase()};
  });
 }
 // Succès entamés, du plus avancé au moins avancé (soirée de fin de saison) : au moins la moitié du chemin, jamais un « tout ou rien ».
 function proches(s){
  if(s===undefined)s=typeof S==='undefined'?null:S;
  let F=null;try{F=obj(s)?faits(s):null;}catch(e){return [];}
  if(!F)return [];
  const out=[];
  for(const r of SUCCES){
   if(r.seuil<3)continue;
   let n=0;try{n=MESURES[r.mesure](F,r.seuil).n;}catch(e){continue;}
   if(n<r.seuil&&n*2>=r.seuil)out.push({id:r.id,titre:r.titre,fait:fait(r,n,false),part:Math.round(n/r.seuil*1000)/1000});
  }
  return out.sort((a,b)=>b.part-a.part||(a.id<b.id?-1:1));
 }
 // Projection pour l'écran : liste à plat et groupes.
 function project(s){
  const l=liste(s);
  return {total:l.length,obtenus:l.filter(x=>x.obtenu).length,liste:l,
   groupes:GROUPES.map(g=>{const x=l.filter(y=>y.groupe===g.id);return {id:g.id,titre:g.titre,total:x.length,obtenus:x.filter(y=>y.obtenu).length,succes:x};})};
 }
 // Export neutre pour un adaptateur futur (aucune dépendance ni appel extérieur) : identifiant et état seulement.
 function exportSteam(l){
  const items=Array.isArray(l)?l:arr(l?.liste);
  return items.map(x=>({id:x.steam,obtenu:x.obtenu===true}));
 }
 return {GROUPES,SUCCES,REGLES,liste,proches,project,exportSteam};
};
