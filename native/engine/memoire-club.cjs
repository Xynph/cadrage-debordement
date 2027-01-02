'use strict';
// Mémoire des saisons du club du manager (écran Club > Histoire, 07/12/2026 ; base du futur chantier « records »).
//
// Au passage de saison (advanceSeason), AVANT que le Monde n'efface l'historique de la saison (S.history=[],
// world-career.cjs), que les notes de match ne basculent (match-notes.cjs, rollover) ou que les joueurs ne vieillissent,
// le club du manager garde une ligne par saison : bilan V-N-D de toutes ses rencontres, points marqués et encaissés,
// plus large victoire, affluence de ses matchs à domicile, capitaine de la saison (celui que les courriers du vestiaire
// ont le plus souvent nommé ; le jeu ne note pas de capitaine par match) et chiffres de chaque joueur pour le club
// (matchs joués, essais, points, depuis le détail des notes de match). Les amicaux (S.reprise.amicaux) n'entrent ni dans
// l'historique ni dans ces notes : ils ne comptent nulle part ici. Rien n'est inventé : une saison jouée avant ce lot
// n'a pas de ligne (écran : null) ; un chiffre inconnu (anciennes lignes de notes sans points) vaut null.
//
// Rejeu (action-journal.cjs) : une ligne de journal sans la marque `memoireClub` (moteur d'avant) n'écrit rien
// (nativeAncienMemoireClub, worker.cjs). Aucune consommation de hasard, aucune autre écriture.
//
// Sauvegarde (facultative, absente = aucune saison retenue) :
//  S.memoireClub = {version:1, saisons:[{saison, club, bilan:[v,n,d], pour, contre,
//   largeVictoire:{pour, contre, adversaire, semaine}|null, affluence:{matchs, total, max}|null,
//   capitaine:{id, nom}|null, joueurs:[[id, nom, matchs, essais, points|null], …]}]}
//  S.memoireClub.souvenirs (facultatif, 19/12/2026) : [{saison, club, date, adversaire, pour, contre, genre, joueur:{id,nom}|null, mail}] — un
//  souvenir par défaite marquante (club-mail.cjs, recitDefaite), les 40 derniers ; absent des anciennes sauvegardes.
//  S.memoireClub.moments (facultatif, 30/12/2026, marque de journal `memoireLongue`) : les beaux moments, [{saison, club, semaine,
//   date, genre, info, adversaire|null, pour|null, contre|null, joueur?:{id,nom}, champion?:true}], les 60 derniers. genre : titre et
//   montee (info : compétition), record (info : "club", "toi" ou matchs|essais|points), selection (info : pays), derby, large,
//   arrachee (victoires marquantes : les 3 plus belles de la saison). Posés par courrier-souvenirs.cjs, la montée au passage de saison.
//  Une ligne par (saison, club), dans l'ordre des saisons. Extension prévue (records) : nouveaux champs facultatifs
//  d'une ligne, déclarés comme `largeVictoire` (absents des anciennes lignes).
// Projection : clubLife.memoireClub = {club, saison, saisons:[résumé des lignes du club du manager], courant:résumé
//  provisoire de la saison en cours, objectifs:{saison:"atteint"|"moyen"|"rate"}} | null. La frise est composée côté
//  worker (histoire-club.cjs) avec le palmarès et les archives du Monde.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const VERSION=1,MAX_SAISONS=200,MAX_JOUEURS=150,MAX_TEXTE=180;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,vide=false)=>typeof x==='string'&&(vide||x.length>0)&&x.length<=MAX_TEXTE;
 const cles=(o,permises)=>Object.keys(o).every(k=>permises.includes(k));
 const check=(ok,msg)=>{if(!ok)throw Error('Mémoire du club : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 // Ligne de journal d'avant ce lot : rien n'est écrit (rejeu identique).
 const ancien=()=>typeof nativeAncienMemoireClub!=='undefined'&&nativeAncienMemoireClub===true;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const roleClub=s=>s.national?.role?.club!==false;
 // Points d'un joueur dans une ligne de détail des notes (21 champs depuis le 21/11/2026 ; avant : inconnus).
 const POINTS=17,ESSAIS=5,MINUTES=3;

 function nomDe(s,id){
  const own=s.clubs?.[s.club]?.players||[];
  const p=own.find(x=>String(x.id)===id)
   ||s.clubs?.flatMap?.(c=>c.players||[]).find(x=>String(x.id)===id)
   ||(s.economy?.freeAgents||[]).find(x=>String(x.id)===id)
   ||(s.development?.academy||[]).find(x=>String(x.id)===id);
  const n=typeof p?.name==='string'?p.name.slice(0,MAX_TEXTE):'';
  return n;
 }
 // Rencontres du club dans l'historique de la saison (championnat, phases finales, coupes) : bilan et affluence.
 function rencontres(s,clubId){
  let v=0,n=0,d=0,pour=0,contre=0,large=null,matchs=0,total=0,max=0;
  for(const r of Array.isArray(s.history)?s.history:[]){
   const i=Array.isArray(r?.pair)?r.pair.indexOf(clubId):-1;
   if(i<0||!Array.isArray(r.score))continue;
   const a=Number(r.score[i])|0,b=Number(r.score[1-i])|0;
   pour+=a;contre+=b;
   if(a>b){v++;if(!large||a-b>large.pour-large.contre||a-b===large.pour-large.contre&&a>large.pour)large={pour:a,contre:b,adversaire:r.pair[1-i],semaine:int(r.week,0,1000)?r.week:0};}
   else if(a===b)n++;else d++;
   if(i===0&&r.neutral!==true&&int(r.affluence,0,1e6)){matchs++;total+=r.affluence;max=Math.max(max,r.affluence);}
  }
  return {bilan:[v,n,d],pour,contre,largeVictoire:large,affluence:matchs?{matchs,total,max}:null};
 }
 // Chiffres des joueurs pour le club (détail des notes de match : matchs du club du manager seulement).
 function joueurs(s){
  const st=s.matchNotes;
  if(!obj(st)||st.saison!==s.season||!obj(st.detail))return [];
  const out=[];
  for(const [id,lignes] of Object.entries(st.detail)){
   if(!Array.isArray(lignes))continue;
   let matchs=0,essais=0,points=0,connus=true;
   for(const l of lignes){
    if(!Array.isArray(l)||!((Number(l[MINUTES])||0)>0))continue;
    matchs++;essais+=Number(l[ESSAIS])|0;
    if(l.length>POINTS)points+=Number(l[POINTS])|0;else connus=false;
   }
   if(matchs)out.push([id,nomDe(s,id),matchs,essais,connus?points:null]);
  }
  out.sort((a,b)=>(b[4]??-1)-(a[4]??-1)||b[2]-a[2]||(a[0]<b[0]?-1:a[0]>b[0]?1:0));
  return out.slice(0,MAX_JOUEURS);
 }
 // Capitaine de la saison, jamais celui du dernier jour (un titulaire épuisé ou blessé ce jour-là n'est plus « leader
 // du moment ») : le joueur le plus souvent signataire du courrier du capitaine (club-mail.cjs, moral_groupe) parmi les
 // courriers de la saison encore en boîte. Sans courrier : le premier au mental (critère du leader du vestiaire,
 // relations-duos-v70.js) parmi les joueurs alignés cette saison, à défaut de l'effectif, quel que soit son état du
 // jour. Lecture seule, aucun hasard.
 function capitaine(s,alignes){
  // Capitaine désigné par le manager (consignes-capitaine.cjs) : c'est lui, même blessé le dernier jour.
  const choisi=typeof CDBrassard!=='undefined'?CDBrassard.capitaine(s):null;
  if(choisi?.name)return {id:String(choisi.id),nom:String(choisi.name).slice(0,MAX_TEXTE)};
  const effectif=s.clubs?.[s.club]?.players||[],mental=p=>p?.skills?.mental??p?.rating??50;
  const joue=new Set(alignes.map(j=>j[0])),parId=new Map(effectif.map(p=>[String(p.id),p]));
  const debut=(2025+s.season)+'-07-01',nommes=new Map();
  for(const m of [...(s.clubMail?.anciens?.lettres||[]),...(Array.isArray(s.clubMail?.mails)?s.clubMail.mails:[])]){
   if(m?.type!=='moral_groupe'||!(m.date>=debut)||m.player==null)continue;
   const id=String(m.player);
   // Courrier d'un autre club (manager arrivé en cours de saison) : écarté.
   if(!parId.has(id)&&!joue.has(id))continue;
   const n=nommes.get(id)||{id,fois:0,nom:''};
   n.fois++;if(typeof m.vars?.capitaine==='string')n.nom=m.vars.capitaine;
   nommes.set(id,n);
  }
  const ordre=(a,b)=>mental(parId.get(b))-mental(parId.get(a))||a.localeCompare(b);
  let id=[...nommes.values()].sort((a,b)=>b.fois-a.fois||ordre(a.id,b.id))[0]?.id??null;
  if(id===null){
   const alignesDuClub=[...parId.keys()].filter(x=>joue.has(x));
   id=(alignesDuClub.length?alignesDuClub:[...parId.keys()]).sort(ordre)[0]??null;
  }
  if(id===null)return null;
  const nom=String(parId.get(id)?.name||nomDe(s,id)||nommes.get(id)?.nom||'').slice(0,MAX_TEXTE);
  return nom?{id,nom}:null;
 }
 function releve(s){
  const lignes=joueurs(s);
  return {saison:s.season,club:s.club,...rencontres(s,s.club),capitaine:capitaine(s,lignes),joueurs:lignes};
 }
 function noter(s,ligne){
  if(!obj(s.memoireClub)||s.memoireClub.version!==VERSION)s.memoireClub={version:VERSION,saisons:[]};
  const saisons=s.memoireClub.saisons.filter(x=>!(x.saison===ligne.saison&&x.club===ligne.club));
  saisons.push(ligne);
  saisons.sort((a,b)=>a.saison-b.saison||a.club-b.club);
  s.memoireClub.saisons=saisons.slice(-MAX_SAISONS);
 }
 // Souvenir d'une défaite marquante (jamais deux pour le même match) ; sans effet sur les lignes de saison.
 const GENRES=['rival','suspense','lourde','blessure','serie'],MAX_SOUVENIRS=40;
 // Libellé de chaque fil dans la mémoire du club (écran : une ligne, jamais une phrase).
 const LIBELLES={rival:'À rendre à {adversaire}',suspense:'Perdu d’un rien',lourde:'Une soirée à oublier',blessure:'Blessé dans le match',serie:'Deux défaites de suite'};
 function souvenir(s,x){
  if(!s||!Number.isSafeInteger(s.club)||!GENRES.includes(x?.genre))return false;
  if(!obj(s.memoireClub)||s.memoireClub.version!==VERSION)s.memoireClub={version:VERSION,saisons:[]};
  const liste=Array.isArray(s.memoireClub.souvenirs)?s.memoireClub.souvenirs:[];
  if(liste.some(y=>y.club===s.club&&y.date===x.date&&y.adversaire===x.adversaire))return false;
  liste.push({saison:x.saison,club:s.club,date:x.date,adversaire:x.adversaire,pour:x.pour,contre:x.contre,genre:x.genre,joueur:x.joueur??null,mail:typeof x.mail==='string'?x.mail:''});
  s.memoireClub.souvenirs=liste.slice(-MAX_SOUVENIRS);
  return true;
 }
 // Souvenirs du club du manager pour l'écran (nom de l'adversaire), du plus récent au plus ancien.
 function souvenirs(s){
  const liste=obj(s.memoireClub)&&Array.isArray(s.memoireClub.souvenirs)?s.memoireClub.souvenirs.filter(y=>y.club===s.club):[];
  return liste.slice().reverse().map(y=>({saison:y.saison,date:y.date,genre:y.genre,libelle:LIBELLES[y.genre].replace('{adversaire}',String(s.clubs?.[y.adversaire]?.name||'')),adversaire:{id:y.adversaire,nom:String(s.clubs?.[y.adversaire]?.name||'')},pour:y.pour,contre:y.contre,joueur:y.joueur,mail:y.mail}));
 }
 // Beaux moments (marque memoireLongue) : jamais deux fois le même ; trois victoires marquantes par saison au plus, une plus belle
 // prend la place de la moins belle. Une finale gagnée reste dans la ligne du titre.
 const MOMENTS=['titre','montee','record','selection','derby','large','arrachee'],MAX_MOMENTS=60,MAX_VICTOIRES=3;
 const BEAUTE={derby:300,large:200,arrachee:100},beaute=x=>BEAUTE[x.genre]+(x.genre==='large'?Math.min(99,x.pour-x.contre):0);
 const MONTEES={nationale:'accession',accession:'elite',champ:'prem','jlo-d2':'jlo-d1'};
 const ancienneLongue=()=>typeof nativeAncienMemoireLongue!=='undefined'&&nativeAncienMemoireLongue===true;
 function moment(s,x){
  if(ancienneLongue()||!s||!Number.isSafeInteger(s.club)||!MOMENTS.includes(x?.genre))return false;
  let liste=obj(s.memoireClub)&&Array.isArray(s.memoireClub.moments)?s.memoireClub.moments:[];
  const m={saison:x.saison,club:s.club,semaine:x.semaine,date:x.date,genre:x.genre,info:String(x.info??''),adversaire:x.adversaire??null,pour:x.pour??null,contre:x.contre??null,...(x.joueur?{joueur:x.joueur}:{}),...(x.champion?{champion:true}:{})};
  const siens=liste.filter(y=>y.club===s.club&&y.saison===m.saison),sacre=y=>y.genre==='titre'||y.genre==='montee';
  if(m.genre==='selection'?liste.some(y=>y.genre==='selection'&&y.joueur?.id===m.joueur?.id):siens.some(y=>y.genre===m.genre&&y.info===m.info&&(m.joueur?y.joueur?.id===m.joueur.id:sacre(m)||y.date===m.date)))return false;
  const victoire=y=>!y.joueur&&!sacre(y);
  if(victoire(m)){
   if(siens.some(y=>(victoire(y)||sacre(y))&&y.pour!==null&&y.date===m.date))return false;
   if(BEAUTE[m.genre]){
    const belles=siens.filter(y=>BEAUTE[y.genre]);
    if(belles.length>=MAX_VICTOIRES){
     const moindre=belles.reduce((a,b)=>beaute(b)<beaute(a)?b:a);
     if(beaute(m)<=beaute(moindre))return false;
     liste=liste.filter(y=>y!==moindre);
    }
   }
  }
  if(m.genre==='titre'&&m.pour!==null)liste=liste.filter(y=>!(y.club===s.club&&victoire(y)&&y.date===m.date));
  if(!obj(s.memoireClub)||s.memoireClub.version!==VERSION)s.memoireClub={version:VERSION,saisons:[]};
  s.memoireClub.moments=[...liste,m].slice(-MAX_MOMENTS);
  return true;
 }
 // Montée constatée au passage de saison (division d'avant → division d'après). Champion de sa division : un seul moment.
 function montee(s,avant){
  if(!avant||ancienneLongue()||s.club!==avant.club||MONTEES[avant.ligue]===undefined||CDWorldCareer.leagueId(s)!==MONTEES[avant.ligue])return;
  const titre=(s.memoireClub?.moments||[]).find(y=>y.genre==='titre'&&y.club===s.club&&y.saison===avant.saison&&y.info===avant.ligue);
  if(titre)s.memoireClub.moments=s.memoireClub.moments.filter(y=>y!==titre);
  moment(s,{...avant.dernier,...(titre||{}),saison:avant.saison,genre:'montee',info:MONTEES[avant.ligue],...(titre?{champion:true}:{})});
 }
 function avantMontee(s){
  const dernier=(Array.isArray(s.history)?s.history:[]).filter(r=>r?.pair?.includes?.(s.club)&&int(r.week,0,1000)&&/^\d{4}-\d{2}-\d{2}$/.test(r.date)).at(-1);
  return dernier?{club:s.club,saison:s.season,ligue:CDWorldCareer.leagueId(s),dernier:{semaine:dernier.week,date:dernier.date}}:null;
 }
 // Moments du club du manager pour l'écran, du plus récent au plus ancien : une ligne, jamais une phrase.
 function moments(s){
  const liste=obj(s.memoireClub)&&Array.isArray(s.memoireClub.moments)?s.memoireClub.moments.filter(y=>y.club===s.club):[];
  const comp=id=>typeof nativeClubMailCompetitions!=='undefined'&&nativeClubMailCompetitions[id]||'',pays=c=>typeof nativeFacts!=='undefined'&&nativeFacts.nations?.[c]?.[0]||'';
  const libelle=y=>({titre:'Champions · '+comp(y.info),montee:'Montée · '+comp(y.info),selection:'Première sélection · '+pays(y.info),derby:'Derby gagné',large:'Large victoire',arrachee:'Gagné d’un rien',
   record:y.joueur?'Record du club · '+y.pour+' '+y.info:y.info==='club'?'Plus large victoire du club':'Ta plus large victoire au club'})[y.genre];
  return liste.map((y,i)=>[y,i]).sort((a,b)=>a[0].date<b[0].date?1:a[0].date>b[0].date?-1:b[1]-a[1]).map(([y])=>({saison:y.saison,date:y.date,genre:y.genre,libelle:libelle(y),adversaire:y.adversaire===null?null:{id:y.adversaire,nom:String(s.clubs?.[y.adversaire]?.name||'')},
   pour:y.contre===null?null:y.pour,contre:y.contre,joueur:y.joueur??null}));
 }
 // Résumé d'une ligne pour l'écran.
 function marqueur(rows){
  const r=rows.find(x=>x[4]!==null&&x[4]>0);
  return r?{id:r[0],nom:r[1],points:r[4]}:null;
 }
 function resume(l){
  const a=l.affluence;
  return {saison:l.saison,bilan:{v:l.bilan[0],n:l.bilan[1],d:l.bilan[2]},capitaine:l.capitaine,marqueur:marqueur(l.joueurs),
   affluence:a?Math.round(a.total/a.matchs):null,affluenceMax:a?a.max:null};
 }
 // Objectifs de la direction déjà archivés (club-strategy.cjs, nativeBoardReports) : tous tenus, aucun, ou entre les deux.
 function verdict(objectives){
  const vus=(Array.isArray(objectives)?objectives:[]).filter(o=>o?.status==='met'||o?.status==='missed');
  if(!vus.length)return null;
  const tenus=vus.filter(o=>o.status==='met').length;
  return tenus===vus.length?'atteint':tenus===0?'rate':'moyen';
 }
 function project(){
  const s=etat();
  if(!s||!monde(s)||!roleClub(s)||!Number.isSafeInteger(s.club))return null;
  const lignes=obj(s.memoireClub)&&Array.isArray(s.memoireClub.saisons)?s.memoireClub.saisons.filter(l=>l.club===s.club):[];
  const objectifs={};
  for(const r of Array.isArray(s.nativeBoardReports)?s.nativeBoardReports:[])if(r?.clubId===s.club){const v=verdict(r.objectives);if(v)objectifs[r.season]=v;}
  let courant=null;
  try{courant=resume(releve(s));}catch(e){courant=null;}
  const souv=souvenirs(s),beaux=moments(s);
  return {club:s.club,saison:s.season,saisons:lignes.map(resume),courant,objectifs,...(souv.length?{souvenirs:souv}:{}),...(beaux.length?{moments:beaux}:{})};
 }
 function validate(s){
  if(!s||s.memoireClub===undefined)return true;
  const m=s.memoireClub;
  check(obj(m)&&m.version===VERSION&&cles(m,['version','saisons','souvenirs','moments'])&&Array.isArray(m.saisons)&&m.saisons.length<=MAX_SAISONS,'état invalide');
  if(m.souvenirs!==undefined){
   check(Array.isArray(m.souvenirs)&&m.souvenirs.length<=MAX_SOUVENIRS,'souvenirs invalides');
   for(const y of m.souvenirs)check(obj(y)&&cles(y,['saison','club','date','adversaire','pour','contre','genre','joueur','mail'])&&int(y.saison,1,s.season)&&int(y.club,0,(s.clubs?.length??1)-1)&&/^\d{4}-\d{2}-\d{2}$/.test(y.date)&&int(y.adversaire,0,1e6)&&int(y.pour,0,1000)&&int(y.contre,0,1000)&&GENRES.includes(y.genre)&&(y.joueur===null||obj(y.joueur)&&cles(y.joueur,['id','nom'])&&texte(y.joueur.id)&&texte(y.joueur.nom,true))&&typeof y.mail==='string'&&y.mail.length<=40,'souvenir invalide');
  }
  if(m.moments!==undefined){
   check(Array.isArray(m.moments)&&m.moments.length<=MAX_MOMENTS,'moments invalides');
   const nombre=x=>x===null||int(x,0,1e6);
   for(const y of m.moments)check(obj(y)&&cles(y,['saison','club','semaine','date','genre','info','adversaire','pour','contre','joueur','champion'])&&int(y.saison,1,s.season)&&int(y.club,0,(s.clubs?.length??1)-1)&&int(y.semaine,0,1000)&&/^\d{4}-\d{2}-\d{2}$/.test(y.date)&&MOMENTS.includes(y.genre)&&texte(y.info,true)
    &&nombre(y.adversaire)&&nombre(y.pour)&&nombre(y.contre)&&(y.joueur===undefined||obj(y.joueur)&&cles(y.joueur,['id','nom'])&&texte(y.joueur.id)&&texte(y.joueur.nom,true))&&(y.champion===undefined||y.champion===true),'moment invalide');
  }
  const vues=new Set();let avant=0;
  for(const l of m.saisons){
   check(obj(l)&&cles(l,['saison','club','bilan','pour','contre','largeVictoire','affluence','capitaine','joueurs'])&&int(l.saison,1,s.season-1)&&int(l.club,0,(s.clubs?.length??1)-1),'saison invalide');
   check(l.saison>=avant&&!vues.has(l.saison+':'+l.club),'saisons dans le désordre');avant=l.saison;vues.add(l.saison+':'+l.club);
   check(Array.isArray(l.bilan)&&l.bilan.length===3&&l.bilan.every(x=>int(x,0,500))&&int(l.pour,0,1e6)&&int(l.contre,0,1e6),'bilan invalide');
   const g=l.largeVictoire;
   check(g===null||obj(g)&&cles(g,['pour','contre','adversaire','semaine'])&&int(g.pour,1,1000)&&int(g.contre,0,g.pour-1)&&int(g.adversaire,0,1e6)&&int(g.semaine,0,1000),'plus large victoire invalide');
   const a=l.affluence;
   check(a===null||obj(a)&&cles(a,['matchs','total','max'])&&int(a.matchs,1,500)&&int(a.max,0,1e6)&&int(a.total,a.max,a.max*a.matchs),'affluence invalide');
   check(l.capitaine===null||obj(l.capitaine)&&cles(l.capitaine,['id','nom'])&&texte(l.capitaine.id)&&texte(l.capitaine.nom),'capitaine invalide');
   check(Array.isArray(l.joueurs)&&l.joueurs.length<=MAX_JOUEURS&&new Set(l.joueurs.map(j=>j?.[0])).size===l.joueurs.length&&l.joueurs.every(j=>Array.isArray(j)&&j.length===5&&texte(j[0])&&texte(j[1],true)&&int(j[2],1,500)&&int(j[3],0,5000)&&(j[4]===null||int(j[4],0,1e5))),'joueurs invalides');
  }
  return true;
 }
 // Avant la saison suivante : relevé sur l'état de fin de saison, écrit seulement si le passage a bien eu lieu.
 function installHooks(){
  if(typeof advanceSeason!=='function'||advanceSeason.__memoireClub)return true;
  const original=advanceSeason;
  const wrapped=function(){
   const s=etat();let ligne=null,monteeAvant=null;
   if(s&&!ancien()&&s.phase==='ended'&&!s.live&&monde(s)&&roleClub(s)&&Number.isSafeInteger(s.club)){try{ligne=releve(s);}catch(e){ligne=null;}try{monteeAvant=avantMontee(s);}catch(e){monteeAvant=null;}}
   const prior=s?.season,result=original.apply(this,arguments),t=etat();
   if(ligne&&t&&t.season===prior+1)noter(t,ligne);
   if(monteeAvant&&t&&t.season===prior+1)montee(t,monteeAvant);
   return result;
  };
  Object.assign(wrapped,original);wrapped.__memoireClub=true;advanceSeason=wrapped;
  return true;
 }
 return {project,validate,execute(){throw Error('Aucune commande de la mémoire du club.');},installHooks,releve,verdict,souvenir,moment};
}
module.exports={files,commands,factory};
