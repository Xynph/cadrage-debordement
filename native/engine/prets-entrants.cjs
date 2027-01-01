'use strict';
// Prêts ENTRANTS en cours de saison (validés par Léo le 16/12/2026, règles : captures/prets-entrants/regles.md) : le manager
// emprunte le joueur d'un autre club français (Élite ou deuxième division) pour combler un poste. Règles du moteur seulement,
// l'écran viendra ensuite. Les prêts sortants sont dans prets-pros.cjs, dont ce module reprend divisions, quotas et dates.
//
// Le prêt : demande (joueur, part du salaire payée par nous, durée), réponse immédiate du club prêteur puis du joueur. Accepté,
// le joueur rejoint l'effectif tout de suite ; sa fiche porte NOTRE part de son salaire (masse, plafond et paie de tous les
// écrans suivent) ; le reste demeure dans la masse facturée au prêteur à chaque clôture de semaine (club-budget.cjs,
// budgetSemaine : même barème et mêmes cotisations que s'il jouait chez lui). Aucune indemnité. Son contrat reste au prêteur. Retour à l'échéance,
// au plus tard le 1er juillet. Aucun rappel ni fin anticipée.
//
// S.pretsEntrants n'existe qu'après un premier prêt accepté : sans lui rien n'est lu ni écrit (anciennes sauvegardes et anciens
// journaux identiques). Un refus n'écrit rien. Aucun tirage dans le flux de hasard de la carrière (empreintes seulement).
//
// Sauvegarde : S.pretsEntrants = {version:1, saison, compteur, prets:[{id, joueur, nom, de, vers, saison, jour, duree, fin, part,
//  salaire, salaireMoi, paye, avant:{salary, joinedSeason, joinedRound, formerClub}, statut}], archives:[{saison, prets:[{joueur,
//  nom, de, statut}]}], derniereSemaine?}.
const files=Object.freeze([]),commands=Object.freeze(['pret_entrant_demander']);
function factory(){
 // Choix de jeu à valider par Léo : tous ici.
 const REGLES=Object.freeze({
  // Part du salaire que nous payons (%).
  parts:Object.freeze([25,50,75,100]),
  // Durées proposées : semaines, ou jusqu'à la fin de saison. Retour au plus tard le 1er juillet.
  durees:Object.freeze([4,8,12,'saison']),
  retourMax:'07-01',
  // Dernier jour d'une demande (MM-JJ, saison suivante), comme les prêts sortants.
  dateLimite:'04-06',
  ageMin:18,
  // Rang minimal chez le prêteur (0 = titulaire) : ni titulaire ni première doublure.
  rangMin:2,
  // Part minimale exigée : le 3e à son poste, puis les suivants ; un jeune est prêté pour jouer, à moindre frais.
  partMinimale:Object.freeze({troisieme:75,autres:50,ageJeune:21,remiseJeune:25}),
  // Part des clubs qui comptent sur le joueur et ne le prêtent pas de la saison (sur 100).
  refusCompte:25,
  // Le joueur refuse de venir pour être encore 3e à son poste chez nous, à partir de cet âge.
  joueur:Object.freeze({ageRefusBanc:24,rangRefus:2}),
  // Note estimée par notre recruteur (joueur jamais observé) : écart maximal, en points de Niveau (2 points = un cran de
  // lettre), selon le niveau de notre meilleur recruteur ; entre les deux, en proportion ; sans recruteur, le plus grand.
  estimation:Object.freeze({bon:Object.freeze({niveau:85,erreur:3}),faible:Object.freeze({niveau:45,erreur:9})}),
  maxPrets:60,
  maxArchives:10
 });
 const RAISONS=Object.freeze({
  titulaire:'Il est titulaire chez eux, il ne part pas.',
  doublure:'C’est leur première doublure, ils le gardent.',
  blesses:'Ils ont des blessés à ce poste et ont besoin de lui.',
  compte:'Ils comptent sur lui cette saison.',
  salaire:'Ils veulent que vous preniez une plus grande part de son salaire.',
  temps:'Il veut jouer : il y a trop de monde à son poste chez vous.'
 });
 const VERSION=1,obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const text=x=>typeof x==='string'&&x.length>0&&x.length<=200&&!/[\x00-\x1f]/.test(x);
 const iso=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const check=(ok,msg)=>{if(!ok)throw Error('Prêts entrants : '+msg);};
 const requis=(ok,msg)=>{if(!ok)throw Error(msg);};
 const etat=()=>typeof S!=='undefined'&&S?S:null;
 const hash=value=>{let h=2166136261;for(const c of String(value)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;return h>>>0;};
 const decaler=(jour,n)=>new Date(Date.parse(jour+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
 const sortants=()=>nativeSystems.domain('pretsPros');
 const niveau=p=>typeof niveauMatch==='function'?niveauMatch(p):p.rating||0;
 const auPoste=(q,p)=>typeof naturalSlot==='function'?naturalSlot(q,Math.max(0,POS.indexOf(p.pos))):q.pos===p.pos;
 const apte=p=>!(Number(p.injury)>0);
 // Joueurs du club mieux placés que lui à son poste.
 const devant=(c,p,seulementAptes)=>c.players.filter(q=>q.id!==p.id&&auPoste(q,p)&&niveau(q)>niveau(p)&&(!seulementAptes||apte(q))).length;
 const places=(s,c)=>typeof professionalPlaces==='function'?professionalPlaces(c,s):Math.max(0,42-c.players.length);
 const preteuse=(s,clubId)=>sortants().REGLES.divisionsPreteuses.includes(sortants().division(s,clubId));
 // Saison n : du 1er juillet (2025+n) au 30 juin suivant.
 const limite=s=>(2026+s.season)+'-'+REGLES.dateLimite;
 const retourMax=s=>(2026+s.season)+'-'+REGLES.retourMax;
 const echeance=(s,jour,duree)=>{const max=retourMax(s);if(duree==='saison')return max;const fin=decaler(jour,duree*7);return fin<max?fin:max;};
 const enCours=s=>s?.pretsEntrants?s.pretsEntrants.prets.filter(l=>l.statut==='en-cours'):[];
 const estEntrant=id=>enCours(etat()).some(l=>l.joueur===id);
 // Fiche d'effectif (model.cjs) : d'où il vient, jusqu'à quand, qui paie quoi.
 const pretDe=id=>{const s=etat(),l=enCours(s).find(x=>x.joueur===id);return l?{club:l.de,nomClub:s.clubs[l.de]?.name||'',fin:l.fin,part:l.part,salaire:l.salaire}:null;};

 // ------------------------------------------------------------------ la demande
 function chercher(s,playerId){
  for(const c of s.clubs){const p=c.players.find(x=>x.id===playerId);if(p)return {p,c};}
  return null;
 }
 function engage(s,p){
  return !!p.espoirLoan||!!s.venteJoueurs?.accords?.some(a=>a.playerId===p.id)
   ||typeof preContratSigne==='function'&&!!preContratSigne(p.id)||typeof calRetraite==='function'&&!!calRetraite(p);
 }
 // Ce qui empêche la demande avant toute réponse, hors argent : la raison, ou null. Partagé avec la feuille des candidats.
 function empechement(s,p,c,jour){
  const P=sortants(),moi=s.clubs[s.club];
  if(!P.ouvert(s))return 'Prêts réservés aux clubs d’Élite et de deuxième division.';
  if(jour>limite(s))return 'Date limite des prêts passée.';
  if(c.id===s.club)return 'Ce joueur est déjà au club.';
  if(!preteuse(s,c.id))return 'Aucun prêt possible avec ce club prêteur.';
  if(!apte(p))return 'Ce joueur est blessé.';
  if(!(p.contractEnd>=s.season))return 'Son contrat est terminé.';
  if(!(p.age>=REGLES.ageMin)||engage(s,p))return 'Ce joueur n’est pas disponible.';
  if(!P.eligible(s,P.courant(s),p))return 'Joueur déjà prêté cette saison.';
  if(!(places(s,moi)>0))return 'Effectif complet.';
  if(!P.quotas(s,P.courant(s),c.id,s.club).ok)return 'Quota de prêts atteint.';
  return null;
 }
 // Masse hebdomadaire comptée contre le plafond : celle de la jauge du bandeau (joker médical hors plafond retiré).
 function masseHebdo(s){
  const moi=s.clubs[s.club],masse=typeof budgetMasse==='function'?budgetMasse(moi):moi.players.reduce((n,q)=>n+q.salary,0);
  return masse-(typeof jokerMedicalHorsPlafondHebdo==='function'?jokerMedicalHorsPlafondHebdo(s.club):0);
 }
 const plafondAnnuel=s=>typeof budgetPlafondAnnuel==='function'?budgetPlafondAnnuel(s.clubs[s.club]):null;
 // Ce qui empêche de payer `salaireMoi` par semaine : la raison, ou null.
 function empechementArgent(s,salaireMoi){
  const plafond=plafondAnnuel(s);
  if(plafond!==null&&!((masseHebdo(s)+salaireMoi)*52<=plafond))return 'Plafond salarial dépassé.';
  return typeof a2rRefusRecrue==='function'&&a2rRefusRecrue(salaireMoi)||null;
 }
 // Ce qui empêche la demande, avant toute réponse (lève la raison). `salaireMoi` : notre part hebdomadaire.
 function verifier(s,p,c,salaireMoi,jour){
  const raison=empechement(s,p,c,jour)||empechementArgent(s,salaireMoi);requis(!raison,raison);
 }
 // Le club compte sur lui : fixé pour la saison, jamais montré avant la demande.
 const compte=(s,playerId,clubId)=>hash('pret-entrant|'+(s.careerVariation?.seed||0)+'|'+s.season+'|'+clubId+'|'+playerId)%100<REGLES.refusCompte;
 // Réponse du club prêteur puis du joueur : null s'ils disent oui, sinon le code de la raison.
 function refus(s,p,c,part){
  const rang=devant(c,p,false);
  if(rang===0)return 'titulaire';
  if(rang<REGLES.rangMin)return 'doublure';
  if(devant(c,p,true)<REGLES.rangMin)return 'blesses';
  if(compte(s,p.id,c.id))return 'compte';
  const m=REGLES.partMinimale,mini=(rang===REGLES.rangMin?m.troisieme:m.autres)-(p.age<=m.ageJeune?m.remiseJeune:0);
  if(part<mini)return 'salaire';
  if(p.age>=REGLES.joueur.ageRefusBanc&&devant(s.clubs[s.club],p,true)>=REGLES.joueur.rangRefus)return 'temps';
  return null;
 }
 function creer(s){return s.pretsEntrants={version:VERSION,saison:s.season,compteur:0,prets:[],archives:[]};}
 function archiver(st){
  if(st.prets.length)st.archives.unshift({saison:st.saison,prets:st.prets.map(l=>({joueur:l.joueur,nom:l.nom,de:l.de,statut:l.statut}))});
  st.archives=st.archives.slice(0,REGLES.maxArchives);st.prets=[];
 }
 function ouvrirSaison(s,st){
  if(st.saison===s.season)return;
  check(!st.prets.some(l=>l.statut==='en-cours'),'prêt en cours d’une saison close.');
  archiver(st);st.saison=s.season;
 }
 function journal(s,texte){if(Array.isArray(s.news)){s.news.unshift(texte);s.news=s.news.slice(0,100);}}
 function sansOffres(s,id){
  if(!s.economy)return;
  if(s.economy.listings)delete s.economy.listings[id];
  if(s.economy.offers?.some(o=>o.playerId===id))s.economy.offers=s.economy.offers.filter(o=>o.playerId!==id);
  for(const key of Object.keys(s.economy.talks||{}))if(s.economy.talks[key]?.id===id)delete s.economy.talks[key];
 }
 function demander(s,payload,jour){
  const {playerId,part,duree}=payload||{};
  requis(REGLES.parts.includes(part),'Choisis la part du salaire.');
  requis(REGLES.durees.includes(duree),'Choisis la durée du prêt.');
  const x=chercher(s,playerId);requis(x,'Joueur introuvable.');
  const {p,c}=x,salaire=p.salary,salaireMoi=Math.round(salaire*part/100);
  verifier(s,p,c,salaireMoi,jour);
  const code=refus(s,p,c,part);
  if(code)return {ok:true,accepte:false,code,raison:RAISONS[code],playerId,nom:p.name,club:c.id};
  const st=s.pretsEntrants||creer(s);ouvrirSaison(s,st);
  check(st.prets.length<REGLES.maxPrets,'trop de prêts cette saison.');
  const l={id:'pret-entrant-'+(++st.compteur),joueur:p.id,nom:p.name,de:c.id,vers:s.club,saison:s.season,jour,duree,fin:echeance(s,jour,duree),part,salaire,salaireMoi,paye:0,
   avant:{salary:salaire,contractEnd:p.contractEnd,joinedSeason:p.joinedSeason??null,joinedRound:p.joinedRound??null,formerClub:p.formerClub??null},statut:'en-cours'};
  c.players=c.players.filter(q=>q.id!==p.id);
  sansOffres(s,p.id);
  p.salary=salaireMoi;p.joinedSeason=s.season;p.joinedRound=s.round;p.formerClub=c.name;
  s.clubs[s.club].players.push(p);
  st.prets.push(l);
  if(typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
  journal(s,p.name+' arrive en prêt de '+c.name+'.');
  return {ok:true,accepte:true,id:l.id,playerId:p.id,nom:p.name,club:c.id,fin:l.fin};
 }

 // ------------------------------------------------------------------ la feuille des candidats (lecture seule)
 // Recrutement › Prêts (commande `prets_entrants_sheet`) : rien n'est écrit, aucun tirage, aucune note vraie du moteur (la
 // frontière de connaissance complète ensuite chaque ligne avec ce que le staff sait, comme au marché ; joueur jamais
 // observé : aucune note, décision de Léo du 17/12/2026).
 function fermeture(s,jour){
  if(s.live||s.phase==='ended')return 'Prêts indisponibles pendant le match ou après la saison.';
  if(jour>limite(s))return 'Date limite des prêts passée.';
  if(!(places(s,s.clubs[s.club])>0))return 'Effectif complet.';
  return null;
 }
 function quotaSaison(s){
  const P=sortants(),autre=s.clubs.find(c=>c.id!==s.club&&preteuse(s,c.id));
  const q=autre?P.quotas(s,P.courant(s),autre.id,s.club):{entrants:0,maxAccueil:0};
  return {pris:q.entrants,max:q.maxAccueil,maxClub:P.REGLES.maxMemePreteur};
 }
 // La note estimée : le Niveau du joueur (celui qu'on découvrira à son arrivée) décalé d'une erreur fixe par carrière et par
 // joueur, d'autant plus grande que le recruteur est faible. Jugement interne du recruteur (recherche ciblée : note minimum,
 // classement de ses propositions) : depuis le 17/12/2026 il ne part plus vers l'écran. Rien d'écrit, aucun tirage.
 function ecartRecruteur(s){
  const {bon,faible}=REGLES.estimation;
  const niveaux=s.staffCareer?.version===1?s.staffCareer.people.flat().filter(p=>p.role==='scout'&&p.clubId===s.club&&Number.isFinite(p.level)&&p.contractEnd>=s.season).map(p=>(typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'niveau',s):p.level)):[];
  const n=Math.min(bon.niveau,Math.max(faible.niveau,...niveaux));
  return faible.erreur+(bon.erreur-faible.erreur)*(n-faible.niveau)/(bon.niveau-faible.niveau);
 }
 // Erreur fixe du recruteur sur ce joueur (par carrière), entre -ecart et +ecart : la même pour toutes ses estimations.
 function erreurEstimee(s,p,ecart=ecartRecruteur(s)){return (hash('pret-estime|jamais-observe|'+(s.careerVariation?.seed||0)+'|'+p.id)/0xffffffff*2-1)*ecart;}
 function noteEstimee(s,p,fiche,ecart){
  const calcule=typeof CDNiveauCalcule!=='undefined'?CDNiveauCalcule.niveauJoueur({...fiche,pos:p.pos})?.niveau:undefined;
  return Math.min(99,Math.max(15,Math.round((Number.isFinite(calcule)?calcule:p.rating)+erreurEstimee(s,p,ecart))));
 }
 // Même estimation pour un joueur seul (recherche ciblée, base des joueurs : recherche-ciblee.cjs).
 function estimer(s,p,ecart=ecartRecruteur(s)){
  const fiche=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(JSON.parse(JSON.stringify(p))):{};
  return noteEstimee(s,p,fiche,ecart);
 }
 // Prêt possible pour ce joueur aujourd'hui (règles de la demande, hors argent et hors réponse) : recherche ciblée.
 const pretPossible=(s,p,c,jour)=>!!c&&!empechement(s,p,c,jour)&&devant(c,p,false)>=REGLES.rangMin;
 // Prêts fermés au club joué aujourd'hui : la raison, ou ''.
 function pretsFermes(s){
  const jour=aujourdhui(s);if(!sortants().ouvert(s))return 'Prêts réservés aux clubs d’Élite et de deuxième division.';
  if(!iso(jour))return 'Date du jour inconnue.';return fermeture(s,jour)||'';
 }
 function ligne(s,p,c,masse){
  const P=sortants(),copie=JSON.parse(JSON.stringify(p)),fiche=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(copie):{};
  // Aucune note estimée vers l'écran (décision de Léo, 17/12/2026) : jamais observé = « — ».
  return {...fiche,
   // Clés absentes quand le joueur n'en a pas (comme l'effectif) : un « null » changerait la banque de visages.
   ...Object.fromEntries(['appearanceId','appearanceBuild','appearanceBankVersion','portraitPath'].filter(k=>p[k]!==undefined&&p[k]!==null).map(k=>[k,p[k]])),
   id:p.id,playerId:p.id,name:p.name,pos:p.pos,age:p.age,condition:p.condition??null,salary:p.salary,clubId:c.id,clubName:c.name,division:P.division(s,c.id),
   // Sa place à son poste chez lui (1 = titulaire).
   rang:devant(c,p,false)+1,clubPris:P.quotas(s,P.courant(s),c.id,s.club).memePreteur,
   parts:REGLES.parts.map(part=>{const montant=Math.round(p.salary*part/100);return {part,montant,masseApres:masse+montant*52,blocage:empechementArgent(s,montant)};})};
 }
 function feuille(payload={}){
  const s=etat(),jour=s?aujourdhui(s):null;
  if(!s||!sortants().ouvert(s)||!iso(jour))return {ouvert:false};
  const moi=s.clubs[s.club],masse=masseHebdo(s)*52,fermee=fermeture(s,jour),quota=quotaSaison(s);
  const examines=[];
  if(!fermee)for(const c of s.clubs)for(const p of c.players)if(!empechement(s,p,c,jour)&&devant(c,p,false)>=REGLES.rangMin)examines.push({p,c});
  const ordre=[...new Set(typeof POS!=='undefined'?POS:s.clubs.flatMap(c=>c.players.map(p=>p.pos)))];
  const blesses=moi.players.filter(p=>!apte(p));
  const postes=ordre.map(pos=>({pos,n:examines.filter(x=>x.p.pos===pos).length,blesses:blesses.filter(p=>p.pos===pos).length}));
  // Sans choix : le poste de notre meilleur blessé, sinon le premier poste qui a des candidats.
  const poste=ordre.includes(payload.poste)?payload.poste
   :[...blesses].sort((a,b)=>niveau(b)-niveau(a)||(a.id<b.id?-1:1)).find(p=>ordre.includes(p.pos))?.pos??postes.find(x=>x.n)?.pos??ordre[0];
  return {ouvert:true,jour,limite:limite(s),fermee:fermee||(quota.max!==null&&quota.pris>=quota.max?'Quota de prêts atteint.':null),quota,masse,plafond:plafondAnnuel(s),
   durees:REGLES.durees.map(duree=>({duree,fin:echeance(s,jour,duree)})),postes,poste,
   blesses:blesses.filter(p=>p.pos===poste).map(p=>({id:p.id,name:p.name,injury:Number(p.injury)})),
   candidats:examines.filter(x=>x.p.pos===poste).map(x=>ligne(s,x.p,x.c,masse))};
 }

 // ------------------------------------------------------------------ retour et paie
 function terminer(s,l){
  const hote=s.clubs[l.vers],p=hote?.players.find(q=>q.id===l.joueur),origine=s.clubs[l.de];
  if(!p||origine.players.some(q=>q.id===l.joueur)){l.statut='interrompu';return false;}
  hote.players=hote.players.filter(q=>q.id!==p.id);
  p.salary=l.avant.salary;p.contractEnd=l.avant.contractEnd;
  for(const k of ['joinedSeason','joinedRound','formerClub']){if(l.avant[k]===null)delete p[k];else p[k]=l.avant[k];}
  origine.players.push(p);l.statut='termine';
  sansOffres(s,p.id);
  if(l.vers===s.club){
   s.lineup=(s.lineup||[]).map(x=>x===p.id?null:x);s.reserves=(s.reserves||[]).map(x=>x===p.id?null:x);
   if(typeof repairSheet==='function')repairSheet();
   if(typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
  }
  journal(s,p.name+' termine son prêt et retourne à '+origine.name+'.');
  return true;
 }
 // Après chaque commande (worker.cjs) : les prêts arrivés à échéance se terminent.
 function observer(s,jour){
  if(!s?.pretsEntrants||!iso(jour)||s.live&&!s.live.finished)return 0;
  let n=0;
  for(const l of enCours(s)){
   // Joueur parti du club d'accueil avant l'échéance : prêt interrompu tout de suite (la carrière reste valide).
   if(!s.clubs[l.vers]?.players.some(p=>p.id===l.joueur)){l.statut='interrompu';continue;}
   if(jour>=l.fin&&terminer(s,l))n++;
  }
  return n;
 }
 // 1er juillet (calendrier-mutations.cjs, avant les fins de contrat) et passage de saison : tout rentre.
 function retours(s){
  const out=[];
  for(const l of enCours(s))if(terminer(s,l))out.push({from:l.de,playerId:l.joueur});
  return out;
 }
 function finSaison(s){
  const st=s.pretsEntrants;if(!obj(st))return false;
  retours(s);archiver(st);st.saison=s.season+1;delete st.derniereSemaine;
  return true;
 }
 // La part de salaire que ce club garde à sa charge pour ses joueurs prêtés, par semaine de contrat (la nôtre est dans
 // notre masse). Comptée tant que le joueur est chez son club d'accueil au moment de la facturation : un seul payeur.
 const pretesPar=(s,clubId)=>enCours(s).filter(l=>l.de===clubId&&s.clubs[l.vers]?.players.some(p=>p.id===l.joueur));
 const masseGardee=(s,clubId)=>pretesPar(s,clubId).reduce((n,l)=>n+l.salaire-l.salaireMoi,0);
 // Trace de ce qui a été facturé (barème : sur les semaines payées de la saison, cotisations comprises).
 function noterPaie(s,clubId,semaines,charges){for(const l of pretesPar(s,clubId))l.paye+=Math.round((l.salaire-l.salaireMoi)*52/semaines*charges);}
 // Carrière sans budget de saison (salaires versés à plat, sans cotisations) : le prêteur verse sa part de la même façon.
 function semaine(s,jour){
  const st=s.pretsEntrants;if(!obj(st)||typeof budgetActif==='function'&&budgetActif())return false;
  const cle=s.season+':'+(s.worldMode?.week??s.round);
  if(st.derniereSemaine===cle)return false;
  st.derniereSemaine=cle;
  for(const l of enCours(s)){
   const montant=l.salaire-l.salaireMoi;if(!(montant>0)||jour>=l.fin)continue;
   s.clubs[l.de].cash-=montant;l.paye+=montant;
  }
  return true;
 }

 // ------------------------------------------------------------------ commandes, lecture, validation
 // Le jour de la barre du haut : pendant l'avant-saison, celui qu'on vit (avant-saison.cjs), pas encore celui de la reprise.
 const aujourdhui=s=>(typeof CDPreseason!=='undefined'?CDPreseason.pending(s)?.today:null)
  ??(typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.calendarToday==='function'?CDWorldCareer.calendarToday(s):null);
 function execute(command,payload){
  check(command==='pret_entrant_demander','commande inconnue.');
  requis(obj(payload)&&Object.keys(payload).every(k=>['playerId','part','duree'].includes(k))&&text(payload.playerId),'Demande de prêt invalide.');
  const s=etat();requis(s&&!s.live&&s.phase!=='ended','Prêts indisponibles pendant le match ou après la saison.');
  const jour=aujourdhui(s);requis(iso(jour),'Date du jour inconnue.');
  return {pretEntrant:demander(s,payload,jour)};
 }
 // Sans état : aucune clé dans le modèle.
 function project(){
  const s=etat(),st=s?.pretsEntrants;if(!obj(st))return undefined;
  return {saison:st.saison,prets:st.prets.map(l=>({id:l.id,joueur:l.joueur,nom:l.nom,club:l.de,nomClub:s.clubs[l.de]?.name||'',depuis:l.jour,fin:l.fin,part:l.part,salaire:l.salaire,salaireMoi:l.salaireMoi,statut:l.statut})),archives:st.archives};
 }
 function validate(s){
  if(!s||s.pretsEntrants===undefined)return true;
  const st=s.pretsEntrants;
  check(obj(st)&&st.version===VERSION&&int(st.saison,1,s.season+1)&&int(st.compteur,0,1e9),'état invalide.');
  check(Object.keys(st).every(k=>['version','saison','compteur','prets','archives','derniereSemaine'].includes(k)),'champs inconnus.');
  check(st.derniereSemaine===undefined||typeof st.derniereSemaine==='string'&&/^\d+:\d+$/.test(st.derniereSemaine),'semaine invalide.');
  const club=id=>int(id,0,s.clubs.length-1),ids=new Set();
  check(Array.isArray(st.prets)&&st.prets.length<=REGLES.maxPrets,'prêts invalides.');
  for(const l of st.prets){
   check(obj(l)&&text(l.id)&&text(l.joueur)&&typeof l.nom==='string'&&club(l.de)&&club(l.vers)&&l.de!==l.vers&&l.saison===st.saison&&iso(l.jour)&&iso(l.fin)&&REGLES.durees.includes(l.duree)&&REGLES.parts.includes(l.part)
    &&int(l.salaire,0,100000)&&int(l.salaireMoi,0,l.salaire)&&Number.isFinite(l.paye)&&l.paye>=0&&obj(l.avant)&&int(l.avant.salary,0,100000)&&['en-cours','termine','interrompu'].includes(l.statut),'prêt invalide.');
   if(l.statut!=='en-cours')continue;
   check(!ids.has(l.joueur),'joueur prêté deux fois.');ids.add(l.joueur);
   check(s.clubs[l.vers].players.some(p=>p.id===l.joueur)&&!s.clubs[l.de].players.some(p=>p.id===l.joueur),'emprunté absent du club d’accueil.');
  }
  check(Array.isArray(st.archives)&&st.archives.length<=REGLES.maxArchives&&st.archives.every(a=>obj(a)&&int(a.saison,1,s.season)&&Array.isArray(a.prets)&&a.prets.length<=REGLES.maxPrets),'archives invalides.');
  return true;
 }
 function installHooks(){
  globalThis.pretEntrantEst=estEntrant;
  globalThis.pretEntrantPret=pretDe;
  globalThis.pretsEntrantsMasse=clubId=>{const s=etat();return s?.pretsEntrants?masseGardee(s,clubId):0;};
  globalThis.pretsEntrantsPaie=(clubId,semaines,charges)=>{const s=etat();if(s?.pretsEntrants)noterPaie(s,clubId,semaines,charges);};
  globalThis.pretsEntrantsRetours=()=>{const s=etat();return s&&!(s.live&&!s.live.finished)?retours(s):[];};
  const train=globalThis.trainWeek;
  if(typeof train==='function'&&!train.__pretsEntrants){
   const wrapped=function(){const s=etat();if(s?.pretsEntrants&&!(s.live&&!s.live.finished)){const jour=aujourdhui(s);if(iso(jour))semaine(s,jour);}return train.apply(this,arguments);};
   Object.assign(wrapped,train);wrapped.__pretsEntrants=true;globalThis.trainWeek=wrapped;
  }
  // Fin de saison : les empruntés repartent avant les échéances de contrat.
  const avancer=globalThis.advanceSeason;
  if(typeof avancer==='function'&&!avancer.__pretsEntrants){
   const wrapped=function(){const s=etat();if(s?.pretsEntrants&&s.phase==='ended'&&!s.live)finSaison(s);return avancer.apply(this,arguments);};
   Object.assign(wrapped,avancer);wrapped.__pretsEntrants=true;globalThis.advanceSeason=wrapped;
  }
  return true;
 }
 return {REGLES,project,validate,execute,installHooks,feuille,demander,observer:(s=etat(),jour)=>s?.pretsEntrants?observer(s,jour??aujourdhui(s)):0,retours,finSaison,semaine,estEntrant,estimer,erreurEstimee,ecartRecruteur,pretPossible,pretsFermes,aujourdhui,_tests:{compte}};
}
module.exports={files,commands,factory};
