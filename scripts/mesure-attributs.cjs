'use strict';
// Poids des attributs (docs/attributs-staff-manager-20261231.md) : la même carrière Monde jouée sans la règle, avec, et avec un staff, un
// effectif ou un manager plus faible ou plus fort. Une ligne JSON par saison : rang, points, progression par âge, blessures, masse
// salariale, puis le Monde (niveaux par tranche, dettes, domination).
// Usage : node scripts/mesure-attributs.cjs --graine 7 --cas sans|moyen|staff-faible|staff-fort|effectif-faible|effectif-fort|temoin-faible|temoin-fort (échange de staff sans la règle)|seance-faible|seance-fort|manager-faible|manager-moyen|manager-fort [--saisons 3] [--club 29]
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const { saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i >= 0 ? process.argv[i + 1] : d; };
// --vite : semaines closes dans le moteur, match du club compris (comme scripts/mesure-elite.cjs), pour jouer beaucoup de graines.
const VITE = process.argv.includes('--vite');
// --etat dossier --minutes n : s'arrête proprement après n minutes, garde la carrière et reprend au lancement suivant.
const fs = require('node:fs'), DEBUT = Date.now(), MINUTES = Number(opt('minutes', 1e6)), ETAT = opt('etat', null);
const graine = Number(opt('graine', 7)), cas = opt('cas', 'moyen'), saisons = Number(opt('saisons', 3)), club = Number(opt('club', 29));
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true, seed: graine, attributsStaff: !/^(sans|temoin|seance)/.test(cas), attributsManager: cas.startsWith('manager') });
const vm = src => jeu.bridge.vm.run(src);
const manager = { genre: 'h', prenom: 'Bastien', nom: 'Orvalle', naissance: '1981-03-14', nation: 'FRA', visage: { type: 'banque', id: 'manager-h15' }, passe: 'pro', poste: 5, diplome: 'initial', rugby: 'equilibre', caractere: 'calme', clubCoeur: null };
// Manager à 5, 10 ou 16 partout, valeurs figées : aucune hausse de carrière ne brouille la comparaison.
const FIGER = { faible: 5, moyen: 10, fort: 16 };
// Échange tout le staff (ou tout l'effectif) avec le club le plus faible ou le plus fort : de vraies personnes, un état valide.
const ECHANGE = {
  staff: sens => `(()=>{const g=S.staffCareer.people.flat(),m=id=>{const l=g.filter(p=>p.clubId===id);return l.length<8?null:l.reduce((n,p)=>n+p.level,0)/l.length};
    const t=S.clubs.map(c=>[c.id,m(c.id)]).filter(x=>x[1]!==null&&x[0]!==S.club).sort((a,b)=>${sens}*(b[1]-a[1])),v=t[0][0],avant=m(S.club);
    for(const p of g){if(p.clubId===v)p.clubId=S.club;else if(p.clubId===S.club)p.clubId=v;}return 'staff '+avant.toFixed(1)+' -> '+t[0][1].toFixed(1)})()`,
  effectif: sens => `(()=>{const l=CDWorldCareer.leagueId(S),n=c=>[...c.players].sort((a,b)=>b.rating-a.rating).slice(0,23).reduce((x,p)=>x+p.rating,0)/23,a=S.clubs[S.club];
    const v=S.clubs.filter(c=>c.id!==a.id&&CDWorldCareer.leagueId(S,c.id)===l).sort((x,y)=>${sens}*(n(y)-n(x)))[0],r='effectif '+n(a).toFixed(1)+' -> '+n(v).toFixed(1);
    [a.players,v.players]=[v.players,a.players];if(typeof autoLineup==='function')autoLineup();return r})()`,
};
const JAPON = `for(const c of S.clubs)if(c.id!==S.club&&/^jlo/.test(CDWorldCareer.leagueId(S,c.id)||'')&&c.players.some(p=>p.injury)){const f=buildSheet(c);if([...f.lineup,...f.bench].filter(Boolean).length<23){for(const p of c.players)p.injury=0;globalThis.retoursJapon=(globalThis.retoursJapon||0)+1}}`;
const releve = () => new Map(JSON.parse(vm('JSON.stringify(S.clubs[S.club].players.map(p=>[p.id,p.age,roleNote(p)]))')).map(x => [x[0], x]));
const moy = l => l.length ? Math.round(l.reduce((a, b) => a + b, 0) / l.length * 100) / 100 : null;
const garde = ETAT && ETAT + '/' + cas + '-' + graine + '.json';
const temps = () => (Date.now() - DEBUT) / 60000 > MINUTES;
try {
  if (garde && fs.existsSync(garde + '.fini')) { console.log('FINI ' + cas + ' ' + graine); process.exitCode = 0; }
  else {
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, detailedLeagues: [], ...(cas.startsWith('manager') ? { manager } : {}) })), note = '', n = 1, avant = null, pct = null, blesses = 0;
  const [quoi, sens] = cas.split('-');
  // seance-fort / seance-faible : sans la règle, notre club seul gagne 3 % de plus ou de moins à chaque séance (bornes de l'encadrement).
  if (quoi === 'seance') vm(`(()=>{const f=${sens === 'fort' ? 1.03 : .97},d=developmentTraining;developmentTraining=function(p,mode,ci){if(ci!==S.club)return d.apply(this,arguments);const g=growPlayer;growPlayer=function(q,xp,...r){return g.call(this,q,q===p?xp*f:xp,...r)};try{return d.apply(this,arguments)}finally{growPlayer=g}};return 0})()`);
  if (quoi === 'manager') vm('nativeAttributsManagerReglages.progression.saison=0;0');
  if (garde && fs.existsSync(garde)) {
    const g = JSON.parse(fs.readFileSync(garde, 'utf8'));
    jeu.bridge.vm.reprendre(g.etat); if (!VITE) model = jeu.regler(jeu.call('snapshot')); ({ note, n, pct, blesses } = g); avant = g.avant && new Map(g.avant);
  } else if (ECHANGE[quoi === 'temoin' ? 'staff' : quoi]) note = vm(ECHANGE[quoi === 'temoin' ? 'staff' : quoi](sens === 'fort' ? 1 : -1));
  else if (quoi === 'manager') note = 'manager à ' + vm(`(()=>{const a=S.attributsManager;for(const k in a.valeurs)a.valeurs[k]=a.depart[k]=${FIGER[sens]};return ${FIGER[sens]}})()`);
  let coupe = false;
  for (; n <= saisons && !coupe; n++) {
    if (!avant) { avant = releve(); pct = JSON.parse(vm(`JSON.stringify(nativeSystems.domain('attributsStaff').progression(S,S.club))`)); blesses = 0; }
    for (let g = 0; g < 200 && vm('S.phase') !== 'ended'; g++) {
      if (garde && temps()) { fs.writeFileSync(garde, JSON.stringify({ etat: jeu.bridge.vm.etat(), note, n, pct, blesses, avant: [...avant] })); coupe = true; console.log('COUPE ' + cas + ' ' + graine + ' s' + n + ' semaine ' + vm('S.worldMode.week')); break; }
      if (VITE) { vm(JAPON + 'S.live=null;finishRound();delete S.academyReport;save=()=>{};'); blesses += vm('S.clubs[S.club].players.filter(p=>p.injury>0).length'); continue; }
      model = jeu.regler(model);
      if (vm('S.phase') === 'ended') break;
      model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
      blesses += vm('S.clubs[S.club].players.filter(p=>p.injury>0).length');
    }
    if (coupe) break;
    const gains = [[0, 21], [22, 25], [26, 29], [30, 50]].map(([a, b]) => moy([...releve().values()].filter(x => avant.has(x[0]) && avant.get(x[0])[1] >= a && avant.get(x[0])[1] <= b).map(x => x[2] - avant.get(x[0])[2])));
    const m = JSON.parse(vm(`JSON.stringify((()=>{const lid=CDWorldCareer.leagueId(S),t=CDWorldCareer.rows(S,lid),i=t.findIndex(r=>r.clubId===S.club),n=[0,0,0,0];let j=0,som=0;
      for(const c of S.clubs)for(const p of c.players){const v=roleNote(p);j++;som+=v;n[v>=90?3:v>=85?2:v>=80?1:v>=75?0:4]++;}
      const force=S.clubs.map(c=>[...c.players].sort((a,b)=>b.rating-a.rating).slice(0,15).reduce((x,p)=>x+p.rating,0)/15).sort((a,b)=>b-a);
      const ligues=[...new Set(S.clubs.map(c=>CDWorldCareer.leagueId(S,c.id)))].filter(Boolean),dom=ligues.map(l=>{const r=CDWorldCareer.rows(S,l)||[];return r.length>2&&r[0].points?r[0].points/(r.reduce((a,x)=>a+x.points,0)/r.length):null}).filter(Boolean);
      return {rang:i+1,sur:t.length,points:t[i]?.points??null,masse:Math.round(S.clubs[S.club].players.reduce((a,p)=>a+(p.salary||0),0)),monde:{n75:n[0],n80:n[1],n85:n[2],n90:n[3],moy:Math.round(som/j*100)/100,dettes:S.clubs.filter(c=>c.cash<0).length,ecart:Math.round((force[0]-force[Math.floor(force.length/2)])*10)/10,domination:Math.round(dom.reduce((a,b)=>a+b,0)/Math.max(1,dom.length)*100)/100}}})())`));
    console.log('ATTR ' + JSON.stringify({ g: graine, cas, s: n, note, pct, ...m, blesses, gains }));
    avant = null;
    if (n < saisons) model = saisonSuivante(jeu);
  }
  if (!coupe && garde) fs.writeFileSync(garde + '.fini', '');
  }
} finally { jeu.fermer(); }
