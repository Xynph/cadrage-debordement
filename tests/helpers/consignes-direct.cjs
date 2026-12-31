'use strict';
// Même match joué avec et sans une consigne posée à la 50e : mesure partagée par match-consignes-direct.cjs (toutes les
// consignes, 192 matchs) et match-consigne-montre.cjs (« jouer la montre », 960 matchs).
const { context } = require('../monde-harness.cjs');
const USER = 102, MOMENTS = 24, MINUTE = 50;

const JOUER = `(pair,seed,cfg)=>{
  for(const id of pair)S.clubs[id]=JSON.parse(__clubs[id]);
  S.club=${USER};S.lineup=[...__base.lineup];S.reserves=[...__base.bench];S.tactic='equilibre';S.defence='equilibre';
  // Consignes gardées d'une rencontre à l'autre (consignes-capitaine.cjs) : chaque essai repart sans celles du précédent.
  if(S.consignesCapitaine)S.consignesCapitaine.clubs={};
  __setSeed(seed);
  const l=createRugbyMatch(pair,null,false,null);initPilotage(l);S.live=l;
  const releve=()=>{const u=l.userSide,o=1-u,s=l.stats[u];
    return {coups:l.tacticalStats[u].kicks,touches:s.lineouts,touchesG:s.lineoutsWon-(s.lineoutsObtenues||0),penalites:s.penalties,actions:l.chrono.actions,
      points:l.score[u],encaisses:l.score[o],tirs:s.goalAttempts||0,porte:l.events.filter(e=>e.scene?.porte&&e.scene?.team===u).length,
      penMelee:l.events.filter(e=>e.type==='penalty'&&e.scene?.cause==='scrum').length}};
  let avant=null,debut=null,ok=true;
  for(let k=0;!l.finished;k++){
    if(k>6000)throw Error('boucle');
    if(avant===null&&l.minute>=${MINUTE}){avant=releve();debut=l.events.length;
      if(cfg){l.paused=true;
        if(cfg.axe==='plan'){setLiveTactic(cfg.v);ok=l.tactics[l.userSide]===cfg.v}
        else ok=setConsigne(l,cfg.axe,cfg.v)&&l.pilotage.consignes[cfg.axe]===cfg.v;
        l.paused=false}}
    l.paused=false;advanceRugby(l);
  }
  S.live=null;
  const apres=releve(),d={};for(const k of Object.keys(apres))d[k]=apres[k]-avant[k];
  return JSON.stringify({ok,d,avant:l.events.slice(0,debut).map(e=>e.text).join('|'),suite:JSON.stringify([l.score,l.events.slice(debut).map(e=>e.text)])})}`;

/** `consignes` : axe → valeurs ; `graines` : matchs par affiche (les 8 premières graines sont toujours les mêmes). */
function mesurer(consignes, graines) {
  const h = context(827381, { club: USER, console: false });
  h.ctx.__setSeed = s => h.setSeed(s);
  const variantes = [null, ...Object.entries(consignes).flatMap(([axe, vs]) => vs.map(v => ({ axe, v }))), { axe: 'plan', v: 'occupation' }];
  const R = Object.fromEntries(variantes.map(c => [c ? c.axe + '=' + c.v : 'base', []]));
  try {
    for (let m = 0; m < MOMENTS; m++) {
      h.toMatch();
      const pair = JSON.parse(h.run('JSON.stringify(nextMatch())'));
      h.ctx.__clubs = Object.fromEntries(pair.map(id => [id, h.run('JSON.stringify(S.clubs[' + id + '])')]));
      h.ctx.__base = JSON.parse(h.run(`JSON.stringify(buildSheet(S.clubs[${USER}],S.lineup,S.reserves))`));
      h.ctx.__pair = pair;
      for (let s = 0; s < graines; s++) {
        const seed = ((s < 8 ? m * 10 + s : 1000 + m * 100 + s) * 7919 + 13) >>> 0;
        for (const c of variantes) { h.ctx.__cfg = c; R[c ? c.axe + '=' + c.v : 'base'].push(JSON.parse(h.run(`(${JOUER})(__pair,${seed},__cfg)`))); }
      }
      if (m < MOMENTS - 1) h.week(1);
    }
  } finally { h.close(); }
  return R;
}

module.exports = { mesurer, USER, MOMENTS, MINUTE };
