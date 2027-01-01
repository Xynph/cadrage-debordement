'use strict';
// Défis de période du conseil d'administration (19/12/2026) : un cap de 4 à 6 semaines, lié à la situation réelle du
// club (série de défaites, derby, infirmerie pleine, trésorerie basse, jeunes à lancer, classement), coché tout seul.
//
// Mesure : uniquement des faits que le manager voit (résultats, classement, matchs joués par les jeunes, trésorerie,
// nombre de blessés). Jamais de chiffre caché. UN SEUL défi actif à la fois (jamais deux : un objectif caché ne doit pas toucher la confiance),
// jamais pendant la préparation ni au-delà de la saison régulière, une semaine de pause au moins entre deux.
// Clôture : à l'échéance, ou plus tôt quand c'est acquis (victoires, jeunes alignés, derby joué) ou devenu impossible.
// Effet : confiance du conseil +2 si tenu, −2 si manqué, bornée à 0-100 : S.trust, celle du jeu (jauge-conseil.cjs, 22/12/2026) ;
// S.nativeBoardCalendar.trust suit comme avant, sans lecteur ; rien d'autre. Courrier du président à la proposition et à la clôture (club-mail.cjs).
//
// Déterminisme : aucun tirage du générateur de S ni d'horloge réelle ; le choix de la durée passe par un hachage local.
// Actif seulement si S.defisConseil existe : posé à la création d'une carrière (marque `defisConseil` du journal,
// worker.cjs) ; les carrières d'avant n'ont ni état, ni courrier, ni effet.
//
// Sauvegarde : S.defisConseil = {version:1, seq, semaine, saison, actifs:[défi], clos:[défi clos], saisons:{[saison]:{proposes,
//  tenus, manques}}, attente?:[{type, cle, vars}] (courrier pas encore déposé)} ; défi = {id, genre, titre, saison, debut, echeance, cible, matchs?, adversaire?, fixture?} ;
//  clos ajoute {etat:'tenu'|'manque', fin, progres:{fait,sur,texte}, effet}.
// Projection : clubLife.defisConseil = {actif:[…], clos:[8 derniers], saison:{proposes,tenus,manques}} | null.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const VERSION=1,MAX_ATTENTE=4,MAX_CLOS=8,MAX_SAISONS=6,PAUSE=1,PAUSE_MANQUE=3,MAX_CLASSEMENT=2,MAX_SAISON=4,DUREE_MIN=4,DUREE_MAX=6,EFFET=2,AGE_JEUNE=21;
 const GENRES=['redressement','derby','infirmerie','tresorerie','jeunes','classement','pays'];
 const ETATS=['tenu','manque'];
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const text=(x,max=160)=>typeof x==='string'&&x.length>0&&x.length<=max;
 const check=(ok,msg)=>{if(!ok)throw Error('Défis du conseil : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const actif=s=>!!s&&obj(s.defisConseil)&&s.defisConseil.version===VERSION;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 // Hachage local (même calcul que pick, season-recap.cjs) : ne touche pas au générateur de la carrière.
 const hash=key=>{let h=2166136261;for(const ch of String(key)){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const pluriel=(n,mot)=>n+' '+mot+(Math.abs(n)>1?'s':'');
 const ordinal=n=>n===1?'1er':n+'e';
 const euros=n=>{const v=Math.round(n),t=String(Math.abs(v)).replace(/\B(?=(\d{3})+(?!\d))/g,' ');return (v<0?'−':'')+t+' €';};
 const nomClub=(s,i)=>String(s.clubs?.[i]?.name||'');
 const own=s=>s.clubs?.[s.club];
 const blesses=s=>(own(s)?.players||[]).filter(p=>Number(p?.injury)>0).length;
 const officiel=r=>r&&Array.isArray(r.pair)&&Array.isArray(r.score)&&!r.friendly&&r.competitionId!=='amical';
 const nosResultats=s=>(Array.isArray(s.history)?s.history:[]).filter(r=>officiel(r)&&r.season===s.season&&r.pair.includes(s.club));
 const issue=(s,r)=>{const i=r.pair.indexOf(s.club);return r.score[i]>r.score[1-i]?'V':r.score[i]<r.score[1-i]?'D':'N';};
 const nosRencontres=s=>(s.worldMode.fixtures||[]).filter(f=>f&&(f.homeId===s.club||f.awayId===s.club));
 const adversaire=(s,f)=>f.homeId===s.club?f.awayId:f.homeId;
 const ligue=s=>{try{return CDWorldCareer.leagueId(s);}catch(e){return null;}};
 const rang=s=>{try{const lid=ligue(s),rows=lid?CDWorldCareer.rows(s,lid):[];const i=(rows||[]).findIndex(r=>r.clubId===s.club);return i>=0?i+1:null;}catch(e){return null;}};
 // Place que le conseil demande pour la saison (même lecture que renvoi-manager.cjs) ; null sans objectif chiffré.
 const objectifSaison=s=>{const o=(s.nativeBoardCalendar?.objectives||[]).find(x=>x?.type==='rank'&&Number(x.target)>0);const t=Number(o?o.target:s.clubDirections?.clubs?.[s.club]?.objective);return Number.isInteger(t)&&t>0?t:null;};
 const tailleLigue=s=>{const lid=ligue(s);const m=lid?s.worldMode.leagues?.[lid]?.members:null;return Array.isArray(m)?m.length:0;};
 // Semaine de la dernière journée de championnat du club : rien ne court au-delà.
 const finReguliere=s=>{let fin=-1;for(const f of nosRencontres(s))if(f.phase==='league'&&Number.isInteger(f.week)&&f.week>fin)fin=f.week;return fin;};
 const premiereJournee=s=>{let d=Infinity;for(const f of nosRencontres(s))if(f.phase==='league'&&Number.isInteger(f.week)&&f.week<d)d=f.week;return d;};
 const estDerby=(s,i)=>{try{if(typeof isDerby==='function')return !!isDerby(s,s.clubs?.[s.club]?.id??s.club,s.clubs?.[i]?.id??i);}catch(e){}return false;};
 // Matchs joués par un jeune (21 ans ou moins) du club pendant le défi : fiches de match (match-notes.cjs, detail).
 function jeunesAlignes(s,d){
  const det=s.matchNotes?.saison===d.saison?s.matchNotes.detail:null;if(!obj(det))return [];
  const ids=new Set((own(s)?.players||[]).filter(p=>Number(p?.age)<=AGE_JEUNE).map(p=>String(p.id)));
  return Object.keys(det).filter(id=>ids.has(id)&&det[id].some(r=>Array.isArray(r)&&r[0]>=d.debut&&r[0]<d.echeance&&Number(r[3])>0)).sort();
 }
 // Enfants du pays (enfants-pays.cjs) : joueurs du club venus de son bassin ; vide sans S.enfantsPays.
 const enfantsPays=s=>{try{return nativeSystems.domain('enfantsPays').effectif(s);}catch(e){return [];}};
 const enfantsAlignes=(s,d)=>{
  const det=s.matchNotes?.saison===d.saison?s.matchNotes.detail:null,r=nosResultats(s).find(x=>x.fixtureId===d.fixture);if(!obj(det)||!r)return 0;
  return enfantsPays(s).filter(p=>(det[p.id]||[]).some(x=>Array.isArray(x)&&x[0]===r.week&&Number(x[3])>0)).length;
 };
 const jeunesDispo=s=>(own(s)?.players||[]).filter(p=>Number(p?.age)<=AGE_JEUNE&&!(Number(p?.injury)>0));
 // Progrès lisible d'un défi en cours (lecture seule) ; `fini` : acquis ou devenu impossible avant l'échéance.
 function progres(s,d){
  const w=s.worldMode.week,echu=w>=d.echeance;
  if(d.genre==='redressement'){
   const res=nosResultats(s).filter(r=>r.week>=d.debut&&r.week<d.echeance),v=res.filter(r=>issue(s,r)==='V').length,reste=Math.max(0,d.matchs-res.length);
   const statut=v>=d.cible?'tenu':echu||v+reste<d.cible?'manque':null;
   return {fait:v,sur:d.cible,ok:v>=d.cible,texte:pluriel(v,'victoire')+' sur '+d.cible+' · '+res.length+'/'+d.matchs+' matchs',statut};
  }
  if(d.genre==='derby'){
   const r=nosResultats(s).find(x=>x.fixtureId===d.fixture),e=r?issue(s,r):null;
   return {fait:e==='V'?1:0,sur:1,ok:e==='V',issue:e,texte:e===null?'À jouer':e==='V'?'Gagné':e==='N'?'Match nul':'Perdu',statut:e==='V'?'tenu':e!==null||echu?'manque':null};
  }
  if(d.genre==='pays'){
   const joue=nosResultats(s).some(x=>x.fixtureId===d.fixture),n=joue?enfantsAlignes(s,d):0;
   return {fait:n,sur:d.cible,ok:n>=d.cible,texte:joue?pluriel(n,'enfant')+' du pays sur '+d.cible:'À jouer',statut:joue?(n>=d.cible?'tenu':'manque'):echu?'manque':null};
  }
  if(d.genre==='jeunes'){
   const n=jeunesAlignes(s,d).length;
   return {fait:n,sur:d.cible,ok:n>=d.cible,texte:n+' jeune'+(n>1?'s':'')+' sur '+d.cible+' aligné'+(n>1?'s':''),statut:n>=d.cible?'tenu':echu?'manque':null};
  }
  if(d.genre==='classement'){
   const r=rang(s);
   return {fait:r??0,sur:d.cible,ok:r!==null&&r<=d.cible,texte:(r?ordinal(r)+' aujourd’hui':'Classement à venir')+' · '+ordinal(d.cible)+' ou mieux',statut:echu?(r!==null&&r<=d.cible?'tenu':'manque'):null};
  }
  if(d.genre==='tresorerie'){
   const c=Math.round(own(s)?.cash??0);
   return {fait:c,sur:d.cible,ok:c>=d.cible,texte:'Trésorerie '+euros(c)+' · seuil '+euros(d.cible),statut:echu?(c>=d.cible?'tenu':'manque'):null};
  }
  const b=blesses(s);
  return {fait:b,sur:d.cible,ok:b<=d.cible,texte:pluriel(b,'blessé')+' · '+d.cible+' au plus',statut:echu?(b<=d.cible?'tenu':'manque'):null};
 }
 const stats=(st,saison)=>st.saisons[saison]||(st.saisons[saison]={proposes:0,tenus:0,manques:0});
 // Courrier du président : mis en attente, puis déposé après la réception du jour (worker.cjs : relevé après le courrier) tant
 // que la boîte n'a pas son plafond du jour (cadence.maxParJour, comme les autres lettres) ; sinon le lendemain. Carrière qui porte
 // S.courrierSansLimite (22/12/2026) : aucun plafond, la lettre part le jour même.
 // Sans boîte du club tenue jour par jour (cadence hebdomadaire) : aucune lettre, l'attente est vidée.
 const courrier=(st,type,cle,vars)=>{st.attente=(st.attente||[]).concat([{type,cle,vars}]).slice(-MAX_ATTENTE);};
 function poster(s,st){
  if(!Array.isArray(st.attente)||!st.attente.length)return 0;
  const boite=s.clubMail;let d=null;try{d=CDWorldCareer.calendarToday(s);}catch(e){d=null;}
  if(!obj(boite)||!boite.last||typeof d!=='string'){delete st.attente;return 1;}
  const max=obj(s.courrierSansLimite)?Infinity:typeof nativeClubMailData!=='undefined'?nativeClubMailData.cadence?.maxParJour??3:3;
  let n=boite.mails.filter(m=>m.date===d&&m.arrivee===undefined).length,k=0;
  while(st.attente.length&&n<max){const c=st.attente.shift();let ok=false;try{ok=nativeSystems.domain('clubMail').deposer(s,c.type,c.cle,c.vars);}catch(e){ok=false;}if(ok)n++;k++;}
  if(!st.attente.length)delete st.attente;
  return k;
 }
 // Défi proposé selon la situation, du plus pressant au plus ordinaire ; null si rien ne tient dans la période.
 function choisir(s,st,w,fin){
  const cle=s.season+':'+s.club+':'+w;
  const duree=(base)=>Math.min(base,fin+1-w);
  const d0=DUREE_MIN+hash('duree:'+cle)%(DUREE_MAX-DUREE_MIN+1),dur=duree(d0);
  if(dur<DUREE_MIN)return [];
  const fx=nosRencontres(s).filter(f=>Number.isInteger(f.week)&&f.week>=w&&!s.history.some(r=>r.fixtureId===f.id)).sort((a,b)=>a.week-b.week||(a.id<b.id?-1:1));
  const dans=n=>fx.filter(f=>f.week<w+n);
  const res=nosResultats(s);let serie=0;for(let i=res.length-1;i>=0&&issue(s,res[i])==='D';i--)serie++;
  const base={saison:s.season,debut:w};
  const cands=[];
  if(serie>=2&&dans(dur).length>=3){
   const n=dans(dur).length,c=Math.max(2,Math.floor(n/2));
   cands.push({...base,genre:'redressement',echeance:w+dur,matchs:n,cible:c,titre:c+' victoire'+(c>1?'s':'')+' sur les '+n+' prochains matchs'});
  }
  const derby=fx.find(f=>f.week<w+duree(DUREE_MAX)&&estDerby(s,adversaire(s,f)));
  if(derby){
   const n=Math.max(DUREE_MIN,derby.week+1-w),a=adversaire(s,derby);
   // Une fois sur deux, quand le club a de quoi : des enfants du pays sur le terrain, plutôt que la victoire.
   const pays=enfantsPays(s).filter(p=>!(Number(p.injury)>0)).length;
   if(n<=duree(DUREE_MAX)&&pays>=2&&hash('pays:'+cle)%2===0){const c=Math.min(3,pays);cands.push({...base,genre:'pays',echeance:w+n,cible:c,fixture:String(derby.id),adversaire:a,titre:'Faire jouer '+c+' enfants du pays contre '+nomClub(s,a)});}
   if(n<=duree(DUREE_MAX))cands.push({...base,genre:'derby',echeance:w+n,cible:1,fixture:String(derby.id),adversaire:a,titre:'Battre '+nomClub(s,a)+' dans le derby'});
  }
  const b=blesses(s),cash=own(s)?.cash??0,masse=(own(s)?.players||[]).reduce((n,p)=>n+(Number(p?.salary)||0),0);
  if(b>=5)cands.push({...base,genre:'infirmerie',echeance:w+dur,cible:b-2,titre:'Ramener l’infirmerie à '+(b-2)+' blessés au plus'});
  if(cash>0&&masse>0&&cash<4*masse){const c=Math.floor(cash*0.9/10000)*10000;if(c>0)cands.push({...base,genre:'tresorerie',echeance:w+dur,cible:c,titre:'Garder la trésorerie au-dessus de '+euros(c)});}
  const jd=jeunesDispo(s);
  if(jd.length>=2&&dans(dur).length>=2&&jeunesAlignes(s,{saison:s.season,debut:w-4,echeance:w}).length===0)cands.push({...base,genre:'jeunes',echeance:w+dur,cible:2,titre:'Faire jouer 2 joueurs de '+AGE_JEUNE+' ans ou moins'});
  const r=rang(s),n=tailleLigue(s);
  // Classement : seulement après trois journées jouées (avant, le tableau ne dit encore rien).
  if(r&&n>=4&&res.filter(x=>x.phase==='league').length>=3){let c=r<=Math.ceil(n/3)?r:r-1;
   // Marque pertinenceCourrier : un club en avance sur son objectif n'a jamais à faire mieux que le milieu du chemin
   // entre sa place et cet objectif (2e pour un objectif de 12e : « rester 7e ou mieux »).
   const but=objectifSaison(s);if(globalThis.nativeAncienPertinenceCourrier!==true&&but&&r<but)c=Math.ceil((r+but)/2);
   cands.push({...base,genre:'classement',echeance:w+dur,cible:c,titre:c>=r?'Rester '+ordinal(c)+' ou mieux':'Gagner une place : '+ordinal(c)+' ou mieux'});}
  // Variété : jamais deux fois de suite le même genre, au plus deux défis de classement et quatre défis par saison.
  const deSaison=st.clos.filter(x=>x.saison===s.season),dernier=st.clos.at(-1);
  if(deSaison.length>=MAX_SAISON)return [];
  const libres=cands.filter(c=>!(dernier&&dernier.genre===c.genre)&&!(c.genre==='classement'&&deSaison.filter(x=>x.genre==='classement').length>=MAX_CLASSEMENT));
  return libres.slice(0,1);
 }
 // Phrase de la lettre de proposition : en toutes lettres, sans reprendre le titre de l'écran (qui peut contenir « : »).
 function propositionTexte(s,d){
  const sem=(d.echeance-d.debut)+' semaines',cap='Coach, pour les '+sem+' à venir, le conseil ';
  if(d.genre==='redressement')return cap+'attend '+pluriel(d.cible,'victoire')+' sur les '+d.matchs+' prochains matchs.';
  if(d.genre==='derby')return cap+'attend une victoire dans le derby contre '+nomClub(s,d.adversaire)+'.';
  if(d.genre==='pays')return cap+'souhaite voir '+d.cible+' enfants du pays sur le terrain dans le derby contre '+nomClub(s,d.adversaire)+'.';
  if(d.genre==='jeunes')return cap+'souhaite voir au moins '+d.cible+' joueurs de '+AGE_JEUNE+' ans ou moins sur le terrain.';
  if(d.genre==='classement')return cap+(/^Gagner/.test(d.titre)?'attend que le club gagne une place et soit '+ordinal(d.cible)+' ou mieux.':'attend que le club reste '+ordinal(d.cible)+' ou mieux.');
  if(d.genre==='tresorerie')return cap+'veut que la trésorerie reste au-dessus de '+euros(d.cible)+'.';
  return cap+'souhaite voir l’infirmerie ramenée à '+d.cible+' blessés au plus.';
 }
 // Phrase de la lettre de clôture : en toutes lettres, sans les séparateurs ni les compteurs de l'écran du Bureau.
 function bilanTexte(s,d,p){
  if(d.genre==='redressement')return pluriel(p.fait,'victoire')+' pour '+d.cible+' attendues sur les '+d.matchs+' matchs du cap';
  if(d.genre==='derby')return p.fait?'victoire dans le derby contre '+nomClub(s,d.adversaire):'le derby contre '+nomClub(s,d.adversaire)+' n’a pas été gagné';
  if(d.genre==='pays')return pluriel(p.fait,'enfant')+' du pays sur le terrain pour '+d.cible+' attendus';
  if(d.genre==='jeunes')return pluriel(p.fait,'jeune')+' aligné'+(p.fait>1?'s':'')+' sur '+d.cible+' attendus';
  if(d.genre==='classement')return p.fait?'le club est '+ordinal(p.fait)+' pour un objectif de '+ordinal(d.cible)+' ou mieux':'le classement n’a pas atteint l’objectif de '+ordinal(d.cible)+' ou mieux';
  if(d.genre==='tresorerie')return 'la trésorerie est à '+euros(p.fait)+' pour un seuil de '+euros(d.cible);
  return pluriel(p.fait,'blessé')+' à l’infirmerie pour '+d.cible+' au plus';
 }
 function clore(s,st,d,p){
  const tenu=p.statut==='tenu',effet=d.saison===s.season?(tenu?EFFET:-EFFET):0;
  const b=s.nativeBoardCalendar;let applique=0;
  if(effet&&obj(b)&&b.season===s.season&&Number.isFinite(b.trust)){const avant=b.trust;b.trust=Math.max(0,Math.min(100,b.trust+effet));applique=b.trust-avant;}
  nativeSystems.domain('jaugeConseil').evenement(effet);
  const c={...d,etat:tenu?'tenu':'manque',fin:s.worldMode.week,progres:{fait:p.fait,sur:p.sur,texte:p.texte},effet:applique};
  st.clos.push(c);st.clos=st.clos.slice(-MAX_CLOS);
  const t=stats(st,d.saison);if(tenu)t.tenus++;else t.manques++;
  courrier(st,'defi_conseil_bilan',d.id,{sujet:(tenu?'Cap tenu : ':'Cap manqué : ')+String(d.titre).replace(/\s*:\s*/g,', '),
   texte:'Coach, '+bilanTexte(s,d,p)+'. '+(tenu?'Le conseil en prend note. Merci.':'Le conseil en prend note. On repart.'),signature:'Le président'});
  return c;
 }
 // Relevé après chaque commande (worker.cjs) : clôtures, puis à chaque nouvelle semaine une éventuelle proposition.
 function observe(){
  const s=etat();
  if(!actif(s)||!monde(s)||s.live&&!s.live.finished||!Number.isInteger(s.worldMode.week))return 0;
  return releve(s)+poster(s,s.defisConseil);
 }
 function releve(s){
  const st=s.defisConseil,w=s.worldMode.week;let n=0;
  for(const d of st.actifs.slice()){
   const p=d.saison===s.season?progres(s,d):{fait:0,sur:d.cible,texte:'Saison terminée',statut:'manque'};
   if(!p.statut)continue;
   st.actifs=st.actifs.filter(x=>x!==d);clore(s,st,d,p);n++;
  }
  if(st.semaine===w&&st.saison===s.season)return n;
  st.semaine=w;st.saison=s.season;n++;
  if(st.actifs.length||s.phase==='ended')return n;
  const dernier=st.clos.at(-1);
  if(dernier&&dernier.saison===s.season&&w<=dernier.fin+(dernier.etat==='manque'?PAUSE_MANQUE:PAUSE))return n;
  const fin=finReguliere(s);
  // Pas de défi pendant la préparation : la saison commence à la première journée de championnat jouée.
  if(fin<0||w<=premiereJournee(s)||!nosResultats(s).some(r=>r.phase==='league'))return n;
  for(const d of choisir(s,st,w,fin)){
   d.id='defi-'+(++st.seq);st.actifs.push(d);stats(st,s.season).proposes++;
   courrier(st,'defi_conseil',d.id,{sujet:'Un cap pour les semaines à venir',texte:propositionTexte(s,d),signature:'Le président'});
  }
  const cles=Object.keys(st.saisons).map(Number).sort((a,b)=>a-b);
  for(const k of cles.slice(0,Math.max(0,cles.length-MAX_SAISONS)))delete st.saisons[k];
  return n;
 }
 // Création d'une carrière marquée (worker.cjs, marque de journal `defisConseil`).
 function activer(s){if(s&&!obj(s.defisConseil))s.defisConseil={version:VERSION,seq:0,semaine:null,saison:null,actifs:[],clos:[],saisons:{}};return true;}
 // Fenêtre du défi pour l'écran : journées de championnat couvertes (n = journée de la rencontre + 1, comme la frise) et, pour un
 // défi de matchs, une étape par rencontre : V, N, D jouée, « prochain » pour la suivante, « avenir » ensuite.
 function fenetre(s,d){
  const fx=nosRencontres(s).filter(f=>Number.isInteger(f.week)&&f.week>=d.debut&&f.week<d.echeance).sort((a,b)=>a.week-b.week||(a.date<b.date?-1:a.date>b.date?1:0));
  const tour=f=>Number.isInteger(f.competitionRound)?f.competitionRound:f.round,tours=fx.filter(f=>f.phase==='league'&&Number.isInteger(tour(f))).map(f=>tour(f)+1);
  const out={journeeDebut:tours.length?Math.min(...tours):0,journeeFin:tours.length?Math.max(...tours):0};
  if(d.genre==='redressement'||d.genre==='derby'||d.genre==='pays'){
   const res=new Map(nosResultats(s).map(r=>[r.fixtureId,r]));let suivant=false;
   out.etapes=(d.genre==='derby'||d.genre==='pays'?fx.filter(f=>String(f.id)===d.fixture):fx).map(f=>{const r=res.get(f.id);if(r)return issue(s,r);if(!suivant){suivant=true;return 'prochain';}return 'avenir';});
  }
  return out;
 }
 // Tuiles chiffrées du Bureau, propres à chaque genre et déjà formatées : objectif, état actuel (`ok` : l'objectif tient
 // aujourd'hui), puis les matchs restants (défis de matchs) ou les semaines restantes.
 function tuiles(s,d,p){
  const reste=Math.max(0,d.echeance-s.worldMode.week),sem={l:'SEMAINES',v:String(reste)};
  const fx=nosRencontres(s).filter(f=>Number.isInteger(f.week)&&f.week>=d.debut&&f.week<d.echeance),res=new Set(nosResultats(s).map(r=>r.fixtureId));
  const matchs={l:'MATCHS',v:String(fx.filter(f=>!res.has(f.id)).length)};
  if(d.genre==='redressement')return [{l:'OBJECTIF',v:pluriel(d.cible,'victoire')},{l:'ACTUEL',v:String(p.fait),ok:p.ok},matchs];
  if(d.genre==='derby')return [{l:'OBJECTIF',v:'Victoire'},{l:'ACTUEL',v:p.issue==='V'?'Gagné':p.issue==='N'?'Nul':p.issue==='D'?'Perdu':'À jouer',ok:p.ok},{l:'MATCHS',v:p.issue?'0':'1'}];
  if(d.genre==='pays')return [{l:'OBJECTIF',v:d.cible+' du pays'},{l:'ACTUEL',v:p.texte==='À jouer'?p.texte:String(p.fait),ok:p.ok},matchs];
  if(d.genre==='jeunes')return [{l:'OBJECTIF',v:pluriel(d.cible,'jeune')},{l:'ACTUEL',v:String(p.fait),ok:p.ok},sem];
  if(d.genre==='classement')return [{l:'OBJECTIF',v:ordinal(d.cible)+' ou mieux'},{l:'ACTUEL',v:p.fait?ordinal(p.fait):'—',ok:p.ok},sem];
  if(d.genre==='tresorerie')return [{l:'OBJECTIF',v:euros(d.cible)},{l:'ACTUEL',v:euros(p.fait),ok:p.ok},sem];
  return [{l:'OBJECTIF',v:d.cible+' au plus'},{l:'ACTUEL',v:pluriel(p.fait,'blessé'),ok:p.ok},sem];
 }
 const vue=(d,p,e,s)=>({id:d.id,genre:d.genre,titre:d.titre,debut:d.debut,echeance:d.echeance,...(s?fenetre(s,d):{}),progres:{fait:p.fait,sur:p.sur,texte:p.texte},etat:e,...(s&&e==='en-cours'?{tuiles:tuiles(s,d,p)}:{})});
 function project(){
  const s=etat();if(!actif(s))return null;
  const st=s.defisConseil,t=st.saisons[s.season]||{proposes:0,tenus:0,manques:0};
  let act=[];try{act=monde(s)?st.actifs.map(d=>vue(d,progres(s,d),'en-cours',s)):[];}catch(e){act=[];}
  return {actif:act,clos:st.clos.slice().reverse().map(d=>vue(d,d.progres,d.etat)),saison:{proposes:t.proposes,tenus:t.tenus,manques:t.manques}};
 }
 // Nombre de défis tenus et proposés de la saison (récap de fin de saison) ; null sans la marque.
 function bilanSaison(s,saison){const t=actif(s)?s.defisConseil.saisons[saison]:null;return t?{proposes:t.proposes,tenus:t.tenus,manques:t.manques}:null;}
 function validDefi(d,clos){
  check(obj(d)&&/^defi-\d{1,9}$/.test(d.id)&&GENRES.includes(d.genre)&&text(d.titre)&&int(d.saison,1,1e6)&&int(d.debut,0,200)&&int(d.echeance,d.debut+1,200)&&d.echeance-d.debut<=DUREE_MAX&&Number.isFinite(d.cible),'défi invalide');
  check(d.matchs===undefined||int(d.matchs,1,20),'nombre de matchs invalide');
  check(d.fixture===undefined||text(d.fixture,120),'rencontre invalide');
  check(d.adversaire===undefined||int(d.adversaire,0,1e6),'adversaire invalide');
  if(clos)check(ETATS.includes(d.etat)&&int(d.fin,0,200)&&obj(d.progres)&&Number.isFinite(d.progres.fait)&&Number.isFinite(d.progres.sur)&&text(d.progres.texte)&&int(d.effet,-EFFET,EFFET),'défi clos invalide');
  else check(d.etat===undefined,'défi en cours invalide');
 }
 function validate(s){
  if(!s||s.defisConseil===undefined)return true;
  const st=s.defisConseil;
  check(st.attente===undefined||Array.isArray(st.attente)&&st.attente.length>=1&&st.attente.length<=MAX_ATTENTE&&st.attente.every(c=>obj(c)&&['defi_conseil','defi_conseil_bilan'].includes(c.type)&&/^defi-\d{1,9}$/.test(c.cle)&&obj(c.vars)&&Object.values(c.vars).every(v=>text(v,400)&&!/[\n\r]/.test(v))),'courrier en attente invalide');
  check(obj(st)&&st.version===VERSION&&int(st.seq,0,1e9)&&(st.semaine===null||int(st.semaine,0,200))&&(st.saison===null||int(st.saison,1,1e6))&&Array.isArray(st.actifs)&&st.actifs.length<=1&&Array.isArray(st.clos)&&st.clos.length<=MAX_CLOS&&obj(st.saisons)&&Object.keys(st.saisons).length<=MAX_SAISONS+1,'état invalide');
  const ids=new Set();
  for(const d of st.actifs){validDefi(d,false);check(!ids.has(d.id),'défi en double');ids.add(d.id);}
  for(const d of st.clos){validDefi(d,true);check(!ids.has(d.id),'défi en double');ids.add(d.id);}
  for(const [k,t] of Object.entries(st.saisons))check(int(Number(k),1,1e6)&&obj(t)&&int(t.proposes,0,100)&&int(t.tenus,0,100)&&int(t.manques,0,100)&&t.tenus+t.manques<=t.proposes,'bilan de saison invalide');
  return true;
 }
 return {project,validate,execute(){throw Error('Aucune commande des défis du conseil.');},installHooks(){return true;},observe,activer,bilanSaison,progres:(s,d)=>progres(s,d)};
}
module.exports={files,commands,factory};
