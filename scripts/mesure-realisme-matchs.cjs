#!/usr/bin/env node
'use strict';
// Faits de jeu d'une saison Monde complète au moteur complet, par championnat (P1-6 à P1-9 de docs/passation/a-faire.md) :
// mêlées, renvois aux 22 m et sur la ligne, coups francs, cartons, remontées tardives, matchs serrés, scores, favori,
// notes par maillot. Crochets en lecture seule, aucun tirage. Une carrière en mémoire (~1,2 Go), environ 7 min par graine.
// Usage : node --max-old-space-size=1400 scripts/mesure-realisme-matchs.cjs --graine 4242 --json sortie.json [--regler "code"]
//   --rejeux 40 : chaque match de championnat mené de 11 à 14 points à la 75e est aussi rejoué 40 fois jusqu'au bout, mêmes tirages,
//   avec chaque réglage de --variantes '{"avant":null,"neuf":{}}' (null : défense d'avant ; objet : retouches de
//   DEFENSE_REGROUPEE.deuxScores.avance). La saison elle-même n'en est pas changée ; l'estimation est bien plus fine que le comptage.
//         node scripts/mesure-realisme-matchs.cjs --lire a.json b.json …   (tableau cumulé, sans rejouer)
const fs = require('node:fs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i < 0 ? d : args[i + 1]; };
const COMPS = { elite: 'Top 14', prem: 'Premiership', urc: 'URC', accession: 'Pro D2', srp: 'Super Rugby', 'jlo-d1': 'Japon' };

const REJEUX = Number(opt('--rejeux', 0)), VARIANTES = JSON.parse(opt('--variantes', '{"avant":null,"neuf":{}}'));
const CROCHETS = `globalThis.__faits=[];globalThis.__rejeux=[];globalThis.__notes=Array.from({length:15},()=>[0,0]);globalThis.__hdm=new Array(15).fill(0);(()=>{
 const avance=advanceRugby,N=${REJEUX},V=${JSON.stringify(VARIANTES)},SIX=${JSON.stringify(Object.keys(COMPS))};
 const tirages=s=>()=>{s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
 // Un match use la condition des vrais joueurs : elle est remise après chaque rejeu.
 const forme=l=>{const f=l.pair.flatMap(id=>S.clubs[id].players).map(p=>[p,p.condition]);return()=>{for(const [p,c] of f)if(p.condition!==c)p.condition=c}};
 const rejouer=l=>{const d=l.score[0]-l.score[1],mene=d>0?1:0,comp=l.worldContext?.competitionId;
  if(!N||Math.abs(d)<11||Math.abs(d)>14||l.worldContext?.phase!=='league'||!SIX.includes(comp))return;
  const m=l.__m;delete l.__m;const txt=JSON.stringify(l);l.__m=m;const reel=Math.random,A=DEFENSE_REGROUPEE.deuxScores.avance,x={comp,ecart:Math.abs(d),n:N,v:{}},remettre=forme(l);
  try{for(const [nom,r] of Object.entries(V)){DEFENSE_REGROUPEE.deuxScores.avance={...A,...(r||{})};const o=x.v[nom]=[0,0,0];
   for(let j=0;j<N;j++){Math.random=tirages(7919*__rejeux.length+31*j+5);const c=JSON.parse(txt);if(r)c.avanceVersion=1;else delete c.avanceVersion;
    for(let k=0;!c.finished;k++){if(k>5000)throw Error('boucle de fin');c.paused=false;avance(c)}
    remettre();const f=c.score[1-mene]-c.score[mene];if(Math.abs(f)<=7)o[0]++;if(f<=0)o[1]++;o[2]+=c.score[0]+c.score[1]}}}
  finally{remettre();Math.random=reel;DEFENSE_REGROUPEE.deuxScores.avance=A}
  __rejeux.push(x)};
 advanceRugby=function(l){
  if(!l.__m){l.__m={niv:teamLevel(activePlayers(l,0))-teamLevel(activePlayers(l,1))}}
  const r=avance.apply(this,arguments);
  if(!l.__m.s75&&!l.finished&&(l.flow?l.flow.period===2:true)&&matchMinute(l)>=75){l.__m.s75=l.score.slice();rejouer(l)}
  return r};
 const fin=finishRugbyMatch;finishRugbyMatch=function(l){const r=fin.apply(this,arguments);
  if(l.finished&&!l.__lu&&l.__m){l.__lu=true;const c=l.worldContext||{},R={};
   for(const x of l.restartLog||[]){const k=x.kind+'|'+x.cause;R[k]=(R[k]||0)+1}
   const n=f=>l.stats.reduce((a,s)=>a+(f(s)||0),0),t=re=>l.events.filter(e=>re.test(e.text)).length;
   __faits.push({comp:c.competitionId||'?',phase:c.phase||'?',score:l.score.slice(),tries:l.tries.slice(),s75:l.__m.s75||null,niv:l.__m.niv,relances:R,
    melees:n(s=>s.scrums),touches:n(s=>s.lineouts),pen:n(s=>s.penalties),jaunes:n(s=>s.yellows),rouges:l.sheets.reduce((a,s)=>a+(s.sentOff||[]).length,0),
    buts:n(s=>s.goals),tirs:n(s=>s.goalAttempts),cf:t(/^Coup franc pour/),pied:n(s=>0)+(l.tacticalStats||[]).reduce((a,s)=>a+(s.kicks||0),0),
    pertes:l.events.filter(e=>e.type==='turnover').length,mt:l.flow?.firstEnd??null,actions:l.chrono?.actions??null})}
  return r};
 if(typeof CDMatchNotesMoteur==='object'){const o=CDMatchNotesMoteur.noter;CDMatchNotesMoteur.noter=function(j,c){const r=o.apply(this,arguments);
  if(c&&c.fini&&!c.journalReduit&&c.postes)for(const [id,n] of Object.entries(r.joueurs)){const k=c.postes[id]??-1;if(k<0||k>14)continue;if(r.hommeDuMatch===id)__hdm[k]++;if(n.minutes>=40){__notes[k][0]++;__notes[k][1]+=n.note}}
  return r}}
})();0`;

function jouer() {
  const { context } = require('../tests/monde-harness.cjs');
  const h = context(Number(opt('--graine', 4242)), { console: false, selections: true });
  try {
    if (opt('--regler')) h.run(opt('--regler') + ';0');
    h.start(Number(opt('--club', 102)));
    h.run(CROCHETS);
    const t0 = Date.now();
    for (let w = 0; w < 80 && h.run("S.phase!=='ended'"); w++) { h.week(1, { validate: false }); if (w % 10 === 0) process.stderr.write(`semaine ${w + 1}, ${Math.round((Date.now() - t0) / 1000)} s\n`); }
    return { graine: Number(opt('--graine', 4242)), faits: JSON.parse(h.run('JSON.stringify(__faits)')), notes: JSON.parse(h.run('JSON.stringify(__notes)')), hdm: JSON.parse(h.run('JSON.stringify(__hdm)')), rejeux: JSON.parse(h.run('JSON.stringify(__rejeux)')) };
  } finally { h.close(); }
}

function tableau(series) {
  const faits = series.flatMap(s => s.faits), lignes = [];
  const relance = (m, k, c) => Object.entries(m.relances).reduce((a, [x, n]) => a + (x.startsWith(k + '|') && (!c || x === k + '|' + c) ? n : 0), 0);
  for (const [id, nom] of [...Object.entries(COMPS), [null, 'Tous (six)']]) {
    const ms = faits.filter(m => (id ? m.comp === id : COMPS[m.comp]) && m.phase === 'league'), N = ms.length; if (!N) continue;
    const moy = f => ms.reduce((a, m) => a + f(m), 0) / N, et = f => { const v = ms.map(f), x = moy(f); return Math.sqrt(v.reduce((a, y) => a + (y - x) ** 2, 0) / N / N); };
    const f1 = x => (Math.round(x * 100) / 100).toFixed(2), pc = x => (100 * x).toFixed(1);
    const menes = ms.filter(m => m.s75 && Math.abs(m.s75[0] - m.s75[1]) >= 11 && Math.abs(m.s75[0] - m.s75[1]) <= 14);
    const fav = ms.filter(m => Math.abs(m.niv) >= 1);
    lignes.push({ '': nom, matchs: N, melees: f1(moy(m => relance(m, 'scrum'))), 'stat mêlées': f1(moy(m => m.melees)), touches: f1(moy(m => m.touches)), 'renv. 22': f1(moy(m => relance(m, 'drop22'))), 'renv. ligne': f1(moy(m => relance(m, 'goalLine'))),
      CF: f1(moy(m => m.cf)), pén: f1(moy(m => m.pen)), jaunes: f1(moy(m => m.jaunes)) + ' ±' + f1(et(m => m.jaunes)), rouges: f1(moy(m => m.rouges)), pied: f1(moy(m => m.pied)), pertes: f1(moy(m => m.pertes)),
      points: f1(moy(m => m.score[0] + m.score[1])), essais: f1(moy(m => m.tries[0] + m.tries[1])), 'écart': f1(moy(m => Math.abs(m.score[0] - m.score[1]))),
      '≤7 %': pc(moy(m => Math.abs(m.score[0] - m.score[1]) <= 7 ? 1 : 0)), 'remontées %': menes.length ? pc(menes.filter(m => Math.abs(m.score[0] - m.score[1]) <= 7).length / menes.length) + ` (${menes.length})` : '-',
      'favori %': pc(fav.filter(m => (m.score[0] - m.score[1]) * m.niv > 0).length / Math.max(1, fav.length)), 'domicile %': pc(moy(m => m.score[0] > m.score[1] ? 1 : 0)) });
  }
  const cols = Object.keys(lignes[0]);
  console.log([cols, cols.map(() => '---'), ...lignes.map(l => cols.map(c => l[c]))].map(l => '| ' + l.join(' | ') + ' |').join('\n'));
  const tousRejeux = series.flatMap(s => s.rejeux || []);
  for (const nom of new Set(tousRejeux.flatMap(x => Object.keys(x.v)))) {
    const rj = tousRejeux.filter(x => x.v[nom]);
    const t = l => { const p = l.map(x => x.v[nom][0] / x.n), m = p.reduce((a, b) => a + b, 0) / p.length, e = Math.sqrt(p.reduce((a, y) => a + (y - m) ** 2, 0) / p.length / p.length); return `${(100 * m).toFixed(1)} ±${(196 * e).toFixed(1)}`; };
    console.log(`Rejeux « ${nom} » : ${t(rj)} % de remontées (${rj.length} situations), rattrapée ${(100 * rj.reduce((a, x) => a + x.v[nom][1] / x.n, 0) / rj.length).toFixed(1)} %, points ${(rj.reduce((a, x) => a + x.v[nom][2] / x.n, 0) / rj.length).toFixed(1)} ; ` + Object.entries(COMPS).filter(([c]) => rj.some(x => x.comp === c)).map(([c, n]) => n + ' ' + t(rj.filter(x => x.comp === c))).join(', ') + ' ; écart 11 à 14 : ' + [11, 12, 13, 14].filter(e => rj.some(x => x.ecart === e)).map(e => t(rj.filter(x => x.ecart === e))).join(' / '));
  }
  const causes = {}, six = faits.filter(m => COMPS[m.comp] && m.phase === 'league'); for (const m of six) for (const [k, n] of Object.entries(m.relances)) causes[k] = (causes[k] || 0) + n / six.length;
  console.log('\nReprises par match : ' + Object.entries(causes).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n.toFixed(2)}`).join(', '));
  const notes = Array.from({ length: 15 }, (_, k) => series.reduce((a, s) => [a[0] + s.notes[k][0], a[1] + s.notes[k][1]], [0, 0])), h = series.reduce((a, s) => a.map((x, k) => x + s.hdm[k]), new Array(15).fill(0)), H = h.reduce((a, b) => a + b, 0) || 1;
  console.log('Notes par maillot : ' + notes.map(([n, s], k) => `${k + 1}:${n ? (s / n).toFixed(2) : '-'}`).join(' ') + '\nHomme du match (%) : ' + h.map((n, k) => `${k + 1}:${(100 * n / H).toFixed(1)}`).join(' '));
}

const i = args.indexOf('--lire');
if (i >= 0) tableau(args.slice(i + 1).map(f => JSON.parse(fs.readFileSync(f, 'utf8'))));
else { const s = jouer(); if (opt('--json')) fs.writeFileSync(opt('--json'), JSON.stringify(s)); tableau([s]); }
