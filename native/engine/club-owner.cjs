'use strict';
// L'argent du propriétaire (demande de Léo du 18/11/2026, inspirée de Football Manager). Deux mécaniques, rares et
// lisibles, calculées en coulisses pour les clubs gérés ; le club joué les vit par un courrier avec une décision.
//
// 1. Actionnaire qui prête au lieu de donner. Certains propriétaires comblent la perte de la saison par un prêt
//    (compte courant d'associé) : le club touche le même montant, mais le rembourse en trois saisons, ce qui lui
//    laisse moins de marge pour les salaires. Surtout les groupes actionnaires (un sur deux), rarement un mécène
//    (un sur sept), jamais une association (personne ne comble). Trait stable du propriétaire : le même club
//    prête toujours ou jamais, jusqu'à un changement de propriétaire. Le prêt réutilise la dette des clubs
//    (worldClub(id).debt) : il pèse sur la caisse nette, la marge salariale des clubs gérés et l'interdiction
//    d'acheter au-delà de 2 M€ ; mais ce n'est pas une crise (pas de stratégie de vente forcée, pas de reprise du
//    club pour cause de dette) : voir detteDeCrise.
//    Plafond : l'encours ne dépasse pas l'enveloppe annuelle du propriétaire (ni 1,5 M€) ; au-delà, il comble.
//    Sans plafond, un club qui perd un peu chaque saison accumulait trois ans de pertes en dette.
// 2. Mécènes qui arrivent et qui partent. Une ou deux fois par saison dans toute la base : un investisseur reprend
//    un club ambitieux de Pro D2 (club devenu mécène), ou un mécène s'en va après une descente, une saison au fond
//    du classement ou trois saisons de pertes. Actualité dans la presse ; pour le club joué, un courrier et un
//    effet sur la confiance du président.
const unite = texte => {
  let h = 2166136261;
  for (let i = 0; i < texte.length; i++) { h ^= texte.charCodeAt(i); h = Math.imul(h, 16777619); }
  h ^= h >>> 15; h = Math.imul(h, 2246822507); h ^= h >>> 13;
  return (h >>> 0) / 4294967296;
};
const rond = x => Math.round(x / 1000) * 1000;
const centimes = x => Math.round(x * 100) / 100, centimesBas = x => Math.floor(Math.round(x * 1e4) / 100) / 100;
const fini = x => typeof x === 'number' && Number.isFinite(x);

const PRET = Object.freeze({ parts: Object.freeze({ entreprise: 0.5, mecene: 0.15, association: 0 }), saisons: 3, plafond: 1.5e6, annuiteMin: 50000, minimum: 50000 });

const preteur = (clubId, type) => unite('preteur|' + clubId + '|' + type) < (PRET.parts[type] ?? 0);

// Prêt accordé à la clôture : ce que le propriétaire comble (apport) devient un prêt, dans la limite de son enveloppe.
//   pret : prêt en cours ({restant, annuite, saison, dernier}) ou null ; renvoie {pret, prete} (prete = 0 : il donne).
//   borne : le prêt ne dépasse jamais la somme réellement versée (l'arrondi au millier ne peut que le réduire) ;
//   prêt et encours sont alors tenus au centime.
function accorder(pret, apport, saison, enveloppe, borne = false) {
  const restant = fini(pret?.restant) && pret.restant > 0 ? pret.restant : 0;
  const plafond = Math.min(fini(enveloppe) ? enveloppe : 0, PRET.plafond);
  const verse = Math.max(0, Math.min(fini(apport) ? apport : 0, plafond - restant));
  const prete = borne ? Math.min(rond(verse), centimesBas(verse)) : rond(verse);
  if (prete < PRET.minimum) return { pret: restant > 0 ? { ...pret } : null, prete: 0 };
  const total = borne ? centimes(restant + prete) : restant + prete;
  return { pret: { restant: total, annuite: Math.max(PRET.annuiteMin, Math.ceil(total / PRET.saisons / 1000) * 1000), saison, dernier: prete }, prete };
}
// Remboursement prévu d'une saison (0 la saison même du prêt : il commence la saison suivante).
const remboursementSaison = (pret, saison) => pret && fini(pret.restant) && pret.restant > 0 && pret.saison < saison ? Math.min(pret.restant, pret.annuite) : 0;

// ---- Changements de propriétaire ----------------------------------------------------------------------------
// clubs : [{id, type, avant, apres, rang, taille, base, pertes}] (avant/apres : division de la saison passée et de la
// nouvelle ; rang/taille : classement final ; pertes : nombre de saisons closes consécutives sous -0,25 M€).
// reputation : {division: réputation}. Renvoie au plus `max` changements, les plus probables d'abord.
const CHANGEMENTS = Object.freeze({
  max: 2,
  arrivee: Object.freeze({ division: 'accession', rangMax: 6, chance: 0.08 }),
  depart: Object.freeze({ descente: 0.3, fondDuClassement: 0.05, pertes: 0.06 }),
});
function changements(clubs, saison, reputation) {
  const out = [];
  for (const c of clubs) {
    const tirage = unite('proprietaire-change|' + c.id + '|' + saison);
    if (c.type === 'mecene') {
      const descente = c.avant !== c.apres && fini(reputation[c.avant]) && fini(reputation[c.apres]) && reputation[c.apres] < reputation[c.avant];
      const fond = !descente && fini(c.rang) && fini(c.taille) && c.rang > c.taille - 2;
      const chance = descente ? CHANGEMENTS.depart.descente : fond ? CHANGEMENTS.depart.fondDuClassement : (c.pertes ?? 0) >= 3 ? CHANGEMENTS.depart.pertes : 0;
      if (tirage < chance) out.push({ id: c.id, de: 'mecene', vers: (c.base ?? 0) >= 72 ? 'entreprise' : 'association', raison: descente ? 'descente' : fond ? 'resultats' : 'pertes', tirage: tirage / chance });
    } else if (c.apres === CHANGEMENTS.arrivee.division && c.avant === c.apres && fini(c.rang) && c.rang <= CHANGEMENTS.arrivee.rangMax && tirage < CHANGEMENTS.arrivee.chance) {
      out.push({ id: c.id, de: c.type, vers: 'mecene', raison: 'ambition', tirage: tirage / CHANGEMENTS.arrivee.chance });
    }
  }
  return out.sort((a, b) => a.tirage - b.tirage || a.id - b.id).slice(0, CHANGEMENTS.max).map(({ tirage, ...x }) => x);
}
const LIBELLES = Object.freeze({ association: 'association', entreprise: 'groupe actionnaire', mecene: 'mécène' });
function annonce(nom, x) {
  if (x.vers === 'mecene') return `${nom} change de mains : un investisseur reprend le club et promet de l’amener dans l’Élite française. Le club passe d’un ${LIBELLES[x.de] ?? 'propriétaire'} à un mécène.`;
  const pourquoi = { descente: 'après la descente', resultats: 'après une saison au fond du classement', pertes: 'après trois saisons de pertes' }[x.raison] ?? '';
  return `${nom} : le mécène se retire ${pourquoi}. Le club ${x.vers === 'association' ? 'revient à ses adhérents, sans personne pour combler un déficit' : 'est repris par un groupe actionnaire, plus regardant sur les comptes'}.`;
}

// Code exécuté dans le moteur (après club-budget.cjs) : prêts à la clôture et remboursements hebdomadaires,
// changements de propriétaire à l'intersaison, courriers du club joué. Attend : nativeClubOwner (ce module).
//   S.pretsActionnaires = {"<id>": {restant, annuite, saison, dernier, vente?:{joueur, prix, acheteur}}}
//   S.proprietaires = {version:1, historique:[{saison, id, de, vers, raison}]}
const BRANCHEMENT = `
const pretsEtat=()=>{if(!S.pretsActionnaires||typeof S.pretsActionnaires!=='object'||Array.isArray(S.pretsActionnaires))S.pretsActionnaires={};return S.pretsActionnaires;};
const pretRestant=id=>{const p=S.pretsActionnaires?.[id];return p&&Number.isFinite(p.restant)&&p.restant>0?p.restant:0;};
// Dette de crise : la dette du club hors prêt de l'actionnaire (stratégie de vente, reprise du club, étiquette).
// Règles courantes : dettes tenues au centime.
const detteCentimes=x=>Math.round(x*100)/100;
function detteDeCrise(id){const d=(typeof worldClub==='function'?worldClub(id)?.debt:0)||0,crise=Math.max(0,d-pretRestant(id));return budgetDettesCourantes()?detteCentimes(crise):crise;}
// Clôture d'un club : le propriétaire prêteur transforme son apport en prêt (dette du club). Renvoie le montant prêté.
function pretAccorder(id,compte,apport,saison){
 if(!(apport>0)||!nativeClubOwner.preteur(id,compte.type))return 0;
 const info=typeof worldClub==='function'?worldClub(id):null;if(!info)return 0;
 const e=pretsEtat(),r=nativeClubOwner.accorder(e[id]??null,apport,saison,compte.enveloppe,budgetDettesCourantes());
 if(!(r.prete>0))return 0;
 e[id]={...r.pret,...(id===S.club?{vente:pretVenteProposee(r.pret.restant)}:{})};info.debt=budgetDettesCourantes()?detteCentimes((info.debt||0)+r.prete):(info.debt||0)+r.prete;
 return r.prete;
}
// Remboursement payé cette semaine (écriture du budget) : la dette et l'encours baissent d'autant.
// anticipe : remboursement hors des écritures de la semaine (vente du joueur proposé), à compter à part dans le résultat.
function pretRembourser(id,montant,anticipe=false){
 const e=S.pretsActionnaires,p=e?.[id];if(!p||!(montant>0))return;
 const paye=Math.min(p.restant,montant),info=typeof worldClub==='function'?worldClub(id):null;
 p.restant=budgetDettesCourantes()?detteCentimes(p.restant-paye):Math.round(p.restant-paye);if(info)info.debt=budgetDettesCourantes()?Math.max(0,detteCentimes((info.debt||0)-paye)):Math.max(0,Math.round((info.debt||0)-paye));
 if(anticipe){
  const k=S.clubBudget?.clubs?.[id];
  if(k){
   if(budgetDettesCourantes()){k.rembourse=detteCentimes((k.rembourse||0)+paye);k.rembourseAnticipe=detteCentimes((k.rembourseAnticipe||0)+paye);}
   else{k.rembourse=(k.rembourse||0)+paye;if(budgetMonde())k.rembourseAnticipe=(k.rembourseAnticipe||0)+paye;}
  }
 }
 if(p.restant<=0)delete e[id];
 if(anticipe&&id===S.club)budgetRafraichirPrevision();
}
// Inverse de pretRembourser (vente pour le prêt dont l'accord tombe : joueur disparu) : la dette est rétablie ; si le prêt avait été
// soldé (ligne supprimée), il est recréé d'après son état d'avant (avant).
function pretRestituer(id,montant,avant){
 if(!(montant>0))return false;
 const e=pretsEtat(),info=typeof worldClub==='function'?worldClub(id):null;
 const arrondi=budgetDettesCourantes()?detteCentimes:Math.round;
 if(e[id])e[id].restant=arrondi(e[id].restant+montant);
 else if(avant&&typeof avant==='object')e[id]={...avant,restant:arrondi(montant)};
 else return false;
 if(info)info.debt=budgetDettesCourantes()?detteCentimes((info.debt||0)+montant):Math.round((info.debt||0)+montant);
 const k=S.clubBudget?.clubs?.[id];
 if(k){
  k.rembourse=Math.max(0,arrondi((k.rembourse||0)-montant));
  if(k.rembourseAnticipe>0)k.rembourseAnticipe=Math.max(0,budgetDettesCourantes()?detteCentimes(k.rembourseAnticipe-montant):k.rembourseAnticipe-montant);
 }
 return true;
}
// Joueur que le président propose de vendre pour rembourser tout de suite : le mieux valorisé hors des cadres.
function pretVenteProposee(restant){
 if(typeof transferValue!=='function')return null;
 const c=club(),cadres=new Set(c.players.slice().sort((a,b)=>(typeof niveauMatch==='function'?niveauMatch(b):b.rating)-(typeof niveauMatch==='function'?niveauMatch(a):a.rating)||String(a.id).localeCompare(String(b.id))).slice(0,10).map(p=>p.id));
 const libres=c.players.filter(p=>!cadres.has(p.id)&&p.age>=23&&pretVendable(p)&&!(typeof saleBlocked==='function'&&saleBlocked(p)));
 const p=libres.map(p=>({p,v:pretPrix(p,transferValue(p))})).sort((a,b)=>b.v-a.v||String(a.p.id).localeCompare(String(b.p.id)))[0];
 return p?{joueur:p.p.id,prix:p.v}:null;
}
// Prix de la vente proposée : jamais au-dessus du plafond de l'indemnité (calendrier-mutations.cjs, calIndemnite), comme toute vente.
// Ligne de journal d'avant la marque « argentVrai » : prix d'avant, sans plafond.
const pretPrix=(p,prix)=>globalThis.nativeAncienArgentVrai||typeof calIndemnite!=='function'?prix:Math.min(prix,calIndemnite(p,prix));
// Joueur encore vendable : en fin de contrat, aucun club ne l'achète (même règle que la mise en vente).
const pretVendable=p=>!!globalThis.nativeAncienArgentVrai||typeof calRaisonVenteFin!=='function'||!calRaisonVenteFin(p);
function pretAcheteur(p,prix){
 const lg=typeof budgetLigue==='function'?budgetLigue(S.club):null;
 return S.clubs.filter(c=>c.id!==S.club&&(typeof professionalPlaces!=='function'||professionalPlaces(c)>0)&&c.cash-350000>=prix&&((worldClub(c.id)?.debt)||0)<2000000)
  .sort((a,b)=>(budgetLigue(b.id)===lg)-(budgetLigue(a.id)===lg)||b.cash-a.cash||a.id-b.id)[0]||null;
}
// Courrier du président (club-mail.cjs, déclencheur « pret_actionnaire ») : la saison qui suit le prêt.
function pretCourrier(){
 const p=S.pretsActionnaires?.[S.club];if(!p||p.saison!==S.season-1||p.repondu)return null;
 const j=p.vente?club().players.find(x=>x.id===p.vente.joueur&&pretVendable(x)):null,prix=j?pretPrix(j,p.vente.prix):0;
 const f=pretFenetre();
 const solde=j&&(!budgetDettesCourantes()||prix>=p.restant),partiel=!solde&&!globalThis.nativeAncienArgentVrai;
 const proposition=j?(solde?'Si tu préfères solder tout de suite, j’ai un acheteur pour ':'J’ai un acheteur pour ')+j.name+' ('+j.pos+') : '+nativeClubBudget.euros(prix)+'. Le prix de la vente irait directement au remboursement'+(solde?', et tu repartirais avec toute ta marge salariale.':'.')
  +(f?(f.bascule?' Les transferts prennent effet au changement de saison : la vente serait conclue et '+(partiel?'l’argent versé':'le prêt remboursé')+' tout de suite, mais il ne partirait que le ':' Nous sommes hors période des mutations : la vente serait conclue tout de suite, mais il ne partirait et '+(partiel?'l’argent ne serait versé':'le prêt ne serait remboursé')+' que le ')+nativeVenteJoueurs.dateFr(f.reouverture)+'.':'')
  :'Je ne vois personne à vendre sans affaiblir le groupe : il faudra rembourser sur la durée.';
 return {montant:nativeClubBudget.euros(p.dernier),encours:nativeClubBudget.euros(p.restant),annuite:nativeClubBudget.euros(p.annuite),saisons:Math.max(1,Math.ceil(p.restant/p.annuite)),proposition,joueur:j?j.name:''};
}
// Période des mutations (calendrier-mutations, décision de Léo du 19/11/2026) : hors période, la vente pour le prêt est
// conclue tout de suite et exécutée à l'ouverture (accord imposé de vente-joueurs.cjs), remboursement compris.
function pretFenetre(){
 if(typeof venteFenetre!=='function'||typeof venteNouvelAccord!=='function')return null;
 const f=venteFenetre();return f.ouverte||!f.reouverture?null:f;
}
function pretVenteRefus(){
 const p=S.pretsActionnaires?.[S.club];if(!p||p.repondu)return 'Le président a déjà tranché.';
 const j=p.vente?club().players.find(x=>x.id===p.vente.joueur):null;if(!j)return 'Le joueur proposé ne fait plus partie de l’effectif.';
 if(!pretVendable(j))return calRaisonVenteFin(j);
 if(typeof venteAccord==='function'&&venteAccord(j.id))return 'Une vente est déjà conclue pour ce joueur.';
 if(typeof calRaisonRetraite==='function'&&calRaisonRetraite(j))return calRaisonRetraite(j);
 if(typeof saleBlocked==='function'&&saleBlocked(j))return saleBlocked(j);
 if(S.live)return 'La vente se fera une fois la journée de championnat close.';
 if(!pretAcheteur(j,pretPrix(j,p.vente.prix)))return 'Aucun club n’a les moyens de l’acheter aujourd’hui.';
 return '';
}
// Solde du prêt une fois le prix de la vente affecté au remboursement (courrier de confirmation).
let pretSoldeVente=null;
// Versionné avec la décision : une réponse rejouée sous les règles de main (régime 0) n'enregistre aucun verdict et garde
// la confirmation de main.
function pretVerdictVente(){
 const solde=pretSoldeVente;pretSoldeVente=null;
 if(solde===null||!budgetDettesCourantes())return '';
 return solde>0?'Le club doit aujourd’hui '+nativeClubBudget.euros(solde)+' à l’actionnaire.':'Le prêt est remboursé tout de suite.';
}
// Réponse au courrier : 'accepter' (la dette reste) ou 'vendre' (vente immédiate, le prix rembourse le prêt).
function pretRepondre(choix){
 const p=S.pretsActionnaires?.[S.club];if(!p||p.repondu)return false;
 pretSoldeVente=null;
 if(choix==='vendre'){
  if(pretVenteRefus())return false;
  const j=club().players.find(x=>x.id===p.vente.joueur),prix=pretPrix(j,p.vente.prix),acheteur=pretAcheteur(j,prix),id='pret-'+S.season+'-'+j.id,f=pretFenetre();
  pretSoldeVente=Math.max(0,p.restant-prix);
  if(f){
   venteNouvelAccord({playerId:j.id,joueur:j.name,buyer:acheteur.id,acheteur:acheteur.name,fee:prix,date:f.reouverture,imposee:true,pret:true});
   delete S.economy.listings[j.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==j.id);
   transferEvent('Vente conclue pour rembourser le prêt de l’actionnaire : '+j.name+' rejoindra '+acheteur.name+' le '+nativeVenteJoueurs.dateFr(f.reouverture)+' pour '+money(prix)+'.');
   const reste=S.pretsActionnaires?.[S.club];if(reste)reste.repondu=true;
   return true;
  }
  S.economy.offers.push({id,playerId:j.id,buyer:acheteur.id,fee:prix,expires:S.economy.week});
  // Vente imposée pour rembourser le prêt : rien ne revient au budget de transferts (budget-transferts.cjs).
  if((typeof budgetTransfertsImposee==='function'?budgetTransfertsImposee(()=>acceptSale(id)):acceptSale(id))!==true)return false;
  const rembourse=Math.min(p.restant,prix);
  ledgerEntryV1('Remboursement anticipé du prêt de l’actionnaire',-rembourse);pretRembourser(S.club,rembourse,true);
 }
 const reste=S.pretsActionnaires?.[S.club];if(reste)reste.repondu=true;
 return true;
}

// ---- Changements de propriétaire (intersaison, avant le recalage des salaires et l'ouverture des comptes) ----
function proprietairesEtat(){const p=S.proprietaires;if(!p||p.version!==1||!Array.isArray(p.historique))S.proprietaires={version:1,historique:[]};return S.proprietaires;}
// forces : liste imposée (tests) à la place du tirage.
function proprietairesChanger(forces=null){
 if(!budgetLisible(S.clubBudget))return [];
 const E=nativeLeagueEconomy.CHAMPIONNATS,reputation=Object.fromEntries(Object.entries(E).map(([k,v])=>[k,v.reputation]));
 const clubs=S.clubs.map(c=>{const k=S.clubBudget.clubs[c.id],h=S.clubFinances?.clubs?.[c.id]||[];let pertes=0;for(let i=h.length-1;i>=0&&h[i][1]<-250;i--)pertes++;
  return {id:c.id,type:k.type,avant:k.division,apres:budgetLigue(c.id),rang:k.rang,taille:k.taille,base:c.base,pertes};});
 const liste=Array.isArray(forces)?forces:nativeClubOwner.changements(clubs,S.season,reputation),etat=proprietairesEtat();
 for(const x of liste){
  const c=S.clubs[x.id];S.clubBudget.clubs[x.id].type=x.vers;
  // Un prêt en cours reste dû : le nouveau propriétaire reprend le compte courant de l'ancien, ou le partant réclame son argent.
  etat.historique.push({saison:S.season,id:x.id,de:x.de,vers:x.vers,raison:x.raison});
  const texte=nativeClubOwner.annonce(c.name,x);
  if(typeof transferEvent==='function')transferEvent(texte);
  if(typeof nativeClubDirections!=='undefined'){try{nativeClubDirections.tally('proprietaire:'+(x.vers==='mecene'?'arrivee':'depart'),x.id);}catch(e){}}
  if(x.id===S.club){S.trust=Math.max(0,Math.min(100,(S.trust??50)+(x.vers==='mecene'?5:-5)));etat.courrier={saison:S.season,...x};}
  else if(budgetLigue(x.id)===budgetLigue(S.club)&&typeof news==='function')news(texte);
 }
 etat.historique=etat.historique.slice(-40);
 return liste;
}
// Courrier du club joué (club-mail.cjs, déclencheur « proprietaire_change ») : la saison du changement.
function proprietaireCourrier(){
 const x=S.proprietaires?.courrier;if(!x||x.saison!==S.season)return null;
 const raison={descente:'la descente',resultats:'une saison au fond du classement',pertes:'trois saisons de pertes',ambition:''}[x.raison]??'';
 return {arrivee:x.vers==='mecene'?'oui':'non',ancien:nativeClubOwner.LIBELLES[x.de]??'',nouveau:nativeClubOwner.LIBELLES[x.vers]??'',raison};
}
`;

module.exports = Object.freeze({ PRET, CHANGEMENTS, LIBELLES, preteur, accorder, remboursementSaison, changements, annonce, unite, BRANCHEMENT });
