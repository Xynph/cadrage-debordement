'use strict';
// Écran Match avant le coup d'envoi (maquette « Retenue » validée par Léo le 17/11/2026) : les données des
// tuiles qui n'existaient pas encore, calculées à partir des vraies statistiques de la carrière, en lecture
// seule et sans tirage (même état → même projection). Servi dans `clubLife.avantMatch` ; null sans
// prochaine rencontre du club, pendant un match ou hors carrière Monde.
//
//  - forme : 5 derniers résultats de chaque club cette saison (V, N, D), du plus ancien au plus récent ;
//  - forces : par match, essais marqués et points encaissés ; touches et mêlées gagnées (en %), sur la saison
//    en cours (`S.history`, toutes compétitions), ou sur la saison passée pour les deux clubs tant que l'un
//    d'eux n'a pas encore joué ; null sans aucun match ;
//  - confrontations : bilan du club du manager face à l'adversaire et 5 dernières rencontres (toutes saisons) ;
//  - aSurveiller : 3 adversaires du XV type (club-sheet.cjs), choisis sur leurs totaux de saison
//    (`S.matchNotes`, match-notes.cjs) : réussite au but, franchissements, ballons grattés, plaquages, essais ;
//    début de saison sans statistiques : leur XV probable (source « probable »), sans chiffre inventé ;
//  - planAdverse : dès la veille, le style d'attaque probable de l'adversaire et sa raison principale, lu par notre
//    staff (peut se tromper) ; null avant l'annonce météo ;
//  - gabi : une phrase et trois clés du match, tirées du plan adverse, de la météo annoncée, des forces et des
//    joueurs à surveiller.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const state=()=>typeof S==='undefined'?null:S;
 const POSTES=['pilier gauche','talonneur','pilier droit','deuxième ligne','deuxième ligne','troisième ligne aile','troisième ligne aile','troisième ligne centre','demi de mêlée','ouvreur','ailier','centre','centre','ailier','arrière'];
 const MIN_MATCHS=2,MIN_TENTATIVES=6;
 const virgule=(x,d=1)=>(Math.round(x*10**d)/10**d).toFixed(d).replace('.',',');
 const issue=(r,id)=>{const i=r.pair.indexOf(id),a=r.score[i],b=r.score[1-i];return a>b?'V':a<b?'D':'N';};
 const ordre=(a,b)=>(a.season??0)-(b.season??0)||String(a.date||'').localeCompare(String(b.date||''))||String(a.fixtureId||'').localeCompare(String(b.fixtureId||''));
 const valide=r=>r&&Array.isArray(r.pair)&&r.pair.length===2&&r.pair[0]!==r.pair[1]&&Array.isArray(r.score)&&r.score.length===2;
 const matchs=(s,id,saison)=>(s.history||[]).filter(r=>valide(r)&&r.pair.includes(id)&&(saison===undefined||(r.season??s.season)===saison)).sort(ordre);
 function fixture(s){
  if(!s||!s.worldMode||s.live||s.worldMode.resultConfirmed||typeof CDWorldCareer==='undefined'||typeof CDWorldCareer.userFixture!=='function')return null;
  try{const f=CDWorldCareer.matchFixture(s);return f&&f.homeId!=null&&f.awayId!=null?f:null;}catch(e){return null;}
 }
 function forme(s,id){return matchs(s,id,s.season).slice(-5).map(r=>issue(r,id));}
 function totaux(s,id,saison){
  const ms=matchs(s,id,saison);if(!ms.length)return null;
  let essais=0,contre=0,t=0,tg=0,m=0,mg=0;
  for(const r of ms){
   const i=r.pair.indexOf(id),st=Array.isArray(r.stats)?r.stats[i]||{}:{};
   essais+=Array.isArray(r.tries)?Number(r.tries[i])||0:0;contre+=Number(r.score[1-i])||0;
   t+=Number(st.lineouts)||0;tg+=Number(st.lineoutsWon)||0;m+=Number(st.scrums)||0;mg+=Number(st.scrumsWon)||0;
  }
  const n=ms.length;
  return {matchs:n,essais:Math.round(essais/n*10)/10,encaisses:Math.round(contre/n*10)/10,touches:t>0?Math.round(tg/t*100):null,melees:m>0?Math.round(mg/m*100):null};
 }
 function forces(s,pair){
  for(const saison of [s.season,s.season-1]){
   if(saison<1)break;
   const rows=pair.map(id=>totaux(s,id,saison));
   if(rows.every(Boolean))return {saison:saison===s.season?'en cours':'passée',equipes:rows};
  }
  return null;
 }
 // Toutes les saisons : `S.history` est vidé à chaque intersaison, le bilan vient donc des cumuls conservés (registre
 // interclubs et archive de la fiche club, club-sheet.cjs). Lecture seule.
 function duels(s,own,adv,limite,historique){
  const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet'):null;
  const b=d.faceAFace(s,own,adv,historique||s.history||[],limite);
  return {joues:b.played,victoires:b.won,nuls:b.drawn,defaites:b.lost,derniers:b.last.map(r=>{
   const domicile=r.home===true&&!r.neutral,neutre=!!r.neutral,exterieur=!domicile&&!neutre;
   return {fixtureId:r.fixtureId==null?null:String(r.fixtureId),date:r.date??null,saison:r.season??s.season,domicile,neutre,
    stade:neutre?null:s.clubs[domicile?own:adv]?.stadium||null,score:exterieur?[r.against,r.for]:[r.for,r.against],pour:Number(r.for)||0,contre:Number(r.against)||0,issue:r.outcome};
  })};
 }
 const confrontations=(s,own,adv)=>duels(s,own,adv,5);
 function xv(s,club){
  try{const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet'):null;if(d&&typeof d.xvType==='function')return d.xvType(s,club);}catch(e){}
  return null;
 }
 // Catégories dans l'ordre de choix ; chaque joueur n'apparaît qu'une fois.
 const CATEGORIES=[
  {id:'buteur',role:'buteur',valeur:j=>j.length>13&&j[13]>=MIN_TENTATIVES?j[12]/j[13]+j[13]/1000:null,chiffre:j=>Math.round(j[12]/j[13]*100)+' %',detail:'réussite au but'},
  {id:'franchissements',role:'franchissements',valeur:j=>j.length>8&&j[8]/j[0]>=.5?j[8]/j[0]:null,chiffre:j=>virgule(j[8]/j[0])+' / m',detail:'franchissements par match'},
  {id:'grattages',role:'grattages',valeur:j=>j.length>11&&j[11]/j[0]>=.5?j[11]/j[0]:null,chiffre:j=>virgule(j[11]/j[0])+' / m',detail:'ballons grattés par match'},
  {id:'plaquages',role:'plaquages',valeur:j=>j[4]/j[0]>=8?j[4]/j[0]:null,chiffre:j=>virgule(j[4]/j[0])+' / m',detail:'plaquages par match'},
  {id:'essais',role:'finisseur',valeur:j=>j[3]>=2?j[3]+j[0]/1000:null,chiffre:j=>j[3]+' essais',detail:'essais cette saison'},
 ];
 function aSurveiller(s,adv){
  const club=s.clubs[adv];if(!club)return {source:'aucune',joueurs:[]};
  const type=xv(s,club),numero=new Map();
  for(const slot of type?.slots||[])if(slot.id!=null)numero.set(String(slot.id),slot.jersey);
  const dispo=club.players.filter(p=>numero.has(String(p.id))&&!(Number(p.injury)>0)&&!(Number(p.suspension)>0));
  const totaux=s.matchNotes?.saison===s.season?s.matchNotes.joueurs||{}:{};
  const pris=new Set(),choix=[];
  for(const c of CATEGORIES){
   if(choix.length>=3)break;
   let meilleur=null;
   for(const p of dispo){
    const id=String(p.id);if(pris.has(id))continue;
    const j=totaux[id]?.s;if(!Array.isArray(j)||j[0]<MIN_MATCHS)continue;
    const v=c.valeur(j);if(v===null||!Number.isFinite(v))continue;
    if(!meilleur||v>meilleur[1]||v===meilleur[1]&&id<meilleur[0].id)meilleur=[{id,p,j},v];
   }
   if(!meilleur)continue;
   const {id,p,j}=meilleur[0],n=numero.get(id);pris.add(id);
   choix.push({id,name:p.name,numero:n,poste:POSTES[n-1]||String(p.pos||''),categorie:c.id,role:c.role,chiffre:c.chiffre(j),detail:c.detail,matchs:j[0]});
  }
  if(choix.length)return {source:'statistiques',joueurs:choix};
  // Pas encore de statistiques : leur XV probable (ouvreur, demi de mêlée, numéro 8), sans chiffre.
  const probables=[10,9,8].map(n=>[...numero.entries()].find(([,x])=>x===n)).filter(Boolean).map(([id,n])=>{const p=club.players.find(x=>String(x.id)===id);return p?{id,name:p.name,numero:n,poste:POSTES[n-1],categorie:'probable',role:'titulaire probable',chiffre:null,detail:null,matchs:0}:null;}).filter(Boolean);
  return {source:probables.length?'probable':'aucune',joueurs:probables};
 }
 function meteo(s,f){
  try{const m=CDWorldCareer.meteoAnnoncee(s);return m&&m.fixtureId===f.id?m:null;}catch(e){return null;}
 }
 const ventOriente=m=>!!m&&m.vent>0&&[0,1].includes(m.sens)&&(typeof WIND_DIRECTION_RULES==='undefined'||!!WIND_DIRECTION_RULES);
 // Écart de niveau des XV probables (même mesure que la complaisance du moteur), null hors du moteur.
 function ecartNiveau(s,own,adv){
  if(typeof buildSheet!=='function'||typeof teamLevel!=='function')return null;
  try{const niveau=id=>{const c=s.clubs[id];if(!c)return null;const by=new Map(c.players.map(p=>[p.id,p]));const xv=buildSheet(c).lineup.map(x=>by.get(x)).filter(Boolean);return xv.length?teamLevel(xv):null;};
   const a=niveau(own),b=niveau(adv);return a===null||b===null?null:a-b;}catch(e){return null;}
 }
 // Arbitre désigné : mêmes fixtureId et competitionId que le direct (`worldContext.id` / `.competitionId`).
 function arbitre(f){
  if(typeof arbitreDuMatch!=='function')return null;
  try{const a=arbitreDuMatch(f.id,f.competitionId);return a?{nom:a.nom,civilite:a.civilite||'M.',pays:a.pays,rucks:a.rucks,melee:a.melee,horsJeu:a.horsJeu,cartons:a.cartons,resume:a.resume}:null;}catch(e){return null;}
 }
 // ---- Plan de jeu probable de l'adversaire (18/11/2026, suite de #906, docs/top14-dispute-20261117.md §16) ----
 // Dès la veille (météo annoncée), le staff lit le style d'attaque que l'IA adverse choisira au coup d'envoi : même
 // calcul que le moteur (opposition.js : managerSheet, styleScores, chooseManagerStyle), avec notre feuille actuelle
 // en face et ses internationaux retenus. La lecture peut se tromper, comme un vrai staff : l'analyste vidéo (à
 // défaut l'adjoint) se trompe d'autant plus souvent qu'il est peu compétent, que les deux meilleurs styles sont
 // proches, et en Classique (en Expert, l'IA est cohérente donc lisible) : de 42 % (analyste faible, choix serré) à
 // 1 % (très bon analyste, choix net, Expert). Erreur = annonce du deuxième style, tirée
 // d'une empreinte (analyste, rencontre) : stable d'une projection à l'autre, sans aléa du jeu. Rien n'est annoncé
 // pendant le match (fixture() rend null dès S.live).
 const PLAN=Object.freeze({
  erreur:{max:.3,min:.08,niveauMin:45,niveauMax:85,expert:.25,serre:2,serreFacteur:1.4,net:5,netFacteur:.5},
  confiance:{sur:5,probable:2,niveauSur:65},
  titres:{conquete:'Ils vont jouer au près',large:'Ils vont jouer au large',occupation:'Ils vont occuper au pied',equilibre:'Ils vont varier le jeu'},
  raisons:{
   conquete:{duel:'leurs avants dominent les nôtres',meteo:'la pluie annoncée les pousse devant',contexte:'en outsiders, ils fermeront le jeu',identite:'c’est l’identité de leur club',qualites:'leurs avants sont leur point fort'},
   large:{duel:'leurs trois-quarts prennent le dessus sur notre défense',contexte:'favoris, ils voudront mettre du rythme',identite:'c’est l’identité de leur club',qualites:'leurs arrières vont vite'},
   occupation:{duel:'leur jeu au pied est meilleur que le nôtre',meteo:'la pluie annoncée ferme le jeu à la main',contexte:'en outsiders, ils joueront dans notre camp',usure:'leur XV est fatigué, ils économiseront les courses',europe:'ils sortent d’une semaine européenne et ménagent leurs jambes',identite:'c’est l’identité de leur club',qualites:'ils ont du pied et du sang-froid'},
   equilibre:{meteo:'le vent annoncé gêne leur jeu au pied',identite:'c’est l’identité de leur club',qualites:'aucun rapport de forces net, ils varieront'}
  },
  contres:{
   conquete:{conseil:'aligne ta meilleure première ligne et tes sauteurs',action:'composition',libelle:'Ouvrir la composition'},
   large:{conseil:'une défense glissée prudente protège les extérieurs',action:'consignes',libelle:'Régler les consignes'},
   occupation:{conseil:'un arrière et des ailiers sûrs sous les ballons hauts',action:'composition',libelle:'Ouvrir la composition'},
   equilibre:{conseil:'garde ton plan et gagne les collisions',action:'consignes',libelle:'Régler les consignes'}
  }
 });
 const empreinte=x=>{let h=2166136261;for(const c of String(x))h=Math.imul(h^c.charCodeAt(0),16777619);return h>>>0;};
 // Lecteur du match : meilleur analyste vidéo du club, à défaut l'adjoint, à défaut un staff moyen (sans nom).
 function lecteur(s,own){
  const gens=s.staffCareer?.version===1&&Array.isArray(s.staffCareer.people)?s.staffCareer.people.flat():[];
  const actifs=gens.filter(p=>p&&p.clubId===own&&Number.isFinite(p.level)&&(p.contractEnd==null||p.contractEnd>=s.season));
  const meilleur=role=>actifs.filter(p=>p.role===role).sort((a,b)=>b.level-a.level||(a.id<b.id?-1:a.id>b.id?1:0))[0];
  const p=meilleur('analyst')||meilleur('assistant');
  return p?{id:String(p.id),nom:p.name||null,role:p.role==='analyst'?'analyste vidéo':'adjoint',niveau:(typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'tactique',s):p.level),fiable:(typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'analyse',s):p.level)}:{id:'club:'+own,nom:null,role:'staff',niveau:60,fiable:60};
 }
 // Passé du manager (passe-manager.cjs) : part gardée du risque d'erreur, 0 contre l'équipe de son ancien coéquipier.
 const duPasse=(s,adv)=>typeof nativeSystems==='undefined'?1:(s.passeManager?nativeSystems.domain('passeManager').lecture(s,adv):1)*(s.attributsManager?nativeSystems.domain('attributsManager').lecture(s):1);
 const pret=()=>typeof managerSheet==='function'&&typeof styleScores==='function'&&typeof chooseManagerStyle==='function'&&typeof managerStyle==='function'&&typeof buildSheet==='function';
 // weather : libellé du moteur (« Pluie », « Vent »…) ; par défaut, la météo annoncée de cette rencontre. controle
 // (tests, mesures) : ajoute `reel`, le style que l'IA retiendrait si notre feuille ne bouge plus ; jamais projeté.
 function planAdverse(s,f,weather,controle=false){
  try{if(!s||!f||s.live||!pret())return null;}catch(e){return null;}
  const own=s.club,pair=[f.homeId,f.awayId];if(!pair.includes(own))return null;
  const adv=pair.find(id=>id!==own),base=s.clubs[adv],nous=s.clubs[own];if(!base||!nous)return null;
  if(weather===undefined){const m=meteo(s,f);if(!m)return null;weather=m.weather;}
  const level=s.difficulty||'classique';
  try{
   const libere=id=>{try{return typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.clubReleaseOn==='function'&&!!CDWorldCareer.clubReleaseOn(s,id,f.date);}catch(e){return false;}};
   const c={...base,players:base.players.filter(p=>!libere(p.id))};
   const notreXV=(Array.isArray(s.lineup)?s.lineup:[]).filter(Boolean);
   const cond=(club,ids)=>{const ps=ids.map(id=>club.players.find(p=>p.id===id)).filter(Boolean);return ps.length?ps.reduce((n,p)=>n+(conditionSemaineBase(p)??100),0)/ps.length:100;};
   const europe=typeof europeAutour==='function'?!!europeAutour(f,adv):false;
   const ctxDe=ids=>({opp:nous,oppIds:notreXV,gap:(c.base??0)-(nous.base??0),fatigue:cond(c,ids)-cond(nous,notreXV),europe});
   const feuille=managerSheet(c,nous,weather,level,europe,ctxDe(buildSheet(c).lineup));
   const ids=feuille.lineup.filter(Boolean),ctx=ctxDe(ids);
   const style=chooseManagerStyle(c,ids,weather,level,ctx);
   const notes=level==='decouverte'?null:styleScores(c,ids,weather,ctx,level);
   const classe=notes?Object.entries(notes).sort((a,b)=>b[1]-a[1]):[[style,0]];
   const ecart=classe.length>1?classe[0][1]-classe[1][1]:99;
   // Lecture du staff : fiable en Découverte (identité fixe), presque en Expert, moins sûre en Classique.
   const qui=lecteur(s,own),E=PLAN.erreur,connu=duPasse(s,adv)===0;
   let chance=0;
   if(level!=='decouverte'&&classe.length>1){
    const t=Math.min(1,Math.max(0,(qui.niveau-E.niveauMin)/(E.niveauMax-E.niveauMin)));
    chance=(E.max+(E.min-E.max)*t)*(ecart<E.serre?E.serreFacteur:ecart>=E.net?E.netFacteur:1)*(level==='expert'?E.expert:1)*duPasse(s,adv);
   }
   const trompe=chance>0&&empreinte(qui.id+'|'+f.id+'|plan')/4294967296<chance;
   const annonce=trompe?classe[1][0]:style;
   // Raison : le facteur dont le retrait creuse le plus l'avance du style annoncé (contrefactuel du même calcul).
   const avance=n=>n[annonce]-Math.max(...Object.entries(n).filter(([k])=>k!==annonce).map(([,v])=>v));
   let raison='qualites';
   if(level==='decouverte')raison='identite';
   else{
    const ref=avance(notes),poids={};
    poids.duel=ref-avance(styleScores(c,ids,weather,{...ctx,oppIds:[]},level));
    poids.meteo=ref-avance(styleScores(c,ids,null,ctx,level));
    poids.contexte=ref-avance(styleScores(c,ids,weather,{...ctx,gap:0},level));
    const usure=ref-avance(styleScores(c,ids,weather,{...ctx,fatigue:0,europe:false},level));
    poids[ctx.europe?'europe':'usure']=usure;
    poids.identite=managerStyle(c.id)===annonce?5:0;
    const R=PLAN.raisons[annonce];
    const top=Object.entries(poids).filter(([k,v])=>R[k]&&v>.5).sort((a,b)=>b[1]-a[1]||(a[0]<b[0]?-1:1))[0];
    if(top)raison=top[0];
   }
   const C=PLAN.confiance;
   const confiance=level==='decouverte'||connu||ecart>=C.sur&&(qui.fiable>=C.niveauSur||level==='expert')?'sure':ecart>=C.probable?'probable':'incertaine';
   const contre=PLAN.contres[annonce];
   const out={style:annonce,titre:PLAN.titres[annonce],raison:PLAN.raisons[annonce][raison],cle:raison,confiance,
    lecteur:{nom:qui.nom,role:qui.role},conseil:contre.conseil,action:contre.action,libelle:contre.libelle};
   if(controle)Object.assign(out,{reel:style,chance:Math.round(chance*1000)/1000,ecart:Math.round(ecart*100)/100});
   return out;
  }catch(e){return null;}
 }
 function gabi(s,f,own,adv,data){
  const nous=[f.homeId,f.awayId].indexOf(own),eux=1-nous,cles=[];
  const ajoute=(id,priorite,titre,detail)=>cles.push({id,priorite,titre,detail});
  const plan=data.planAdverse;
  // Le plan probable passe avant tout sauf un vent fort : c'est ce que le manager doit préparer.
  if(plan)ajoute('plan-adverse',90,plan.titre,plan.raison+(plan.confiance==='incertaine'?' (lecture incertaine)':''));
  for(const c of data.clesEnPlus||[])ajoute(c.id,c.priorite,c.titre,c.detail);
  const m=data.meteo!==undefined?data.meteo:meteo(s,f);
  if(ventOriente(m)){
   const fort=m.vent===2?10:0;
   if(m.sens===nous){ajoute('vent-dos',88+fort,'Marquer tôt avec le vent','il est dans notre dos en 1re période');ajoute('vent-face-2',62+fort,'Tenir après la pause','le vent nous fera face en 2e période');}
   else{ajoute('vent-face',88+fort,'Tenir le score face au vent','prends les points faciles, joue la touche');ajoute('vent-dos-2',62+fort,'Accélérer après la pause','le vent passe dans notre dos');}
  }
  if(m&&m.pluie>0)ajoute('pluie',80+(m.pluie===2?8:0),m.pluie===2?'Avancer devant sur une pelouse lourde':'Jouer simple sous la pluie',m.pluie===2?'ballon porté, jeu au pied, peu de passes':'peu de passes, conquête et jeu au pied');
  if(m&&m.chaleur>0)ajoute('chaleur',72,'Gérer l’effort dans la chaleur','fais entrer ton banc plus tôt');
  const buteur=data.aSurveiller.joueurs.find(x=>x.categorie==='buteur');
  if(buteur&&parseInt(buteur.chiffre,10)>=75)ajoute('discipline',76,'Zéro pénalité dans nos 40',buteur.name+' réussit '+buteur.chiffre+' au but');
  const franchisseur=data.aSurveiller.joueurs.find(x=>x.categorie==='franchissements');
  if(franchisseur)ajoute('franchisseur',58,'Couper '+franchisseur.name,franchisseur.chiffre.replace(' / m','')+' franchissements par match');
  const fo=data.forces;
  if(fo){
   const a=fo.equipes[nous],b=fo.equipes[eux];
   if(b.essais>=3)ajoute('essais',64,'Fermer les extérieurs','ils marquent '+virgule(b.essais)+' essais par match');
   if(b.encaisses>=25)ajoute('rythme',56,'Mettre du rythme','ils encaissent '+virgule(b.encaisses,0)+' points par match');
   if(a.touches!==null&&b.touches!==null&&a.touches-b.touches>=5)ajoute('touche',52,'Jouer sur notre touche',a.touches+' % de touches gagnées contre '+b.touches+' %');
   if(a.touches!==null&&b.touches!==null&&b.touches-a.touches>=5)ajoute('touche-secu',54,'Sécuriser nos lancers','leur touche gagne '+b.touches+' %, la nôtre '+a.touches+' %');
   if(a.melees!==null&&b.melees!==null&&a.melees-b.melees>=5)ajoute('melee',50,'Pousser en mêlée',a.melees+' % de mêlées gagnées contre '+b.melees+' %');
   if(a.melees!==null&&b.melees!==null&&b.melees-a.melees>=5)ajoute('melee-tenir',53,'Tenir en mêlée','leur mêlée gagne '+b.melees+' % de ses introductions');
  }
  // Complaisance (tactical-plans.js, RELACHEMENT) : gros favori → risque de jour sans, qu'une causerie exigeante annule.
  const ecart=data.ecart!==undefined?data.ecart:ecartNiveau(s,own,adv);
  if(ecart!==null&&typeof RELACHEMENT!=='undefined'&&ecart>=RELACHEMENT.seuil)ajoute('relachement',84,'Pas de relâchement','on est favoris : causerie exigeante avant le coup d’envoi');
  const leur=data.forme[eux]||[],victoires=leur.filter(x=>x==='V').length;
  if(leur.length>=4&&victoires>=4)ajoute('dynamique',48,'Casser leur dynamique',victoires+' victoires sur leurs '+leur.length+' derniers matchs');
  const ar=data.arbitre;
  if(ar&&ar.rucks>=4)ajoute('arbitre-rucks',66,(ar.civilite||'M.')+' '+ar.nom.split(' ').slice(1).join(' ')+' siffle beaucoup les rucks','on évite de contester chaque ruck');
  ajoute('collisions',20,'Gagner les collisions','avancer sur chaque impact');
  ajoute('plan',10,'Respecter le plan de jeu','patience et discipline');
  ajoute('depart',15,'Réussir les 20 premières minutes','le premier temps fort donne le ton');
  cles.sort((x,y)=>y.priorite-x.priorite||(x.id<y.id?-1:1));
  // Deux clés « 1re/2e période » du même vent : la seconde n'a de sens qu'avec la première.
  const retenues=[];for(const c of cles){if(retenues.length>=3)break;if(c.id.endsWith('-2')&&!retenues.some(x=>x.id.startsWith('vent-')))continue;retenues.push(c);}
  let phrase='';
  const rang=data.rangs[eux];
  if(data.phrase)phrase=data.phrase;
  else if(fo&&rang)phrase='Ils sont '+(rang===1?'1ers':rang+'es')+' et prennent '+virgule(fo.equipes[eux].encaisses,0)+' points par match.';
  else if(fo)phrase='Ils marquent '+virgule(fo.equipes[eux].essais)+' essais et prennent '+virgule(fo.equipes[eux].encaisses,0)+' points par match.';
  else if(leur.length)phrase='Ils restent sur '+victoires+' victoire'+(victoires>1?'s':'')+' en '+leur.length+' match'+(leur.length>1?'s':'')+'.';
  else phrase='Premier match de la saison pour eux comme pour nous.';
  return {phrase:phrase+' Trois clés pour moi :',cles:retenues.map(({titre,detail})=>({titre,detail}))};
 }
 // Mot de Gabi pour le match de la sélection dirigée (international-native.cjs, directProjection) : mêmes clés que le
 // club (météo de la rencontre, clés de toujours), plus ce que le staff sait d'une sélection : la condition des
 // convoqués et le rang mondial des deux sélections. `r` = model.next (forme du contrat), `convoques` = lignes de
 // international.squad, `classement` = international.rankings. Lecture seule, sans tirage.
 const ORDINAL=n=>n===1?'1ers':n+'es';
 function gabiSelection(s,{r,meteo:m=null,convoques=[],classement=[]}={}){
  if(!r||!r.international)return null;
  const nation=r.international.nation,adverse=r.international.opponent;
  const nous=r.home?.nation===nation?0:1;
  const f={id:r.international.fixtureId,competitionId:r.international.competitionId,homeId:nous===0?'nous':'eux',awayId:nous===0?'eux':'nous'};
  const plus=[];
  const joueurs=convoques.filter(p=>p&&!p.nationalReserve);
  const fatigues=joueurs.filter(p=>!(p.injury>0)&&Number(p.condition)<85).length;
  if(fatigues>=3)plus.push({id:'fraicheur',priorite:70,titre:'Ménager les organismes',detail:fatigues+' convoqués sous 85 % de condition'});
  const rang=id=>classement.find(x=>x&&x.nation===id)?.rank??null,a=rang(nation),b=rang(adverse);
  const nom=r[nous===0?'away':'home']?.name||adverse;
  if(a&&b&&b<a)plus.push({id:'outsider',priorite:74,titre:'Les faire douter tôt',detail:nom+' est '+(b===1?'1re':b+'e')+' nation mondiale'});
  if(a&&b&&b-a>=5)plus.push({id:'relachement',priorite:84,titre:'Pas de relâchement',detail:'on est favoris, ils n’ont rien à perdre'});
  const phrase=a&&b?'Ils sont '+ORDINAL(b)+' mondiaux, nous '+ORDINAL(a)+'.':'On prépare ce match ensemble.';
  return gabi(s,f,'nous','eux',{planAdverse:null,aSurveiller:{joueurs:[]},forces:null,forme:[[],[]],rangs:[null,null],arbitre:null,
   meteo:m,ecart:null,clesEnPlus:plus,phrase});
 }
 function rangs(s,pair){
  return pair.map(id=>{
   try{
    const W=CDWorldCareer,lg=W.leagueId(s,id),table=W.ranked(s,lg);
    if(!Array.isArray(table)||!table.some(x=>x.played>0))return null;
    const i=table.findIndex(x=>x.id===id);return i>=0?i+1:null;
   }catch(e){return null;}
  });
 }
 function project(){
  const s=state(),f=fixture(s);if(!f)return null;
  const own=s.club,pair=[f.homeId,f.awayId];if(!pair.includes(own))return null;
  const adv=pair.find(id=>id!==own);
  const data={fixtureId:f.id,forme:pair.map(id=>forme(s,id)),forces:forces(s,pair),confrontations:confrontations(s,own,adv),aSurveiller:aSurveiller(s,adv),rangs:rangs(s,pair)};
  // Les cinq derniers matchs de chaque club : identifiant, date, adversaire et score de son point de vue (pour, contre) ; chaque pastille de forme ouvre son match.
  data.formeMatchs=pair.map(id=>matchs(s,id,s.season).slice(-5).map(r=>{const i=r.pair.indexOf(id);return {fixtureId:r.fixtureId==null?null:String(r.fixtureId),date:r.date||null,issue:issue(r,id),adversaire:r.pair[1-i],pour:Number(r.score[i])||0,contre:Number(r.score[1-i])||0,domicile:i===0&&!r.neutral,neutre:!!r.neutral};}));
  // Leurs attributs se voient toujours (Léo, 01/01/2027) : même ligne que la fiche de leur club, sous la connaissance du joueur.
  const fiches=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet')?.lignesNiveau?.(s,data.aSurveiller.joueurs.map(j=>[j.id,adv])):null;
  if(fiches&&Object.keys(fiches).length)data.fichesAdverses=Object.values(fiches);
  data.arbitre=arbitre(f);
  data.planAdverse=planAdverse(s,f);
  data.gabi=gabi(s,f,own,adv,data);
  delete data.rangs;
  return data;
 }
 // ---- Page d'une rencontre (Compétitions > un match, 07/12/2026) -------------------------------------------------
 // Commande de lecture `match_sheet` (worker.cjs) : n'importe quelle rencontre de la saison (à venir ou jouée), de
 // notre club ou entre deux autres. Rien n'est écrit ni tiré ; une donnée que le jeu n'a pas vaut null.
 const DUELS_PAGE=9;
 const journee=id=>{const m=/:league:(?:[^:]+:)?(\d+):\d+$/.exec(String(id||''));return m?Number(m[1])+1:null;};
 // Statistiques réellement mesurées d'une rencontre jouée : [clé, domicile, extérieur, tentatives dom., tentatives ext.].
 // Essai de pénalité : sans tentative, retiré des transformations ; drops : comptés avec les buts, retirés des pénalités.
 function mesures(r){
  const st=Array.isArray(r.stats)&&r.stats.length===2&&r.stats.every(x=>x&&typeof x==='object')?r.stats:null;
  const n=x=>Number.isFinite(x)&&x>=0?x:null,lignes=[];
  const ajoute=(cle,valeurs,sur)=>{if(valeurs.every(v=>v!==null)&&(!sur||sur.every(v=>v!==null)))lignes.push([cle,valeurs[0],valeurs[1],sur?sur[0]:null,sur?sur[1]:null]);};
  if(Array.isArray(r.tries))ajoute('essais',r.tries.map(n));
  if(!st)return lignes;
  const net=(x,cle,retire)=>n(x[cle])===null?null:Math.max(0,x[cle]-(Number(x[retire])||0));
  const part=cle=>{const t=st.map(x=>n(x[cle]));if(t.some(v=>v===null)||!(t[0]+t[1]>0))return;const a=Math.round(100*t[0]/(t[0]+t[1]));lignes.push([cle,a,100-a,null,null]);};
  ajoute('transformations',st.map(x=>net(x,'conversions','penaltyTries')),st.map(x=>net(x,'conversionAttempts','penaltyTries')));
  ajoute('butsPenalite',st.map(x=>net(x,'goals','drops')),st.map(x=>net(x,'goalAttempts','dropAttempts')));
  if(st.some(x=>Number(x.dropAttempts)>0))ajoute('drops',st.map(x=>Number(x.drops)||0),st.map(x=>Number(x.dropAttempts)||0));
  part('possession');part('territory');
  ajoute('melees',st.map(x=>n(x.scrumsWon)),st.map(x=>n(x.scrums)));
  ajoute('touches',st.map(x=>n(x.lineoutsWon)),st.map(x=>n(x.lineouts)));
  ajoute('penalites',st.map(x=>n(x.penalties)));
  ajoute('jaunes',st.map(x=>n(x.yellows)));
  return lignes;
 }
 function rencontre(fixtureId){
  const s=state();if(!s||!s.worldMode||typeof fixtureId!=='string'||!fixtureId)return null;
  const clubs=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet'):null;if(!clubs)return null;
  const f=(s.worldMode.fixtures||[]).find(x=>x.id===fixtureId)||null;
  // Entre la validation du résultat et la clôture de la semaine, il est encore dans le direct (comme club-sheet.cjs).
  let historique=s.history||[];
  const confirme=s.worldMode.resultConfirmed===true&&s.live?.finished?s.live.worldContext:null;
  if(confirme&&!historique.some(r=>r.fixtureId===confirme.id)){
   try{historique=historique.concat({...CDWorldCareer.multiplex(s).live(),fixtureId:confirme.id,date:confirme.date,competitionId:confirme.competitionId,phase:confirme.phase,neutral:confirme.neutral,season:s.season});}catch(e){}
  }
  const r=historique.find(x=>x.fixtureId===fixtureId&&valide(x))||null;
  const pair=r?r.pair.slice():f&&f.homeId!=null&&f.awayId!=null?[f.homeId,f.awayId]:null;
  if(!pair||pair.some(id=>!s.clubs[id]))return null;
  const pov=pair.includes(s.club)?s.club:pair[0],autre=pair.find(id=>id!==pov);
  const avant={...s,history:historique};
  const bilan=duels(s,pov,autre,DUELS_PAGE,historique);
  const forme=pair.map(id=>matchs(avant,id,s.season).slice(-5).map(m=>{const i=m.pair.indexOf(id);
   return {fixtureId:m.fixtureId==null?null:String(m.fixtureId),date:m.date||null,issue:issue(m,id),adversaire:m.pair[1-i],pour:Number(m.score[i])||0,contre:Number(m.score[1-i])||0};}));
  const prochain=fixture(s),suivant=!!prochain&&prochain.id===fixtureId;
  const out={fixtureId,pair,pov,joue:!!r,forme,
   faceAFace:{...bilan,derniers:bilan.derniers.map(d=>({...d,journee:journee(d.fixtureId)}))},
   // Arbitre désigné : le prochain match du manager (comme l'avant-match) ou une rencontre jouée.
   arbitre:null,meteo:null,stats:null,joueurs:null,
   // Stade tel que le calendrier le publie (un résultat de l'historique ne le porte pas, terrain neutre compris).
   stade:f&&typeof nativeWorldVenue==='function'?nativeWorldVenue(f,s.season,s.clubs)??null:null};
  const competitionId=r?.competitionId??f?.competitionId;
  if((r||suivant)&&competitionId!=null)out.arbitre=arbitre({id:fixtureId,competitionId})?.nom??null;
  if(r){
   out.meteo=typeof r.weather==='string'&&r.weather?r.weather:null;
   out.stats=mesures(r);
  }else{
   if(suivant)out.meteo=meteo(s,f||prochain)?.weather??null;
   // Joueurs à suivre : même choix que l'avant-match, pour les deux clubs ; la ligne `joueur` porte de quoi lire le
   // Niveau et le visage (connaissance appliquée ensuite, comme sur la fiche d'un club).
   out.joueurs=pair.map(id=>{
    const lu=aSurveiller(s,id);
    return {source:lu.source,joueurs:lu.joueurs.map(j=>{
     const p=s.clubs[id].players.find(x=>String(x.id)===String(j.id));
     return {...j,joueur:p?{...clubs.ligneNiveau(p),appearanceId:p.appearanceId??null,appearanceBuild:p.appearanceBuild??null,appearanceBankVersion:p.appearanceBankVersion??null,portraitPath:p.portraitPath??null}:null};
    })};
   });
  }
  return out;
 }
 function validate(){return true;}
 function execute(){throw Error('Avant-match : aucune commande.');}
 function installHooks(){return true;}
 return {project,validate,execute,installHooks,rencontre,forme,forces,confrontations,aSurveiller,gabi,gabiSelection,planAdverse,PLAN};
}
module.exports={files,commands,factory};
