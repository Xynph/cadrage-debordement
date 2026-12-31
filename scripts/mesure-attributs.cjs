'use strict';
// Poids des attributs (docs/attributs-staff-manager-20261231.md) : la même carrière Monde jouée sans la règle, avec, et avec un staff, un
// effectif ou un manager plus faible ou plus fort. Une ligne JSON par saison : rang, points, progression par âge, blessures, masse
// salariale, puis le Monde (niveaux par tranche, dettes, domination).
// Usage : node scripts/mesure-attributs.cjs --graine 7 --cas sans|moyen|staff-faible|staff-fort|effectif-faible|effectif-fort|manager-faible|manager-fort [--saisons 3] [--club 29]
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const { saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i >= 0 ? process.argv[i + 1] : d; };
const graine = Number(opt('graine', 7)), cas = opt('cas', 'moyen'), saisons = Number(opt('saisons', 3)), club = Number(opt('club', 29));
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine, attributsStaff: cas !== 'sans', attributsManager: cas.startsWith('manager') });
const vm = src => jeu.bridge.vm.run(src);
// Échange tout le staff (ou tout l'effectif) avec le club le plus faible ou le plus fort : de vraies personnes, un état valide.
const ECHANGE = {
  staff: sens => `(()=>{const g=S.staffCareer.people.flat(),m=id=>{const l=g.filter(p=>p.clubId===id);return l.length<8?null:l.reduce((n,p)=>n+p.level,0)/l.length};
    const t=S.clubs.map(c=>[c.id,m(c.id)]).filter(x=>x[1]!==null&&x[0]!==S.club).sort((a,b)=>${sens}*(b[1]-a[1])),v=t[0][0],avant=m(S.club);
    for(const p of g){if(p.clubId===v)p.clubId=S.club;else if(p.clubId===S.club)p.clubId=v;}return 'staff '+avant.toFixed(1)+' -> '+t[0][1].toFixed(1)})()`,
  effectif: sens => `(()=>{const l=CDWorldCareer.leagueId(S),n=c=>[...c.players].sort((a,b)=>b.rating-a.rating).slice(0,23).reduce((x,p)=>x+p.rating,0)/23,a=S.clubs[S.club];
    const v=S.clubs.filter(c=>c.id!==a.id&&CDWorldCareer.leagueId(S,c.id)===l).sort((x,y)=>${sens}*(n(y)-n(x)))[0],r='effectif '+n(a).toFixed(1)+' -> '+n(v).toFixed(1);
    [a.players,v.players]=[v.players,a.players];if(typeof autoLineup==='function')autoLineup();return r})()`,
};
const releve = () => new Map(JSON.parse(vm('JSON.stringify(S.clubs[S.club].players.map(p=>[p.id,p.age,roleNote(p)]))')).map(x => [x[0], x]));
const moy = l => l.length ? Math.round(l.reduce((a, b) => a + b, 0) / l.length * 100) / 100 : null;
try {
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, detailedLeagues: [] })), note = '';
  const [quoi, sens] = cas.split('-');
  if (ECHANGE[quoi]) note = vm(ECHANGE[quoi](sens === 'fort' ? 1 : -1));
  for (let n = 1; n <= saisons; n++) {
    if (n > 1) model = saisonSuivante(jeu);
    const avant = releve(), pct = vm(`JSON.stringify(nativeSystems.domain('attributsStaff').progression(S,S.club))`);
    let blesses = 0;
    for (let g = 0; g < 200 && vm('S.phase') !== 'ended'; g++) {
      model = jeu.regler(model);
      if (vm('S.phase') === 'ended') break;
      model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
      blesses += vm('S.clubs[S.club].players.filter(p=>p.injury>0).length');
    }
    const gains = [[0, 21], [22, 25], [26, 29], [30, 50]].map(([a, b]) => moy([...releve().values()].filter(x => avant.has(x[0]) && avant.get(x[0])[1] >= a && avant.get(x[0])[1] <= b).map(x => x[2] - avant.get(x[0])[2])));
    const m = JSON.parse(vm(`JSON.stringify((()=>{const lid=CDWorldCareer.leagueId(S),t=CDWorldCareer.rows(S,lid),i=t.findIndex(r=>r.clubId===S.club),n=[0,0,0,0];let j=0,som=0;
      for(const c of S.clubs)for(const p of c.players){const v=roleNote(p);j++;som+=v;n[v>=90?3:v>=85?2:v>=80?1:v>=75?0:4]++;}
      const force=S.clubs.map(c=>[...c.players].sort((a,b)=>b.rating-a.rating).slice(0,15).reduce((x,p)=>x+p.rating,0)/15).sort((a,b)=>b-a);
      const ligues=[...new Set(S.clubs.map(c=>CDWorldCareer.leagueId(S,c.id)))].filter(Boolean),dom=ligues.map(l=>{const r=CDWorldCareer.rows(S,l)||[];return r.length>2&&r[0].points?r[0].points/(r.reduce((a,x)=>a+x.points,0)/r.length):null}).filter(Boolean);
      return {rang:i+1,sur:t.length,points:t[i]?.points??null,masse:Math.round(S.clubs[S.club].players.reduce((a,p)=>a+(p.salary||0),0)),monde:{n75:n[0],n80:n[1],n85:n[2],n90:n[3],moy:Math.round(som/j*100)/100,dettes:S.clubs.filter(c=>c.cash<0).length,ecart:Math.round((force[0]-force[Math.floor(force.length/2)])*10)/10,domination:Math.round(dom.reduce((a,b)=>a+b,0)/Math.max(1,dom.length)*100)/100}}})())`));
    console.log('ATTR ' + JSON.stringify({ g: graine, cas, s: n, note, pct: JSON.parse(pct), ...m, blesses, gains }));
  }
} finally { jeu.fermer(); }
