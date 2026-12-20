'use strict';
// Récit de fin de saison (model.seasonRecap.recit) : quelques phrases écrites à partir des faits du récap
// (début de saison, tournant, meilleur moment, épreuve, révélation, verdict). Fonction pure : lit le récap déjà calculé,
// n'écrit rien, ne tire rien au hasard (variante choisie par hachage de la saison et du club), n'appelle aucun service.
// Chaque phrase n'existe que si son fait existe : donnée absente = pas de phrase, jamais de fait inventé.
// Injecté tel quel dans la VM (worker.cjs) : aucune dépendance, aucun require.
module.exports=function nativeRecitSaisonFactory(){
 const num=v=>typeof v==='number'&&Number.isFinite(v);
 const pick=(list,key)=>{let h=2166136261;for(const ch of key){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return list[(h>>>0)%list.length];};
 const ORD=n=>n===1?'1er':n+'e';
 const nom=c=>c&&c.name?c.name:'';
 const sem=n=>n+(n>1?' semaines':' semaine');
 const nombre=['aucune','une','deux','trois'];
 const JOURNEES=3;
 // Références des faits (écrans : portraits, écussons, scores, pastilles) : mêmes données que le texte, rien de plus.
 const adv=c=>c?{id:c.id,name:c.name||''}:null;
 const pers=p=>p?{id:p.id,name:p.name||'',pos:p.pos||'',age:num(p.age)?p.age:null}:null;
 const manche=r=>({journee:r.round,adversaire:adv(r.opponent),score:r.score,resultat:r.result,domicile:!!r.home});

 // Début : les trois premières journées du championnat.
 function debut(f,key){
  const r=(f.rounds||[]).slice(0,JOURNEES);
  if(r.length<2)return null;
  const v=r.filter(x=>x.result==='V').length,d=r.filter(x=>x.result==='D').length,n=r.length;
  const un=r[0],adv=nom(un.opponent);
  let t;
  if(v===n)t=pick(['Le club démarre fort : '+nombre[n]+' victoires sur '+nombre[n]+', dont '+(un.home?'la réception de ':'le déplacement à ')+adv+'.','Un sans-faute pour commencer : '+n+' matchs, '+n+' victoires.'],key+':d');
  else if(d===n)t=pick(['Un début de saison difficile : '+n+' défaites d’affilée, à commencer par '+adv+'.','La saison s’ouvre sur '+n+' défaites, le club est déjà sous pression.'],key+':d');
  else if(v===0)t=pick(['Le club cherche ses marques : pas une victoire sur les '+nombre[n]+' premières journées.'],key+':d');
  else t=pick(['Le club lance sa saison avec '+(v>1?nombre[v]+' victoires':nombre[v]+' victoire')+' sur '+nombre[n]+', premier match face à '+adv+'.','Un départ en demi-teinte : '+v+' victoire'+(v>1?'s':'')+' sur les '+nombre[n]+' premières journées.'],key+':d');
  return {cle:'debut',texte:t,journee:1,ref:{matchs:r.map(manche),victoires:v,defaites:d}};
 }

 // Tournant : le plus grand saut au classement entre deux journées (≥ 3 places), sinon la plus longue série de victoires (≥ 4).
 function tournant(f,key){
  const rs=f.rounds||[];let best=null;
  for(let i=1;i<rs.length;i++){const dv=rs[i-1].rank-rs[i].rank;if(Math.abs(dv)>=3&&(!best||Math.abs(dv)>Math.abs(best.dv)))best={dv,r:rs[i],avant:rs[i-1].rank};}
  if(best){
   const adv=nom(best.r.opponent),j=best.r.round;
   const t=best.dv>0
    ?pick(['Journée '+j+' : '+(best.r.result==='V'?'la victoire':'le résultat')+' face à '+adv+' fait grimper le club de la '+ORD(best.avant)+' à la '+ORD(best.r.rank)+' place.','Tournant à la journée '+j+' : le club passe de la '+ORD(best.avant)+' à la '+ORD(best.r.rank)+' place après '+adv+'.'],key+':t')
    :pick(['Journée '+j+' : face à '+adv+', le club chute de la '+ORD(best.avant)+' à la '+ORD(best.r.rank)+' place.','La saison bascule à la journée '+j+' : de la '+ORD(best.avant)+' à la '+ORD(best.r.rank)+' place après '+adv+'.'],key+':t');
   return {cle:'tournant',texte:t,journee:j,ref:{...manche(best.r),rangAvant:best.avant,rangApres:best.r.rank}};
  }
  const s=f.winStreak;
  if(s&&s.n>=4)return {cle:'tournant',texte:pick(['De la journée '+s.from+' à la journée '+s.to+', '+s.n+' victoires de suite.',s.n+' victoires consécutives, de la journée '+s.from+' à la journée '+s.to+'.'],key+':t'),journee:s.from,ref:{serie:s.n,de:s.from,a:s.to}};
  return null;
 }

 // Meilleur moment : la finale (ou le dernier match de phase finale), sinon la plus large victoire ; à défaut la meilleure place tenue.
 function sommet(f,key){
  const h=f.highlight;
  if(h&&h.score&&h.opponent){
   const sc=h.score[0]+'-'+h.score[1],adv=nom(h.opponent);
   if(h.reason==='Finale'&&h.won)return {cle:'sommet',texte:pick(['La finale, gagnée '+sc+' face à '+adv+', est le sommet de la saison.','Finale remportée contre '+adv+', '+sc+' : le meilleur moment de l’année.'],key+':s')};
   if(h.reason==='Finale')return {cle:'sommet',texte:pick(['La finale face à '+adv+' se termine sur une défaite, '+sc+'.','Battus '+sc+' en finale par '+adv+', après un long parcours.'],key+':s')};
   if(h.reason==='Plus large victoire')return {cle:'sommet',texte:pick(['Meilleur moment : '+sc+' contre '+adv+' ('+String(h.label).toLowerCase()+'), la plus large victoire de la saison.','La plus large victoire de la saison : '+sc+' face à '+adv+'.'],key+':s')};
   return {cle:'sommet',texte:(h.won?'Dernier succès marquant : ':'Dernier grand rendez-vous : ')+String(h.label).toLowerCase()+' face à '+adv+', '+sc+'.'};
  }
  const b=f.rankBest;
  if(b)return {cle:'sommet',texte:b.from===b.to?'Meilleure place de la saison : '+ORD(b.rank)+', à la journée '+b.from+'.':'Meilleure place de la saison : '+ORD(b.rank)+', tenue de la journée '+b.from+' à la journée '+b.to+'.'};
  return null;
 }

 // Épreuve : la blessure la plus longue (≥ 4 semaines), sinon le départ le plus marquant (celui qui a le plus joué).
 function epreuve(f,key){
  const l=f.injuries&&f.injuries.longest;
  if(l&&l.name&&num(l.weeks)&&l.weeks>=4)return {cle:'epreuve',texte:pick([l.name+' a manqué '+sem(l.weeks)+' sur blessure.','Blessure de '+l.name+' : '+sem(l.weeks)+' d’absence.'],key+':e'),ref:{type:'blessure',joueur:pers(l),semaines:l.weeks}};
  const ds=((f.soiree&&f.soiree.departs)||[]).filter(d=>d&&d.name&&num(d.matchs)&&d.matchs>0).sort((a,b)=>b.matchs-a.matchs||(a.id<b.id?-1:1));
  const d=ds[0];
  if(d)return {cle:'epreuve',texte:d.raison==='retraite'?d.name+' met un terme à sa carrière après '+d.matchs+' matchs cette saison.':d.raison==='transfert'?d.name+' quitte le club'+(d.vers?' pour '+d.vers:'')+' après '+d.matchs+' matchs cette saison.':d.name+' s’en va en fin de contrat, après '+d.matchs+' matchs cette saison.'};
  return null;
 }

 // Révélation : le jeune le mieux noté (soiree.revelation).
 function revelation(f,key){
  const r=f.soiree&&f.soiree.revelation;
  if(!r||!r.name||!num(r.matchs))return null;
  return {cle:'revelation',texte:pick([r.name+', '+r.age+' ans, s’impose : '+r.matchs+' matchs joués.','La révélation s’appelle '+r.name+' : '+r.matchs+' matchs à '+r.age+' ans.'],key+':r')};
 }

 // Verdict : mot du verdict, rang, bilan victoires-nuls-défaites.
 function verdict(f,key){
  const v=f.verdict;if(!v||!v.word)return null;
  const rec=f.record||{},n=(f.standings||[]).length;
  const bilan=num(rec.won)&&num(rec.drawn)&&num(rec.lost)?rec.won+' victoire'+(rec.won>1?'s':'')+', '+rec.drawn+' nul'+(rec.drawn>1?'s':'')+', '+rec.lost+' défaite'+(rec.lost>1?'s':''):'';
  const rang=v.regularRank?ORD(v.regularRank)+(n?' sur '+n:''):'';
  const code=v.code;
  const phrase=code==='champion'?pick(['Champions : '+(rang?rang+' en saison régulière, ':'')+'puis le titre.','Le titre au bout : une saison à retenir.'],key+':v')
   :code==='finalist'?'Finalistes : la saison s’achève sur la dernière marche.'
   :code==='relegated'?'Relégués : le club descend d’un étage.'
   :code==='promoted'?'Promus : le club monte d’un étage.'
   :code==='eliminated'?'Hors des phases finales cette saison.'
   :code==='maintained'?'Maintenus.'
   :'Verdict : '+String(v.word).toLowerCase()+'.';
  return {cle:'verdict',texte:phrase+(rang&&code!=='champion'?' '+rang+' au classement.':'')+(bilan?' '+bilan+'.':'')};
 }

 // Récit d'une saison : liste ordonnée de phrases {cle, texte}, `null` s'il n'y a rien à dire (aucun match connu).
 function build(f){
  if(!f||!f.verdict)return null;
  const key=f.season+':'+(f.club&&f.club.id);
  const parts=[debut,tournant,sommet,epreuve,revelation,verdict].map(g=>{try{return g(f,key);}catch(e){return null;}}).filter(Boolean);
  // Références des faits restants (sommet, départ, révélation, verdict) : lues dans le récap, comme le texte.
  for(const p of parts){
   if(p.ref)continue;
   if(p.cle==='sommet'){const h=f.highlight;p.ref=h&&h.score&&h.opponent?{libelle:h.label||'',adversaire:adv(h.opponent),score:h.score,gagne:!!h.won,raison:h.reason||''}:{rang:f.rankBest&&f.rankBest.rank,de:f.rankBest&&f.rankBest.from,a:f.rankBest&&f.rankBest.to};}
   else if(p.cle==='epreuve'){const d=((f.soiree&&f.soiree.departs)||[]).filter(x=>x&&x.name&&num(x.matchs)&&x.matchs>0).sort((a,b)=>b.matchs-a.matchs||(a.id<b.id?-1:1))[0];p.ref={type:'depart',joueur:pers(d),raison:d.raison,vers:d.vers||null,matchs:d.matchs};}
   else if(p.cle==='revelation'){const r=f.soiree.revelation;p.ref={joueur:pers(r),matchs:r.matchs,moyenne:num(r.moyenne)?r.moyenne:null};}
   else if(p.cle==='verdict'){const rec=f.record||{};p.ref={code:f.verdict.code,mot:f.verdict.word,rang:f.verdict.regularRank||null,sur:(f.standings||[]).length||null,victoires:rec.won,nuls:rec.drawn,defaites:rec.lost};}
  }
  if(parts.length<2)return null;
  return {titre:String(f.label||''),club:nom(f.club),parties:parts};
 }
 return {build};
};
