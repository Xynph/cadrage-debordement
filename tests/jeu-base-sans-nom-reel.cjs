'use strict';
// Garde-fou (décision de Léo, 06/12/2026) : le jeu de base ne porte aucun vrai nom de compétition ; les vrais noms
// n'existent que dans un pack privé. Le test lit toutes les chaînes de texte du jeu (moteur, données, interface Godot,
// scripts du navigateur) — pas les commentaires, ni les identifiants, URL et noms de fichiers — et échoue si l'une
// contient un nom de la liste noire. La liste noire est faite d'empreintes (sha256 tronqué de mots normalisés) pour que
// le dépôt public ne contienne pas ces noms ; l'inventaire en clair reste hors dépôt.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'..');
const BANNED={"phrases":["03ec21589bbf0764","06f401b037dc4c4b","0bb99cfc76197844","0ff0ac8ac60a6c61","1075dac23d58be7c","196c7f9cee58fc02","205e74d12253ee91","214e9332b292eca2","217c8a8e0b04b634","2412ca254c2b91a0","2abb4edf167ba557","2bbd3d861c78418b","31306c2fa4b50a6d","3341f623bd4d47b1","3c65521d8b957a63","418a9b5549403ba1","48087bae2b121016","485a3213a1d655cc","4919c5a3b937c9a8","533055b90f99defa","53a5f7fdeff847ae","5cf2c8b2190042ee","5dbd2481abf5158d","5de60f6dee881a49","600696fd021b7065","60a52fd878304e1f","615e65f070feb971","630bedff0014fa6b","643349a54bdde044","6ad33491f1cff45b","6dfb7b552f607074","7c9a5d367224c6fd","87cf4f18c09bcf17","8ac4ec62dca2ea35","8d540bb54c927c35","8dbb1fe7268af062","8f58aec30b98e26a","91886f303904a3cf","9211368202f94969","948509de6b011c7a","97af4d4069e1e3fa","9af5e83cd4e2d98f","a0426cb8a44a87e7","a0690cb88006103f","a756964daf89f0e0","aa87988361c47b6c","af6dfdfd07224e54","b209bd41e487144e","b388fd4a16af4a85","b64d452aed2ab0a4","bbedca1c515b22e3","bd219f9d58b84c49","bf0bddc8bea5c541","c083018a284922a1","c9c13ab25cacf1a4","cbea471f407c47be","ccaac7b5af17c87e","d30c129a9fd5d36f","d64a24b5f80df28f","d68b39a96d6a18f0","d6f3541fc80d70ac","dc490ed9aaaa53ff","dcc07a6e8806603c","f49a6738db295335","f8d1732f19bd44cc"],"tokens":["14b659778af98a05","1b136ffa98328d28","1d2df272e408e78d","23493d9cc82876f0","324dc4c3c69046a0","3453d3fe38606529","3865314d04ecdedc","3b0869e3fe6ed085","4b4946986e0d7338","50e0563244c65b81","51968430649678d8","54f4c61f2a003696","581f31da840a0b61","67339b4a2580c66f","68cc4932cf2b6365","7041a2eb11a5dfea","8d28b69685f24862","92e99e8680b760f2","9469d8f388578927","9608a5830bf77168","98570f949b3979e5","9d978619a3a91af7","a69ceb334ce1cc68","aad3abdeabdfd634","ba64ec89bf40d4ce","bf1d987b63b7d4d4","c9347bb01fa04cc4","d6314089fe532929","d949da19d4dbb0a3","f14c531d2a84f443","f1632fa0f92c24cd"],"maxWords":4};
// Dette visible connue (décision du directeur, 07/12/2026) : un titre de ligne du grand livre, écrit dans le journal des carrières
// existantes (fixtures de rejeu figées) ; il ne peut changer qu'avec une table de présentation. Une seule chaîne, jamais plus.
const DETTE_JOURNAL={'native/engine/club-budget.cjs':'db552b79d3017a1d'};
// DETTE_N3_DEBUT
// Vrais clubs, stades et personnes (empreintes de noms entiers, au moins deux mots) : aucun nouveau texte du jeu de base ne peut en
// porter. Les chaînes déjà présentes sont sous un plafond par fichier qui ne peut que baisser (tables réel → alternatif lues
// seulement par des tests, à traiter avec le pack privé).
const REELS=["0059bb7b796179b4","0090d373ff1575be","024d0cc1371b6049","030801599c605792","032a73ab12d653f4","036b5eec07648948","0376dd95e66fffad","044cbd0f349b69eb","04b988b507cced67","08464078518e8eff","08bfa81185fcf344","08c5b176ff409892","095bd62577111e3e","0a3ed1d416a4344d","0d648223e39a5980","0e0a5e24dcb80281","0fe8a30d1317c709","0fec3ba25c39108b","11d7f1ca89ed02c9","12f44dca093cdc14","1572137fab07cdd2","196f6ffec9c40ea1","199369153ef3e00f","1a06f2897109766f","1ba8809c7b1d669f","1c4282632a333e43","1ce5ddbb956322cc","1cf491fc1105a5de","1d8a15c117be5b4f","1e9ab3ef2576f29a","1f6efd41a72763d5","1f6fa831fbd9702b","20995bbc6bd40a75","20d6ff0db8832048","24d126ae6e705d40","2611dd0476702ed9","29af80b65734dbb7","2acce1ea4adc456a","2aeb76f23c03694e","2c46cb97d3500b61","2d1c819e16167b7d","333ab24430918084","3376b18ed6589ca7","354d17428935f5f8","35613c7d830fc8fb","36f729b1975f2f71","3aeb0dccaa16eaa7","3c1626ada396b656","3d1c0b003aaebf76","3e65d453d22b355d","400db92823c281b5","41699e0ed3e558a1","4189e18accbb2678","46ad24d19448a1d5","4864addd75f68ae1","4b1730505bcbc98e","4d16bd755e8e49dc","4da4630070b65b8f","4df84f5fce1fe4c4","4eca630a3e0cfbc9","52388eeb0e97f9aa","52711d2abc899f6f","541ea5abf5f9fe73","55cf1c8f54b0a845","5753454027e03345","5a556b2d488e94ca","5a5eaa7ccd3a050b","5a6889d1fc6c4b48","5bdf48c35d4e5339","5c45d0f0da3752c0","5f17758709a5c44b","601b1ba0369a4a4b","60565ec214900694","62b75aec05e44fcd","63de19935fdb30ee","67670013255edb2e","6776fb9ca0797d8d","683a784fe649c8ab","693f67ea38e747c3","69e7bd6e87aced4b","6a48f56affa7719b","70314ec819729f17","7032e59c0669fe72","737cd0bec7970164","761b5b9e3ee7b6cf","79275e875e5d297c","81694278d84b7d7d","81fd48713fa63762","836a5283b1b83c95","84895e18ea3a6b13","84efeced8222a5f7","86e7aa8e3e964e52","8813399219b3c07e","882ea9e21e8a9db3","89ef240b2939ab14","8b5dc830a109c23b","8be2d073e5217d3c","8ce232fdd03ebfd9","8d613eedbcdcb8b2","8e25d0fd0b1e2e77","8e7fdec144b030eb","8e8cddcfe9df94ea","93500ceb4f169d01","9603b81177e01897","98e319fb4e6c8804","9b03b9d0d8c9a8d1","9cf848be5ab9fdf6","9e4f6c7835365574","a5664401435d461a","a5daf9b539f30551","a77db6e608ff11bc","a789ec3bfb3c003a","a7c7b2be141b1c55","a921ac452373a31f","aa94c778f24f3af2","abe1f29697fa02ef","ac022545d820587a","ae1e657882439231","b143428b60926834","b1b9439051d2cb3c","b2098f1c770c0014","b34c3ebb7592baae","b46a38662851dfd9","b5ebf33413cab5a5","bd0aecc860e3170b","c134a85cd97a1e07","c146a9b857cd9ddd","c5b29c3414f672f5","c788c934d77ae87c","c7af1b286c6b2022","c90085a3e472d17b","c9bf36522ccc5e14","ca0445d9d2c55214","ca0552d33dabb502","cbd0b6e49fa86f01","cbdde37b9ec6f499","cc4b6ccf4ee96d6d","cd7ccc39b7fc6567","cd902d1d8fb90742","cf75f6d098536820","cfab9c5221d02ecc","d0017be8343d39db","d133ab2bd24a3524","d3151630d4df61a6","d486b5ef19090bc5","d7ee7607dcb66751","db42418d8e9bb7c0","dd6405494423b948","dfcf1a8dbd8d9a7a","e3ae692d82dd3b2a","e711a6a266b5411c","e7923b2e64863251","e973416832ebc160","eaf39fcb873fee97","eb8bc3f3c98ac2cf","ed11b5787926b910","eeb88de05d3f5b04","f0bc64ba0732e1b4","f20ea5a3bf7273d1","f283af634560f28b","f2e9836a954e1b04","f54a7a9fedb9d12b","f8cda55f28fa7f54","f8f010b7968235d7","f9cd26f60063a602","fbfd883de2b78727","fd41d80d6a6abbf8","fee0a8474bfe6237","ff41c9b32dc49530"];
const DETTE_N3={"dist/espoirs-accession-v74.js":2,"world-data/calendrier01/official-fixtures-partial.json":24,"world-data/calendrier02/official-next-rounds.json":35,"world-data/mapping01/real-to-alternative-2026-2027.json":26};
// DETTE_N3_FIN
const hash=text=>crypto.createHash('sha256').update(text).digest('hex').slice(0,16);
const fold=text=>text.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim();
const phrases=new Set(BANNED.phrases),tokens=new Set(BANNED.tokens);
// Identifiants, URL, noms de fichiers : jamais affichés (minuscules sans espace, avec un séparateur ou un chiffre).
const idLike=text=>/^https?:\/\//.test(text)||/^[A-Z0-9]+(?:_[A-Z0-9]+)+$/.test(text)||(/^[a-z0-9_.:\/\-#?=&%+@]*$/.test(text)&&/[-_.\/:0-9]/.test(text));
function offending(text){
 if(idLike(text))return null;
 const words=fold(text).split(' ').filter(Boolean);
 for(let n=1;n<=BANNED.maxWords;n++)for(let i=0;i+n<=words.length;i++)if(phrases.has(hash(words.slice(i,i+n).join(' '))))return words.slice(i,i+n).join(' ');
 for(const t of text.match(/[A-Za-zÀ-ÿ0-9]+/g)||[])if(tokens.has(hash(t)))return t;
 return null;
}
const reels=new Set(REELS);
function reelHit(text){const words=fold(text).split(' ').filter(Boolean);for(let n=2;n<=4;n++)for(let i=0;i+n<=words.length;i++)if(reels.has(hash(words.slice(i,i+n).join(' '))))return true;return false;}
// Chaînes d'un source JS/GDScript, hors commentaires.
function codeStrings(source,hashComment){
 const out=[];let i=0;const n=source.length;
 while(i<n){
  const c=source[i],d=source[i+1];
  if(!hashComment&&c==='/'&&d==='/'){while(i<n&&source[i]!=='\n')i++;continue;}
  if(!hashComment&&c==='/'&&d==='*'){const e=source.indexOf('*/',i+2);i=e<0?n:e+2;continue;}
  if(hashComment&&c==='#'){while(i<n&&source[i]!=='\n')i++;continue;}
  if(c==='"'||c==="'"||c==='`'){
   const triple=hashComment&&source.startsWith(c.repeat(3),i),close=triple?c.repeat(3):c;i+=close.length;let s='';
   while(i<n&&!source.startsWith(close,i)){
    if(source.charCodeAt(i)===92){s+=source[i+1]??'';i+=2;continue;}
    if(source[i]==='\n'&&!triple&&c!=='`')break;
    s+=source[i++];
   }
   i+=close.length;out.push(s);continue;
  }
  i++;
 }
 return out;
}
function jsonStrings(value,out=[]){
 if(typeof value==='string')out.push(value);
 else if(Array.isArray(value))for(const v of value)jsonStrings(v,out);
 else if(value&&typeof value==='object')for(const [k,v] of Object.entries(value)){out.push(k);jsonStrings(v,out);}
 return out;
}
// player-real-facts : provenance interne des faits réels volontaires (éditeurs des sources), jamais affichée.
const SKIP=/(^|\/)(\.godot|node_modules|assets|art|fixtures|imported|addons|player-real-facts)(\/|$)/;
function files(dir,exts,out=[]){
 for(const e of fs.readdirSync(path.join(root,dir),{withFileTypes:true})){
  const rel=dir+'/'+e.name;
  if(e.isDirectory()){if(!SKIP.test(rel+'/'))files(rel,exts,out);}
  else if(exts.test(e.name))out.push(rel);
 }
 return out;
}
const sources=[...files('native',/\.(cjs|js|gd|json|tscn|tres)$/),...files('dist',/\.js$/),...files('data',/\.json$/),...files('world-data',/\.json$/)];
const found=[],detteN3={};let scanned=0,toleres=0;
for(const rel of sources){
 const text=fs.readFileSync(path.join(root,rel),'utf8');let strings;
 if(rel.endsWith('.json'))strings=jsonStrings(JSON.parse(text));
 else if(rel.endsWith('.gd'))strings=codeStrings(text,true);
 else if(rel.endsWith('.tscn')||rel.endsWith('.tres'))strings=text.split('\n').flatMap(line=>codeStrings(line,false));
 else strings=codeStrings(text,false);
 scanned++;
 for(const s of strings){const bad=offending(s);if(bad&&DETTE_JOURNAL[rel]===hash(s))toleres++;
  else if(bad)found.push(rel+' : « '+s.slice(0,80)+' » → '+bad);
  else if(!idLike(s)&&reelHit(s))detteN3[rel]=(detteN3[rel]||0)+1;}
}
assert.ok(scanned>300,'fichiers lus : '+scanned);
assert.deepEqual(found,[],'Vrais noms de compétition dans le jeu de base ('+found.length+') :\n'+found.slice(0,40).join('\n'));
if(process.env.CD_DETTE_N3)console.log(JSON.stringify(detteN3));
const hausseN3=Object.entries(detteN3).filter(([rel,n])=>n>(DETTE_N3[rel]||0)).map(([rel,n])=>rel+' : '+n+' chaînes avec un vrai club, stade ou nom de personne (au plus '+(DETTE_N3[rel]||0)+')');
assert.deepEqual(hausseN3,[],'Nouveau vrai club, stade ou nom de personne dans le jeu de base : '+hausseN3.join(' | '));
assert.ok(toleres<=1,'dette du journal : '+toleres+' chaînes tolérées (une seule permise)');
// Sens du détecteur : un nom inventé n'est jamais refusé, une chaîne sans nom non plus.
for(const ok of ['Tournoi du Nord','Championnat des Hémisphères','Le Grand Bouclier','Élite française','quota de joueurs formés','top14','prem-urc-venues-2026-27.json'])assert.equal(offending(ok),null,ok);
for(const ok of ['Tournoi du Nord','Clermont-Ferrand Volcans XV','Toulouse Capitole XV','Parc de la Grande Houle'])assert.equal(reelHit(ok),false,ok);
console.log('jeu-base-sans-nom-reel PASS : '+scanned+' fichiers, aucune chaîne portant un nom réel');
