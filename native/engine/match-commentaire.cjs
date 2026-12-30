'use strict';
// Mots du bandeau sous le terrain 2D (30/12/2026) : phrases des essais, tirs au but, cartons et pénalités selon le moment
// du match, et enjeu des dix dernières minutes serrées. Réécriture à l'AFFICHAGE : lecture seule du journal déjà montré,
// aucun tirage, aucune écriture ; le texte du journal, le match et son rejeu ne changent pas.
//
// Variété (demande de Léo) : chaque situation a ses tournures ; une tournure ne revient pas dans un match tant que
// d'autres conviennent, et le point de départ avance d'un match à l'autre (`numero` : rang du match dans la carrière).
// Une phrase ne dépend que des faits qui la précèdent : même partie rechargée, même texte ; elle ne change plus ensuite.
//
// Une tournure est un texte, ou [texte, condition] quand elle n'est vraie que dans certains cas. Repères : {n} auteur,
// {dn} « de » + auteur, {c} son équipe, {a} l'autre, {e} écart, {s} points de chacun à égalité, {quand} moment de la fin.
const MINUTE_FIN=70,ECART_SERRE=7,SIRENE=80;

const ESSAIS={
 ouvre:{pas:1,mots:['Essai {dn} : {c} ouvre le score','{n} marque les premiers points du match','Premier essai de la rencontre, signé {n}','{n} débloque le tableau d’affichage',
  '{n} va marquer et lance {c}','Les premiers points sont pour {c}, essai {dn}',['{c} frappe d’entrée avec {n}',f=>f.m<=10],['Enfin des points ! {n} aplatit',f=>f.m>=18],'0 à 0 jusque-là : {n} trouve la ligne']},
 devant:{pas:2,mots:['Essai {dn} : {c} passe devant','{c} prend les commandes grâce à {n}',['{n} renverse le score',f=>f.avant<0],['L’avantage change de camp avec {n}',f=>f.avant<0],'{n} marque, {a} est mené',
  ['{c} repasse devant avec {n}',f=>f.dejaMene],'Cette fois {c} mène : essai {dn}','{n} donne l’avantage aux siens',['{a} menait, {n} a tout changé',f=>f.avant<0],'{e} d’avance pour {c} après l’essai {dn}','{n} aplatit et {c} vire en tête']},
 devantFin:{pas:1,mots:['{n} fait passer {c} devant {quand} !','Quel moment ! {n} marque et {c} mène','{c} arrache l’avantage {quand}, essai {dn}','{n} marque {quand} : {c} est devant','Il restait si peu de temps : {n} marque, {c} mène']},
 egal:{pas:1,mots:['Essai {dn} : les deux équipes à égalité','{n} remet {c} à hauteur','{c} revient à {s} partout avec {n}','Tout est à refaire : {n} égalise','{n} marque, plus rien ne sépare les deux équipes','Égalité ! {n} a trouvé la ligne']},
 egalFin:{pas:1,mots:['{n} égalise {quand} !','{c} s’accroche jusqu’au bout : essai {dn}, égalité','Égalité {quand} : {n} a marqué','{s} partout {quand}, essai {dn}']},
 creuse:{pas:3,mots:[['Essai {dn} : {c} prend le large',f=>f.apres>=15],'{c} mène maintenant de {e}, essai {dn}',['{n} enfonce le clou',f=>f.apres>=13],['{n} donne de l’air à {c}',f=>f.avant<=7],['Nouvel essai pour {c}, signé {n}',f=>f.essais>=1],
  '{n} marque, l’écart passe à {e}',['{c} ne s’arrête plus : {n} marque à son tour',f=>f.essais>=3],['{a} cède encore, {n} aplatit',f=>f.essais>=1],'{n} creuse l’écart',['Encore {c} ! {n} va au bout',f=>f.suite],'{e} d’avance : {n} a marqué pour {c}']},
 reduit:{pas:3,mots:['Essai {dn} : {c} revient à {e}',['{n} relance {c}',f=>f.avant>=-21],['{c} n’a pas dit son dernier mot, essai {dn}',f=>f.m>=25],'{n} réduit l’écart','{c} se rapproche grâce à {n}','{n} marque, {c} garde {e} de retard',['{c} réagit : {n} aplatit',f=>f.reponse],
  ['{n} sauve l’honneur',f=>f.essais===0&&f.apres<=-20&&f.m>=60],['{c} tient enfin son essai avec {n}',f=>f.essais===0&&f.m>=30],['{a} voit revenir {c} : essai {dn}',f=>f.apres>=-10],['{n} redonne espoir à {c}',f=>f.apres>=-14&&f.m>=50]]},
 // Faits propres à l'essai : pour varier aussi ce que l'on raconte.
 jeune:{pas:1,mots:['Premier essai officiel {dn} avec nous !','{n} n’oubliera pas cette minute : premier essai officiel','Formé chez nous, {n} marque son premier essai officiel','{age} ans, formé au club : premier essai officiel {dn}']},
 bonus:{pas:1,mots:['L’essai du bonus pour {c}, signé {n}','{n} apporte le bonus offensif à {c}','{c} tient le bonus offensif grâce à {n}','Essai {dn} : {c} entre dans le bonus offensif','Avec {n}, {c} a le bonus offensif en main','{n} marque : bonus offensif, si {c} tient']},
 double:{pas:1,mots:['Doublé {dn}','{n} remet ça : deuxième essai','Encore {n} ! Deux essais pour lui','Et de deux pour {n}','{n} récidive pour {c}','{n} marque son deuxième essai du match']},
 triple:{pas:1,mots:['Triplé {dn} !','{n} marque pour la troisième fois','Et de trois pour {n}','Trois essais à lui seul : {n}']},
 course:{pas:1,mots:['{n} s’échappe sur {d} mètres et marque','Parti de loin, {n} va au bout','{d} mètres de course et l’essai pour {n}','Personne ne rattrape {n}',['{n} traverse le terrain et aplatit',f=>f.d>=60],'{n} prend tout le monde de vitesse','{n} file à l’essai, {a} est pris de court','Une percée de {d} mètres, conclue par {n}','{n} voit l’espace et ne s’arrête qu’à la ligne']},
 maul:{pas:1,mots:['{c} avance groupé, {n} aplatit','{c} fait parler son ballon porté, essai {dn}','Essai du paquet : {n} à la conclusion','{n} marque derrière un ballon porté','Les avants poussent, {n} marque pour {c}','{a} recule sur le ballon porté, essai {dn}','Tout le pack pousse et {n} conclut','Porté par son pack, {n} aplatit']},
 melee:{pas:1,mots:['La mêlée avance, {n} marque','{n} marque au sortir de la mêlée','{c} transforme sa mêlée en essai avec {n}','Mêlée, départ, essai : {n} a marqué']}
};
const penal=f=>!f.drop;
const BUTS={
 ouvre:{pas:1,mots:['{n} ouvre le score au pied',['Pénalité {dn}, {c} débloque le score',penal],'Premiers points du match, au pied, pour {n}',['Trois points d’entrée pour {n}',f=>f.m<=12],'Trois points pour commencer : {n}','{c} mène 3 à 0, merci {n}','{n} met {c} sur les rails','{c} marque en premier, par le pied {dn}','Le compteur est ouvert : {n} a visé juste']},
 devant:{pas:2,mots:['{n} fait passer {c} devant',['Pénalité {dn} : {c} prend l’avantage',penal],'{c} mène grâce au pied {dn}','{n} ne tremble pas, {c} est devant','Trois points et la tête pour {c}, par {n}','{n} fait passer {a} derrière','{n} ajuste les poteaux, {c} mène de {e}',['{c} reprend l’avantage, tir réussi {dn}',f=>f.dejaMene],'C’est bon pour {n}, et {c} vire en tête']},
 devantFin:{pas:1,mots:['{n} donne l’avantage à {c} {quand} !','Sang-froid {dn} : {c} mène {quand}','{c} passe devant {quand}, au pied, par {n}','Entre les poteaux ! {n} met {c} devant','Tout reposait sur {n} : {c} est devant']},
 egal:{pas:1,mots:['{n} égalise au pied','{s} partout après le tir {dn}','Égalité : {n} a visé juste','{n} ramène {c} à hauteur','Trois points {dn}, les deux équipes à {s}']},
 egalFin:{pas:1,mots:['{n} égalise {quand} !','{s} partout {quand} : {n} n’a pas tremblé','Au pied, {n} arrache l’égalité {quand}','Égalité {quand}, et c’est {n} qui l’offre à {c}']},
 creuse:{pas:3,mots:['{n} ajoute trois points',['{c} prend ses distances : {n} réussit son tir',f=>f.apres>=8],'Trois points de plus pour {c}, par {n}','{n} porte l’avance à {e}',['{n} punit la faute, {c} mène de {e}',penal],'{c} engrange, {n} fait le travail au pied',['{c} prend les points avec {n}',penal],
  ['{n} met {c} à plus d’un essai transformé',f=>f.avant<=7&&f.apres>7],'Tir réussi {dn}, {e} d’écart','{n} trouve la cible','Le pied {dn} fait avancer {c}']},
 reduit:{pas:3,mots:['{n} ramène {c} à {e}','Trois points de repris par {n}','{c} grignote son retard : tir réussi {dn}',['{n} garde {c} dans le match',f=>f.apres>=-10],'{n} réduit l’écart au pied',['{c} reste en embuscade avec {n}',f=>f.apres>=-7],'Au pied, {n} rapproche {c}','{n} fait mouche, {c} à {e}','Encore {e} à refaire après le tir {dn}',
  ['{n} remet {c} à portée d’un essai transformé',f=>f.avant<-7&&f.apres>=-7]]},
 drop:{pas:1,mots:['Drop {dn} !','{n} tente le drop et le réussit','Un drop {dn}, trois points pour {c}','{n} claque un drop','En plein jeu, {n} passe un drop']}
};
const AUTRES={
 jaune:{pas:2,mots:['Carton jaune pour {n}',['{n} sort pour dix minutes',f=>f.m<=69],'{n} voit jaune','L’arbitre sort le jaune : {n} est puni',['Dix minutes sans {n} pour {c}',f=>f.m<=69],'{c} devra tenir sans {n}','{n} prend le chemin du banc','{n} laisse ses partenaires, carton jaune','{c} perd {n} sur carton jaune']},
 rouge:{pas:1,mots:['Carton rouge pour {n}','{n} est exclu','C’est fini pour {n}, carton rouge','{c} perd {n} sur carton rouge','Rouge ! {n} rentre au vestiaire']},
 manque:{pas:1,mots:['{n} manque la cible','Le tir {dn} ne passe pas','{c} laisse filer trois points, {n} a manqué','Pas de points pour {c} : {n} échoue','{n} ne trouve pas les poteaux','{a} respire, {n} a manqué son tir','Occasion gâchée au pied par {n}','Trois points envolés pour {n}']},
 penalite:{pas:7,mots:['{Faute}, pénalité pour {c}','{c} obtient une pénalité : {faute}','L’arbitre siffle contre {a} : {faute}','{a} se met à la faute : {faute}','Coup de sifflet, {faute} : ballon pour {c}','{Faute} côté {a}, {c} récupère la pénalité','Pénalité pour {c}, {a} puni pour {faute}','{a} fautif ({faute}), {c} a la main',
  'Pénalité {c}. Motif : {faute}','{c} profite d’une faute : {faute}','Encore à jouer pour {c} après la faute : {faute}']},
 essaiPenalite:{pas:1,mots:['Essai de pénalité accordé à {c}, 7 points','{a} a fauté devant sa ligne : essai de pénalité pour {c}','L’arbitre va sous les poteaux : essai de pénalité pour {c}','7 points d’un coup pour {c}, essai de pénalité']}
};
// Enjeu vu de notre banc : ce que le prochain score changerait. Toujours vrai au score montré.
const ENJEUX={
 egal:{pas:2,mots:['Égalité : le prochain score peut tout décider','{s} partout, le match est à prendre','Une pénalité suffirait à faire la différence','Plus rien ne sépare les deux équipes','Un drop, une pénalité : tout peut se jouer au pied','À égalité, la moindre faute peut coûter le match']},
 m1:{pas:2,mots:['Une pénalité nous ferait passer devant','Menés de {e} : trois points au pied suffisent','{e} de retard, un coup de pied peut tout renverser','Il nous manque {e} : un tir réussi et nous menons','{a} ne tient qu’à {e}','Une faute à portée de tir, voilà ce qu’il nous faut']},
 m3:{pas:2,mots:['Une pénalité pour égaliser, un essai pour passer devant','Menés de 3 points : un tir réussi et c’est l’égalité','Un essai, et nous sommes devant','3 points à refaire : au pied pour égaliser, à la main pour mener','{a} n’a que 3 points d’avance, un essai renverse tout']},
 m4:{pas:2,mots:['Il nous faut un essai pour passer devant','4 points de retard : une pénalité ne suffira pas','Un essai, même sans la transformation, nous met devant','{a} mène de 4 points, un essai renverse tout','Trois points ne suffisent plus, il faut viser la ligne']},
 m5:{pas:2,mots:['Un essai égalise, la transformation nous met devant','5 points de retard : un essai transformé et nous menons','{a} mène de 5 points, un essai transformé renverse tout','Marquer un essai, puis le transformer : le compte y est','L’essai pour revenir, la transformation pour mener']},
 m6:{pas:2,mots:['Un essai transformé nous met devant d’un point','Deux pénalités pour égaliser, un essai transformé pour mener','{a} mène de 6 points : l’essai seul ne suffira pas','6 points de retard, un essai transformé et nous menons','Il faudra l’essai et la transformation pour passer devant']},
 m7:{pas:2,mots:['Un essai transformé pour égaliser','7 points de retard : l’essai et la transformation, pas moins','{a} a tout juste un essai transformé d’avance','Un essai et sa transformation : le prix de l’égalité','Menés de 7 points, l’égalité est à une action']},
 p1:{pas:2,mots:['Pas de faute : un tir réussi et {a} passe devant','Notre avance tient à {e}','{e} d’avance, {a} peut nous dépasser au pied','{a} n’est qu’à {e}','Une pénalité nous ferait passer derrière','Devant de {e} : la discipline avant tout']},
 p3:{pas:2,mots:['Une pénalité ramènerait {a} à égalité','3 points d’avance : un essai nous ferait passer derrière','{a} peut égaliser au pied','Nous menons de 3 points, rien n’est fait','Tenir 3 points, sans faute devant nos poteaux']},
 p4:{pas:2,mots:['Si {a} marque un essai, nous passons derrière','4 points d’avance : une pénalité ne suffirait pas à {a}','{a} va chercher l’essai : à nous de défendre notre ligne','Nous menons de 4 points, un essai renverserait tout']},
 p5:{pas:2,mots:['Si {a} marque et transforme, nous passons derrière','5 points d’avance, moins qu’un essai transformé','Un essai et {a} égalise : notre ligne à défendre','Devant de 5 points, un seul essai peut nous rattraper']},
 p6:{pas:2,mots:['{a} doit marquer et transformer pour passer devant','6 points d’avance : l’essai seul ne suffirait pas à {a}','Une pénalité de plus, et {a} devrait marquer deux fois','Devant de 6 points, à un essai transformé d’être dépassés']},
 p7:{pas:2,mots:['{a} est à un essai transformé de l’égalité','7 points d’avance : une pénalité nous mettrait à plus d’un essai transformé','Un essai transformé, et tout serait à refaire','Nous tenons 7 points, {a} peut encore égaliser']},
 bonus:{pas:1,mots:['Encore un essai et le bonus offensif est pour nous','Devant de {e}, bonus offensif à un essai','Un essai de plus vaudrait le bonus offensif','Le bonus offensif se joue sur un essai']},
 menesSirene:{pas:1,mots:['La sirène a sonné : garder le ballon, coûte que coûte','Temps écoulé, {e} de retard : dernière chance','Plus de chrono : il faut marquer maintenant','La sirène est passée, {e} à refaire sans perdre le ballon']},
 devantSirene:{pas:1,mots:['La sirène a sonné : un ballon mort et nous gagnons','Temps écoulé, {e} d’avance : encore une action à tenir','Plus de chrono, il reste à finir proprement','Sortir le ballon, et la victoire est à nous']},
 egalSirene:{pas:1,mots:['La sirène a sonné, {s} partout : tout sur cette action','Temps écoulé, toujours à égalité','Dernier ballon, et personne devant','À égalité après la sirène : un score, et c’est gagné']}
};
const TOURNURES=Object.freeze({essais:ESSAIS,buts:BUTS,autres:AUTRES,enjeux:ENJEUX});

const maj=t=>t?t[0].toUpperCase()+t.slice(1):t;
const de=nom=>(/^[aeiouyàâäéèêëîïôöùûüœæ]/i.test(nom)?'d’':'de ')+nom;
const points=n=>n+(n>1?' points':' point');
// Moment d'une fin de match (75e et après).
const quand=m=>m>SIRENE?'après la sirène':m===SIRENE?'sur la sirène':'à la '+m+'e minute';
function remplir(mot,f){
 const v={n:f.n,dn:de(f.n||''),c:f.c,a:f.a,e:points(Math.abs(f.apres)),s:f.s,d:f.d,age:f.age,quand:quand(f.m),faute:f.faute,Faute:maj(f.faute||'')};
 return mot.replace(/\{(\w+)\}/g,(_,k)=>String(v[k])).replace(/ ([:!?;])/g,' $1');
}
// Tournure d'une situation : la suivante de sa liste qui soit vraie ici et n'ait pas encore servi dans ce match.
function tourneur(numero){
 const emplois=new Map();
 const dire=(famille,situation,f)=>{
  const {mots,pas}=TOURNURES[famille][situation],n=mots.length,cle=famille+'.'+situation;
  const vus=emplois.get(cle)||mots.map(()=>0),depart=((numero*pas)%n+n)%n;
  let choix=-1;
  for(let k=0;k<n;k++){
   const i=(depart+k)%n;if(Array.isArray(mots[i])&&!mots[i][1](f))continue;
   if(choix<0||vus[i]<vus[choix])choix=i;
  }
  vus[choix]++;emplois.set(cle,vus);
  return {cle:cle+'.'+choix,texte:remplir(Array.isArray(mots[choix])?mots[choix][0]:mots[choix],f)};
 };
 return {dire,emplois:cle=>(emplois.get(cle)||[]).reduce((a,b)=>a+b,0)};
}

const acquis=(regle,score,essais,u)=>{
 const o=regle?.offensif;if(!o)return false;const v=1-u;
 return (o.type==='ecart'?essais[u]-essais[v]>=o.n:essais[u]>=o.n)&&(!o.victoire||score[u]>score[v]);
};
const serre=l=>l.periode===2&&l.minute>=MINUTE_FIN&&Math.abs(l.scoreApres[0]-l.scoreApres[1])<=ECART_SERRE;
// Faits de routine : l'enjeu peut prendre leur place dans le bandeau. Pénalité, ballon perdu, tir, essai, carton : jamais.
const ROUTINE=new Set(['carry','kick','kickoff','drop22','goalLine','touch','setpiece-win','reception']);

// `lignes` : journal montré (match-highlights.normaliser), `events` : journal du moteur ; `options` : {numero, sigles, camp,
// bonus (barème, match-bonus.cjs), jeunes ({id: âge} : formés au club sans essai officiel), nom(id), eliminatoire}.
// Rend {phrases: Map(indice → {cle, texte}), enjeux: Map(indice → {cle, texte}), serres: Set(indices)}.
function commenter(lignes,events,{numero=0,sigles=['',''],camp=-1,bonus=null,jeunes=null,nom=()=>'',eliminatoire=false}={}){
 const t=tourneur(numero),phrases=new Map(),enjeux=new Map(),serres=new Set();
 const parJoueur=new Map(),mene=[false,false];let dernier=null,partie=null;
 for(const l of lignes){
  const scene=events[l.i]?.scene,loi=l.loi||(l.kind==='message'?scene?.loi:null),u=l.equipe,id=scene?.actor==null?null:String(scene.actor);
  const marque=l.kind==='try'||l.kind==='goal'||loi==='essai-penalite'||loi==='drop-reussi';
  if(u!==null&&(marque||l.kind==='card'&&l.incident||l.kind==='penalty'||l.kind==='miss'&&l.type==='miss')){
   const v=1-u,f={m:l.minute,n:id?nom(id):'',c:sigles[u],a:sigles[v],avant:l.scoreAvant[u]-l.scoreAvant[v],apres:l.scoreApres[u]-l.scoreApres[v],s:l.scoreApres[u],
    essais:l.essaisAvant[u],dejaMene:mene[u],suite:dernier===u,reponse:dernier===v,drop:loi==='drop-reussi'};
   const issue=f.avant===0&&l.scoreAvant[u]===0?'ouvre':f.apres===0?'egal':f.apres<0?'reduit':f.avant<=0?'devant':'creuse';
   const fin=f.m>=75&&(issue==='devant'||issue==='egal')?issue+'Fin':issue;
   let dit=null;
   if(!f.c||!f.a)dit=null;
   else if(loi==='essai-penalite')dit=t.dire('autres','essaiPenalite',f);
   else if(l.kind==='try'&&f.n){
    const rang=(parJoueur.get(id)||0)+1;parJoueur.set(id,rang);
    f.d=Number.isFinite(l.x)&&Number.isFinite(l.depuis)?Math.round(Math.abs(l.x-l.depuis)):0;
    const faits=[];
    if(rang===2)faits.push('double');
    if(scene.origin==='maul')faits.push('maul');else if(scene.origin==='scrum')faits.push('melee');else if(f.d>=35)faits.push('course');
    let sit=fin;
    if(u===camp&&rang===1&&jeunes&&jeunes[id]!==undefined){f.age=jeunes[id];sit='jeune';}
    else if(fin!==issue)sit=fin;
    else if(rang===3)sit='triple';
    else if(!eliminatoire&&f.m>=30&&acquis(bonus,l.scoreApres,l.essaisApres,u)&&!acquis(bonus,l.scoreAvant,l.essaisAvant,u))sit='bonus';
    else if(!(f.m>=50&&(issue==='devant'||issue==='egal')))for(const x of faits)if(t.emplois('essais.'+x)<=t.emplois('essais.'+sit)){sit=x;break;}
    dit=t.dire('essais',sit,f);
   }
   else if(marque&&f.n)dit=t.dire('buts',f.drop&&fin===issue?'drop':fin,f);
   else if(l.kind==='card'&&f.n)dit=t.dire('autres',l.cause==='red'?'rouge':'jaune',f);
   else if(l.kind==='miss'&&f.n)dit=t.dire('autres','manque',f);
   else if(l.kind==='penalty'){
    const motif=/ sanctionné pour (.+?)\. Pénalité pour [^.]+\.$/u.exec(String(events[l.i].text||''));
    if(motif){f.faute=motif[1];dit=t.dire('autres','penalite',f);}
   }
   if(dit)phrases.set(l.i,dit);
   if(marque)dernier=u;
  }
  for(const k of [0,1])if(l.scoreApres[k]>l.scoreApres[1-k])mene[k]=true;
  // Prolongation d'un match couperet : après la 80e, l'horloge ne dit plus une fin de match.
  if(!serre(l)||l.kind==='end'||eliminatoire&&l.minute>=SIRENE){partie=null;continue;}
  serres.add(l.i);
  if(camp!==0&&camp!==1||!sigles[1-camp])continue;
  const ecart=l.scoreApres[camp]-l.scoreApres[1-camp],temps=l.minute>=SIRENE?2:l.minute>=77?1:0;
  const cle=l.scoreApres.join('-')+'|'+temps;
  if(partie?.cle!==cle)partie={cle,depuis:l.minute,dit:null};
  // L'enjeu se dit quand il est neuf (trois minutes), puis à partir de la 77e ; le reste du temps, le jeu se raconte.
  if(!ROUTINE.has(l.kind)||l.bandeau||temps===0&&l.minute-partie.depuis>2)continue;
  if(!partie.dit){
   const n=Math.abs(ecart),f={m:l.minute,a:sigles[1-camp],c:sigles[camp],apres:ecart,s:l.scoreApres[camp]};
   const unEssai=l.scoreApres.map((x,k)=>x+(k===camp?5:0)),plusUn=l.essaisApres.map((x,k)=>x+(k===camp?1:0));
   const sit=temps===2?(ecart>0?'devantSirene':ecart<0?'menesSirene':'egalSirene')
    :ecart>0&&temps===0&&!eliminatoire&&!acquis(bonus,l.scoreApres,l.essaisApres,camp)&&acquis(bonus,unEssai,plusUn,camp)?'bonus'
    :ecart===0?'egal':(ecart<0?'m':'p')+(n===2?1:n);
   partie.dit=t.dire('enjeux',sit,f);
  }
  enjeux.set(l.i,partie.dit);
 }
 return {phrases,enjeux,serres};
}

module.exports=Object.freeze({commenter,TOURNURES,MINUTE_FIN,ECART_SERRE,ROUTINE});
