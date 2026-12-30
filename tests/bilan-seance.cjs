'use strict';
// Bilan court d'une séance (bilan-seance.cjs, décision de Léo du 30/12/2026) : seulement des progrès réels et des joueurs
// vraiment fatigués, rien quand rien n'a bougé. Carrière Monde.
const test = require('node:test');
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const P = require('../native/engine/calendar-planning.cjs');

const h = context(827381, { club: 102 }).toMatch();
test.after(() => h.close());
const jour = (d, n) => new Date(Date.parse(d) + n * 864e5).toISOString().slice(0, 10);
const TYPE = [['strength', 'Force'], ['team', 'Ateliers par poste', 'Mêlée', 'Lancements'], ['video', 'Vidéo'], ['skills', 'Plaquage'], ['kicking', 'Jeu au pied']];
// `regler(joueurs)` prépare l'effectif ; `semaines` décale le relevé pour la rotation des tournures.
const bilans = (regler, semaines = 0, aujourdhui = 5) => JSON.parse(h.run(`(()=>{
 const s={...S,releveQualites:{...S.releveQualites},clubs:S.clubs.slice()};s.clubs[s.club]=JSON.parse(JSON.stringify(S.clubs[S.club]));delete s.preseason;const j=s.clubs[s.club].players;for(const p of j){p.condition=96;p.injury=0;}
 const d=Date.parse(s.releveQualites.s)-0,lundi=new Date(d+${semaines}*7*864e5).toISOString().slice(0,10);s.releveQualites.s=lundi;
 // Relevé du lundi = valeurs du jour ; « monter » retire ensuite des dixièmes au relevé.
 const vrai=CDReleveQualites,baisse=new Map();const monter=(p,q,n)=>baisse.set(p.id+q,n);
 const faux={...vrai,semaines:p=>[{lundi,dix:vrai.CLES.map(k=>Math.round(vrai.valeurs(p)[k]*10)-(baisse.get(p.id+k)||0))}]};
 const avants=j.filter(p=>p.fam<=3),arrieres=j.filter(p=>p.fam>3);
 (${regler})({j,avants,arrieres,monter});
 const seances=${JSON.stringify(TYPE)}.map(([kind,label,forwards,backs],i)=>({id:'s'+i,date:new Date(Date.parse(lundi)+i*864e5).toISOString().slice(0,10),kind,label,forwards,backs}));
 const q=${JSON.stringify(TYPE.map(([kind, label, forwards, backs]) => P.qualitesCamp({ kind, label, forwards, backs })))};
 seances.forEach((x,i)=>x.q=q[i]);
 CDReleveQualites=faux;try{return JSON.stringify({b:nativeSystems.domain('bilanSeance').lire(s,seances,new Date(Date.parse(lundi)+${aujourdhui}*864e5).toISOString().slice(0,10)),noms:Object.fromEntries(j.map(p=>[p.id,staffReasonName(p)])),av:avants.map(p=>p.id),ar:arrieres.map(p=>p.id)})}finally{CDReleveQualites=vrai}})()`));

test('rien n’a bougé : aucun bilan', () => assert.deepEqual(bilans('()=>{}').b, {}));

test('un progrès est dit par la séance qui le travaille, avec le bon joueur et la bonne qualité', () => {
  const r = bilans("({avants,arrieres,monter})=>{monter(avants[0],'scrumTechnique',4);monter(arrieres[0],'kickDistance',3);monter(avants[1],'vision',1)}");
  assert.deepEqual(Object.keys(r.b).sort(), ['s1', 's4']);
  assert.ok(r.b.s1.includes(r.noms[r.av[0]]) && /en mêlée/iu.test(r.b.s1), r.b.s1);
  assert.ok(r.b.s4.includes(r.noms[r.ar[0]]) && /au pied/iu.test(r.b.s4), r.b.s4);
});

test('blessé : jamais cité ; fatigue réelle seulement, une fois', () => {
  const r = bilans("({avants,monter})=>{monter(avants[0],'strength',5);avants[0].injury=2;avants[1].condition=61;avants[1].name='Paul LE GOFF';avants[2].condition=75}", 0, 2);
  assert.deepEqual(Object.keys(r.b), ['s0']);
  assert.match(r.b.s0, /Le Goff/u);
});

test('tournures : huit par cas, jamais deux fois de suite, sans trou', () => {
  for (const regler of ["({avants,monter})=>monter(avants[0],'strength',5)", "({avants,monter})=>{monter(avants[0],'strength',5);monter(avants[1],'strength',5)}", '({avants})=>{avants[1].condition=61}', '({avants})=>{avants[1].condition=61;avants[2].condition=62}']) {
    const vus = Array.from({ length: 16 }, (_, k) => Object.values(bilans(regler, k, /condition/u.test(regler) ? 2 : 5).b)[0]);
    assert.equal(new Set(vus).size, 8, vus.join(' | '));
    for (let k = 1; k < vus.length; k++) assert.notEqual(vus[k], vus[k - 1]);
    for (const x of vus) assert.doesNotMatch(x, /[{}]|undefined|NaN|  /u, x);
  }
});
