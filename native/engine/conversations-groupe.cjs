'use strict';
// Réunion du groupe dans le panneau de conversation (lot 6 des vraies conversations, 07/12/2026). L'invitation
// « Réunion du groupe » (scene-invitations.cjs, après une série : consolider, repartir, rebond) s'ouvre dans le même panneau
// de droite que les entretiens : le capitaine parle au nom du groupe, et un joueur mécontent peut prendre la parole (voix
// discordante). AU PLUS 2 échanges. Domaine séparé : conversations.cjs et scene-invitations.cjs restent intacts (seul ajout,
// l'export de teamChoice, déjà utilisé par l'ancien écran).
//  - 1er échange = la décision, nommée sur la pilule (Rassembler, Exiger, Apaiser), sans chiffre. Elle est appliquée tout
//    de suite par le domaine des invitations, exactement comme l'ancien écran : scene_invitation_open, puis
//    scene_invitation_reply avec la réponse de l'ancien écran qui mène au même choix (teamChoice -> v39TeamTalk : moral et
//    cohésion habituels, une fois par semaine, lastTeamDecision), puis scene_invitation_close. Rien de perdu, rien de plus.
//  - Le capitaine réagit (son caractère, le sujet, une part d'imprévu hachée). Puis : la voix discordante parle s'il y a un
//    mécontent (satisfaction sous 45, le plus bas, départage par identifiant) ; sinon, si la réaction est bonne, il clôt ;
//    sinon il relance (« Et maintenant, coach ? »).
//  - 2e échange (voix ou relance) : la réponse de la voix (ou du capitaine) puis le mot de la fin du capitaine. Une bonne
//    réponse à la voix discordante relève sa satisfaction (bien : +2, très bien : +3) ; jamais de baisse : la réunion
//    jouée ne fait jamais moins que l'ancien choix.
//  - Panneau seulement si : suivi du vestiaire actif (satisfactionVersion), vie du groupe active et réunion de la semaine
//    libre (v39), capitaine disponible (CDRelationsV70.leader), invitation en attente, disponible et non ouverte à l'ancien
//    écran. Sinon l'ancien écran, inchangé.
//  - Aucun Math.random : hachage FNV de la graine, de la saison, de la semaine, de l'invitation et de l'échange.
// Sauvegarde (créée à la première ouverture seulement : une carrière qui n'en ouvre aucune reste identique) :
// S.conversationsGroupe = {version:1, courante:C|null, historique:[H] (30 au plus), dits:[clé] (16 au plus)}.
// Commandes : conversation_groupe_ouvrir {context, invitation}, conversation_groupe_dire {context, id, phrase}.
// Projection : model.clubLife.conversationsGroupe = {version, context, reunions:[{invitation, sujet}], courante}.
const DATA=require('./conversations-groupe-repliques.json');
const files=Object.freeze([]),commands=Object.freeze(['conversation_groupe_ouvrir','conversation_groupe_dire']);
const prelude='const nativeConversationsGroupeData=JSON.parse('+JSON.stringify(JSON.stringify(DATA))+');';
function factory(donnees,outils,invitations){
 const BANQUE=donnees||(typeof nativeConversationsGroupeData!=='undefined'?nativeConversationsGroupeData:null);
 const J=()=>outils||(typeof nativeSystems!=='undefined'?nativeSystems.domain('conversations'):null);
 const INV=()=>invitations||(typeof nativeSystems!=='undefined'?nativeSystems.domain('sceneInvitations'):null);
 const DECISIONS=Object.freeze({rassembler:'Rassembler',exiger:'Exiger',apaiser:'Apaiser'});
 // Ce que le groupe attend selon la série (décision de l'échange 1).
 const SUJETS_MOD=Object.freeze({
  consolider:Object.freeze({exiger:1,apaiser:-1}),
  repartir:Object.freeze({rassembler:1}),
  rebond:Object.freeze({rassembler:1,exiger:-1})});
 // Le mécontent veut être écouté ; la franchise le braque (même tendance que le sujet « mecontent » des entretiens).
 const VOIX_MOD=Object.freeze({ecoute:1,franchise:-1});
 const BORNE=5,MAX_ECHANGES=2,MAX_HISTORIQUE=30,MEMOIRE=16,SEUIL_VOIX=45,SEUILS_ATTITUDE=Object.freeze([30,45,55,65,80]);
 const vm=()=>typeof S==='undefined'?null:S;
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const entier=(x,a=-1e9,b=1e9)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,max=300)=>typeof x==='string'&&x.length>0&&x.length<=max&&!/[\u0000-\u001f]/.test(x);
 const objet=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const cles=(x,ok)=>objet(x)&&Object.keys(x).every(k=>ok.includes(k));
 const hache=t=>J().hache(t);
 const graine=s=>Number.isInteger(s?.careerVariation?.seed)?s.careerVariation.seed:0;
 const semaine=s=>s?.economy?.week??0;
 const context=s=>({season:s.season,week:semaine(s),club:s.club});
 const sujet=id=>BANQUE&&Object.hasOwn(BANQUE.sujets,id)?BANQUE.sujets[id]:null;
 const moment=id=>BANQUE&&Object.hasOwn(BANQUE.moments,id)?BANQUE.moments[id]:null;
 const phrase=id=>BANQUE&&Object.hasOwn(BANQUE.phrases,id)?BANQUE.phrases[id]:null;
 const bucket=d=>d==='tres_bien'||d==='bien'?'bien':d==='neutre'?'neutre':'mal';
 const tendance=e=>e>=3?'▲▲':e>0?'▲':e<=-3?'▼▼':e<0?'▼':'=';
 const geste=(m,cle)=>Array.isArray(m?.geste)&&m.geste.length?m.geste[hache(cle+':geste')%m.geste.length]:'';
 // --- Lecture du club ----------------------------------------------------------------------------------------------
 const effectif=s=>s?.clubs?.[s.club]?.players||[];
 const joueur=(s,id)=>effectif(s).find(p=>p&&p.id===id)||null;
 const score=p=>Number.isFinite(p?.satisfaction?.score)?p.satisfaction.score:65;
 const traitDe=p=>{try{return typeof CDLivingLockerRoom!=='undefined'?String(CDLivingLockerRoom.personality(p)?.trait||''):'';}catch(e){return '';}};
 function capitaine(s){try{return typeof CDRelationsV70!=='undefined'?CDRelationsV70.leader(s)||null:null;}catch(e){return null;}}
 function voixDe(s,cap){
  const l=effectif(s).filter(p=>p&&p.id!==cap?.id&&Number.isFinite(p.satisfaction?.score)&&p.satisfaction.score<SEUIL_VOIX);
  l.sort((a,b)=>a.satisfaction.score-b.satisfaction.score||(a.id<b.id?-1:1));
  return l[0]||null;
 }
 // Le mécontent parle de sa situation : blessé, titulaire, ou hors du quinze.
 const momentVoix=(s,v)=>Number(v.injury)>0?'grp.voix.blesse':Array.isArray(s.lineup)&&s.lineup.slice(0,15).includes(v.id)?'grp.voix.titulaire':'grp.voix';
 const enVoix=id=>id==='grp.voix'||id==='grp.voix.titulaire'||id==='grp.voix.blesse';
 // Réunion de la semaine encore libre (v39TeamTalk refuserait sinon : l'ancien écran garde la main).
 const reunionLibre=s=>typeof v39Active==='function'&&typeof v39Week==='function'&&typeof v39TeamTalk==='function'&&v39Active()&&s.v39.lastTalk!==v39Week();
 const etatG=s=>objet(s?.conversationsGroupe)?s.conversationsGroupe:null;
 // Invitation « Réunion du groupe » qu'on peut tenir dans le panneau maintenant (null sinon).
 function reunion(s,id){
  if(s.satisfactionVersion!==1||!J()||!INV()||!reunionLibre(s)||!capitaine(s))return null;
  if(s.live&&!s.live.finished)return null;
  const st=s.sceneInvitations;if(!st||st.activeId!==null)return null;
  const brut=st.invitations.find(e=>e.id===id);
  if(!brut||brut.kind!=='team_meeting'||brut.status!=='pending'||brut.decision||!sujet(brut.topic))return null;
  const vue=(INV().project()?.invitations||[]).find(e=>e.id===id);
  return vue&&vue.available?brut:null;
 }
 // --- Réaction (pure) -------------------------------------------------------------------------------------------------
 function reaction(nature,trait,mods,cle){
  let r=(J().BASE[nature]||0)+(J().TRAITS[nature]?.[trait]||0)+(mods||0);
  r+=[-1,0,0,1][hache(cle+':imprevu')%4];
  return borne(r,-BORNE,BORNE);
 }
 // --- État ------------------------------------------------------------------------------------------------------------
 function etat(s,ecrire){
  const e=etatG(s);if(e)return e;
  const neuf={version:1,courante:null,historique:[],dits:[]};
  if(ecrire&&s)s.conversationsGroupe=neuf;
  return neuf;
 }
 const noterDit=(e,cle)=>{e.dits=e.dits.filter(x=>x!==cle);e.dits.push(cle);e.dits=e.dits.slice(-MEMOIRE);};
 const dire1=(e,liste,base,trait,degre,cle)=>{const x=J().choisir(liste,base,trait,degre,{},e.dits,cle);noterDit(e,x.cle);return x.t;};
 function options(c){
  if(!c||c.fin)return [];
  const m=moment(c.moment);if(!m)return [];
  return (m.choix||[]).filter(id=>phrase(id)).slice(0,3).map(id=>{const ph=phrase(id);
   return {id,texte:ph.texte,nature:ph.nature,...(ph.decision?{decision:DECISIONS[ph.decision]}:{})};});
 }
 function ouvrir(s,p){
  if(!texte(p.invitation,240))throw Error('Réunion : invitation indisponible.');
  const inv=reunion(s,p.invitation);if(!inv)throw Error('Réunion : invitation indisponible.');
  const e0=etatG(s);
  if(e0?.courante&&!e0.courante.fin&&e0.courante.invitation===inv.id)throw Error('Réunion : déjà ouverte.');
  const cap=capitaine(s),v=voixDe(s,cap),su=sujet(inv.topic),m=moment(su.ouverture);
  if(!m)throw Error('Réunion : invitation indisponible.');
  const trait=traitDe(cap),cle=graine(s)+':'+s.season+':'+semaine(s)+':'+inv.id+':groupe:0';
  const e=etat(s,true);
  if(e.courante&&!e.courante.fin)clore(e,'interrompue');
  const t=dire1(e,m.dit,su.ouverture,trait,'neutre',cle);
  e.courante={id:s.season+':'+semaine(s)+':'+inv.id,invitation:inv.id,sujet:inv.topic,season:s.season,week:semaine(s),capitaine:cap.id,trait,
   voix:v?v.id:'',traitVoix:v?traitDe(v):'',avant:score(cap),moment:su.ouverture,ouverture:{t,g:geste(m,cle)},tours:[],decision:'',
   effets:{moral:0,cohesion:0,voix:0},fin:''};
 }
 function clore(e,issue){
  const c=e.courante;c.fin=issue;c.moment='';
  e.historique.unshift({id:c.id,invitation:c.invitation,sujet:c.sujet,season:c.season,week:c.week,capitaine:c.capitaine,voix:c.voix,
   decision:c.decision,chemin:c.tours.map(t=>t.p),reactions:c.tours.map(t=>t.r),issue});
  e.historique=e.historique.slice(0,MAX_HISTORIQUE);
 }
 // La décision par le domaine des invitations, comme l'ancien écran (même réponse, mêmes effets, même reçu).
 function decider(s,c,decision){
  const inv=INV();if(!inv||typeof inv.teamChoice!=='function')throw Error('Réunion : invitation indisponible.');
  const moral=s.morale,coh=s.v39?.cohesion;
  inv.execute('scene_invitation_open',{id:c.invitation});
  const opt=(inv.project()?.active?.options||[]).find(o=>inv.teamChoice(o)===decision);
  if(!opt)throw Error('Réunion : décision indisponible.');
  inv.execute('scene_invitation_reply',{id:c.invitation,choiceId:opt.id});
  inv.execute('scene_invitation_close',{id:c.invitation});
  const e=s.sceneInvitations.invitations.find(x=>x.id===c.invitation);
  if(e?.decision?.effect!=='team_talk')throw Error('Réunion : décision indisponible.');
  c.effets.moral=Number.isFinite(moral)?s.morale-moral:0;
  c.effets.cohesion=Number.isFinite(coh)&&Number.isFinite(s.v39?.cohesion)?s.v39.cohesion-coh:0;
 }
 function dire(s,p){
  const e=etatG(s),c=e?.courante;
  if(!c||c.fin||c.id!==p.id)throw Error('Réunion : aucune réunion en cours.');
  if(c.season!==s.season||c.week!==semaine(s))throw Error('Réunion périmée.');
  const cap=joueur(s,c.capitaine);if(!cap)throw Error('Réunion : capitaine absent de l’effectif.');
  if(!texte(p.phrase,80)||!options(c).some(o=>o.id===p.phrase))throw Error('Réunion : phrase indisponible.');
  const ph=phrase(p.phrase),i=c.tours.length,cle=graine(s)+':'+s.season+':'+semaine(s)+':'+c.invitation+':groupe:'+(i+1)+':'+p.phrase;
  if(i===0){
   if(!ph.decision)throw Error('Réunion : phrase indisponible.');
   decider(s,c,ph.decision);c.decision=ph.decision;
   const r=reaction(ph.nature,c.trait,SUJETS_MOD[c.sujet]?.[ph.decision]||0,cle),d=J().degreDe(r),b=bucket(d);
   // Après une victoire, exiger mal reçu n'est pas « les gars pointés du doigt » : ils voulaient savourer.
   const base='grp.cap.'+ph.decision+'.'+b+(ph.decision==='exiger'&&b==='mal'&&c.sujet!=='repartir'?'.serie':''),m=moment(base);
   const dits=[{q:'cap',t:dire1(e,m.dit,base,c.trait,d,cle),g:geste(m,cle)}];
   const v=c.voix?joueur(s,c.voix):null;
   if(v){const bv=momentVoix(s,v),mv=moment(bv);dits.push({q:'voix',t:dire1(e,mv.dit,bv,c.traitVoix,'neutre',cle+':voix'),g:geste(mv,cle+':voix')});c.moment=bv;}
   else if(b!=='bien'){const mr=moment('grp.relance');dits[0].t+=' '+dire1(e,mr.dit,'grp.relance',c.trait,'neutre',cle+':relance');c.moment='grp.relance';}
   c.tours.push({p:p.phrase,r,dits});
   if(!enVoix(c.moment)&&c.moment!=='grp.relance')clore(e,'close');
   return;
  }
  // 2e et dernier échange : à la voix discordante, ou au capitaine qui relance.
  const voix=enVoix(c.moment),v=voix?joueur(s,c.voix):null;
  if(voix&&!v)throw Error('Réunion : joueur absent de l’effectif.');
  const r=voix?reaction(ph.nature,c.traitVoix,(VOIX_MOD[ph.nature]||0)+(score(v)<35?-1:0),cle):reaction(ph.nature,c.trait,0,cle);
  const d=J().degreDe(r),b=bucket(d),dits=[];
  if(voix){
   const mv=moment('grp.voix.fin.'+b);dits.push({q:'voix',t:dire1(e,mv.dit,'grp.voix.fin.'+b,c.traitVoix,d,cle+':voix'),g:''});
   const plus=d==='tres_bien'?3:d==='bien'?2:0;
   if(plus&&v.satisfaction&&Number.isFinite(v.satisfaction.score)){const avant=v.satisfaction.score;v.satisfaction.score=borne(Math.round(avant+plus),20,95);c.effets.voix=v.satisfaction.score-avant;}
  }
  const mc=moment('grp.cap.fin.'+b);dits.push({q:'cap',t:dire1(e,mc.dit,'grp.cap.fin.'+b,c.trait,d,cle),g:geste(mc,cle)});
  c.tours.push({p:p.phrase,r,dits});
  clore(e,'conclue');
 }
 // --- Vue (rien de chiffré) ---------------------------------------------------------------------------------------------
 // « Exiger » fait baisser le moral : la pastille du capitaine ne monte pas et ne dit pas « Enthousiaste » (affichage seul).
 const attitudeCap=(decision,avant,r)=>decision==='exiger'?Math.min(4,borne(avant+Math.min(0,Math.sign(r)),0,5)):borne(avant+Math.sign(r),0,5);
 function vue(c,s){
  const cap=joueur(s,c.capitaine),v=c.voix?joueur(s,c.voix):null;
  const qui=q=>q==='voix'?{playerId:c.voix,nom:v?.name||''}:{playerId:c.capitaine,nom:cap?.name||''};
  const fil=[{qui:'lui',...qui('cap'),texte:c.ouverture.t,...(c.ouverture.g?{geste:c.ouverture.g}:{})}];
  for(const t of c.tours){const ph=phrase(t.p);
   fil.push({qui:'toi',texte:ph?.texte||'',nature:ph?.nature||'',...(ph?.decision?{decision:DECISIONS[ph.decision]}:{})});
   for(const x of t.dits)fil.push({qui:'lui',...qui(x.q),texte:x.t,...(x.g?{geste:x.g}:{})});}
  const palier=v=>SEUILS_ATTITUDE.filter(x=>v>=x).length,avant=palier(c.avant),r1=c.tours[0]?.r??0;
  const connus=objet(s.conversations?.connus)?s.conversations.connus[c.capitaine]||0:0;
  return {id:c.id,invitation:c.invitation,groupe:true,sujet:c.sujet,titre:sujet(c.sujet)?.titre||'',playerId:c.capitaine,nom:cap?.name||'',
   voixId:c.voix,voixNom:v?.name||'',echange:c.tours.length,attitudeAvant:avant,attitude:attitudeCap(c.decision,avant,r1),
   caractere:connus>=2?c.trait:'',decision:c.decision?DECISIONS[c.decision]:'',fil,phrases:options(c),fini:!!c.fin,issue:c.fin||'',
   ...(c.fin?{bilan:{moral:tendance(c.effets.moral),cohesion:tendance(c.effets.cohesion),...(c.voix?{voix:tendance(c.effets.voix)}:{})}}:{})};
 }
 function project(){
  const s=vm();if(!s||s.satisfactionVersion!==1||!J()||!INV())return null;
  const reunions=[];
  for(const e of s.sceneInvitations?.invitations||[])if(e?.kind==='team_meeting'&&reunion(s,e.id))reunions.push({invitation:e.id,sujet:e.topic});
  const e=etatG(s),c=e?.courante&&e.courante.season===s.season&&e.courante.week===semaine(s)?e.courante:null;
  return {version:1,context:context(s),reunions,courante:c?vue(c,s):null};
 }
 function execute(command,p){
  const s=vm();if(!s)throw Error('Aucune carrière.');
  if(!objet(p)||!cles(p.context,['season','week','club'])||JSON.stringify(context(s))!==JSON.stringify({season:p.context.season,week:p.context.week,club:p.context.club}))throw Error('Réunion : contexte périmé.');
  if(s.live&&!s.live.finished)throw Error('Réunion : indisponible pendant un match.');
  if(command==='conversation_groupe_ouvrir'){if(!cles(p,['context','invitation']))throw Error('Réunion invalide.');ouvrir(s,p);}
  else if(command==='conversation_groupe_dire'){if(!cles(p,['context','id','phrase']))throw Error('Réunion invalide.');dire(s,p);}
  else throw Error('Commande de réunion inconnue.');
  validate(s);
  return {conversationGroupe:{command,context:context(s)}};
 }
 // --- Validation stricte de la sauvegarde -------------------------------------------------------------------------------
 const ISSUES=['conclue','close','interrompue'];
 const ditValide=x=>cles(x,['q','t','g'])&&['cap','voix'].includes(x.q)&&texte(x.t,600)&&typeof x.g==='string'&&x.g.length<=80;
 const tourValide=t=>cles(t,['p','r','dits'])&&texte(t.p,80)&&entier(t.r,-BORNE,BORNE)&&Array.isArray(t.dits)&&t.dits.length>=1&&t.dits.length<=2&&t.dits.every(ditValide);
 const courValide=c=>c===null||(cles(c,['id','invitation','sujet','season','week','capitaine','trait','voix','traitVoix','avant','moment','ouverture','tours','decision','effets','fin'])
  &&texte(c.id,300)&&texte(c.invitation,240)&&Object.hasOwn(SUJETS_MOD,c.sujet)&&entier(c.season,1)&&entier(c.week,0)&&texte(c.capitaine,180)
  &&typeof c.trait==='string'&&c.trait.length<=40&&typeof c.voix==='string'&&c.voix.length<=180&&typeof c.traitVoix==='string'&&c.traitVoix.length<=40
  &&Number.isFinite(c.avant)&&typeof c.moment==='string'&&c.moment.length<=80&&cles(c.ouverture,['t','g'])&&texte(c.ouverture.t,600)&&typeof c.ouverture.g==='string'
  &&Array.isArray(c.tours)&&c.tours.length<=MAX_ECHANGES&&c.tours.every(tourValide)&&(c.decision===''||Object.hasOwn(DECISIONS,c.decision))
  &&cles(c.effets,['moral','cohesion','voix'])&&Object.values(c.effets).every(x=>entier(x,-100,100))&&['',...ISSUES].includes(c.fin));
 const histValide=h=>cles(h,['id','invitation','sujet','season','week','capitaine','voix','decision','chemin','reactions','issue'])&&texte(h.id,300)&&texte(h.invitation,240)
  &&Object.hasOwn(SUJETS_MOD,h.sujet)&&entier(h.season,1)&&entier(h.week,0)&&texte(h.capitaine,180)&&typeof h.voix==='string'&&h.voix.length<=180
  &&(h.decision===''||Object.hasOwn(DECISIONS,h.decision))&&Array.isArray(h.chemin)&&h.chemin.length<=MAX_ECHANGES&&h.chemin.every(x=>texte(x,80))
  &&Array.isArray(h.reactions)&&h.reactions.length===h.chemin.length&&h.reactions.every(x=>entier(x,-BORNE,BORNE))&&ISSUES.includes(h.issue);
 function validate(s){
  const e=s?.conversationsGroupe;if(e===undefined)return true;
  const ok=cles(e,['version','courante','historique','dits'])&&e.version===1&&courValide(e.courante)&&Array.isArray(e.historique)
   &&e.historique.length<=MAX_HISTORIQUE&&e.historique.every(histValide)&&Array.isArray(e.dits)&&e.dits.length<=MEMOIRE&&e.dits.every(x=>texte(x,120));
  if(!ok)throw Error('Réunions du groupe invalides.');
  return true;
 }
 function installHooks(){return true;}
 return {project,validate,execute,installHooks,DECISIONS,reaction,capitaine,voixDe,reunion};
}
// Contrôle de la banque du groupe : formes, aucune apostrophe droite, aucun chiffre, tutoiement (jamais « vous »).
function verifierBanque(d=DATA){
 const err=[],natures=['ecoute','soutien','eloge','franchise','exigence','collectif','conclure'];
 const variante=(x,ou)=>{if(!x||typeof x.t!=='string'||x.t.length<4||x.t.length>220)err.push(ou+' : texte');
  for(const k of Object.keys(x||{}))if(!['t','car','fort'].includes(k))err.push(ou+' : champ '+k);};
 const tout=JSON.stringify(d);
 if(/'/.test(tout))err.push('apostrophe droite');
 if(/[0-9]/.test(tout.replace(/"version":\s*1/,'')))err.push('chiffre dans la banque');
 if(/\b(vous|votre|vos)\b/i.test(tout))err.push('vouvoiement');
 for(const [id,s] of Object.entries(d.sujets||{}))if(!d.moments?.[s.ouverture]||typeof s.titre!=='string')err.push(id+' : ouverture ou titre');
 const requis=['grp.voix','grp.voix.titulaire','grp.voix.blesse','grp.relance','grp.cap.exiger.mal.serie'];
 for(const dec of ['rassembler','exiger','apaiser'])for(const b of ['bien','neutre','mal'])requis.push('grp.cap.'+dec+'.'+b);
 for(const b of ['bien','neutre','mal'])requis.push('grp.voix.fin.'+b,'grp.cap.fin.'+b);
 for(const id of requis)if(!d.moments?.[id])err.push(id+' : absent');
 for(const [id,m] of Object.entries(d.moments||{})){
  if(!Array.isArray(m.dit)||!m.dit.length)err.push(id+' : vide');else{m.dit.forEach((x,i)=>variante(x,id+'#'+i));if(!m.dit.some(x=>!x.car))err.push(id+' : aucune formulation générique');}
  for(const p of m.choix||[])if(!d.phrases?.[p])err.push(id+' : phrase absente '+p);
  if(m.choix&&m.choix.length!==3)err.push(id+' : trois phrases attendues');
 }
 for(const [id,s] of Object.entries(d.sujets||{})){const ch=d.moments?.[s.ouverture]?.choix||[];
  if(ch.map(p=>d.phrases?.[p]?.decision).sort().join()!=='apaiser,exiger,rassembler')err.push(id+' : les trois décisions');}
 for(const [id,p] of Object.entries(d.phrases||{})){
  if(!natures.includes(p.nature))err.push(id+' : nature');
  if(typeof p.texte!=='string'||p.texte.length<4||p.texte.length>140)err.push(id+' : texte');
  if(p.decision!==undefined&&!['rassembler','exiger','apaiser'].includes(p.decision))err.push(id+' : décision');
 }
 return err;
}
module.exports={files,commands,factory,prelude,DATA,verifierBanque};
