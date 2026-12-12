'use strict';
// Carrière Monde de N saisons (cadence hebdomadaire, mode rapide) : par saison, temps de jeu et de bascule, mémoire,
// taille de l'état S (et de ses plus grosses sections), taille de l'export, cohérence (effectifs, soldes, doublons,
// valeurs non finies, calendrier) et erreurs. Sortie JSON comparable entre deux versions du moteur.
// Usage : node scripts/mesure-carriere-longue.cjs --graine 7 --saisons 12 [--club 29] [--sortie m.json] [--export] [--tous]
//   --export : mesure aussi l'export complet (temps, octets) à chaque fin de saison ; --tous : une ligne par section.
//   node --expose-gc ... : mémoire mesurée après ramasse-miettes.
const fs = require('node:fs');
const { createHash } = require('node:crypto');
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 10)), CLUB = Number(opt('--club', 29)), SORTIE = opt('--sortie', null);
const EXPORT = args.includes('--export'), TOUS = args.includes('--tous'), PHASES = args.includes('--phases'), DEPUIS = Number(opt('--depuis', 1));
const mo = n => Math.round(n / 1048576 * 10) / 10;
const h = t => createHash('sha256').update(t).digest('hex').slice(0, 16);

const { jeu, model: depart, garder } = ouvrirSaison({ graine: GRAINE, saison: DEPUIS, carriere: { club: CLUB }, options: { ...(PHASES ? { timing: true } : {}), ...(args.includes('--minimal') ? { projectionMinimale: true } : {}) } });
// Phases de la clôture de semaine (timing du pont) et temps par commande, cumulés par saison.
let phases = {}, chrono = {};
const handle = jeu.bridge.handle;
jeu.bridge.handle = req => { const d = process.hrtime.bigint(); try { const r = handle(req); for (const [k, v] of Object.entries(r?.timing || {})) phases[k] = (phases[k] || 0) + v; return r; } finally { const c = (chrono[req.command] ||= { n: 0, ms: 0 }); c.n++; c.ms += Number(process.hrtime.bigint() - d) / 1e6; } };
const releve = () => { const r = { phases: Object.fromEntries(Object.entries(phases).sort((a, b) => b[1] - a[1]).slice(0, 10).map(([k, v]) => [k, Math.round(v)])), commandes: Object.fromEntries(Object.entries(chrono).sort((a, b) => b[1].ms - a[1].ms).slice(0, 6).map(([k, v]) => [k, { n: v.n, ms: Math.round(v.ms) }])) }; phases = {}; chrono = {}; return r; };
const run = src => jeu.bridge.vm.run(src);
let model = depart;
const erreurs = [];

// Cohérence de l'état : tout est calculé dans la machine du jeu (S), rien n'est modifié.
const COHERENCE = `(()=>{
  const clubs=(Array.isArray(S.clubs)?S.clubs:Object.values(S.clubs||{})).filter(Boolean);
  const vus=new Map(),doublons=[];let sansJoueur=0,min=1e9,max=0,cashBad=0,total=0,noeuds=0,nonFinis=[];
  for(const c of clubs){const n=(c.players||[]).length;total+=n;if(n<1)sansJoueur++;min=Math.min(min,n);max=Math.max(max,n);
    if(!Number.isFinite(c.cash))cashBad++;
    for(const p of c.players||[]){if(vus.has(p.id)){if(doublons.length<5)doublons.push([p.id,vus.get(p.id),c.id]);}else vus.set(p.id,c.id);}}
  const pile=[[S,'S',0]];const seen=new Set();
  while(pile.length){const [v,chemin,d]=pile.pop();noeuds++;
    if(typeof v==='number'){if(!Number.isFinite(v)&&nonFinis.length<8)nonFinis.push(chemin);continue;}
    if(!v||typeof v!=='object'||seen.has(v)||d>40)continue;seen.add(v);
    if(Array.isArray(v)){for(let i=0;i<v.length;i++)pile.push([v[i],chemin+'['+i+']',d+1]);}
    else for(const k of Object.keys(v))pile.push([v[k],chemin+'.'+k,d+1]);}
  return JSON.stringify({clubs:clubs.length,joueursPros:total,min,max,sansJoueur,cashBad,doublons,noeuds,nonFinis,saison:S.season,phase:S.phase});
})()`;

function mesurer(label) {
  if (global.gc) global.gc();
  const mem = process.memoryUsage();
  const t = Date.now();
  const texte = run('JSON.stringify(S)');
  const msStringify = Date.now() - t;
  const sections = JSON.parse(run(`JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k]??null).length])))`));
  const top = Object.entries(sections).sort((a, b) => b[1] - a[1]);
  const coh = JSON.parse(run(COHERENCE));
  const r = { label, heapMo: mo(mem.heapUsed), rssMo: mo(mem.rss), etatMo: mo(Buffer.byteLength(texte)), msStringify, coherence: coh, top: top.slice(0, TOUS ? top.length : 8).map(([k, v]) => [k, Math.round(v / 1024)]) };
  if (EXPORT) {
    const te = Date.now();
    try {
      const e = jeu.brut('export', { proof: true });
      r.export = e.ok ? { ms: Date.now() - te, octets: Buffer.byteLength(e.model.meta.exportText) } : { erreur: e.error };
    } catch (err) { r.export = { erreur: String(err.message || err) }; }
  }
  return r;
}

const rapport = { graine: GRAINE, club: CLUB, saisons: [] };
const t0 = Date.now();
rapport.saisons.push({ saison: DEPUIS, debut: mesurer('début') });
for (let saison = DEPUIS; saison <= SAISONS; saison++) {
  const ts = Date.now(), cpu0 = process.cpuUsage();
  let cpuJeuMs, msJeu, msBascule, fin, apres, err = null;
  try {
    model = jouerSaison(jeu, model);
    msJeu = Date.now() - ts;
    const cpu1 = process.cpuUsage(cpu0); cpuJeuMs = Math.round((cpu1.user + cpu1.system) / 1000);
    fin = mesurer('fin');
    const tb = Date.now();
    model = saisonSuivante(jeu);
    msBascule = Date.now() - tb;
    garder(saison + 1);
    apres = mesurer('après bascule');
  } catch (e) { err = String(e.stack || e).split('\n').slice(0, 6).join(' | '); erreurs.push({ saison, err }); }
  const ligne = { saison, msJeu, cpuJeuMs, msBascule, ...releve(), fin, apres, erreur: err };
  rapport.saisons.push(ligne);
  if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport, null, 1));
  console.log(`saison ${saison} : jeu ${Math.round((msJeu || 0) / 1000)} s (cpu ${Math.round((cpuJeuMs || 0) / 1000)} s), bascule ${Math.round((msBascule || 0) / 1000)} s, état ${apres?.etatMo ?? '?'} Mo, tas ${apres?.heapMo ?? '?'} Mo, clubs ${apres?.coherence?.clubs} pros ${apres?.coherence?.joueursPros} (${apres?.coherence?.min}-${apres?.coherence?.max}) ${err ? 'ERREUR ' + err : ''}`);
  if (err) break;
}
rapport.msTotal = Date.now() - t0;
rapport.erreurs = erreurs;
if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport, null, 1));
jeu.fermer();
