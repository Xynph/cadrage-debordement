'use strict';
// Fenêtre d'achat du club du manager promu (décision de Léo du 30/12/2026 ; règle des promus gérés : docs/promus-20261229.md).
// Un achat entre clubs prend effet au 1er juillet suivant (calendrier-mutations.cjs) : un club qui vient de monter ne pouvait donc
// signer que des libres pour la saison qui s'ouvre. Carrières créées avec la règle (S.achatsPromu, marque de journal
// `achatsPromu`) : l'été de sa montée, il achète pendant « jours » jours à partir de l'ouverture de la nouvelle saison, et le
// joueur arrive tout de suite. Même marché, même négociation (interclub-market.cjs, affaires-transferts.cjs) ; budget de
// transferts et limite de salaires sont ceux de la nouvelle division ; le conseil relève aussi son budget des salaires (partSalaires).
//  - Le vendeur garde ses cadres, son groupe de match (club de notre division ou au-dessus), un effectif complet, et ne laisse partir
//    qu'un joueur dans l'été : les gardes des promus gérés. Seule une clause libératoire payée passe outre, comme d'habitude.
//  - Un joueur au-dessus du niveau d'un titulaire de la division ne rejoint pas un promu.
//  - Les autres promus n'achètent plus d'un bloc avant le manager : ils passent tour par tour pendant la même fenêtre, à partir du
//    jour « avance » ; un joueur dont le club nous a déjà donné son accord nous est réservé.
//  - Achats confiés (responsabilites.cjs, tâche `achats`) : le directeur sportif du club achète à chaque tour, aux conditions du marché.
// État : S.achatsPromu = {version:1, fenetre?: {saison, clubId, mouvements:[[club, 1|-1]], ouverture, fin (AAAA-MM-JJ, null jusqu'à la
// première date vue), tour, servis:{club:n}, vendus:{club:n}, achats:[joueur], staff, close}}. Aucun tirage.
// Réglages : affaires-transferts.json divisionChangee.fenetre (durée) et divisionChangee.mutations (gardes et niveaux).

const DAY = 86400000, plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * DAY).toISOString().slice(0, 10);
const jours = (a, b) => Math.round((Date.parse(b + 'T00:00:00Z') - Date.parse(a + 'T00:00:00Z')) / DAY);

// Dernier jour (compris) : « jours » jours, jamais au-delà de la veille du premier match officiel du club.
function fin(ouverture, premierMatch, R) {
  const f = plus(ouverture, R.jours - 1), veille = premierMatch ? plus(premierMatch, -1) : null;
  return veille && veille < f ? (veille < ouverture ? ouverture : veille) : f;
}
// Tours des autres promus dus à ce jour : le premier au jour « avance », le dernier au dernier jour, régulièrement entre les deux.
function toursDus(jour, f, total, R) {
  if (jour > f.fin) return total;
  const ecoules = jours(f.ouverture, jour) - R.avance, duree = Math.max(1, jours(f.ouverture, f.fin) - R.avance);
  return ecoules < 0 ? 0 : Math.min(total, 1 + Math.floor(ecoules * (total - 1) / duree));
}

// Exécuté dans le moteur après calendrier-mutations.cjs.
const BRANCHEMENT = `
const promuEtat=()=>S?.achatsPromu?.version===1&&S.achatsPromu.fenetre?S.achatsPromu.fenetre:null;
// Avance de plusieurs jours par-dessus la fin : les tours dus se jouent à la date du dernier jour.
let promuJourDu=null;
const promuJour=()=>promuJourDu||aiRosterJour();
// Fenêtre ouverte aujourd'hui pour le club du manager, sinon null.
function promuFenetre(){
 return calPasse('promu:fenetre',()=>{
  const f=promuEtat();if(!f||f.close||f.saison!==S.season||f.clubId!==S.club||!f.ouverture||S.phase!=='league')return null;
  const j=promuJour();return j>=f.ouverture&&j<=f.fin?f:null;
 });
}
const promuReglages=()=>aiRosterDivisionReglages();
const promuMouvements=f=>new Map(f.mouvements);
const promuOutils=f=>calPasse('promu:outils',()=>aiRosterPromusOutils(promuMouvements(f),promuReglages().mutations));
// Changement de saison (club-budget.cjs) : vrai si le club du manager monte ; les achats des autres promus attendent alors sa fenêtre.
function promuOuvrirFenetre(mouvements){
 if(S?.achatsPromu?.version!==1)return false;
 delete S.achatsPromu.fenetre;
 if(!promuReglages()?.fenetre||!budgetActif()||mouvements.get(S.club)!==1)return false;
 S.achatsPromu.fenetre={saison:S.season,clubId:S.club,mouvements:[...mouvements],ouverture:null,fin:null,tour:0,servis:{},vendus:{},achats:[],staff:0,close:false};
 // Budget des salaires du conseil : il partait de la masse de la petite division (dix pour cent de marge), de quoi signer un joueur.
 const e=typeof budgetSalairesEtat==='function'?budgetSalairesEtat(true):null,vise=e?Math.floor(budgetSalairesLimite()*promuReglages().fenetre.partSalaires/100)*100:0;
 if(e&&vise>e.budget){e.budget=vise;news('Montée : le conseil porte le budget salaires à '+nativeBudgetSalaires.euros(vise)+' par semaine.');}
 return true;
}
// Raison du vendeur de ne pas vendre pendant la fenêtre ('' s'il écoute) : mêmes gardes que face à un promu géré.
function promuGarde(c,p){
 const f=promuFenetre();if(!f)return '';
 const m=promuReglages().mutations,{rang}=promuOutils(f);
 if(c.players.length<=m.effectifVendeur)return 'Le vendeur garde au moins '+m.effectifVendeur+' professionnels à l’ouverture de la saison';
 if((f.vendus[c.id]||0)>=m.parVendeur)return 'Le vendeur a déjà laissé partir un joueur à l’ouverture de la saison';
 const i=calPasse('promu:rangs:'+c.id,()=>new Map(c.players.slice().sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).map((q,k)=>[q.id,k]))).get(p.id);
 if(i<m.cadres)return 'Le vendeur ne se sépare pas d’un cadre à l’ouverture de la saison';
 if(i<m.groupe&&rang(c.id)>=rang(S.club))return 'Le vendeur garde son groupe de match à l’ouverture de la saison';
 if(!aiRosterReleasable(c,p,new Set()))return 'Le vendeur n’a personne pour le remplacer à son poste';
 return '';
}
// Le joueur : au-dessus d'un titulaire de la division, il ne rejoint pas un promu (s'ajoute au refus ordinaire des vedettes).
const vedetteRefusPromuV1=vedetteRefus;
vedetteRefus=function(p){
 const r=vedetteRefusPromuV1.apply(this,arguments);if(r)return r;
 const f=promuFenetre();if(!f||!p||p.contractEnd==null||!Number.isFinite(p.rating)||!recrueSousContrat(p))return r;
 const {ligue,plafond}=promuOutils(f);
 return p.rating>plafond(ligue.get(S.club))?'Il ne veut pas rejoindre un promu.':r;
};
// Après un achat du club du manager : le vendeur a laissé partir son joueur, plus personne ne se sert chez lui.
function promuApresAchat(seller,player){
 const f=promuFenetre();if(!f)return;
 f.vendus[seller.id]=(f.vendus[seller.id]||0)+1;f.achats.push(player.id);
}
const promuAffaires=()=>Object.values(S.affairesTransferts?.affaires||{}).filter(a=>a.sens==='achat'&&a.libre!==true&&a.statut==='a_traiter');
// Achats confiés : une recrue par tour au plus, celle qui renforce le plus un poste, au prix demandé par son club et au salaire
// demandé par son agent. Il voit les joueurs avec les yeux du directeur sportif et s'arrête comme les autres promus.
function promuAchatDelegue(f){
 if(S.manager?.delegation?.achats!==true||f.clubId!==S.club||S.live||S.phase!=='league')return;
 const IM=nativeSystems.domain('interclubMarket'),own=club(),m=promuReglages().mutations;
 const {lot,oeil,arme,plafond,ligue,quotaTenu}=aiRosterPromusOutils(promuMouvements(f),m);
 if(f.staff>=lot(own)||arme(own)||professionalPlaces(own)<=0)return;
 const xv=aiRosterTitulaires(own),flou=(100-oeil(own))*m.erreur/100,haut=plafond(ligue.get(own.id)),suivis=new Set(promuAffaires().map(a=>a.playerId)),cibles=[];
 for(const c of S.clubs)if(c.id!==own.id)for(const p of c.players){
  if(suivis.has(p.id)||p.rating>haut||p.age>m.ageMax||p.joinedSeason===S.season)continue;
  const vue=p.rating+(seedHash(p.id+':promu:'+own.id+':'+S.season)%2001/1000-1)*flou;
  let ecart=-Infinity;for(let slot=0;slot<15;slot++)if(naturalSlot(p,slot))ecart=Math.max(ecart,vue-(xv[slot]?.rating??0));
  if(ecart>=m.ecart)cibles.push({c,p,ecart});
 }
 cibles.sort((a,b)=>b.ecart-a.ecart||(a.p.id<b.p.id?-1:1));
 // Lecture groupée (recrueMemoAvec) : la première cible achetable, puis l'achat ; refusé, il passe à la suivante.
 for(let i=0;i<cibles.length;i++){
  let d=null;
  recrueMemoAvec(()=>{for(;i<cibles.length;i++)if(quotaTenu(own,cibles[i].p)&&(d=IM.devisDelegue(cibles[i].c,cibles[i].p)))return;});
  if(!d)return;
  const {c,p}=cibles[i];
  try{IM.conclure({playerId:p.id,sellerId:c.id,fee:d.fee,salary:d.salary,years:d.years});}catch(e){continue;}
  f.staff++;
  const ds=dsContratsDirecteur().nom;
  news((ds||'Le directeur sportif')+' a recruté '+p.name+' ('+c.name+') pour '+nativeVenteJoueurs.euros(d.fee)+' : il rejoint le groupe tout de suite.');
  return;
 }
}
// Jour après jour (worker.cjs) : dates et courrier à l'ouverture, tours d'achat, fermeture. Sans fenêtre : rien.
function promuObserver(){
 const f=promuEtat();if(!f||f.close||S.live)return false;
 if(f.saison!==S.season){f.close=true;return true;}
 if(S.phase!=='league')return false;
 const j=promuJour(),R=promuReglages();if(!j||!R?.fenetre)return false;
 if(!f.ouverture){
  const matchs=(S.worldMode?.fixtures||[]).filter(x=>(x.homeId===f.clubId||x.awayId===f.clubId)&&typeof x.date==='string'&&x.date>=j).map(x=>x.date).sort();
  f.ouverture=j;f.fin=nativeFenetrePromu.fin(j,matchs[0]||null,R.fenetre);
  if(f.clubId===S.club)nativeSystems.domain('clubMail').deposerFenetrePromu?.(S,j,promuCourrier(f));
 }
 const total=R.mutations.signatures[1],dus=nativeFenetrePromu.toursDus(j,f,total,R.fenetre);
 // Un dossier dont le club vendeur a déjà dit oui au manager est à lui : les autres promus passent leur chemin.
 while(f.tour<dus){
  f.tour++;
  promuJourDu=j>f.fin?f.fin:null;try{promuAchatDelegue(f);}finally{promuJourDu=null;}
  const carte=o=>new Map(Object.entries(o).map(([k,n])=>[Number(k),n])),suite={tours:1,servis:carte(f.servis),vendus:carte(f.vendus),reserves:new Set(f.clubId===S.club?promuAffaires().filter(a=>a.etape>=3).map(a=>a.playerId):[])};
  if(typeof aiRosterMutationsPromus==='function')aiRosterMutationsPromus(promuMouvements(f),suite);
  f.servis=Object.fromEntries(suite.servis);f.vendus=Object.fromEntries(suite.vendus);
 }
 if(j>f.fin){
  f.close=true;
  if(f.clubId===S.club){
   // Dossiers d'achat encore ouverts : trop tard pour une arrivée immédiate, ils tombent.
   const tombes=promuAffaires();for(const a of tombes)a.statut='abandonne';
   const n=f.achats.length;
   news('Montée : la fenêtre d’achat est fermée.',(n?n>1?n+' joueurs sont arrivés d’autres clubs. ':'Un joueur est arrivé d’un autre club. ':'Aucun joueur acheté à un autre club. ')+(tombes.length?'Les négociations en cours s’arrêtent là. ':'')+'Un achat conclu maintenant prendra effet le '+calDateFr(calArrivee())+'.');
  }
 }
 return true;
}
const promuCourrier=f=>{const c=typeof budgetTransfertsContexte==='function'?budgetTransfertsContexte():null,libre=c?Math.max(0,nativeBudgetTransferts.disponible(c.e,c.cash,c.matelas)):null,b=typeof budgetSalairesVue==='function'?budgetSalairesVue():null;
 return {cle:String(f.saison),vars:{fin:calDateFr(f.fin),jours:nativeFenetrePromu.jours(f.ouverture,f.fin)+1,budget:libre===null?'':'Budget de transferts : '+nativeVenteJoueurs.euros(libre)+'.',salaires:b&&Number.isFinite(b.reste)?'Salaires encore libres : '+nativeVenteJoueurs.euros(Math.max(0,b.reste))+' par semaine.':''}};};
// Budget des salaires : un achat de la fenêtre pèse tout de suite, il est jugé sur la masse de cette saison, jamais sur celle de la
// suivante (règle \`salairesSaison\` des achats du 1er juillet, budget-salaires.cjs, #2159).
const a2rRefusRecruePromuV1=a2rRefusRecrue;
a2rRefusRecrue=function(salaire,achat){return a2rRefusRecruePromuV1(salaire,!!achat&&!promuFenetre());};
if(typeof budgetSalairesPoids==='function'){const poidsPromuV1=budgetSalairesPoids;budgetSalairesPoids=q=>poidsPromuV1(q?.achat&&!q.prolongation&&promuFenetre()?{...q,achat:false}:q);}
// Écran Recrutement : la fenêtre et sa date de fin.
function promuVue(){
 const f=promuFenetre();if(!f)return null;
 const reste=nativeFenetrePromu.jours(promuJour(),f.fin);
 return {until:f.fin,untilLabel:calDateFr(f.fin),shortLabel:calJourMois(f.fin),remaining:reste,bought:f.achats.length,delegated:S.manager?.delegation?.achats===true,
  note:'Montée : jusqu’au '+calDateFr(f.fin)+', un joueur acheté à un autre club arrive tout de suite. Ensuite, un achat ne prendra effet que le '+calDateFr(calArrivee())+'.'};
}
{const calendrierVuePromuV1=calendrierVue;calendrierVue=function(){const v=calendrierVuePromuV1.apply(this,arguments),w=v&&v.available?promuVue():null;
 if(w){v.interclub={open:true,reopens:null,reopensLabel:'',reason:'',note:w.note,promoted:w};v.detail=[v.freeAgents?.note,w.note].filter(Boolean).join(' ');}return v;};}
`;

module.exports = Object.freeze({ fin, toursDus, jours, plus, BRANCHEMENT });
