'use strict';
// Garde-fou (décision de Léo, 06/12/2026) : le jeu de base ne porte aucun vrai nom de compétition ; les vrais noms
// n'existent que dans un pack privé. Le test lit toutes les chaînes de texte du jeu (moteur, données, interface Godot,
// scripts du navigateur) — pas les commentaires, ni les identifiants, URL et noms de fichiers — et échoue si l'une
// contient un nom de la liste noire. La liste noire est faite d'empreintes (sha256 tronqué de mots normalisés) pour que
// le dépôt public ne contienne pas ces noms ; l'inventaire en clair reste hors dépôt.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'..');
const BANNED={"phrases":["03ec21589bbf0764","06f401b037dc4c4b","0bb99cfc76197844","0ff0ac8ac60a6c61","1075dac23d58be7c","196c7f9cee58fc02","205e74d12253ee91","214e9332b292eca2","217c8a8e0b04b634","2412ca254c2b91a0","2bbd3d861c78418b","31306c2fa4b50a6d","3341f623bd4d47b1","3c65521d8b957a63","418a9b5549403ba1","48087bae2b121016","485a3213a1d655cc","4919c5a3b937c9a8","533055b90f99defa","53a5f7fdeff847ae","5cf2c8b2190042ee","5dbd2481abf5158d","5de60f6dee881a49","600696fd021b7065","60a52fd878304e1f","615e65f070feb971","630bedff0014fa6b","643349a54bdde044","6ad33491f1cff45b","7c9a5d367224c6fd","87cf4f18c09bcf17","8ac4ec62dca2ea35","8d540bb54c927c35","8dbb1fe7268af062","8f58aec30b98e26a","9211368202f94969","948509de6b011c7a","97af4d4069e1e3fa","9af5e83cd4e2d98f","a0426cb8a44a87e7","a0690cb88006103f","aa87988361c47b6c","af6dfdfd07224e54","b209bd41e487144e","b388fd4a16af4a85","b64d452aed2ab0a4","bbedca1c515b22e3","bd219f9d58b84c49","bf0bddc8bea5c541","c083018a284922a1","c9c13ab25cacf1a4","cbea471f407c47be","ccaac7b5af17c87e","d30c129a9fd5d36f","d64a24b5f80df28f","d68b39a96d6a18f0","d6f3541fc80d70ac","dc490ed9aaaa53ff","dcc07a6e8806603c","f49a6738db295335","f8d1732f19bd44cc"],"tokens":["1d2df272e408e78d","23493d9cc82876f0","324dc4c3c69046a0","3453d3fe38606529","3865314d04ecdedc","3b0869e3fe6ed085","4b4946986e0d7338","50e0563244c65b81","67339b4a2580c66f","68cc4932cf2b6365","7041a2eb11a5dfea","8d28b69685f24862","92e99e8680b760f2","9469d8f388578927","9608a5830bf77168","98570f949b3979e5","9d978619a3a91af7","aad3abdeabdfd634","d6314089fe532929","f1632fa0f92c24cd"],"maxWords":4};
// DETTE_N2_DEBUT
// Sigles de fédérations et d'organismes encore affichés dans le jeu de base (lot N2 : fédérations inventées). Le nombre de
// chaînes par fichier ne doit jamais augmenter ; chaque fichier nettoyé sort de la liste.
const FEDERATIONS=["1b136ffa98328d28","54f4c61f2a003696","e5d57bf225dbec01","f14c531d2a84f443"];
const DETTE_N2={"native/engine/calendrier-mutations.json":2,"native/engine/club-budget.cjs":1,"native/engine/club-mail.json":1,"native/engine/doublons.cjs":1,"native/engine/nationale-qualification.cjs":1,"native/engine/nationale.cjs":1,"native/engine/vente-joueurs.json":2,"native/engine/worker.cjs":1,"native/engine/world-standings-zones.json":2,"native/godot/ui/banque_images.gd":1,"native/godot/ui/immersive08/competition_socle.gd":3,"native/godot/ui/immersive08/player_canvas.gd":1,"native/godot/ui/immersive08/tactics_onglets.gd":2,"native/godot/ui/squad_views_composition.gd":1,"dist/espoirs-league-v73.js":1,"dist/france-save-validation.js":2,"dist/game.js":13,"dist/lnr-career.js":21,"dist/lnr05-evidence-center.js":11,"dist/main-menu-v3.js":2,"dist/premium-editorial.js":1,"dist/saves.js":2,"data/world/policy.json":1,"world-data/calendrier02/official-next-rounds.json":1};
// DETTE_N2_FIN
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
const found=[],dette={};let scanned=0;
for(const rel of sources){
 const text=fs.readFileSync(path.join(root,rel),'utf8');let strings;
 if(rel.endsWith('.json'))strings=jsonStrings(JSON.parse(text));
 else if(rel.endsWith('.gd'))strings=codeStrings(text,true);
 else if(rel.endsWith('.tscn')||rel.endsWith('.tres'))strings=text.split('\n').flatMap(line=>codeStrings(line,false));
 else strings=codeStrings(text,false);
 scanned++;
 for(const s of strings){const bad=offending(s);if(bad)found.push(rel+' : « '+s.slice(0,80)+' » → '+bad);
  else if(!idLike(s)&&fold(s).split(' ').some(w=>FEDERATIONS.includes(hash(w))))dette[rel]=(dette[rel]||0)+1;}
}
assert.ok(scanned>300,'fichiers lus : '+scanned);
assert.deepEqual(found,[],'Vrais noms de compétition dans le jeu de base ('+found.length+') :\n'+found.slice(0,40).join('\n'));
if(process.env.CD_DETTE_N2)console.log(JSON.stringify(dette));
const hausse=Object.entries(dette).filter(([rel,n])=>n>(DETTE_N2[rel]||0)).map(([rel,n])=>rel+' : '+n+' chaînes avec un sigle de fédération (au plus '+(DETTE_N2[rel]||0)+')');
assert.deepEqual(hausse,[],'Nouveau sigle de fédération réel dans le jeu de base : '+hausse.join(' | '));
// Sens du détecteur : un nom inventé n'est jamais refusé, une chaîne sans nom non plus.
for(const ok of ['Tournoi du Nord','Championnat des Hémisphères','Le Grand Bouclier','Élite française','quota de joueurs formés','top14','prem-urc-venues-2026-27.json'])assert.equal(offending(ok),null,ok);
console.log('jeu-base-sans-nom-reel PASS : '+scanned+' fichiers, aucune chaîne portant un nom réel');
