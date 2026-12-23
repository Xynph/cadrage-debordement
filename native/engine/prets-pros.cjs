'use strict';
// Prêts de joueurs professionnels sortants (cadrage du 07/12/2026, prompts/CADRAGE-prets-20261207.md) : règles du
// moteur seulement, sans écran. Carrière Monde, club joué en Élite ou en deuxième division française.
//
// Règle réelle 2026-27 (LNR Livre 4 art. 4049 à 4056, CCRP art. 2.4.2, RG FFR art. 259, lus le 07/12/2026) :
//  - tout joueur professionnel sous contrat, sans limite d'âge, vers un club français (Élite, deuxième division,
//    Nationale ; la Nationale 2 n'existe pas dans le jeu) ; un seul prêt par joueur et par saison ; prêt jusqu'à la
//    fin de la saison ;
//  - quotas par saison : l'Élite prête 8 et accueille 6, la deuxième division prête 6 et accueille 8 ; 3 joueurs au
//    plus du même prêteur dans un même club ; les prêts vers la Nationale ne comptent pas dans les prêts sortants ;
//  - dates : prêt conclu au plus tard le 6 avril (31 mars vers la Nationale) ;
//  - salaire : le club d'accueil l'emploie et le paie ; le prêteur peut en rembourser une part ; le salaire du joueur ne
//    change pas ; aucune indemnité (prêt sans but lucratif) ;
//  - retours : allers-retours permis si les divisions diffèrent (ou entre deux clubs de deuxième division), avec
//    l'accord des trois à chaque fois (clause de rappel écrite au départ = accord du club d'accueil ; le joueur
//    accepte) ; entre deux clubs d'Élite, seulement pendant les doublons et si c'est écrit au départ (le joker médical
//    reste hors de ce module) ; Nationale : jusqu'au 31 mars.
//
// En jeu depuis l'onglet Effectif › Prêts (maquette B, 08/12/2026) : un joueur déposé sur un club (`pret_pro_conclure`,
// conditions annoncées sur la ligne du club, sans offre à attendre), ou un joueur mis sur la liste des prêts, dont les offres arrivent chaque semaine (22/12/2026).
// Les commandes pret_pro_* portent le marqueur de journal `vPrets` (REGLES.marqueur) : une ligne sans marque les refuse.
// L'état S.pretsPros (version 1) n'existe qu'après un premier prêt : sans lui, aucun relevé, aucun hasard, aucun
// courrier, carrière identique au bit près.
// Le hasard des offres est un hachage déterministe (jamais Math.random ni le flux de la carrière).
//
// `base` : [matchs notés, minutes, matchs du club d'accueil] au départ (suivi de l'onglet).
// Sauvegarde : S.pretsPros = {version:1, saison, graine, compteur, liste:[{id, jour}], offres:[{id, joueur, club,
//  jour, expire, temps, partAccueil, interet, statut, raison?}], prets:[{id, joueur, nom, de, vers, saison, jour, temps,
//  partPreteur, rappel, rappelDoublons, statut, allersRetours, doublon, suivi, semaines:[[jour, blessure, forme]],
//  rembourse}], archives:[{saison, prets:[{joueur, nom, vers, statut, allersRetours}]}]}.
const files=Object.freeze([]);
const commands=Object.freeze(['pret_pro_lister','pret_pro_accepter','pret_pro_refuser','pret_pro_rappeler','pret_pro_renvoyer','pret_pro_conclure']);
function factory(){
 // Toutes les constantes de la règle et des choix de jeu, en un seul endroit (questions ouvertes : recommandation du
 // cadrage, prêts entrants et étranger fermés).
 const REGLES=Object.freeze({
  version:1,
  // Marqueur de la ligne de journal qui autorise les commandes (worker.cjs, REGLES_PRETS_JOURNAL).
  marqueur:Object.freeze({cle:'vPrets',version:1}),
  // Questions du cadrage : recommandation suivie (non aux deux).
  pretsEntrants:false,
  etranger:false,
  // Divisions qui prêtent (championnats LNR) et destinations françaises présentes dans le jeu.
  divisionsPreteuses:Object.freeze(['elite','accession']),
  destinations:Object.freeze(['elite','accession','nationale']),
  // Rang des divisions (0 = Élite) : écart pour la réponse du joueur et les allers-retours.
  rangDivision:Object.freeze({elite:0,accession:1,nationale:2}),
  // Quotas par saison (art. 4051 à 4053). Nationale : aucun quota d'accueil publié (null).
  quotaPrets:Object.freeze({elite:8,accession:6}),
  quotaAccueil:Object.freeze({elite:6,accession:8,nationale:null}),
  horsQuotaPrets:Object.freeze(['nationale']),
  maxMemePreteur:3,
  // Dernier jour (MM-JJ, saison suivante) pour conclure un prêt ou rappeler un joueur.
  dateLimite:Object.freeze({elite:'04-06',accession:'04-06',nationale:'03-31'}),
  // Part du salaire remboursée par le prêteur : 0 à 100 %, par pas de 5.
  pasPart:5,
  // Salaire minimum de la division d'accueil : donnée absente du jeu (null = non contrôlé).
  salaireMinimumDivision:null,
  // Offres des clubs : au plus 3 ouvertes par joueur, une nouvelle par semaine, valables 14 jours.
  offres:Object.freeze({maxOuvertes:3,parSemaine:1,dureeJours:14,seuilInteret:60}),
  // Temps de jeu promis selon le rang du joueur à son poste dans le club d'accueil (0 = meilleur) et part du salaire
  // que l'accueil accepte de payer (le prêteur rembourse au moins le reste).
  temps:Object.freeze([
   Object.freeze({id:'titulaire',rang:0,partAccueil:80}),
   Object.freeze({id:'rotation',rang:1,partAccueil:60}),
   Object.freeze({id:'appoint',rang:2,partAccueil:40})
  ]),
  // Clause de rappel : le club d'accueil l'accepte si son intérêt atteint ce seuil (sur 100).
  seuilClauseRappel:75,
  // Réponse du joueur : refuse un temps « appoint » à partir de 24 ans, une descente de deux divisions à partir de 26 ans.
  joueur:Object.freeze({ageRefusAppoint:24,ageRefusDescente:26,descenteRefusee:2}),
  // Retour : le joueur accepte toujours de revenir (aucune donnée pour juger un refus).
  joueurAccepteRappel:true,
  // Relevés du suivi gardés par prêt (une ligne par semaine).
  maxSemaines:60,
  maxArchives:10
 });
 const VERSION=1,obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const text=x=>typeof x==='string'&&x.length>0&&x.length<=200&&!/[\x00-\x1f]/.test(x);
 const iso=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const check=(ok,msg)=>{if(!ok)throw Error('Prêts de pros : '+msg);};
 const etat=()=>typeof S!=='undefined'&&S?S:null;
 const hash=value=>{let h=2166136261;for(const c of String(value)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const decaler=(jour,n)=>new Date(Date.parse(jour+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
 // Saison n : du 1er juillet (2025+n) au 30 juin suivant.
 const limite=(s,division)=>(2026+s.season)+'-'+REGLES.dateLimite[division];
 const niveau=p=>typeof niveauMatch==='function'?niveauMatch(p):p.rating||0;

 // ------------------------------------------------------------------ marqueur, divisions, clubs
 function marque(){return typeof nativeReglesPretsJournal!=='undefined'&&nativeReglesPretsJournal===REGLES.marqueur.version;}
 function division(s,clubId){
  const leagues=s?.worldMode?.leagues;if(!obj(leagues))return null;
  for(const [id,l] of Object.entries(leagues))if(Array.isArray(l?.members)&&l.members.includes(clubId))return id;
  return null;
 }
 const francaise=(s,clubId)=>REGLES.destinations.includes(division(s,clubId));
 function ouvert(s){return !!s&&obj(s.worldMode)&&REGLES.divisionsPreteuses.includes(division(s,s.club));}
 function places(s,c){return typeof professionalPlaces==='function'?professionalPlaces(c,s):Math.max(0,42-c.players.length);}
 // Joueur prêté cette saison par un autre système (centre de formation, clubs de l'ordinateur) : un seul prêt par joueur.
 function autresPrets(s){
  const academy=[s.v78to81,...Object.values(s.nativeAcademy?.offices||{}).map(o=>o?.v78to81)].flatMap(o=>Array.isArray(o?.loans)?o.loans:[]).filter(l=>l.season===s.season).map(l=>({joueur:l.id,de:l.from,vers:l.to}));
  const ia=(Array.isArray(s.clubDirections?.loans)?s.clubDirections.loans:[]).map(l=>({joueur:l.playerId,de:l.from,vers:l.to}));
  // Prêts entrants (prets-entrants.cjs) : comptés dans les mêmes quotas, un seul prêt par joueur et par saison.
  const entrants=(s.pretsEntrants?.prets||[]).filter(l=>l.saison===s.season&&l.statut!=='interrompu').map(l=>({joueur:l.joueur,de:l.de,vers:l.vers}));
  return academy.concat(ia,entrants);
 }
 // Prêts de la saison qui comptent (en cours ou rappelés : un rappel garde le prêt, art. 4055).
 const comptes=st=>st.prets.filter(l=>l.saison===st.saison&&l.statut!=='interrompu');
 function quotas(s,st,de,vers){
  const divDe=division(s,de),divVers=division(s,vers),miens=comptes(st),autres=autresPrets(s);
  const sortants=miens.filter(l=>l.de===de&&!REGLES.horsQuotaPrets.includes(division(s,l.vers))).length+autres.filter(l=>l.de===de&&!REGLES.horsQuotaPrets.includes(division(s,l.vers))).length;
  const entrants=miens.filter(l=>l.vers===vers).length+autres.filter(l=>l.vers===vers).length;
  const memePreteur=miens.filter(l=>l.vers===vers&&l.de===de).length+autres.filter(l=>l.vers===vers&&l.de===de).length;
  const maxPrets=REGLES.horsQuotaPrets.includes(divVers)?null:REGLES.quotaPrets[divDe]??0,maxAccueil=REGLES.quotaAccueil[divVers]??null;
  return {sortants,entrants,memePreteur,maxPrets,maxAccueil,
   ok:(maxPrets===null||sortants<maxPrets)&&(maxAccueil===null||entrants<maxAccueil)&&memePreteur<REGLES.maxMemePreteur};
 }
 function dejaPrete(s,st,id){return comptes(st).some(l=>l.joueur===id)||autresPrets(s).some(l=>l.joueur===id);}
 function eligible(s,st,p){
  if(!p||p.injury>0||!(p.contractEnd>=s.season))return false;
  if((s.lineup||[]).includes(p.id)||(s.reserves||[]).includes(p.id))return false;
  return !dejaPrete(s,st,p.id);
 }
 const raisonEligible=(s,st,p)=>!p?'joueur absent de l’effectif':p.injury>0?'joueur blessé':!(p.contractEnd>=s.season)?'contrat terminé':(s.lineup||[]).includes(p.id)||(s.reserves||[]).includes(p.id)?'joueur dans les 23':'joueur déjà prêté cette saison';

 // ------------------------------------------------------------------ état
 function creer(s){
  check(ouvert(s),'réservés aux clubs d’Élite et de deuxième division française.');
  s.pretsPros={version:VERSION,saison:s.season,graine:hash(s.clubs.map(c=>c.name).join('|')+'|'+s.season),compteur:0,liste:[],offres:[],prets:[],archives:[]};
  return s.pretsPros;
 }
 const etatPrets=(s,creation)=>s.pretsPros||(creation?creer(s):null);
 function ouvrirSaison(s,st){
  if(st.saison===s.season)return;
  // Changement de saison sans clôture (sécurité) : rien ne reste ouvert d'une saison à l'autre.
  check(!st.prets.some(l=>l.statut==='en-cours'),'prêt en cours d’une saison close.');
  archiver(st);st.saison=s.season;st.liste=[];st.offres=[];
 }
 function archiver(st){
  if(st.prets.length)st.archives.unshift({saison:st.saison,prets:st.prets.map(l=>({joueur:l.joueur,nom:l.nom,vers:l.vers,statut:l.statut,allersRetours:l.allersRetours}))});
  st.archives=st.archives.slice(0,REGLES.maxArchives);st.prets=[];
 }
 const pret=(st,id)=>st.prets.find(l=>l.id===id)||null;
 function deplacer(s,id,de,vers){
  const from=s.clubs[de],to=s.clubs[vers],p=from?.players.find(x=>x.id===id);
  check(p&&to&&!to.players.some(x=>x.id===id),'joueur introuvable ou déjà présent.');
  from.players=from.players.filter(x=>x.id!==id);to.players.push(p);
  if((de===s.club||vers===s.club)&&typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
  if(de===s.club){s.lineup=(s.lineup||[]).map(x=>x===id?null:x);s.reserves=(s.reserves||[]).filter(x=>x!==id);}
  return p;
 }
 function journal(s,texte){if(Array.isArray(s.news)){s.news.unshift(texte);s.news=s.news.slice(0,100);}}

 // ------------------------------------------------------------------ liste et offres
 function lister(s,id,oui,jour){
  const st=etatPrets(s,true);ouvrirSaison(s,st);
  const p=s.clubs[s.club].players.find(x=>x.id===id);
  if(!oui){check(st.liste.some(x=>x.id===id),'joueur absent de la liste des prêts.');st.liste=st.liste.filter(x=>x.id!==id);for(const o of st.offres)if(o.joueur===id&&o.statut==='ouverte'){o.statut='caduque';}return {ok:true};}
  check(eligible(s,st,p),raisonEligible(s,st,p)+'.');
  check(!st.liste.some(x=>x.id===id),'joueur déjà proposé au prêt.');
  check(jour<=limite(s,'elite'),'date limite des prêts passée.');
  st.liste.push({id,jour});return {ok:true};
 }
 // Temps de jeu que le club d'accueil peut promettre : rang du joueur à son poste (null : pas de place).
 function tempsPromis(s,c,p){
  const rang=c.players.filter(x=>x.pos===p.pos&&niveau(x)>niveau(p)).length;
  return REGLES.temps.find(t=>t.rang===rang)||null;
 }
 function candidats(s,st,p,jour){
  const pris=new Set(st.offres.filter(o=>o.joueur===p.id&&['ouverte','refusee-joueur'].includes(o.statut)).map(o=>o.club));
  const out=[];
  for(const c of s.clubs){
   const div=division(s,c.id);
   if(c.id===s.club||!REGLES.destinations.includes(div)||pris.has(c.id)||jour>limite(s,div)||places(s,c)<=0||!quotas(s,st,s.club,c.id).ok)continue;
   const t=tempsPromis(s,c,p);if(!t)continue;
   const interet=hash(st.graine+'|'+s.season+'|'+jour+'|'+p.id+'|'+c.id)%100;
   if(interet<REGLES.offres.seuilInteret)continue;
   out.push({c,t,interet});
  }
  return out.sort((a,b)=>b.interet-a.interet||a.c.id-b.c.id);
 }
 function offresSemaine(s,st,jour){
  for(const o of st.offres)if(o.statut==='ouverte'&&o.expire<jour)o.statut='expiree';
  for(const x of st.liste){
   const p=s.clubs[s.club].players.find(q=>q.id===x.id);
   if(!eligible(s,st,p))continue;
   const ouvertes=st.offres.filter(o=>o.joueur===x.id&&o.statut==='ouverte').length;
   const n=Math.min(REGLES.offres.parSemaine,REGLES.offres.maxOuvertes-ouvertes);
   for(const {c,t,interet} of candidats(s,st,p,jour).slice(0,Math.max(0,n)))
    st.offres.push({id:'pret-offre-'+(++st.compteur),joueur:p.id,club:c.id,jour,expire:decaler(jour,REGLES.offres.dureeJours),temps:t.id,partAccueil:t.partAccueil,interet,statut:'ouverte'});
  }
  st.offres=st.offres.filter(o=>o.statut==='ouverte'||o.jour>=decaler(jour,-60)).slice(-60);
 }
 // Réponse du joueur à une offre : null s'il accepte, sinon la raison.
 function reponseJoueur(s,p,o){
  const ecart=(REGLES.rangDivision[division(s,o.club)]??0)-(REGLES.rangDivision[division(s,s.club)]??0);
  if(o.temps==='appoint'&&p.age>=REGLES.joueur.ageRefusAppoint)return 'veut un vrai temps de jeu';
  if(ecart>=REGLES.joueur.descenteRefusee&&p.age>=REGLES.joueur.ageRefusDescente)return 'refuse de descendre aussi bas';
  return null;
 }
 // Le joueur part : commun à l'offre acceptée et au dépôt sur un club. `base` : matchs et minutes déjà joués au départ.
 function signer(s,st,p,club,{temps,partPreteur,rappel,rappelDoublons},jour){
  const notes=s.matchNotes?.joueurs?.[p.id]?.s;
  deplacer(s,p.id,s.club,club);
  st.prets.push({id:'pret-'+(++st.compteur),joueur:p.id,nom:p.name,de:s.club,vers:club,saison:s.season,jour,temps,partPreteur,rappel:!!rappel,rappelDoublons:!!rappelDoublons,statut:'en-cours',allersRetours:0,doublon:false,suivi:true,semaines:[],rembourse:0,base:[notes?.[0]||0,notes?.[2]||0,s.clubs[club].played||0]});
  for(const x of st.offres)if(x.joueur===p.id&&x.statut==='ouverte')x.statut='caduque';
  st.liste=st.liste.filter(x=>x.id!==p.id);
  journal(s,p.name+' prêté à '+s.clubs[club].name+' jusqu’à la fin de saison.');
 }

 // ------------------------------------------------------------------ dépôt d'un joueur sur un club
 const graineSaison=s=>s.pretsPros?.graine??hash(s.clubs.map(c=>c.name).join('|')+'|'+s.season);
 // Vide tant qu'aucun prêt n'existe : lire les clubs d'accueil n'écrit rien dans la carrière.
 const vierge=s=>({saison:s.season,graine:graineSaison(s),compteur:0,liste:[],offres:[],prets:[],archives:[]});
 // Ce que le club répondrait aujourd'hui pour ce joueur (intérêt tiré par semaine, sans le hasard de la carrière).
 function destination(s,st,p,c,jour){
  const div=division(s,c.id),t=tempsPromis(s,c,p),q=quotas(s,st,s.club,c.id);
  const interet=hash(st.graine+'|'+s.season+'|'+(s.worldMode?.week??s.round)+'|'+p.id+'|'+c.id)%100;
  const ferme=jour>limite(s,div)?'date':places(s,c)<=0?'complet':!q.ok?'quota':!t?'place':interet<REGLES.offres.seuilInteret?'interet':null;
  // Le joueur peut dire non : annoncé avant le dépôt, jamais découvert après.
  const refus=ferme?null:reponseJoueur(s,p,{club:c.id,temps:t.id});
  const blocage=ferme||(refus?'refus':null);
  const clause=!blocage&&interet>=REGLES.seuilClauseRappel;
  return {division:div,temps:t?.id??null,partPreteur:t?100-t.partAccueil:null,blocage,refus,
   rappel:clause&&allersRetours(s,{de:s.club,vers:c.id}),rappelDoublons:clause,quotas:q};
 }
 const accueillants=s=>s.clubs.filter(c=>c.id!==s.club&&francaise(s,c.id));
 const RAISONS_BLOCAGE=Object.freeze({date:'date limite des prêts passée',complet:'effectif du club d’accueil complet',quota:'quota de prêts atteint',place:'pas de place à son poste',interet:'ce club n’en veut pas'});
 function conclure(s,joueur,club,jour){
  const st=s.pretsPros||vierge(s);if(s.pretsPros)ouvrirSaison(s,st);
  const p=s.clubs[s.club].players.find(x=>x.id===joueur),c=s.clubs[club];
  check(eligible(s,st,p),raisonEligible(s,st,p)+'.');
  check(c&&c.id!==s.club&&francaise(s,c.id),'club d’accueil hors de France.');
  const d=destination(s,st,p,c,jour);
  check(!d.refus,p.name+' refuse : il '+d.refus+'.');
  check(!d.blocage,RAISONS_BLOCAGE[d.blocage]+'.');
  const neuf=etatPrets(s,true);ouvrirSaison(s,neuf);
  signer(s,neuf,p,c.id,d,jour);
  return {ok:true};
 }

 function accepter(s,offreId,{partPreteur,rappel,rappelDoublons},jour){
  const st=etatPrets(s,false);check(st,'aucune offre.');ouvrirSaison(s,st);
  const o=st.offres.find(x=>x.id===offreId);
  check(o&&o.statut==='ouverte'&&o.expire>=jour,'offre close ou expirée.');
  const p=s.clubs[s.club].players.find(x=>x.id===o.joueur),c=s.clubs[o.club],div=division(s,o.club);
  check(eligible(s,st,p),raisonEligible(s,st,p)+'.');
  check(c&&REGLES.destinations.includes(div),'club d’accueil hors de France.');
  check(jour<=limite(s,div),'date limite des prêts passée.');
  check(places(s,c)>0,'effectif du club d’accueil complet.');
  check(quotas(s,st,s.club,o.club).ok,'quota de prêts atteint.');
  check(int(partPreteur,0,100)&&partPreteur%REGLES.pasPart===0,'part du salaire invalide.');
  check(partPreteur>=100-o.partAccueil,'le club d’accueil ne paie pas autant.');
  // Clause de rappel qui ne pourrait jamais servir (deux clubs d'Élite : retour seulement pendant un doublon) : refusée.
  check(!rappel||allersRetours(s,{de:s.club,vers:o.club}),'rappel impossible entre deux clubs d’Élite hors doublon : choisis la clause doublons.');
  check((!rappel&&!rappelDoublons)||o.interet>=REGLES.seuilClauseRappel,'le club d’accueil refuse la clause de rappel.');
  const refus=reponseJoueur(s,p,o);
  if(refus){o.statut='refusee-joueur';o.raison=refus;return {ok:false,raison:refus};}
  o.statut='acceptee';
  signer(s,st,p,o.club,{temps:o.temps,partPreteur,rappel,rappelDoublons},jour);
  return {ok:true};
 }
 function refuser(s,offreId){
  const st=etatPrets(s,false);check(st,'aucune offre.');
  const o=st.offres.find(x=>x.id===offreId);check(o&&o.statut==='ouverte','offre close.');
  o.statut='refusee';return {ok:true};
 }

 // ------------------------------------------------------------------ rappels et retours
 // Allers-retours (art. 4055.2) : divisions différentes, ou deux clubs de deuxième division.
 function allersRetours(s,l){const a=division(s,l.de),b=division(s,l.vers);return a!==b||a==='accession';}
 // Doublon : un joueur du prêteur est retenu par sa sélection ce jour-là (convocations de la carrière internationale).
 function periodeDoublon(s,clubId,jour){
  const ids=new Set((s.clubs[clubId]?.players||[]).map(p=>p.id));
  return (s.national?.career?.callups||[]).some(c=>c&&c.from<=jour&&jour<=c.through&&Array.isArray(c.playerIds)&&c.playerIds.some(id=>ids.has(id)));
 }
 function rappeler(s,pretId,jour){
  const st=etatPrets(s,false);check(st,'aucun prêt.');
  const l=pret(st,pretId);
  check(l&&l.statut==='en-cours'&&l.de===s.club,'prêt introuvable.');
  check(jour<=limite(s,division(s,l.vers)),'date limite des rappels passée.');
  const doublon=l.rappelDoublons&&periodeDoublon(s,l.de,jour);
  check(doublon||l.rappel&&allersRetours(s,l),l.rappel?'retour interdit entre ces deux divisions hors doublon.':'aucune clause de rappel.');
  check(REGLES.joueurAccepteRappel,'le joueur refuse de revenir.');
  check(places(s,s.clubs[l.de])>0,'effectif complet.');
  deplacer(s,l.joueur,l.vers,l.de);
  l.statut='rappele';l.allersRetours++;l.doublon=!!doublon;
  journal(s,l.nom+' revient de son prêt à '+s.clubs[l.vers].name+'.');
  return {ok:true,doublon:!!doublon};
 }
 function renvoyer(s,pretId,jour){
  const st=etatPrets(s,false);check(st,'aucun prêt.');
  const l=pret(st,pretId);
  check(l&&l.statut==='rappele'&&l.de===s.club,'prêt introuvable.');
  const p=s.clubs[l.de].players.find(x=>x.id===l.joueur);
  check(p&&!p.injury&&!(s.lineup||[]).includes(p.id)&&!(s.reserves||[]).includes(p.id),raisonEligible(s,{prets:[],saison:s.season},p)+'.');
  check(jour<=limite(s,division(s,l.vers)),'date limite des prêts passée.');
  check(l.doublon||allersRetours(s,l),'aller-retour interdit entre ces deux divisions.');
  check(places(s,s.clubs[l.vers])>0,'effectif du club d’accueil complet.');
  deplacer(s,l.joueur,l.de,l.vers);
  l.statut='en-cours';l.doublon=false;
  journal(s,l.nom+' repart en prêt à '+s.clubs[l.vers].name+'.');
  return {ok:true};
 }

 // ------------------------------------------------------------------ semaine et fin de saison
 // Part du salaire remboursée chaque semaine au club d'accueil (p.salary : salaire de la semaine).
 function rembourser(s,l,p){
  const montant=Math.round(p.salary*l.partPreteur/100);if(!(montant>0))return;
  const de=s.clubs[l.de],vers=s.clubs[l.vers];
  if(l.de===s.club&&typeof ledgerEntry==='function')ledgerEntry('Prêt de '+l.nom+' : part du salaire',-montant);else de.cash-=montant;
  vers.cash+=montant;l.rembourse+=montant;
 }
 function semaine(s,jour){
  const st=s.pretsPros;if(!obj(st))return false;
  const cle=s.season+':'+(s.worldMode?.week??s.round);
  if(st.derniereSemaine===cle)return false;
  ouvrirSaison(s,st);st.derniereSemaine=cle;
  for(const l of st.prets){
   if(l.statut!=='en-cours')continue;
   const p=s.clubs[l.vers]?.players.find(x=>x.id===l.joueur);
   // Joueur parti du club d'accueil (vente, fin de contrat imposée par l'ordinateur) : prêt interrompu, signalé.
   if(!p){l.statut='interrompu';continue;}
   rembourser(s,l,p);
   l.semaines.push([jour,p.injury||0,Math.round(p.condition??100)]);l.semaines=l.semaines.slice(-REGLES.maxSemaines);
  }
  if(ouvert(s))offresSemaine(s,st,jour);
  return true;
 }
 // Fin de saison : chaque prêté en cours revient (avant les contrats et le vieillissement de l'intersaison).
 // Retour des prêtés (1er juillet, calJuilletObserver ; sinon au passage de saison) : seuls les prêts en cours bougent, donc rejouable.
 function retours(s){
  const st=s.pretsPros;if(!obj(st))return 0;let n=0;
  for(const l of st.prets)if(l.statut==='en-cours'){
   if(s.clubs[l.vers]?.players.some(x=>x.id===l.joueur)&&!s.clubs[l.de].players.some(x=>x.id===l.joueur))deplacer(s,l.joueur,l.vers,l.de);
   l.statut='termine';n++;
  }
  return n;
 }
 function finSaison(s){
  const st=s.pretsPros;if(!obj(st))return false;
  retours(s);
  for(const o of st.offres)if(o.statut==='ouverte')o.statut='expiree';
  archiver(st);st.liste=[];st.offres=[];st.saison=s.season+1;delete st.derniereSemaine;
  return true;
 }
 // Clubs d'accueil des nouveaux prêts : leurs rencontres sont jouées en détail (league-detail.cjs).
 function clubSuivi(s,clubId){const l=s?.pretsPros?.prets;return Array.isArray(l)&&l.some(x=>x.statut==='en-cours'&&x.suivi===true&&x.vers===clubId);}

 // ------------------------------------------------------------------ commandes, projection, validation
 const today=s=>typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.calendarToday==='function'?CDWorldCareer.calendarToday(s):null;
 function shape(p,keys){check(obj(p)&&Object.keys(p).every(k=>keys.includes(k)),'paramètres inconnus.');}
 function execute(command,p){
  check(marque(),'pas encore ouverts.');
  const s=etat();check(s&&!s.live&&s.phase!=='ended','indisponibles pendant le match ou après la saison.');
  check(ouvert(s),'réservés aux clubs d’Élite et de deuxième division française.');
  const jour=today(s);check(iso(jour),'date du jour inconnue.');
  return run(s,command,p,jour);
 }
 function run(s,command,p,jour){
  if(command==='pret_pro_conclure'){shape(p,['playerId','club']);check(text(p.playerId)&&int(p.club,0,s.clubs.length-1),'paramètres invalides.');return conclure(s,p.playerId,p.club,jour);}
  if(command==='pret_pro_lister'){shape(p,['playerId','oui']);check(text(p.playerId)&&typeof p.oui==='boolean','paramètres invalides.');return lister(s,p.playerId,p.oui,jour);}
  if(command==='pret_pro_accepter'){shape(p,['offreId','partPreteur','rappel','rappelDoublons']);check(text(p.offreId)&&typeof p.rappel==='boolean'&&typeof p.rappelDoublons==='boolean','paramètres invalides.');return accepter(s,p.offreId,p,jour);}
  if(command==='pret_pro_refuser'){shape(p,['offreId']);check(text(p.offreId),'paramètres invalides.');return refuser(s,p.offreId);}
  if(command==='pret_pro_rappeler'){shape(p,['pretId']);check(text(p.pretId),'paramètres invalides.');return rappeler(s,p.pretId,jour);}
  if(command==='pret_pro_renvoyer'){shape(p,['pretId']);check(text(p.pretId),'paramètres invalides.');return renvoyer(s,p.pretId,jour);}
  throw Error('Prêts de pros : commande inconnue.');
 }
 // Sans état : aucune clé dans le modèle (projection identique au jeu de base).
 function project(){
  const s=etat(),st=s?.pretsPros;if(!obj(st))return undefined;
  const nomClub=id=>s.clubs[id]?.name||'';
  return {saison:st.saison,liste:st.liste.map(x=>x.id),
   offres:st.offres.filter(o=>o.statut==='ouverte'||o.statut==='refusee-joueur').map(o=>({id:o.id,joueur:o.joueur,club:o.club,nomClub:nomClub(o.club),division:division(s,o.club),temps:o.temps,expire:o.expire,statut:o.statut,...(o.raison?{raison:o.raison}:{})})),
   prets:st.prets.map(l=>{const p=s.clubs[l.statut==='en-cours'?l.vers:l.de]?.players.find(x=>x.id===l.joueur);return {id:l.id,joueur:l.joueur,nom:l.nom,club:l.vers,nomClub:nomClub(l.vers),division:division(s,l.vers),temps:l.temps,partPreteur:l.partPreteur,rappel:l.rappel,rappelDoublons:l.rappelDoublons,statut:l.statut,allersRetours:l.allersRetours,blessure:p?.injury||0,semaines:l.semaines.slice(-5)};}),
   archives:st.archives};
 }
 // Onglet Effectif › Prêts (commande de lecture `prets_sheet`, rien n'est écrit) : nos joueurs prêtables, les clubs
 // d'accueil et leur titulaire à chaque poste concerné, les réponses de chaque club et le suivi de nos prêtés.
 function ligneJoueur(s,p,clubId){
  const base=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet').lignesNiveau(s,[[p.id,clubId]])[String(p.id)]:null;
  // Faits du joueur (taille, poids, nation) : la projection des visages (portrait-looks) en tient compte, comme pour l'effectif ;
  // sans eux le prêté recevrait un autre visage que dans l'effectif (lecture seule, rien n'est écrit).
  const qa=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(p):{},faits=qa.playerFacts||p.playerFacts;
  return {...(base||{id:String(p.id),name:p.name,pos:p.pos,age:p.age,rating:p.rating}),clubId,injury:Number(p.injury)||0,...(faits?{playerFacts:faits}:{}),
   // Clés absentes quand le joueur n'en a pas (comme l'effectif) : un « null » changerait la banque de visages de la projection.
   ...Object.fromEntries(['appearanceId','appearanceBuild','appearanceBankVersion','portraitPath'].filter(k=>p[k]!==undefined&&p[k]!==null).map(k=>[k,p[k]]))};
 }
 const MOTIFS=Object.freeze({'joueur blessé':'blesse','contrat terminé':'contrat','joueur dans les 23':'feuille','joueur déjà prêté cette saison':'prete'});
 function feuille(){
  const s=etat(),jour=s?today(s):null;
  if(!ouvert(s)||!iso(jour))return {ouvert:false};
  const st=s.pretsPros&&s.pretsPros.saison===s.season?s.pretsPros:vierge(s),moi=s.clubs[s.club];
  const joueurs=moi.players.map(p=>{const ok=eligible(s,st,p);return {...ligneJoueur(s,p,s.club),salary:p.salary??null,contractEnd:p.contractEnd??null,dernierContrat:p.contractEnd===s.season,ok,motif:ok?null:MOTIFS[raisonEligible(s,st,p)]||null};});
  const pretables=moi.players.filter(p=>eligible(s,st,p)),postes=[...new Set(pretables.map(p=>p.pos))],reponses={};
  const clubs=accueillants(s).map(c=>{
   const q=quotas(s,st,s.club,c.id),titulaires={};
   for(const pos of postes){const best=c.players.filter(x=>x.pos===pos).sort((a,b)=>niveau(b)-niveau(a))[0];if(best)titulaires[pos]=ligneJoueur(s,best,c.id);}
   return {id:c.id,division:division(s,c.id),recus:q.entrants,maxRecus:q.maxAccueil,titulaires};
  });
  for(const p of pretables){
   const par={};
   for(const c of accueillants(s)){const d=destination(s,st,p,c,jour);par[c.id]={temps:d.temps,partPreteur:d.partPreteur,blocage:d.blocage,rappel:d.rappel};}
   reponses[p.id]=par;
  }
  const prets=st.prets.filter(l=>l.statut==='en-cours'||l.statut==='rappele').map(l=>{
   const chez=l.statut==='en-cours'?l.vers:l.de,p=s.clubs[chez]?.players.find(x=>x.id===l.joueur),n=s.matchNotes?.joueurs?.[l.joueur];
   const matchs=Math.max(0,(n?.s?.[0]||0)-(l.base?.[0]||0)),minutes=Math.max(0,(n?.s?.[2]||0)-(l.base?.[1]||0));
   const notes=matchs?(n.f||[]).slice(-Math.min(matchs,5)).map(x=>x/10):[];
   // Retour possible : mêmes contrôles que `rappeler` et `renvoyer`.
   const dansLesDates=jour<=limite(s,division(s,l.vers));
   const rappelable=l.statut==='en-cours'&&dansLesDates&&places(s,moi)>0&&((l.rappelDoublons&&periodeDoublon(s,l.de,jour))||(l.rappel&&allersRetours(s,l)));
   const renvoyable=l.statut==='rappele'&&dansLesDates&&!!p&&!p.injury&&!(s.lineup||[]).includes(l.joueur)&&!(s.reserves||[]).includes(l.joueur)&&(l.doublon||allersRetours(s,l))&&places(s,s.clubs[l.vers])>0;
   // Raison courte quand le rappel est impossible (la date limite reste affichée par la raison « DATE LIMITE »).
   const raison=l.statut!=='en-cours'?'':rappelable?'':!dansLesDates?'DATE LIMITE PASSÉE':places(s,moi)<=0?'EFFECTIF COMPLET':!l.rappel&&!l.rappelDoublons?'PAS DE RAPPEL':!l.rappel?'RAPPEL PENDANT LES DOUBLONS':'RETOUR IMPOSSIBLE';
   return {id:l.id,joueur:l.joueur,nom:l.nom,club:l.vers,statut:l.statut,partPreteur:l.partPreteur,temps:l.temps,depuis:l.jour,rappel:l.rappel,rappelDoublons:l.rappelDoublons,
    // Matchs de championnat joués par le club d'accueil depuis le départ.
    matchs,minutes,notes,joues:Math.max(0,(s.clubs[l.vers]?.played||0)-(l.base?.[2]||0)),semaines:l.semaines.length,rappelable,raison,renvoyable,...(p?{fiche:ligneJoueur(s,p,chez)}:{})};
  });
  const q=quotas(s,st,s.club,s.club),div=division(s,s.club);
  // Liste des prêts : joueurs proposés et offres ouvertes, avec la réponse du joueur et les clauses que l'accueil accepte.
  const proposes=st.liste.map(x=>x.id),offres=st.offres.filter(o=>o.statut==='ouverte'&&o.expire>=jour).flatMap(o=>{
   const p=moi.players.find(x=>x.id===o.joueur);if(!p)return [];
   const clause=o.interet>=REGLES.seuilClauseRappel;
   const blocage=!eligible(s,st,p)?'indisponible':jour>limite(s,division(s,o.club))?'date':places(s,s.clubs[o.club])<=0?'complet':!quotas(s,st,s.club,o.club).ok?'quota':reponseJoueur(s,p,o)?'refus':null;
   return [{id:o.id,joueur:o.joueur,club:o.club,temps:o.temps,expire:o.expire,partPreteur:100-o.partAccueil,rappel:clause&&allersRetours(s,{de:s.club,vers:o.club}),rappelDoublons:clause,blocage}];
  });
  return {ouvert:true,jour,...(proposes.length?{proposes}:{}),...(offres.length?{offres}:{}),quota:{pris:q.sortants,max:REGLES.quotaPrets[div]},limites:{nationale:limite(s,'nationale'),autres:limite(s,'elite')},joueurs,clubs,reponses,prets};
 }
 function validate(s){
  if(!s||s.pretsPros===undefined)return true;
  const st=s.pretsPros;
  check(obj(st)&&st.version===VERSION&&int(st.saison,1,s.season+1)&&int(st.graine,0,4294967295)&&int(st.compteur,0,1e9),'état invalide.');
  check(Object.keys(st).every(k=>['version','saison','graine','compteur','liste','offres','prets','archives','derniereSemaine'].includes(k)),'champs inconnus.');
  check(st.derniereSemaine===undefined||typeof st.derniereSemaine==='string'&&/^\d+:\d+$/.test(st.derniereSemaine),'semaine invalide.');
  const club=id=>int(id,0,s.clubs.length-1);
  check(Array.isArray(st.liste)&&st.liste.length<=60&&st.liste.every(x=>obj(x)&&text(x.id)&&iso(x.jour))&&new Set(st.liste.map(x=>x.id)).size===st.liste.length,'liste invalide.');
  check(Array.isArray(st.offres)&&st.offres.length<=200&&st.offres.every(o=>obj(o)&&text(o.id)&&text(o.joueur)&&club(o.club)&&iso(o.jour)&&iso(o.expire)&&REGLES.temps.some(t=>t.id===o.temps)&&int(o.partAccueil,0,100)&&int(o.interet,0,99)&&['ouverte','acceptee','refusee','refusee-joueur','expiree','caduque'].includes(o.statut)&&(o.raison===undefined||text(o.raison))),'offres invalides.');
  const ids=new Set();
  check(Array.isArray(st.prets)&&st.prets.length<=60,'prêts invalides.');
  for(const l of st.prets){
   check(obj(l)&&text(l.id)&&text(l.joueur)&&typeof l.nom==='string'&&club(l.de)&&club(l.vers)&&l.de!==l.vers&&l.saison===st.saison&&iso(l.jour)&&REGLES.temps.some(t=>t.id===l.temps)&&int(l.partPreteur,0,100)&&typeof l.rappel==='boolean'&&typeof l.rappelDoublons==='boolean'&&['en-cours','rappele','termine','interrompu'].includes(l.statut)&&int(l.allersRetours,0,1000)&&typeof l.doublon==='boolean'&&l.suivi===true&&Number.isFinite(l.rembourse)&&l.rembourse>=0,'prêt invalide.');
   check(Array.isArray(l.semaines)&&l.semaines.length<=REGLES.maxSemaines&&l.semaines.every(w=>Array.isArray(w)&&w.length===3&&iso(w[0])&&int(w[1],0,1000)&&int(w[2],0,100)),'suivi invalide.');
   check(!ids.has(l.joueur),'joueur prêté deux fois.');ids.add(l.joueur);
   // Un prêté en cours est au club d'accueil, jamais chez le prêteur.
   if(l.statut==='en-cours')check(s.clubs[l.vers].players.some(p=>p.id===l.joueur)&&!s.clubs[l.de].players.some(p=>p.id===l.joueur),'prêté absent du club d’accueil.');
  }
  check(Array.isArray(st.archives)&&st.archives.length<=REGLES.maxArchives&&st.archives.every(a=>obj(a)&&int(a.saison,1,s.season)&&Array.isArray(a.prets)&&a.prets.length<=60),'archives invalides.');
  return true;
 }
 // Relevé hebdomadaire au premier entraînement de la semaine (clôture de semaine du monde, ou séance jouée avant) ;
 // retours de fin de saison avant le vieillissement de l'intersaison. Sans S.pretsPros : rien.
 function installHooks(){
  const train=globalThis.trainWeek;
  if(typeof train==='function'&&!train.__pretsPros){
   const wrapped=function(){const s=etat();if(s&&s.pretsPros!==undefined&&!(s.live&&!s.live.finished)){const jour=today(s);if(iso(jour))semaine(s,jour);}return train.apply(this,arguments);};
   Object.assign(wrapped,train);wrapped.__pretsPros=true;globalThis.trainWeek=wrapped;
  }
  const roll=globalThis.rollDevelopmentYear;
  if(typeof roll==='function'&&!roll.__pretsPros){
   const wrapped=function(){const s=etat();if(s&&s.pretsPros!==undefined&&s.phase==='ended')finSaison(s);return roll.apply(this,arguments);};
   Object.assign(wrapped,roll);wrapped.__pretsPros=true;globalThis.rollDevelopmentYear=wrapped;
  }
  return true;
 }
 const courant=s=>s.pretsPros&&s.pretsPros.saison===s.season?s.pretsPros:vierge(s);
 return {REGLES,project,validate,execute,installHooks,run,courant,creer,feuille,conclure,destination,division,ouvert,eligible,quotas,lister,offresSemaine,reponseJoueur,accepter,refuser,rappeler,renvoyer,allersRetours,periodeDoublon,semaine,retours,finSaison,clubSuivi,limite};
}
// Joueurs concernés par un prêt de pro de la saison (en cours ou rappelé), au format des prêts du centre ({id, from, to,
// season}) : le marché (interclub-market.cjs, vente-joueurs.cjs, calendrier-mutations.cjs) et les clubs de l'ordinateur
// (club-directions.cjs, ai-roster-cycle.js) ne les achètent, vendent, libèrent ni reprêtent. Sans S.pretsPros : liste vide.
// Les empruntés (prets-entrants.cjs) suivent la même règle : ni achat, ni vente, ni libération.
const prelude=`function pretsProsSortants(s){const l=s&&s.pretsPros&&s.pretsPros.prets,e=s&&s.pretsEntrants&&s.pretsEntrants.prets;return [].concat(Array.isArray(l)?l.filter(x=>x.saison===s.season&&(x.statut==='en-cours'||x.statut==='rappele')):[],Array.isArray(e)?e.filter(x=>x.saison===s.season&&x.statut==='en-cours'):[]).map(x=>({id:x.joueur,from:x.de,to:x.vers,season:x.saison}));}`;
module.exports={files,commands,factory,prelude};
