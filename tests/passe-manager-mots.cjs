'use strict';
// Ce que l'écran « Ta fiche » annonce (passe_manager_mots.gd) et ce que le moteur fait (passe-manager.json, identite-manager.cjs) :
// mêmes choix, mêmes seuils ; rien n'est promis pour plus tard ; textes sans accord caché.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const mots=lire('native/godot/ui/immersive08/passe_manager_mots.gd'),ecran=lire('native/godot/ui/immersive08/creation_passe.gd');
const I=require('../native/engine/identite-manager.cjs'),R=require('../native/engine/passe-manager.json'),T=require('../native/engine/club-mail.json').types;
const bloc=nom=>{const a=mots.indexOf('const '+nom+' := {');assert.ok(a>=0,nom);return mots.slice(a,mots.indexOf('\n}',a));};
const cles=nom=>[...bloc(nom).matchAll(/^\t"([a-z]+)": \[/gm)].map(x=>x[1]).sort();
assert.deepEqual(cles('PASSES'),[...I.PASSES].sort());assert.deepEqual(cles('RUGBY'),[...I.RUGBY].sort());assert.deepEqual(cles('CARACTERES'),[...I.CARACTERES].sort());
// Seuils dits à l'écran.
assert.ok(bloc('PASSES').includes('joueurs de '+R.formateur.jeune+' ans et moins')&&bloc('PASSES').includes('À '+R.formateur.cadre+' ans et plus'));
assert.equal(R.international.defaites,2);assert.ok(bloc('PASSES').includes('Dès deux défaites de suite'));assert.equal(R.analyste.erreur,.5);assert.ok(bloc('PASSES').includes('deux fois moins'));
assert.deepEqual([R.rugby.familles.conquete,R.rugby.familles.large,R.rugby.familles.occupation],[[1,2,3,4],[7,8,9],[5,6,9]]);
assert.deepEqual(R.tons.calme,{ton:'protective',contraire:'furious'});assert.deepEqual(R.tons.passionne,{ton:'furious',contraire:'calm'});assert.deepEqual(R.tons.methodique,{ton:'demanding',contraire:'warm'});
// Diplômes (diplomes-manager.json) : mêmes noms partout, tournures en nombre.
const P=require('../native/engine/diplomes-manager.json'),fenetre=lire('native/godot/ui/immersive08/diplome_manager.gd');
assert.deepEqual(P.niveaux,[...I.DIPLOMES]);assert.deepEqual(cles('DIPLOMES'),[...I.DIPLOMES].sort());for(const [k,nom] of Object.entries(P.noms))assert.ok(fenetre.includes('["'+k+'", "'+nom+'"]'),nom);
for(const [k,n] of [['diplome_accord',4],['diplome_refus',4],['diplome_seance',8],['diplome_obtenu',4],['diplome_ajourne',4]])assert.ok(T[k].formulations.length>=n,k);
// L'écran ne promet que ce qui existe.
assert.doesNotMatch(mots+ecran,/"[^"\n]*(Plus tard|Et ensuite)[^"\n]*"/i);
// Lettres et questions : assez de tournures, aucun accord qui ne vaudrait que pour un homme.
for(const p of I.PASSES)assert.ok(T.passe_lettre.formulations.filter(x=>x.passe===p).length>=4,p);
for(const c of ['pro','formateur'])assert.ok(T.passe_retrouvailles.formulations.filter(x=>x.cas===c).length>=4,c);
assert.ok(T.coeur_veille.formulations.length>=4);
const textes=[...['passe_lettre','passe_retrouvailles','coeur_veille','diplome_accord','diplome_refus','diplome_seance','diplome_obtenu','diplome_ajourne'].flatMap(k=>T[k].formulations.map(x=>x.sujet+' '+x.corps)),...['etiquette','rugby','coeur'].flatMap(k=>{const q=R.questions[k];assert.ok(q.length>=4,k);return q.flatMap(x=>{assert.equal(x.reponses.length,5);return [x.question,...x.reponses];});})];
for(const t of textes)assert.doesNotMatch(t,/\b(le manager|un manager|tu es (prêt|venu|arrivé|parti|content|sûr)|vous êtes (venu|arrivé|prêt)|je suis (prêt|sûr|venu|payé|arrivé)|bienvenu\b)/i,t);
assert.equal(new Set(textes).size,textes.length,'aucun texte en double');
console.log('ok passe-manager-mots : '+textes.length+' textes');
