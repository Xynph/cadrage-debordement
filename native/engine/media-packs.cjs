'use strict';
// Identity data is parsed outside the simulation VM. Only normalized data and
// hash-named images are installed; archive paths never become output paths.
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib'),crypto=require('node:crypto');
const staffRegistry=require('./staff.cjs');
const venues=require('./venue-media.cjs');
// Sentinelle d'une section reprise (projection-sections.cjs) : laissée telle quelle par le parcours des packs.
const SECTION_SENTINEL=Symbol.for('cd.sectionSentinel');
const leagues=require('./competition-identities.cjs');
const pressIdentities=require('./press-identities.cjs');
const boardIdentities=require('./board-identities.cjs');
const recordsIdentities=require('./records-identities.cjs');
// Rubrique facultative `berceaux` : bassins et premiers clubs amateurs des jeunes présentés autrement (données externes remplaçables).
const berceauxIdentites=require('./berceaux-identites.cjs');
// Rubrique facultative `venues` (carrières Monde) : enceintes sans club, nom et photo créditée, par identifiant `venue:…`.
const venueIdentities=require('./venue-identities.cjs');
// Club créé par le joueur : même remplacement des noms, et aucun fichier de personnalisation ne le recouvre.
const clubCree=require('./club-cree.cjs');
// Rubrique facultative `talents` (carrières Monde) : potentiels relevés et joueurs ajoutés, par identifiant.
const packTalents=require('./pack-talents.cjs');
const legacyAliases=require('./world-legacy-aliases.json');
const aliasesFor=database=>database.id===legacyAliases.databaseId&&database.version===5?legacyAliases.aliases:{};
const identityPlayers=database=>[...database.clubs.flatMap(c=>c.players),...Object.values(aliasesFor(database)).map(row=>row.player)];
function playerIdentity(pack,id){
 if(typeof id!=='string')return undefined;
 const aliases=pack.meta.databaseId===legacyAliases.databaseId?legacyAliases.aliases:{},canonicalId=aliases[id]?.canonicalId||id,canonical=pack.players[canonicalId];
 const fallback=aliases[id]?pack.players[id]:Object.entries(aliases).filter(([,row])=>row.canonicalId===canonicalId).map(([alias])=>pack.players[alias]).find(Boolean);
 return canonical||fallback?{...fallback,...canonical}:undefined;
}
const MiB=1024*1024,LIMITS=Object.freeze({archive:512*MiB,total:768*MiB,entries:5000,image:16*MiB,manifest:4*MiB,pixels:40000000});
const WORLD_LIMITS=Object.freeze({...LIMITS,archive:1024*MiB,total:1536*MiB,entries:9000});
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
function check(ok,message){if(!ok)throw Error('Fichier refusé : '+message);}
function object(v){return v!==null&&typeof v==='object'&&!Array.isArray(v);}
function keys(v,allowed){check(object(v)&&Object.keys(v).every(k=>allowed.includes(k)),'champ non autorisé.');}
function name(v){check(typeof v==='string'&&v.trim().length>0&&v.length<=120&&!/[<>\x00-\x1f\x7f]/.test(v),'nom invalide.');return v.normalize('NFC');}
function abbreviation(v){check(typeof v==='string'&&/^[\p{L}\p{N}]{1,8}$/u.test(v),'abréviation invalide.');return v.normalize('NFC');}
function deriveAbbreviation(title){return abbreviation(title.split(/[\s’'\-]+/u).filter(w=>w&&!['de','du','des','la','le','les','et'].includes(w.toLowerCase())).map(w=>/^[A-Z0-9]{1,4}$/.test(w)?w:[...w][0].toUpperCase()).join('').slice(0,8));}
function zipPath(raw){check(typeof raw==='string'&&raw.length>0&&raw.length<=600&&!/[\\:\x00-\x1f\x7f]/.test(raw)&&!raw.startsWith('/'),'chemin ZIP interdit.');const n=raw.normalize('NFC'),parts=n.replace(/\/$/,'').split('/');check(parts.every(p=>p&&p!=='.'&&p!=='..'&&!/[. ]$/.test(p)&&! /^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i.test(p)),'chemin ZIP interdit.');return n;}
const crcTable=Array.from({length:256},(_,n)=>{for(let i=0;i<8;i++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0;});
function crc32(b){let c=0xffffffff;for(const v of b)c=crcTable[(c^v)&255]^(c>>>8);return (c^0xffffffff)>>>0;}
function utf8(b){return new TextDecoder('utf-8',{fatal:true}).decode(b);}
function extra(b){let p=0;while(p<b.length){check(p+4<=b.length,'extra ZIP tronqué.');const id=b.readUInt16LE(p),n=b.readUInt16LE(p+2);check(id!==1&&p+4+n<=b.length,'ZIP64 ou extra invalide.');p+=4+n;}}
function readZip(file,limits=LIMITS){
 check(typeof file==='string'&&path.isAbsolute(file),'chemin absolu requis.');const fd=fs.openSync(file,'r');let b;
 try{const s=fs.fstatSync(fd);check(s.isFile()&&s.size<=limits.archive&&s.size>=22,'taille archive invalide.');b=Buffer.alloc(s.size);let n=0;while(n<b.length){const got=fs.readSync(fd,b,n,b.length-n,n);check(got>0,'archive tronquée.');n+=got;}check(fs.fstatSync(fd).size===s.size,'archive modifiée.');}finally{fs.closeSync(fd);}
 let end=-1;for(let i=b.length-22;i>=Math.max(0,b.length-65557);i--)if(b.readUInt32LE(i)===0x06054b50&&i+22+b.readUInt16LE(i+20)===b.length){end=i;break;}
 check(end>=0,'fin ZIP absente.');check(b.readUInt16LE(end+4)===0&&b.readUInt16LE(end+6)===0,'ZIP multi-disque.');const count=b.readUInt16LE(end+10),size=b.readUInt32LE(end+12),offset=b.readUInt32LE(end+16);check(count===b.readUInt16LE(end+8)&&count>0&&count<=limits.entries&&count!==65535&&offset+size===end,'annuaire ZIP invalide/ZIP64.');
 const entries=new Map(),folded=new Set(),ranges=[];let p=offset,total=0;
 for(let i=0;i<count;i++){
  check(p+46<=end&&b.readUInt32LE(p)===0x02014b50,'annuaire ZIP tronqué.');const flags=b.readUInt16LE(p+8),method=b.readUInt16LE(p+10),crc=b.readUInt32LE(p+16),compressed=b.readUInt32LE(p+20),length=b.readUInt32LE(p+24),nl=b.readUInt16LE(p+28),el=b.readUInt16LE(p+30),cl=b.readUInt16LE(p+32),start=b.readUInt32LE(p+42),mode=b.readUInt32LE(p+38)>>>16;
  check(p+46+nl+el+cl<=end&&b.readUInt16LE(p+34)===0,'entrée tronquée/multi-disque.');check((flags&~0x808)===0&&[0,8].includes(method),'chiffrement ou méthode ZIP interdite.');check((mode&0xf000)!==0xa000&&[0,0x8000,0x4000].includes(mode&0xf000),'lien ou fichier spécial interdit.');check(compressed!==0xffffffff&&length!==0xffffffff&&start!==0xffffffff,'ZIP64 interdit.');
  const raw=b.subarray(p+46,p+46+nl);check(flags&0x800||raw.every(v=>v<128),'nom ZIP non UTF-8.');const n=zipPath(utf8(raw)),fold=n.replace(/\/$/,'').toLowerCase();check(!folded.has(fold),'doublon de chemin Unicode/casse.');folded.add(fold);extra(b.subarray(p+46+nl,p+46+nl+el));
  const dir=n.endsWith('/');check(!dir||length===0,'répertoire non vide.');check(length<=limits.image,'entrée trop volumineuse.');total+=length;check(total<=limits.total,'décompression totale trop volumineuse.');
  check(start+30<=offset&&b.readUInt32LE(start)===0x04034b50,'en-tête local invalide.');const lnl=b.readUInt16LE(start+26),lel=b.readUInt16LE(start+28),data=start+30+lnl+lel;
  check(data+compressed<=offset&&b.readUInt16LE(start+6)===flags&&b.readUInt16LE(start+8)===method&&raw.equals(b.subarray(start+30,start+30+lnl)),'en-têtes ZIP incohérents.');extra(b.subarray(start+30+lnl,data));
  if(!(flags&8))check(b.readUInt32LE(start+14)===crc&&b.readUInt32LE(start+18)===compressed&&b.readUInt32LE(start+22)===length,'tailles ZIP incohérentes.');
  let finish=data+compressed;if(flags&8){let q=finish;if(q+4<=offset&&b.readUInt32LE(q)===0x08074b50)q+=4;check(q+12<=offset&&b.readUInt32LE(q)===crc&&b.readUInt32LE(q+4)===compressed&&b.readUInt32LE(q+8)===length,'descripteur ZIP invalide.');finish=q+12;}
  ranges.push([start,finish]);entries.set(n,{name:n,dir,length,read(max=limits.image){check(length<=max,'fichier trop volumineux.');const input=b.subarray(data,data+compressed),out=method===0?input:zlib.inflateRawSync(input,{maxOutputLength:Math.max(1,length)});check(out.length===length&&crc32(out)===crc,'taille ou CRC invalide.');return out;}});p+=46+nl+el+cl;
 }
 check(p===end,'annuaire ZIP incohérent.');ranges.sort((a,b)=>a[0]-b[0]);let previous=0;for(const [start,finish]of ranges){check(start===previous,'chevauchement ou données ZIP non déclarées.');previous=finish;}check(previous===offset,'données ZIP non déclarées.');
 for(const n of entries.keys()){let parent=n.replace(/\/$/,'');while(parent.includes('/')){parent=parent.slice(0,parent.lastIndexOf('/'));check(!entries.has(parent),'fichier parent de répertoire.');}}
 return {digest:hash(b),entries};
}
function imageInfo(b){
 let width,height,ext;
 if(b.length>=33&&b.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))&&b.toString('ascii',12,16)==='IHDR'){width=b.readUInt32BE(16);height=b.readUInt32BE(20);ext='png';}
 else if(b.length>=12&&b[0]===255&&b[1]===216){let p=2;while(p+4<=b.length){check(b[p]===255,'JPEG invalide.');while(b[p]===255)p++;const marker=b[p++];if(marker===217||marker===218)break;if(marker===1||marker>=208&&marker<=215)continue;check(p+2<=b.length,'JPEG tronqué.');const len=b.readUInt16BE(p);check(len>=2&&p+len<=b.length,'JPEG tronqué.');if([192,193,194,195,197,198,199,201,202,203,205,206,207].includes(marker)){check(len>=8,'JPEG SOF invalide.');height=b.readUInt16BE(p+3);width=b.readUInt16BE(p+5);break;}p+=len;}ext='jpg';}
 else if(b.length>=30&&b.toString('ascii',0,4)==='RIFF'&&b.toString('ascii',8,12)==='WEBP'&&b.readUInt32LE(4)+8===b.length){const kind=b.toString('ascii',12,16);if(kind==='VP8X'){check(!(b[20]&2),'WebP animé interdit.');width=b.readUIntLE(24,3)+1;height=b.readUIntLE(27,3)+1;}else if(kind==='VP8 '&&b[23]===157&&b[24]===1&&b[25]===42){width=b.readUInt16LE(26)&16383;height=b.readUInt16LE(28)&16383;}else if(kind==='VP8L'&&b[20]===47){const bits=b.readUInt32LE(21);width=(bits&16383)+1;height=((bits>>>14)&16383)+1;}ext='webp';}
 check(Number.isInteger(width)&&Number.isInteger(height)&&width>0&&height>0&&width*height<=LIMITS.pixels,'image invalide ou dimensions excessives.');return {width,height,ext};
}
function textEntity(s){return s.replace(/&(#x[0-9a-f]+|#\d+|amp|quot|apos|lt|gt|nbsp);/gi,(_,e)=>{if(e[0]==='#'){const n=e[1].toLowerCase()==='x'?parseInt(e.slice(2),16):Number(e.slice(1));check(n>0&&n<=0x10ffff,'entité invalide.');return String.fromCodePoint(n);}return {amp:'&',quot:'"',apos:"'",lt:'<',gt:'>',nbsp:' '}[e.toLowerCase()];});}
function analyse(file,database,pressCatalogue=pressIdentities.defaultCatalogue(),venueCatalogue=venueIdentities.defaultCatalogue()){
 const world=staffRegistry.isWorld(database.id),staffIds=staffRegistry.forDatabase(database.id).ids;
 const zip=readZip(file,world?WORLD_LIMITS:LIMITS),{entries}=zip;let manifest,root='',custom=entries.has('pack.json');
 const readJson=n=>{
  const entry=entries.get(n);check(entry&&!entry.dir,'manifeste absent.');
  const bytes=entry.read(LIMITS.manifest);
  try{return JSON.parse(utf8(bytes));}
  catch(error){throw Error('Le manifeste de l’archive est illisible.',{cause:error});}
 };
 if(custom)manifest=readJson('pack.json');else{check(!world,'base de données incompatible.');const found=[...entries.keys()].filter(n=>n.endsWith('/inventaire.json')||n==='inventaire.json');check(found.length===1,'un seul manifeste requis.');root=found[0].slice(0,-'inventaire.json'.length);const source=readJson(found[0]);check(source.schema==='rugby-real-unified-pack-v2'&&Array.isArray(source.entries),'format non pris en charge.');manifest={schema:'cd-identity-pack-v1',id:'rugby-reel',name:name(source.packName),version:name(source.season),databaseId:database.id,rightsStatus:'not-cleared-for-public-distribution',clubs:[],players:[],assets:[]};
  for(const entry of source.entries){check(object(entry)&&['logo','portrait'].includes(entry.kind)&&(entry.kind==='logo'||typeof entry.synthetic==='boolean')&&['downloaded','generated-ai'].includes(entry.status),'inventaire invalide.');const aid='asset-'+manifest.assets.length;manifest.assets.push({id:aid,path:root+entry.path,sha256:entry.sha256,bytes:entry.bytes});if(entry.kind==='logo'){const club=database.clubs.find(c=>c.slug===entry.id);check(club,'club inconnu.');const gallery=entries.get(root+'Photos/'+entry.id+'/index.html');check(gallery,'titre de club absent.');const title=/<title>([^<]{1,500})<\/title>/i.exec(utf8(gallery.read(LIMITS.manifest)));check(title,'titre de club invalide.');manifest.clubs.push({id:club.id,name:name(textEntity(title[1])),abbr:deriveAbbreviation(textEntity(title[1])),logo:aid});}else manifest.players.push({id:entry.id,name:name(entry.name),portrait:aid,synthetic:entry.synthetic});}
 }
 const v5=manifest.schema==='cd-identity-pack-v5',v4=v5||manifest.schema==='cd-identity-pack-v4';keys(manifest,['schema','id','name','version','databaseId','rightsStatus','clubs','players','assets','staff',...(v4?['competitions']:[]),...(custom?['press','boards','records']:[]),...(custom&&world?['talents','venues','berceaux']:[])]);const addedCount=packTalents.addedIds(manifest.talents).size;const v3=v4||manifest.schema==='cd-identity-pack-v3';const v2=v3||manifest.schema==='cd-identity-pack-v2';check((v2||manifest.schema==='cd-identity-pack-v1')&&manifest.databaseId===database.id&&(!v3||world&&database.version>=5),'base de données incompatible.');check(v2?Array.isArray(manifest.staff)&&manifest.staff.length<=staffIds.size:!Object.hasOwn(manifest,'staff'),'liste staff incompatible.');check(typeof manifest.id==='string'&&/^[a-z0-9][a-z0-9-]{0,39}$/.test(manifest.id),'identifiant de fichier invalide.');manifest.name=name(manifest.name);manifest.version=name(manifest.version);manifest.rightsStatus=name(manifest.rightsStatus);check(Array.isArray(manifest.clubs)&&manifest.clubs.length<=(world?database.clubCount:30)&&Array.isArray(manifest.players)&&manifest.players.length<=identityPlayers(database).length+addedCount&&Array.isArray(manifest.assets)&&manifest.assets.length<=(world?identityPlayers(database).length+addedCount+database.clubCount:1622)+(v2?staffIds.size:0)+(v3?2*database.clubCount:0)+(v4?leagues.allowedPack(database,v5).size:0)+(v3&&Array.isArray(manifest.venues)?Math.min(manifest.venues.filter(x=>x&&x.photo!==undefined).length,venueCatalogue.venues.size):0),'listes invalides.');
 const players=new Set(identityPlayers(database).map(p=>p.id)),talentRubric=Object.hasOwn(manifest,'talents')?packTalents.ingest(manifest.talents,database,players):null;for(const p of talentRubric?.talents.added||[])players.add(p.id);const clubs=new Set(database.clubs.map(c=>c.id)),assetMap=new Map(),photoAssets=v3?new Map():null,used=new Set(),files=new Map();
 for(const a of manifest.assets){keys(a,['id','path','sha256','bytes']);check(typeof a.id==='string'&&/^[a-zA-Z0-9_-]{1,80}$/.test(a.id)&&!assetMap.has(a.id),'identifiant de média invalide/dupliqué.');check(typeof a.sha256==='string'&&/^[0-9a-f]{64}$/.test(a.sha256)&&Number.isSafeInteger(a.bytes)&&a.bytes>0&&a.bytes<=LIMITS.image,'empreinte/taille média invalide.');a.path=zipPath(a.path);check(!used.has(a.path),'média déclaré plusieurs fois.');used.add(a.path);const e=entries.get(a.path);check(e&&!e.dir&&e.length===a.bytes,'média absent/taille incorrecte.');const data=e.read(),info=imageInfo(data);check(hash(data)===a.sha256,'empreinte SHA256 incorrecte.');const filename=a.sha256+'.'+info.ext;assetMap.set(a.id,filename);if(photoAssets)photoAssets.set(a.id,{file:filename,bytes:a.bytes,...info});files.set(filename,data);}
 const extended=v2&&database.version>=4;
 const mappedClubs={},mappedPlayers={},mappedStaff={};let logos=0,official=0,synthetic=0,staffOfficial=0,staffSynthetic=0,cityPhotos=0,stadiumPhotos=0;const referenced=new Set();
 for(const c of manifest.clubs){keys(c,['id','name','abbr','logo',...(extended?['city','stadium']:[]),...(v3?['photos']:[])]);check(clubs.has(c.id)&&!mappedClubs[c.id],'club inconnu/dupliqué.');check(c.name!==undefined||c.abbr!==undefined||c.logo!==undefined||c.city!==undefined||c.stadium!==undefined||c.photos!==undefined,'fiche vide.');const out={};if(c.name!==undefined)out.name=name(c.name);if(c.abbr!==undefined)out.abbr=abbreviation(c.abbr);if(c.city!==undefined)out.city=name(c.city);if(c.stadium!==undefined)out.stadium=name(c.stadium);if(c.logo!==undefined){check(assetMap.has(c.logo),'logo inconnu.');out.logo=assetMap.get(c.logo);referenced.add(c.logo);logos++;}if(c.photos!==undefined){out.photos=venues.ingest(c.photos,photoAssets,referenced);cityPhotos+=Number(!!out.photos.city);stadiumPhotos+=Number(!!out.photos.stadium);}mappedClubs[c.id]=out;}
 for(const p of manifest.players){keys(p,['id','name','portrait','synthetic']);check(players.has(p.id)&&!mappedPlayers[p.id],'joueur inconnu/dupliqué.');check(p.name!==undefined||p.portrait!==undefined,'fiche vide.');const out={};if(p.name!==undefined)out.name=name(p.name);if(p.portrait!==undefined){check(assetMap.has(p.portrait)&&typeof p.synthetic==='boolean','portrait ou mention synthétique invalide.');out.portrait=assetMap.get(p.portrait);out.portraitStatus=p.synthetic?'synthetic':'official';referenced.add(p.portrait);p.synthetic?synthetic++:official++;}else check(p.synthetic===undefined,'mention synthétique sans portrait.');mappedPlayers[p.id]=out;}
 for(const p of manifest.staff||[]){keys(p,['id','name','portrait','synthetic',...(extended?['role']:[])]);check(staffIds.has(p.id)&&!mappedStaff[p.id],'membre du staff inconnu/dupliqué.');check(p.name!==undefined||p.portrait!==undefined||p.role!==undefined,'fiche du staff vide.');const out={};if(p.name!==undefined)out.name=name(p.name);if(p.role!==undefined)out.role=name(p.role);if(p.portrait!==undefined){check(assetMap.has(p.portrait)&&typeof p.synthetic==='boolean','portrait staff ou mention synthétique invalide.');out.portrait=assetMap.get(p.portrait);out.portraitStatus=p.synthetic?'synthetic':'official';referenced.add(p.portrait);p.synthetic?staffSynthetic++:staffOfficial++;}else check(p.synthetic===undefined,'mention synthétique sans portrait staff.');mappedStaff[p.id]=out;}
 let competitions,competitionLogos=0;
 if(v4){
  const allowed=leagues.allowedPack(database,v5);
  check(Array.isArray(manifest.competitions)&&manifest.competitions.length<=allowed.size,'liste compétitions incompatible.');
  competitions=Object.create(null);
  for(const item of manifest.competitions){
   keys(item,['id','name','shortName','logo',...(v5?['article']:[])]);
   check(allowed.has(item.id)&&!Object.hasOwn(competitions,item.id),'compétition inconnue/dupliquée.');
   const entry={name:name(item.name)};
   if(item.shortName!==undefined){entry.shortName=name(item.shortName);check(entry.shortName.length<=40,'nom court trop long.');}
   if(item.article!==undefined){check(leagues.ARTICLES.includes(item.article),'article de compétition invalide.');entry.article=item.article;}
   if(item.logo!==undefined){check(assetMap.has(item.logo),'logo de compétition inconnu.');entry.logo=assetMap.get(item.logo);referenced.add(item.logo);competitionLogos++;}
   competitions[item.id]=entry;
  }
 }
 // Rubrique facultative, quel que soit le schéma v1 à v4 : un pack qui ne la
 // porte pas garde exactement son contenu, son empreinte et son comportement.
 const pressRubric=Object.hasOwn(manifest,'press')?pressIdentities.ingest(manifest.press,pressCatalogue):null;
 // Les portraits des entraîneurs désignés par nom utilisent les mêmes images vérifiées que le staff.
 const boardRubric=Object.hasOwn(manifest,'boards')?boardIdentities.ingest(manifest.boards,database,assetMap,referenced):null;
 const recordsRubric=Object.hasOwn(manifest,'records')?recordsIdentities.ingest(manifest.records):null;
 const berceauxRubric=Object.hasOwn(manifest,'berceaux')?berceauxIdentites.ingest(manifest.berceaux):null;
 // Enceintes sans club : nom et photo facultative (mêmes contrôles que les photos de stade des clubs).
 const venueRubric=Object.hasOwn(manifest,'venues')?venueIdentities.ingest(manifest.venues,venueCatalogue,photoAssets,referenced):null;
 check(referenced.size===assetMap.size,'média non associé.');
 for(const e of entries.values()){
  if(e.dir||used.has(e.name))continue;
  if(!/\.(json|csv|txt|html)$/i.test(e.name))throw Error('Fichier refusé : fichier supplémentaire interdit.',{cause:Error(e.name)});
  e.read(LIMITS.manifest);
 }
 const meta={id:manifest.id+'-'+zip.digest,name:manifest.name,version:manifest.version,digest:zip.digest,databaseId:manifest.databaseId,counts:{clubs:manifest.clubs.length,players:manifest.players.length,logos,official,synthetic,...(v2?{staff:manifest.staff.length,staffOfficial,staffSynthetic}:{}),...(v3?{cityPhotos,stadiumPhotos}:{}),...(v4?{competitions:manifest.competitions.length,competitionLogos}:{}),...(pressRubric?pressRubric.counts:{}),...(boardRubric?boardRubric.counts:{}),...(recordsRubric?recordsRubric.counts:{}),...(berceauxRubric?berceauxRubric.counts:{}),...(talentRubric?talentRubric.counts:{}),...(venueRubric?venueRubric.counts:{})},rightsStatus:manifest.rightsStatus,...(v3?{venueMediaVersion:1}:{}),...(v4?{competitionIdentityVersion:v5?2:1}:{}),...(pressRubric?{pressIdentityVersion:1}:{}),...(boardRubric?{boardIdentityVersion:1}:{}),...(recordsRubric?{recordsIdentityVersion:1}:{}),...(berceauxRubric?{berceauxIdentityVersion:1}:{}),...(talentRubric?{talentsVersion:1}:{}),...(venueRubric?{venueIdentityVersion:1}:{})};
 return {meta,clubs:mappedClubs,players:mappedPlayers,staff:mappedStaff,competitions,press:pressRubric?.press,boards:boardRubric?.boards,records:recordsRubric?.records,talents:talentRubric?.talents,venues:venueRubric?.venues,berceaux:berceauxRubric?.berceaux,files};
}
function* mediaFiles(pack){
 for(const group of [pack.clubs,pack.players,pack.staff||{},pack.competitions||{},pack.boards||{}])for(const item of Object.values(group)){
  const file=item.logo||item.portrait;if(file)yield file;
  if(item.photos)yield* venues.files(item.photos);
 }
 yield* venueIdentities.files(pack.venues);
}
const echappe=s=>s.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
// « Paul LE GOFF » → « Le Goff » ; sans majuscules, tout ce qui suit le prénom (même règle que staffReasonName du jeu).
function nomDeFamille(complet){
 const mots=complet.trim().split(/\s+/),capitales=mots.filter(x=>x.length>1&&x===x.toUpperCase()&&x!==x.toLowerCase());
 const n=(capitales.length?capitales:mots.length>1?mots.slice(1):mots).join(' ');
 return capitales.length?n.toLowerCase().replace(/(^|[\s'’-])(\p{L})/gu,(m,a,b)=>a+b.toUpperCase()):n;
}
function createStore(dataDir,database,worldDatabase=null,pacificDatabase=null,japanDatabase=null,nationaleDatabase=null,champDatabase=null,pressCatalogue=null,venueCatalogue=null,readCoachContext=null){
 const pressBank=pressCatalogue||pressIdentities.defaultCatalogue();
 const venueBank=venueCatalogue||venueIdentities.defaultCatalogue();
 const databases=new Map([database,worldDatabase,pacificDatabase,japanDatabase,nationaleDatabase,champDatabase].filter(Boolean).map(db=>[db.id,db]));
 const databaseFor=id=>{const found=databases.get(id);check(found,'base de données incompatible.');return found;};
 const physical=fs.realpathSync.native(dataDir),root=path.join(physical,'packs');let preview=null,storageWarning=null;const cache=new Map();let lastWalk=null;
 function confined(target){let p=path.resolve(target);while(!fs.existsSync(p))p=path.dirname(p);const real=fs.realpathSync.native(p),rel=path.relative(physical,real);check(rel===''||!rel.startsWith('..'+path.sep)&&rel!=='..'&&!path.isAbsolute(rel),'stockage hors du profil physique.');let ancestor=p;while(ancestor!==physical){check(!fs.lstatSync(ancestor).isSymbolicLink(),'lien de stockage interdit.');const parent=path.dirname(ancestor);if(parent===ancestor)break;ancestor=parent;}}
 function mediaSignature(pack,folder){
  const names=new Set(mediaFiles(pack));
  return [...names].sort().map(n=>{check(/^[0-9a-f]{64}\.(png|jpg|webp)$/.test(n),'média installé invalide.');const info=fs.lstatSync(path.join(folder,n),{bigint:true});check(info.isFile()&&!info.isSymbolicLink(),'média absent ou lien interdit.');return n+':'+info.dev+':'+info.ino+':'+info.size+':'+info.mtimeNs+':'+info.ctimeNs;}).join('|');
 }
 // Preuve de vérification gardée sur disque (packs/.verifications/<id>.json) : le cache mémoire ci-dessous disparaît
 // avec le moteur, relancé à chaque « Nouvelle carrière » (career-slots.cjs) ; sans cette preuve, chaque relance relisait
 // et rehachait toutes les images de chaque fichier installé (≈ 4 s pour un fichier de ~8 000 images). La preuve ne
 // vaut que pour le même manifeste (stamp : appareil, inode, dates, taille) et les mêmes médias (empreinte de leur
 // signature : appareil, inode, taille, dates de modification et de changement de chacun) : tout fichier modifié,
 // remplacé, ajouté ou retiré la rend caduque et la vérification complète est refaite. Elle n'est écrite qu'après une
 // vérification complète réussie. Exemple : `proofMatches(id, stamp, mediaKey)` après `rememberProof(id, stamp, mediaKey)`.
 const proofs=path.join(root,'.verifications'),proofFile=id=>path.join(proofs,id+'.json');
 const proofOf=(stamp,mediaKey)=>({version:1,stamp,media:hash(Buffer.from(mediaKey,'utf8'))});
 function proofMatches(id,stamp,mediaKey){
  try{
   const file=proofFile(id);if(!fs.existsSync(file))return false;confined(file);
   const info=fs.lstatSync(file);if(!info.isFile()||info.size>4096)return false;
   const saved=JSON.parse(fs.readFileSync(file,'utf8')),expected=proofOf(stamp,mediaKey);
   return object(saved)&&saved.version===expected.version&&saved.stamp===expected.stamp&&saved.media===expected.media;
  }catch{return false;}
 }
 function rememberProof(id,stamp,mediaKey){
  // Profil en lecture seule ou disque plein : la vérification complète sera simplement refaite au prochain démarrage.
  let temp=null;
  try{
   confined(root);fs.mkdirSync(proofs,{recursive:true});confined(proofs);
   check(!fs.lstatSync(proofs).isSymbolicLink(),'lien de stockage interdit.');
   temp=path.join(proofs,'.'+id+'-'+crypto.randomUUID());
   fs.writeFileSync(temp,JSON.stringify(proofOf(stamp,mediaKey)),{flag:'wx'});fs.renameSync(temp,proofFile(id));temp=null;
  }catch{}finally{if(temp)try{fs.unlinkSync(temp);}catch{}}
 }
 function forgetProof(id){try{const file=proofFile(id);if(fs.existsSync(file)){confined(file);fs.unlinkSync(file);}}catch{}}
 function read(id,verifyMedia=true){
  if(typeof id!=='string'||! /^[a-z0-9][a-z0-9-]{0,39}-[0-9a-f]{64}$/.test(id))return null;
  const folder=path.join(root,id),file=path.join(folder,'manifest.json');
  if(!fs.existsSync(file)){cache.delete(id);return null;}
  try{
   confined(file);const stat=fs.statSync(file,{bigint:true});check(stat.isFile()&&stat.size<=LIMITS.manifest,'manifeste installé invalide.');
   const stamp=stat.dev+':'+stat.ino+':'+stat.mtimeNs+':'+stat.ctimeNs+':'+stat.size+':'+fs.statSync(folder,{bigint:true}).mtimeNs;
   const cached=cache.get(id);if(cached?.stamp===stamp){
    // An unselected world pack only needs its already validated inventory for
    // the list. Selection, active projection and creation preview still check
    // the full media signature, and a changed manifest is always revalidated.
    if(!verifyMedia&&staffRegistry.isWorld(cached.pack.meta.databaseId))return cached.pack;
    if(mediaSignature(cached.pack,folder)===cached.mediaKey)return cached.pack;
   }
   cache.delete(id);const pack=JSON.parse(fs.readFileSync(file,'utf8'));
   check(pack.meta.id===id&&pack.meta.digest===id.slice(-64)&&databases.has(pack.meta.databaseId)&&object(pack.clubs)&&object(pack.players)&&(pack.staff===undefined||object(pack.staff)),'fichier installé invalide.');
   const edition=databaseFor(pack.meta.databaseId),world=staffRegistry.isWorld(edition.id),atlas=pack.meta.venueMediaVersion===1;
   check(pack.meta.venueMediaVersion===undefined||atlas&&world&&edition.version>=5,'version atlas installée invalide.');
   const clubIds=new Set(edition.clubs.map(c=>String(c.id))),playerIds=new Set(identityPlayers(edition).map(p=>p.id)),staffIds=staffRegistry.forDatabase(edition.id).ids;
   check(pack.meta.talentsVersion===1?world&&object(pack.talents)&&!!packTalents.validateInstalled(pack.talents,edition,playerIds):pack.meta.talentsVersion===undefined&&pack.talents===undefined,'talents installés invalides.');
   for(const p of pack.talents?.added||[])playerIds.add(p.id);
   for(const [clubId,p]of Object.entries(pack.clubs)){check(clubIds.has(clubId),'club installé inconnu.');keys(p,['name','abbr','logo',...(edition.version>=4?['city','stadium']:[]),...(atlas?['photos']:[])]);if(p.name!==undefined)name(p.name);if(p.abbr!==undefined)abbreviation(p.abbr);if(p.city!==undefined)name(p.city);if(p.stadium!==undefined)name(p.stadium);if(p.photos!==undefined)venues.validateInstalled(p.photos);check(p.name!==undefined||p.abbr!==undefined||p.logo!==undefined||p.city!==undefined||p.stadium!==undefined||p.photos!==undefined,'fiche de club installée vide.');}
   for(const [group,allowed]of [[pack.players,playerIds],[pack.staff||{},staffIds]])for(const [playerId,p]of Object.entries(group)){
    check(allowed.has(playerId),'personne installée inconnue.');keys(p,['name','portrait','portraitStatus',...(edition.version>=4&&group===pack.staff?['role']:[])]);if(p.name!==undefined)name(p.name);if(p.role!==undefined)name(p.role);check(p.name!==undefined||p.portrait!==undefined||p.role!==undefined,'fiche installée vide.');check(p.portrait!==undefined?['official','synthetic'].includes(p.portraitStatus):p.portraitStatus===undefined,'mention portrait installé invalide.');
   }
   check(pack.meta.pressIdentityVersion===1?pack.press!==undefined&&!!pressIdentities.validateInstalled(pack.press,pressBank):pack.meta.pressIdentityVersion===undefined&&pack.press===undefined,'fiches de presse installées invalides.');
   check(pack.meta.boardIdentityVersion===1?pack.boards!==undefined&&!!boardIdentities.validateInstalled(pack.boards,edition):pack.meta.boardIdentityVersion===undefined&&pack.boards===undefined,'fiches des directions installées invalides.');
   check(pack.meta.recordsIdentityVersion===1?pack.records!==undefined&&!!recordsIdentities.validateInstalled(pack.records):pack.meta.recordsIdentityVersion===undefined&&pack.records===undefined,'rubrique records installée invalide.');
   check(pack.meta.berceauxIdentityVersion===1?world&&pack.berceaux!==undefined&&!!berceauxIdentites.validateInstalled(pack.berceaux):pack.meta.berceauxIdentityVersion===undefined&&pack.berceaux===undefined,'rubrique berceaux installée invalide.');
   check(pack.meta.venueIdentityVersion===1?world&&pack.venues!==undefined&&!!venueIdentities.validateInstalled(pack.venues,venueBank):pack.meta.venueIdentityVersion===undefined&&pack.venues===undefined,'fiches des lieux installées invalides.');
   check(!Object.values(pack.venues||{}).some(v=>v.photo)||atlas,'photo de lieu installée hors atlas.');
   const extended=pack.meta.competitionIdentityVersion===2,branded=extended||pack.meta.competitionIdentityVersion===1;
   check(branded?atlas&&object(pack.competitions):pack.meta.competitionIdentityVersion===undefined&&pack.competitions===undefined,'fiches de compétition installées invalides.');
   if(branded){
    const allowed=leagues.allowedPack(edition,extended);
    for(const [id,item]of Object.entries(pack.competitions)){
     check(allowed.has(id),'compétition installée inconnue.');
     keys(item,['name','shortName','logo',...(extended?['article']:[])]);name(item.name);
     if(item.article!==undefined)check(leagues.ARTICLES.includes(item.article),'article de compétition installé invalide.');
     if(item.shortName!==undefined)check(name(item.shortName).length<=40,'nom court trop long.');
     if(item.logo!==undefined)check(typeof item.logo==='string','logo de compétition installé invalide.');
    }
   }
   // Signature relevée AVANT la lecture des médias : un média changé pendant la vérification rend la preuve caduque.
   const mediaKey=mediaSignature(pack,folder);
   if(!proofMatches(id,stamp,mediaKey)){
    for(const n of new Set(mediaFiles(pack))){check(/^[0-9a-f]{64}\.(png|jpg|webp)$/.test(n),'média installé invalide.');const asset=path.join(folder,n);confined(asset);check(fs.statSync(asset).isFile()&&hash(fs.readFileSync(asset))===n.slice(0,64),'média installé absent/corrompu.');}
    rememberProof(id,stamp,mediaKey);
   }
   pack.folder=folder;cache.set(id,{stamp,pack,mediaKey});return pack;
  }catch{cache.delete(id);forgetProof(id);return null;}
 }
 function installed(readPack=read){storageWarning=null;try{if(!fs.existsSync(root))return [];confined(root);/* Ordre d’installation : les numéros « Ma personnalisation 2, 3… » restent ceux du fichier. */return fs.readdirSync(root).filter(n=>!n.startsWith('.')).map(n=>{const p=readPack(n);return p&&{meta:p.meta,pose:fs.statSync(path.join(root,n)).birthtimeMs};}).filter(Boolean).sort((a,b)=>a.pose-b.pose||a.meta.name.localeCompare(b.meta.name)).map(p=>p.meta);}catch(e){storageWarning='Impossible d’accéder au stockage des fichiers personnalisés : '+(e.code??e.message);return [];}}
 function inspect(file,databaseId=database.id){preview=null;preview=analyse(file,databaseFor(databaseId),pressBank,venueBank).meta;return preview;}
 function install(file,digest,databaseId=preview?.databaseId??database.id){
  check(typeof digest==='string'&&/^[a-f0-9]{64}$/.test(digest),'empreinte de confirmation requise.');
  const pack=analyse(file,databaseFor(databaseId),pressBank,venueBank);check(pack.meta.digest===digest,'archive changée depuis l’analyse.');
  const manifest=JSON.stringify({meta:pack.meta,clubs:pack.clubs,players:pack.players,staff:pack.staff,competitions:pack.competitions,press:pack.press,boards:pack.boards,records:pack.records,talents:pack.talents,venues:pack.venues,berceaux:pack.berceaux});
  confined(root);fs.mkdirSync(root,{recursive:true});confined(root);
  const target=path.join(root,pack.meta.id);cache.delete(pack.meta.id);
  if(fs.existsSync(target)){
   confined(target);
   const installed=read(pack.meta.id);
   if(installed){
    const {folder,...contents}=installed;
    if(JSON.stringify(contents)===manifest)return pack.meta;
   }
  }
  const stage=path.join(root,'.staging-'+crypto.randomUUID()),backup=path.join(root,'.previous-'+crypto.randomUUID());let moved=false;
  fs.mkdirSync(stage);
  try{
   confined(stage);
   for(const [n,data]of pack.files)fs.writeFileSync(path.join(stage,n),data,{flag:'wx'});
   fs.writeFileSync(path.join(stage,'manifest.json'),manifest,{flag:'wx'});
   confined(target);
   if(fs.existsSync(target)){fs.renameSync(target,backup);moved=true;}
   try{fs.renameSync(stage,target);}catch(error){if(moved)fs.renameSync(backup,target);throw error;}
  }catch(e){
   if(fs.existsSync(stage)&&!fs.lstatSync(stage).isSymbolicLink())fs.rmSync(stage,{recursive:true,force:true});
   throw Error('Installation impossible : '+e.message);
  }
  // A retained previous directory is harmless if cleanup fails. Never undo a
  // successfully published pack because of a nonessential cleanup operation.
  if(moved){try{fs.rmSync(backup,{recursive:true,force:true});}catch{}}
  cache.delete(pack.meta.id);return pack.meta;
 }

 function get(id){return id==='base'?null:read(id);}
 // `hooks` (projection-sections.cjs, facultatif) : sections reprises d'une réponse à l'autre. Une section reprise est une
 // sentinelle laissée telle quelle par le parcours ; ses noms portés (carried) sont ceux mémorisés à son dernier calcul,
 // relus à la même place et dans le même ordre ; `signature` reçoit l'empreinte des remplacements de noms.
 function project(model,binding,creation,worldCreation='base',pacificCreation='base',japanCreation='base',nationaleCreation='base',champCreation='base',hooks=null,cree=null){
  const memo=new Map(),getOnce=id=>{if(id==='base')return null;if(!memo.has(id))memo.set(id,read(id));return memo.get(id);};
  const world=model.meta.mode==='world',edition=world?databaseFor(model.meta.database?.id??worldDatabase.id):database;
  const champ=world&&edition.id===champDatabase?.id,nationale=world&&edition.id===nationaleDatabase?.id,japan=world&&edition.id===japanDatabase?.id,pacific=world&&edition.id===pacificDatabase?.id,staff=staffRegistry.forDatabase(edition.id);
  const compatible=(pack,id)=>pack?.meta.databaseId===id?pack:null;
  const active=binding?compatible(getOnce(binding.id),edition.id):null;
  const legacyCreation=compatible(getOnce(creation),database.id),internationalCreation=worldDatabase?compatible(getOnce(worldCreation),worldDatabase.id):null;
  const pacificPack=pacificDatabase?compatible(getOnce(pacificCreation),pacificDatabase.id):null;
  const japanPack=japanDatabase?compatible(getOnce(japanCreation),japanDatabase.id):null;
  const nationalePack=nationaleDatabase?compatible(getOnce(nationaleCreation),nationaleDatabase.id):null;
  const champPack=champDatabase?compatible(getOnce(champCreation),champDatabase.id):null;
   const creationPack=champ?champPack:nationale?nationalePack:japan?japanPack:pacific?pacificPack:world?internationalCreation:legacyCreation;
  const bound=binding&&active?.meta.digest===binding.digest?active:null;
  const chosen=cree&&bound?.clubs[cree.cree.clubId]?{...bound,clubs:Object.fromEntries(Object.entries(bound.clubs).filter(([id])=>Number(id)!==cree.cree.clubId))}:bound;
  const coachEntries=world?Object.entries(chosen?.boards||{}).filter(([id])=>id.startsWith('coach-')):[];
  const coaches=new Map(),dismissals=[];
  if(coachEntries.length){
   const context=readCoachContext?.();
   const employees=new Map(context?.people?.flat().map(p=>[p.sourceStaffId,p]));
   for(const [id,item] of coachEntries){
    const clubId=Number(id.slice(6)),direction=context?.directions?.[clubId];
    let coach={name:item.name,coachId:null};
    if(item.staffId){
     const member=boardIdentities.coachMember(edition,clubId,item.staffId);
     const employee=employees.get(member.id);
     coach={name:chosen.staff?.[member.id]?.name??employee?.name??member.name,coachId:employee?.id??member.id};
     // Un ancien reste consultable par sa référence, sans l'ajouter aux salariés.
     if(!employee)coach.profile={id:member.id,name:coach.name,role:member.role,appearanceId:member.id,...(Number.isInteger(member.age)?{age:member.age}:{})};
    }else if(item.portrait){
     coach.coachId=id;
     coach.profile={id,name:item.name,role:'Entraîneur principal',portraitPath:path.join(chosen.folder,item.portrait)};
    }
    if(!direction||direction.coach?.since==='1:0')coaches.set(clubId,coach);
    else{
     const report=context.firstDismissal?.(clubId);
     if(report)dismissals.push({report,name:coach.name});
    }
   }
  }
  const replacements=new Map();if(chosen){for(const c of edition.clubs){const cp=chosen.clubs[c.id];if(cp?.name)replacements.set(c.name,cp.name);}for(const p of identityPlayers(edition)){const pp=playerIdentity(chosen,p.id);if(pp?.name)replacements.set(p.name,pp.name);}for(const c of model.meta.catalogue){if(chosen.clubs[c.id]?.name)replacements.set(c.name,chosen.clubs[c.id].name);}
   // Ancien nom gardé par une carrière créée avant un renommage du registre (world-model.cjs) : présenté par le pack aussi.
   if(world)for(const [id,name] of Object.entries(model.meta.careerClubNames||{})){const to=chosen.clubs[id]?.name;if(to&&typeof name==='string'&&name)replacements.set(name,to);}}
  if(chosen)for(const c of staff.registry.clubs)for(const p of c.members){const custom=chosen.staff?.[p.id];if(custom?.name)replacements.set(p.name,custom.name);}
  // A career keeps the names it was started with. Texts that quote them follow the pack too, by identifier.
  const carried=(value,sink)=>{
   if(!value||typeof value!=='object')return;
   if(Array.isArray(value)){for(const item of value)carried(item,sink);return;}
   if(typeof value.id==='string'&&/^(?:lnr|world|staff|pack):/.test(value.id)&&typeof value.name==='string'&&value.name){const identity=playerIdentity(chosen,value.id)||chosen.staff?.[value.id];if(typeof identity?.name==='string'&&identity.name!==value.name)sink(value.name,identity.name);}
   for(const item of Object.values(value))carried(item,sink);
  };
  const setReplacement=(from,to)=>replacements.set(from,to);
  if(chosen&&!hooks)carried(model,setReplacement);
  else if(chosen){
   // Même parcours, section par section (chemins « clé » et « clé.sous-clé » des clés imbriquées de l'encodeur).
   const section=(sectionPath,value)=>{
    if(value&&typeof value==='object'&&value[SECTION_SENTINEL]){for(const [from,to] of hooks.carriedOf(sectionPath)||[])replacements.set(from,to);return;}
    const list=[];carried(value,(from,to)=>{list.push([from,to]);replacements.set(from,to);});hooks.recordCarried(sectionPath,list);
   };
   for(const [key,value] of Object.entries(model)){
    if(hooks.nested.has(key)&&value&&typeof value==='object'&&!Array.isArray(value)&&!value[SECTION_SENTINEL]){
     carried({id:value.id,name:value.name},setReplacement);
     for(const [name,inner] of Object.entries(value))section(key+'.'+name,inner);
    }else section(key,value);
   }
  }
  // Compétitions : les textes générés (courrier, objectifs, notes) citent le nom de base ; le pack actif les présente.
  if(chosen)for(const [from,to]of leagues.replacements(edition,chosen))replacements.set(from,to);
  // Journalistes et rédactions : le texte archivé garde les noms de base, le pack actif les présente.
  if(chosen)for(const [from,to]of pressIdentities.replacements(chosen.press,pressBank))replacements.set(from,to);
  // Présidents et directeurs sportifs de départ : nom inventé de la base → nom du pack.
  // Carrière créée après le 07/12/2026 : noms de base des dirigeants tirés au pays du club (board-identities.cjs).
  if(chosen)for(const [from,to]of boardIdentities.replacements(chosen.boards,edition,chosen.boards?readCoachContext?.nomsNationalite?.()===true:false))replacements.set(from,to);
  // Records et légendes d'avant carrière : noms du jeu de base → noms du pack (rubrique facultative).
  if(chosen)for(const [from,to]of recordsIdentities.replacements(chosen.records))replacements.set(from,to);
  // Pack portant la rubrique des lieux : les textes (calendrier, finales, courriers, récap) citent aussi le stade de base
  // d'un club (base de l'édition ou catalogue de la partie) → stade du pack, puis les enceintes sans club du registre.
  // Un pack sans cette rubrique garde exactement la présentation d'avant.
  const venueRows=chosen?.venues?venueIdentities.presentation(chosen.venues,venueBank,chosen.folder):null;
  if(venueRows){
   for(const c of [...edition.clubs,...(model.meta.catalogue||[])]){const to=chosen.clubs[c.id]?.stadium;if(to&&typeof c.stadium==='string'&&c.stadium&&c.stadium!==to)replacements.set(c.stadium,to);}
   for(const [from,to]of venueIdentities.replacements(chosen.venues,venueBank))replacements.set(from,to);
  }
  // Ne remplacer le nom du partant que dans son annonce de renvoi. Le membre du
  // staff peut être cité ailleurs sous sa propre identité, même dans ce club.
  for(const {report,name} of dismissals){
   const lead=' se sépare de son entraîneur ',club=replacements.get(report.club)??report.club;
   let after=report.text.slice(report.club.length+lead.length+report.gone.length);
   if(report.next)after=after.replace(' ; '+report.next+' prend l’équipe.',()=>' ; '+(replacements.get(report.next)??report.next)+' prend l’équipe.');
   replacements.set(report.text,club+lead+name+after);
  }
  // Club créé : ancien nom complet et ancien stade → les siens ; après tous les autres, ils l'emportent.
  const creeRows=cree?clubCree.remplacements(cree.cree,cree.origine):null;
  for(const [from,to]of creeRows||[])replacements.set(from,to);
  // Les catalogues de création repris dépendent aussi des packs de création réellement lus (un média corrompu les écarte).
  const creations=[legacyCreation,internationalCreation,pacificPack,japanPack,nationalePack,champPack].map(p=>p?p.meta.id:'-').join(',');
  if(hooks)hooks.signature((chosen?chosen.meta.id+'|'+chosen.meta.digest+'|'+JSON.stringify([...replacements]):'base')+'|'+creations+(coaches.size?'|'+JSON.stringify([...coaches]):'')+(cree?'|'+JSON.stringify(cree):''));
  const escaped=[...replacements.keys()].filter(Boolean).sort((a,b)=>b.length-a.length).map(s=>s.replace(/[.*+?^${}()|[\]\\]/g,'\\$&'));const pattern=escaped.length?new RegExp(escaped.join('|'),'gu'):null;
  // Les textes habituels servent aux identifiants de Réception. Pour l'affichage,
  // transmettre séparément les morceaux du gabarit et les noms fournis par le pack.
  const messageParts={};
  if(pattern&&Array.isArray(model.messages))for(const [index,message] of model.messages.entries()){
   if(typeof message!=='string')continue;
   const parts=[];
   let end=0;
   for(const match of message.matchAll(pattern)){
    parts.push(message.slice(end,match.index),replacements.get(match[0]));
    end=match.index+match[0].length;
   }
   if(parts.length)messageParts[index]=[...parts,message.slice(end)];
  }
  function projectTerritory(club,pack){
   const photos=pack.clubs[club.id]?.photos;
   if(photos)club.photos=venues.project(photos,pack.folder);
   // This edition deliberately left the first 30 territories in the licensed local atlas.
   if(pack.meta.id.slice(0,-65)==='rugby-reel-monde-champ-atlas'&&club.id>=0&&club.id<30)club.licensedTerritoryArchive=true;
  }
  // Clés gardées telles quelles (identifiants, chemins, export) : jamais renommées par le pack.
  const PHRASES_FAMILLE=new Set(['raisonsMots','bilan','seasonRecap']);
  const KEPT_KEYS=new Set(['id','playerId','outId','inIds','eligibleIds','captain','kicker','pair','slug','dataDir','database','exportText']);
  // Quelques phrases ne citent que le nom de famille (avis du staff sur la feuille, bilan de séance, point de crise, bilan de
  // saison) : le remplacement par nom complet ne les voit pas. Dans ces seules rubriques, le nom de famille des joueurs du
  // club suit le pack. Deux joueurs de même nom de base et de noms différents dans le pack : rien n'est deviné.
  const familles=new Map(),partagees=new Set();
  if(chosen)for(const p of Array.isArray(model.squad)?model.squad:[]){
   const to=playerIdentity(chosen,p?.id)?.name;if(!to||typeof p.name!=='string')continue;
   const a=nomDeFamille(p.name),b=nomDeFamille(to);
   if(familles.has(a)&&familles.get(a)!==b)partagees.add(a);
   familles.set(a,b);
  }
  for(const [a,b]of familles)if(a.length<3||a===b||partagees.has(a))familles.delete(a);
  const motifFamilles=familles.size?new RegExp('(qu’|que )?(?<![\\p{L}-])('+[...familles.keys()].sort((a,b)=>b.length-a.length).map(echappe).join('|')+')(?![\\p{L}-])','gu'):null;
  const enFamille=value=>{
   if(typeof value==='string')return value.replace(motifFamilles,(s,que,nom)=>{const to=familles.get(nom);return (que?/^[aeiouyàâäéèêëîïôöùûü]/iu.test(to)?'qu’':'que ':'')+to;});
   if(!value||typeof value!=='object')return value;
   if(Array.isArray(value))return value.map(enFamille);
   return Object.fromEntries(Object.entries(value).map(([k,v])=>[k,KEPT_KEYS.has(k)?v:enFamille(v)]));
  };
  function walk(value,pack,replace){if(value&&typeof value==='object'&&value[SECTION_SENTINEL])return value;if(typeof value==='string')return replace&&pattern?value.replace(pattern,s=>replacements.get(s)):value;if(!value||typeof value!=='object')return value;if(Array.isArray(value))return value.map(x=>walk(x,pack,replace));const out={};for(const k of Object.keys(value)){const v=value[k];out[k]=k==='coachNotebook'?walk(v,pack,false):KEPT_KEYS.has(k)||cree&&k==='clubCree'?v:walk(v,pack,replace);if(replace&&motifFamilles&&PHRASES_FAMILLE.has(k))out[k]=enFamille(out[k]);}if(pack){if(typeof value.slug==='string'&&Number.isInteger(value.id))projectTerritory(out,pack);if(typeof value.playerId==='string'&&Object.hasOwn(value,'playerName')&&playerIdentity(pack,value.playerId)?.name)out.playerName=playerIdentity(pack,value.playerId).name;if(Number.isInteger(value.clubId)&&Object.hasOwn(value,'clubName')&&pack.clubs[value.clubId]?.name)out.clubName=pack.clubs[value.clubId].name;if(typeof value.venue==='string'&&Number.isInteger(value.home?.id)&&!value.neutral&&value.venue===value.home.stadium&&pack.clubs[value.home.id]?.stadium)out.venue=pack.clubs[value.home.id].stadium;if(replace&&pack===chosen&&venueRows&&typeof value.venue==='string'){const venueId=venueIdentities.idOf(value.venue,venueBank);if(venueId&&venueRows[venueId]){out.venueId=venueId;if(venueRows[venueId].photo)out.venuePhoto={...venueRows[venueId].photo};}}const item=typeof value.id==='number'?pack.clubs[value.id]:playerIdentity(pack,value.id)||pack.staff?.[value.id];if(item){if(staff.ids.has(value.id)){out.identityStatus='custom';if(!item.portrait)out.portraitStatus='missing';}if(item.name)out.name=item.name;if(item.abbr)out.abbr=item.abbr;if(item.city)out.city=item.city;if(item.stadium)out.stadium=item.stadium;if(item.role)out.role=item.role;if(item.logo)out.logoPath=path.join(pack.folder,item.logo);if(item.portrait){out.portraitPath=path.join(pack.folder,item.portrait);out.portraitStatus=item.portraitStatus;/* photo réelle : le visage de la banque (visages-clubs.cjs) n'est pas exposé */if(typeof value.pos==='string'&&Object.hasOwn(out,'appearanceId')&&value.sourcePlayerId===undefined)delete out.appearanceId;}}}if(cree&&replace)clubCree.habiller(cree.cree,cree.origine,value,out);return replace&&motifFamilles&&value.type==='point_crise'?enFamille(out):out;}
  const quotaMails=chosen?.competitions?model.clubLife?.clubMail?.mails:null;
  const catalogue=model.meta.catalogue,worldCatalogue=model.meta.worldCatalogue,legacyCatalogue=model.meta.legacyCatalogue,pacificCatalogue=model.meta.pacificCatalogue,japanCatalogue=model.meta.japanCatalogue,nationaleCatalogue=model.meta.nationaleCatalogue,champCatalogue=model.meta.champCatalogue;model=walk(model,chosen,true);
  // Berceaux des jeunes : champs de la fiche seulement, à l'égalité exacte (berceaux-identites.cjs).
  if(chosen?.berceaux)berceauxIdentites.presenter(model,chosen.berceaux);
  if(Object.keys(messageParts).length)model.messageParts=messageParts;
  const ownCoach=coaches.get(model.club?.id);
  if(ownCoach&&model.clubLife?.staffServices?.direction)model.clubLife.staffServices.direction.coach=ownCoach.name;
  const scopes=[['common',database,legacyCreation],['world',worldDatabase,internationalCreation],['world-pacific',pacificDatabase,pacificPack],['world-japan',japanDatabase,japanPack],['world-nationale',nationaleDatabase,nationalePack],['world-champ',champDatabase,champPack]];
  model.meta.creationCompetitions=Object.fromEntries(scopes.filter(([,db])=>db).map(([mode,db,pack])=>[mode,leagues.presentation(db,pack)]));
  if(world)leagues.apply(model,leagues.presentation(edition,chosen),chosen);
  // Le nom du pack entre après les autres remplacements et garde sa graphie exacte.
  for(const [index,mail] of (quotaMails||[]).entries()){
   if(!mail.ligueId||!Object.hasOwn(chosen.competitions,mail.ligueId))continue;
   const nom=model.meta.competitionIdentities[mail.ligueId].name;
   const morceaux=mail.corps.split(leagues.deChampionnat(leagues.baseName(mail.ligueId)));
   model.clubLife.clubMail.mails[index].corps=morceaux.map(texte=>walk(texte,chosen,true)).join(leagues.deChampionnat(nom,chosen.competitions[mail.ligueId].article));
  }
  // Pack v5 : les histoires de clubs du catalogue citent aussi le trophée ; elles suivent les noms de compétitions.
  // Les histoires citent aussi des stades et des clubs par leur nom : celui du pack de ce catalogue.
  const projectCatalogue=(clubs,pack)=>{const out=walk(clubs,pack,false)||[],rename=pack&&leagues.renamer(databaseFor(pack.meta.databaseId),pack);
   if(pack){const histoire=histoiresDe(pack,databaseFor(pack.meta.databaseId));if(histoire&&Array.isArray(out))for(const c of out)if(c?.history)c.history=histoire(c.history);}
   return rename?rename(out):out;};
  model.meta.catalogue=projectCatalogue(catalogue,creationPack);
  // Club gardant un ancien nom (carrière d'avant un renommage) : le pack de la carrière le présente aussi au catalogue.
  if(world&&chosen&&model.meta.careerClubNames)model.meta.catalogue=model.meta.catalogue.map(c=>Object.hasOwn(model.meta.careerClubNames,c.id)&&chosen.clubs[c.id]?.name?{...c,name:chosen.clubs[c.id].name,...(chosen.clubs[c.id].abbr?{abbr:chosen.clubs[c.id].abbr}:{})}:c);
  if(cree){
   const renameCree=clubCree.renommeur(cree.cree,cree.origine);
   // Catalogue de la partie en cours seulement : les catalogues de création gardent les clubs d'origine.
   model.meta.catalogue=model.meta.catalogue.map((row,index)=>row.id===cree.cree.clubId?clubCree.ligneCatalogue(cree.cree,catalogue[index]):renameCree(row));
  }
  const selectedId=pack=>pack?.meta.id??'base';
  for(const [key,clubs,pack] of [['world',worldCatalogue,internationalCreation],['legacy',legacyCatalogue,legacyCreation],['pacific',pacificCatalogue,pacificPack],['japan',japanCatalogue,japanPack],['nationale',nationaleCatalogue,nationalePack],['champ',champCatalogue,champPack]]){
   if(!clubs)continue;
   model.meta[key+'Catalogue']=projectCatalogue(clubs,pack);
   model.meta[key+'PackCreation']=selectedId(pack);
  }
  lastWalk=value=>{
   const out=walk(value,chosen,true),coach=coaches.get(value?.id);
   if(coach&&Object.hasOwn(value,'coachId')){out.coach=coach.name;out.coachId=coach.coachId;}
   return out;
  };
  const list=installed(id=>memo.has(id)?memo.get(id):read(id,false));
  model.packs={installed:list,creation:selectedId(creationPack),career:selectedId(chosen),preview,...(storageWarning?{storageWarning}:{}),...(venueRows?{venues:venueRows}:{})};
  for(const coach of coaches.values())if(coach.profile){
   (model.packs.coachProfiles??={})[coach.coachId]=walk(coach.profile,chosen,false);
  }
  return model;
 }
  // Noms de clubs, de stades et d'enceintes cités dans les histoires de clubs du catalogue de création.
  function histoiresDe(pack,edition){
   const paires=new Map(pack.venues?venueIdentities.replacements(pack.venues,venueBank):[]);
   for(const c of edition.clubs){const to=pack.clubs[c.id];if(to?.name)paires.set(c.name,to.name);if(to?.stadium&&c.stadium)paires.set(c.stadium,to.stadium);}
   if(!paires.size)return null;
   const motif=new RegExp([...paires.keys()].sort((a,b)=>b.length-a.length).map(echappe).join('|'),'gu');
   const dire=v=>typeof v==='string'?v.replace(motif,s=>paires.get(s)):Array.isArray(v)?v.map(dire):v&&typeof v==='object'?Object.fromEntries(Object.entries(v).map(([k,x])=>[k,dire(x)])):v;
   return dire;
  }
 // Données lues à part (fiche d'un club…) : même présentation que la dernière projection du modèle (pack actif compris).
 function projectExtra(value){return lastWalk?lastWalk(value):value;}
 return {inspect,install,get,project,installed,projectExtra};
}
module.exports={createStore,playerIdentity,analyse,readZip,imageInfo,crc32,LIMITS,WORLD_LIMITS};
