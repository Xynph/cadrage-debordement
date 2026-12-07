'use strict';
// LNR-01 : mode de nouvelle carrière facultatif. Aucun état fictif préexistant modifié.
let lnrWelcomeMode='fiction',lnrBrowseIndex=0,lnrBrowsePlayerId=null;
// Noms des clubs de la base du jeu (mêmes slugs que dist/france-clubs.js et data/world/catalogue.json).
const LNR_NAMES={
 'clermont':['Clermont-Ferrand Volcans XV','CVX'],'bayonne':['Bayonne Nive Rugby','BNR'],
 'castres':['Castres Tarn Rugby','CTR'],'lyon':['Lyon Confluences XV','LCX'],
 'montpellier':['Montpellier Garrigues XV','MGX'],'toulon':['Toulon Rade Rugby','TRR'],
 'vannes':['Vannes Morbihan XV','VMX'],'racing-92':['Nanterre Ciel XV','NCX'],
 'pau':['Pau Béarn XV','PBX'],'paris':['Paris Deux-Rives XV','PDX'],
 'la-rochelle':['La Rochelle Océan XV','LOX'],'toulouse':['Toulouse Capitole XV','TCX'],
 'perpignan':['Perpignan Catalan XV','PCX'],'bordeaux-begles':['Bordeaux Estuaire Rugby','BER']
};
// Carrières de ce mode créées avant le 07/12/2026 : identité d'alors gardée en lecture seule, sous forme de
// condensat SHA-256 de « nom|abréviation » (dist/saves.js, saveLegacyIdentity).
const LNR_LEGACY_DIGESTS={"clermont":"12cb89a810a984371099413af10dff87361fb0d9666cc554a98d1694e0e420dc","bayonne":"b1b2611a989a7237c10fee4a3bbfa9e1d01a1ad1ddebc98c93e252bcb602277d","castres":"f33c5ce5d1f0914e156bdc6aaeebf32be8b787cf1130a0dc9d0fc5e781883478","lyon":"a4e5c8bd146ab52e1cff6498a37246b4173b898bb988f47b2b8ffca8572d292c","montpellier":"592db38bbe497e02185af3a90ca2f5252f571716026d1840eb411410caafff89","toulon":"ddad99f4bbab49bdc7a6d35ddc0ba41bfe398be56d70336f479129802af270b4","vannes":"8275a1ca1e9a0e8e0b910a4e2fb61110635f6199c6b40955942b6de1bbb10901","racing-92":"bba7da0ee79cfb466ce3387ded2a5fe7901f4ef311fa1a5fc7532261aac583fd","pau":"52704307f285659e9b7cef8626e76eedbdff2c7d3e6b4ed4f05857c34d094fd5","paris":"38220ad52ea9f54d1480c27f232f725fa7d9ec4105600bdb6a0cf5e7aa903f73","la-rochelle":"528b89ae3fb3943fdaadb10ee6e772d40bea032df4167b81e77721a6a529a782","toulouse":"326f9d6245d4e8f7c929e209ca245c2134d0eba509bd0e675ef07c70e1078c24","perpignan":"40491c17c6cd3759227efbe945e018742e26ba9f8c893336bc34281bea5b21c8","bordeaux-begles":"885d600ad831e93e6eccc01f282973747caec0f23a5f2f122c2dee0d564fd60f"};
function lnrLegacyDigest(i){const source=LNR_TOP14[i];return source?LNR_LEGACY_DIGESTS[source[0]]:undefined;}
const LNR_TOP14=LNR_CATALOGUE.clubs.filter(c=>c[1]==='top14');
const LNR_PROD2=LNR_CATALOGUE.clubs.filter(c=>c[1]==='prod2');
function lnrGameClub(i){
 const source=LNR_TOP14[i];if(!source)return null;
 const title=LNR_NAMES[source[0]]||[source[0].replaceAll('-',' '),source[0].slice(0,3).toUpperCase()];
 return {name:title[0],abbr:title[1],slug:source[0],source:source[2],players:source[3]};
}
function lnrCareerMode(s){return !!s&&s.lnrMode?.version===1&&s.lnrMode.snapshot==='2026-10-31'&&s.lnrMode.scope==='top14'&&s.lnrMode.simulated===true;}
function lnrAssignment(group,index){
 // Une famille précise est NÉCESSAIRE au moteur mais non attestée par les groupes LNR.
 // Attribution de rôle déterministe, explicitement simulée, sans affirmation de poste exact.
 if(group==='1ère ligne')return [0,1,2][index%3];
 if(group==='2ème ligne')return 3;
 if(group==='3ème ligne')return 5;
 if(group==='Demi de mêlée')return 8;
 if(group==="Demi d'ouverture")return 9;
 if(group==='Ailier')return 10;
 if(group==='Centre')return 11;
 if(group==='Arrière')return 14;
 return 13;
}
function lnrBirthAge(lnrId){
 const birth=typeof LNR_BIRTHYEARS_DATA!=='undefined'&&LNR_BIRTHYEARS_DATA.byId[lnrId];
 if(typeof birth==='number'&&Number.isInteger(birth))return {age:2026-birth-1,birthYear:birth,ageEstimated:true};
 if(typeof birth==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(birth)){
  const [year,month,day]=birth.split('-').map(Number);
  return {age:2026-year-(month>7||month===7&&day>1?1:0),birthYear:year,birthDate:birth,ageEstimated:false};
 }
 throw Error('Année LPR introuvable pour '+lnrId);
}
function lnrGamePlayers(i,base){
 const origin=lnrGameClub(i);if(!origin)throw Error('Club LPR inconnu');
 const groups=Object.create(null);
 return origin.players.map(([id,name,group,nationality],index)=>{
  const order=groups[group]||0;groups[group]=order+1;
  const position=lnrAssignment(group,order),family=FAMILIES[position];
  // Évaluation, âge, salaire et condition = PARAMÈTRES DE JEU SIMULÉS.
  const birthday=typeof LNR_BIRTHYEARS_DATA==='undefined'?{age:21+(seedHash(id)%14),ageEstimated:true}:lnrBirthAge(id);
  const seed=seedHash(id);const rating=clamp(base+(seed%15)-8,48,92);
  const p=ensureSkills({id,name,pos:POS[position],fam:family,
   ...birthday,rating,condition:90+(seed%11),injury:0,
   salary:3500+(seed%18)*330,lnrGroup:group,lnrNationality:nationality||null});
  // V12 is a NEW-CAREER initializer only. Never re-score players loaded from a save.
  if(typeof LNR_V12_PLAYER_DATA==='undefined')return p;
  const data=LNR_V12_PLAYER_DATA,entry=data.players[id];
  if(data.version!==1||!entry||!Array.isArray(entry[3])||entry[3].length!==36||entry[4].length!==11)
   throw Error('Profil V12 incomplet : '+id);
  const [roleRating,oldRating,oldPotential,attributes,skills,role,traits]=entry;
  const keys=['scrum','lineout','tackle','speed','pass','kick','goal','mental','discipline','stamina','power'];
  const attrs=Object.fromEntries(data.attributeKeys.map((k,j)=>[k,attributes[j]]));
  if(!Number.isInteger(roleRating)||roleRating<20||roleRating>97||!Number.isFinite(oldPotential))
   throw Error('Profil V12 hors bornes : '+id);
  p.rating=roleRating;p.skillBase=p.rating;
  p.skills=Object.fromEntries(keys.map((k,j)=>[k,skills[j]]));
  p.attributesV2=attrs;p.gameplayPosition=role;p.hiddenTraitsV2=JSON.parse(JSON.stringify(traits));
  p.potential=oldPotential;
  p.lnrRatingsVersion=1;
  // Rebase only the remaining historical room, never the old absolute scale.
  ensureDevelopment(p);
  p.dev.potential=clamp(p.rating+Math.max(0,oldPotential-oldRating),p.rating,99);
  return p;
 });
}
function lnrChooseMode(mode){
 if(S||!['fiction','lnr'].includes(mode))return false;
 lnrWelcomeMode=mode;render();return true;
}
function lnrWelcomeToggle(){
 return '<section class="lnr-choice" aria-label="Type de nouvelle carrière">'+
  '<h2>Choisir votre univers</h2><div class="lnr-mode-buttons" role="group" aria-label="Mode de carrière">'+
  '<button type="button" aria-pressed="'+(lnrWelcomeMode==='fiction')+'" onclick="lnrChooseMode(\'fiction\')">Univers fictif classique</button>'+
  '<button type="button" aria-pressed="'+(lnrWelcomeMode==='lnr')+'" onclick="lnrChooseMode(\'lnr\')">Effectifs LPR · 31/10/2026</button></div>'+
  '<p class="help">'+(lnrWelcomeMode==='lnr'?
  'Mode optionnel : 14 clubs du catalogue de l’Élite française, joueurs et groupes de postes issus des pages de la Ligue au 31/10/2026. Postes précis, notes, contrats, salaires, trésoreries, calendrier et résultats sont SIMULÉS. Âges calculés à partir des années de naissance disponibles : lorsque seul le millésime est connu, l’âge retenu au 01/07/2026 est conservateur et estimé. Pas de reconstitution des effectifs au 01/07/2026. Les 16 clubs de la Division d’accession française restent consultables, non jouables dans cette ligue à 14.':
  'Carrière fictive historique inchangée : clubs, joueurs, contrats et résultats inventés pour le jeu.')+
  '</p></section>';
}
function lnrWelcomeClubs(){
 return lnrWelcomeMode==='lnr'?LNR_TOP14.map((_,i)=>{
  const d=lnrGameClub(i),c=CLUBS[i];return [d.name,d.abbr,c[2],c[3],c[4],c[5]];
 }):CLUBS;
}
function lnrBrowseClub(value){
 const idx=Number(value);if(!Number.isInteger(idx)||idx<0||idx>=LNR_CATALOGUE.clubs.length)return;
 lnrBrowseIndex=idx;render();
}
function lnrSelectPlayer(id){
 const club=LNR_CATALOGUE.clubs[lnrBrowseIndex];
 if(!S||!lnrCareerMode(S)||!club||!club[3].some(p=>p[0]===id))return false;
 lnrBrowsePlayerId=id;render();return true;
}
function lnrPlayerFacts(club,player){
 if(!player)return '';
 const id=player[0],birth=typeof LNR_BIRTHYEARS_DATA==='undefined'?null:lnrBirthAge(id);
 const gamePlayer=S.clubs.flatMap(c=>c.players).find(p=>p.id===id);
 const fact=(label,value)=>'<dt>'+lnrEscape(label)+'</dt><dd>'+lnrEscape(value)+'</dd>';
 const provenance='<p class="help">Référence pour les groupes et nationalités : effectif de la Ligue au 31/10/2026. Année de naissance : compilation DATA-06. Les trois dates complètes sont les seules confirmées par l’utilisateur, non vérifiées indépendamment.</p>';
 const real='<dl>'+fact('Identifiant LPR',id)+fact('Nom LPR',player[1])+fact('Groupe de poste LPR',player[2])+fact('Nationalité LPR',player[3]||'Non renseignée')+
  fact('Naissance',birth?(birth.birthDate?birth.birthDate:String(birth.birthYear)+(birth.ageEstimated?' (année seulement)':'')):'Non disponible')+
  fact('Âge au 01/07/2026',birth?String(birth.age)+(birth.ageEstimated?' (estimé)':' (date complète)'):'Non disponible')+'</dl>';
 const simulated=gamePlayer?'<dl>'+fact('Poste de simulation',gamePlayer.pos||'Non disponible')+
  fact('Note de simulation',gamePlayer.rating==null?'Non disponible':String(gamePlayer.rating))+
  fact('Salaire simulé',gamePlayer.salary==null?'Non disponible':String(gamePlayer.salary)+' €')+
  fact('Condition simulée',gamePlayer.condition==null?'Non disponible':String(gamePlayer.condition))+'</dl>':
  '<p class="help">Aucun indicateur de simulation pour ce joueur dans cette carrière. Club consultable seulement.</p>';
 return '<aside class="lnr-player-facts" aria-label="Fiche joueur LPR"><h3>'+lnrEscape(player[1])+'</h3>'+
  '<h4>Informations sourcées</h4>'+real+provenance+
  '<p><a href="'+lnrEscape(club[2])+'" target="_blank" rel="noopener noreferrer">Consulter l’effectif officiel du club</a></p>'+
  '<h4>Paramètres fictifs du jeu — non officiels</h4>'+simulated+'</aside>';
}
function lnrEscape(value){
 return String(value).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
}
function lnrCatalogueView(){
 if(!S||!lnrCareerMode(S))return '';
 const opts=LNR_CATALOGUE.clubs.map((c,i)=>'<option value="'+i+'"'+(i===lnrBrowseIndex?' selected':'')+'>'+
  lnrEscape((c[1]==='top14'?'Élite française':'Division d’accession française')+' · '+(LNR_NAMES[c[0]]?.[0]||c[0]))+'</option>').join('');
 const c=LNR_CATALOGUE.clubs[lnrBrowseIndex];
 const rows=c[3].map(p=>{const born=typeof LNR_BIRTHYEARS_DATA==='undefined'?null:lnrBirthAge(p[0]);return '<tr><td><button type="button" onclick="lnrSelectPlayer('+JSON.stringify(p[0]).replace(/\"/g,'&quot;')+')">'+lnrEscape(p[1])+'</button></td><td>'+lnrEscape(p[2])+
  '</td><td>'+lnrEscape(p[3]||'Non renseignée')+'</td><td>'+(born?born.age+(born.ageEstimated?' (estimé)':''):'Non disponible')+'</td></tr>';}).join('');
 return '<section class="card lnr-catalogue" aria-label="Catalogue officiel LPR">'+
  '<div class="cardtitle"><h2>Catalogue LPR · 30 clubs</h2><span class="tag">SNAPSHOT 31/10/2026</span></div>'+
  '<p class="help">1 592 joueurs recensés au 31 octobre 2026 ; 14 clubs de l’Élite française dans cette carrière, 16 clubs de la Division d’accession française en lecture seule. Les postes précis, capacités, contrats et finances de la simulation ne sont pas des données officielles. Aucune certitude sur le 01/07/2026.</p>'+
  '<label for="lnr-club">Consulter un club</label><select id="lnr-club" onchange="lnrBrowseClub(this.value)">'+opts+'</select>'+
  '<p><a href="'+lnrEscape(c[2])+'" target="_blank" rel="noopener noreferrer">Source officielle : effectif et staff de la Ligue</a></p>'+
  '<p class="help">Âges au 01/07/2026 ; les âges déduits de la seule année de naissance sont conservateurs et estimés.</p>'+ 
  '<div class="lnr-scroll"><table><thead><tr><th>Joueur</th><th>Groupe de poste LPR</th><th>Nationalité LPR</th><th>Âge au 01/07/2026</th></tr></thead>'+
  '<tbody>'+rows+'</tbody></table></div>'+lnrPlayerFacts(c,c[3].find(p=>p[0]===lnrBrowsePlayerId))+'</section>';
}
