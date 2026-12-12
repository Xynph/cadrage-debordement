'use strict';
// Nombre de nœuds de la sauvegarde (même décompte que safeTree, dist/saves.js) semaine après semaine pendant une saison
// Monde jouée depuis un point de reprise : repère le moment où la limite maxSaveNodes de l'édition est atteinte.
// Usage : node scripts/noeuds-en-saison.cjs --graine 7 --saison 5 [--pas 2] [--minimal] [--phases]
const { ouvrirSaison } = require('../tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), SAISON = Number(opt('--saison', 5)), PAS = Number(opt('--pas', 2));
const { jeu, model: depart } = ouvrirSaison({ graine: GRAINE, saison: SAISON, carriere: { club: 29 }, options: { ...(args.includes('--phases') ? { timing: true } : {}), ...(args.includes('--minimal') ? { projectionMinimale: true } : {}) } });
const run = src => jeu.bridge.vm.run(src);
const COMPTE = `(()=>{const K=S.playerKnowledge,E=S.potentialEvolution;let c=0,k=0,e=0;const par={};
 const visit=(v,inK,inE,sec)=>{if(inE)e++;else if(inK)k++;else{c++;par[sec]=(par[sec]||0)+1;}
  if(Array.isArray(v)){for(const x of v)visit(x,inK,inE,sec);}else if(v&&typeof v==='object'){for(const x of Object.values(v))visit(x,inK,inE,sec);}};
 c++;for(const [key,x] of Object.entries(S))visit(x,x===K&&K!==undefined,x===E&&E!==undefined,key);
 return JSON.stringify({c,k,e,round:S.round,phase:S.phase,top:Object.entries(par).sort((a,b)=>b[1]-a[1]).slice(0,8)});})()`;
let model = depart;
const ligne = () => { const r = JSON.parse(run(COMPTE)); console.log(`semaine ${r.round} (${r.phase}) : général ${r.c} / plafond de l\'édition (4 200 000), connaissance ${r.k}, évolution ${r.e} | ` + r.top.map(([a, b]) => a + ':' + Math.round(b / 1000) + 'k').join(' ')); return r; };
ligne();
try {
  for (let g = 0; g < 200 && run('S.phase') !== 'ended'; g++) {
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') break;
    model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
    if (g % PAS === 0) ligne();
  }
  ligne();
} catch (e) { console.log('ERREUR', String(e.message || e).slice(0, 300)); try { ligne(); } catch (x) { console.log('compte impossible'); } }
jeu.fermer();
