'use strict';
// Ce que le staff dit au manager, une seule carrière de départ pour les trois parties : raisons des choix, postes sans
// personne (alerte-postes.cjs), bilan d'une séance (bilan-seance.cjs).
//
// Raisons des choix du staff (choix C de Léo, docs/saison-joueur-2-20261227.md) : la raison écrite à côté d'un
// titulaire est ce qui a réellement fait pencher le staff face à un autre joueur. Carrière Monde, sans hasard.
const test = require('node:test');
const assert = require('node:assert/strict');
const {context} = require('./monde-harness.cjs');

const shared = context(827381, {club: 102}).toMatch(), base = shared.checkpoint();
test.after(() => shared.close());
const setup = () => shared.restore(base);

// Deux piliers gauches en concurrence au n° 1 (le titulaire `y`, le rival `x`), mêmes qualités, mêmes conditions ;
// les autres prétendants sont blessés. `jugement(y, x)` remplace le jugement du staff (erreur et penchant).
const DUEL = `var duel=(regler,parts)=>{
 const c=club(),i=0,pretendants=c.players.filter(p=>slotEligible(p,i));const [y,x]=pretendants;
 for(const p of pretendants.slice(2))p.injury=3;
 for(const p of [y,x]){p.injury=0;p.suspension=0;p.condition=90;p.age=26;ensureSkills(p);p.rating=p.skillBase=70;for(const k in p.skills)p.skills[k]=70;delete p.dev;delete p.familiarite}
 x.pos=y.pos;x.fam=y.fam;x.worldProfile=y.worldProfile&&JSON.parse(JSON.stringify(y.worldProfile));x.nationaleQualifications=y.nationaleQualifications&&[...y.nationaleQualifications];
 regler(y,x);
 const orig=perceivedParts;
 perceivedParts=(j,p,f)=>({judge:{id:'t',level:60},erreur:0,penchant:0,kind:'experience',...(parts&&(p.id===y.id?parts.y:p.id===x.id?parts.x:null))});
 try{const sheet={lineup:[y.id],bench:[]};return {raison:staffSheetReasons(sheet)?.[0]?.[x.id]??null,y:y.id,x:x.id}}finally{perceivedParts=orig}
};`;
const jouer = (regler, parts = null) => setup().run(`${DUEL};duel(${regler},${JSON.stringify(parts)}).raison`);

test('plus frais : sans la fatigue, le rival passerait devant', () => {
  assert.equal(jouer('(y,x)=>{x.condition=60;x.skills.scrum=74}'), 'Plus frais');
});

test('la qualité citée est celle qui pèse le plus au poste', () => {
  assert.equal(jouer('(y,x)=>{y.skills.scrum=85}'), 'Meilleur en mêlée');
  assert.equal(jouer('(y,x)=>{y.skills.power=88}'), 'Plus puissant');
});

test('avis du staff : quand seul son jugement fait la différence, aucune qualité inventée', () => {
  assert.equal(jouer('(y,x)=>{x.skills.scrum=75}', {y: {erreur: 8}}), 'Jugé meilleur');
});

test('penchant du staff : expérience ou forme, quand c’est lui qui fait la différence', () => {
  assert.equal(jouer('(y,x)=>{y.age=32;x.skills.scrum=73}', {y: {penchant: 6}}), 'Plus expérimenté');
  assert.equal(jouer('(y,x)=>{x.skills.scrum=73;S.matchNotes={...S.matchNotes,joueurs:{...S.matchNotes?.joueurs,[y.id]:{f:[75]},[x.id]:{f:[55]}}}}', {y: {penchant: 6, kind: 'forme'}}), 'Meilleure forme');
});

test('jamais « plus expérimenté » pour le plus jeune, ni « meilleure forme » sans forme connue', () => {
  assert.equal(jouer('(y,x)=>{y.age=30;x.age=34;x.skills.scrum=73}', {y: {penchant: 6}}), null);
  assert.equal(jouer('(y,x)=>{x.skills.scrum=73}', {y: {penchant: 6, kind: 'forme'}}), null);
});

test('plusieurs causes à la fois : la plus lourde est dite, pas le détail', () => {
  assert.equal(jouer('(y,x)=>{y.skills.scrum=72;x.condition=87}', {y: {erreur: 6}}), 'Jugé meilleur');
});

test('rien à dire : joueurs à égalité, ou le rival mieux placé sans cause connue', () => {
  assert.equal(jouer('(y,x)=>{}'), null);
  assert.equal(jouer('(y,x)=>{x.skills.scrum=80}'), null);
});

test('obligations de la feuille : quota JIFF et international au repos, nommés comme tels', () => {
  const quota = setup().run(`${DUEL};(()=>{const orig=CDJiff.qualifierFor,v=S.jiff;S.jiff={...S.jiff,version:1};let cible;
    CDJiff.qualifierFor=()=>({target:1,label:'JIFF',yes:p=>p.id===cible});
    try{return duel((y,x)=>{cible=y.id;x.skills.scrum=85},null).raison}finally{CDJiff.qualifierFor=orig;S.jiff=v}})()`);
  assert.equal(quota, 'Quota JIFF');
  const repos = setup().run(`${DUEL};(()=>{const orig=nativeSystems.domain;let rival;
    nativeSystems.domain=n=>n==='doublons'?{project:()=>({players:[{id:rival,mustRest:true}]})}:orig.call(nativeSystems,n);
    try{return duel((y,x)=>{rival=x.id;x.skills.scrum=85},null).raison}finally{nativeSystems.domain=orig}})()`);
  assert.equal(repos, 'Concurrent au repos');
  // L'autre est ailleurs sur la feuille du staff : le quota ne peut pas être la raison.
  const banc = setup().run(`${DUEL};(()=>{const orig=CDJiff.qualifierFor,v=S.jiff,f=staffSheetReasons;S.jiff={...S.jiff,version:1};let cible,rival;
    CDJiff.qualifierFor=()=>({target:1,label:'JIFF',yes:p=>p.id===cible});
    staffSheetReasons=s=>f({lineup:s.lineup,bench:[rival]});
    try{return duel((y,x)=>{cible=y.id;rival=x.id;x.skills.scrum=85},null).raison}finally{staffSheetReasons=f;CDJiff.qualifierFor=orig;S.jiff=v}})()`);
  assert.equal(banc, null);
});

test('projection : des raisons seulement aux places où la feuille suit le staff, jamais pour un joueur de la feuille', () => {
  const h = setup();
  const r = JSON.parse(h.run(`autoLineup();const staff=buildSheet(club());const all=staffSheetReasons(staff);
   const mine=[...S.lineup,...S.reserves];const interdits=all.flatMap((m,i)=>Object.keys(m||{}).filter(id=>i<15?S.lineup.includes(id):mine.includes(id)));
   const n=all.reduce((s,m)=>s+Object.keys(m||{}).length,0);
   const a=S.lineup[0];const autre=club().players.find(p=>!mine.includes(p.id)&&slotEligible(p,0));
   let remplace=null;if(autre){S.lineup[0]=autre.id;remplace=staffSheetReasons(staff)[0];S.lineup[0]=a}
   JSON.stringify({interdits:interdits.length,n,remplace,places:all.length})`));
  assert.equal(r.interdits, 0);
  assert.ok(r.n > 0, 'au moins une raison sur une vraie feuille');
  assert.equal(r.places, 23);
  assert.equal(r.remplace, null, 'choix du manager : aucune raison prêtée au staff');
  const model = h.command('auto_lineup');
  assert.ok(model.selection.slots.some(s => s.raisons && Object.keys(s.raisons).length), 'raisons publiées à l’écran');
});

test('mots : même cause, tournures variées, jamais de trou ni deux fois la même de suite', () => {
  const h = setup();
  const lignes = JSON.parse(h.run(`${DUEL};(()=>{const r=S.round,out=[];
    const c=club(),pretendants=c.players.filter(p=>slotEligible(p,0)),[y,x]=pretendants,sheet=[...S.lineup];
    y.name='Paul LE GOFF';x.name='Marc ABADIE';y.age=33;x.age=24;y.condition=94;x.condition=71;S.lineup[0]=y.id;
    S.matchNotes={...S.matchNotes,joueurs:{...S.matchNotes?.joueurs,[y.id]:{f:[72]},[x.id]:{f:[58]}}};
    for(const label of ['Plus frais','Plus expérimenté','Meilleure forme','Jugé meilleur','Mieux à ce poste','Quota EQP','Concurrent au repos',...Object.values(STAFF_REASON_QUALITY)])
      for(let k=0;k<24;k++){S.round=k;out.push([label,...staffReasonWords([{[x.id]:label}])[0][x.id]]);}
    S.round=r;S.lineup=sheet;return JSON.stringify(out)})()`));
  const parCause = Map.groupBy(lignes, l => l[0]);
  for (const [cause, l] of parCause) {
    for (const c of [1, 2, 3]) for (const x of l) assert.doesNotMatch(x[c], /[{}]|undefined|NaN|que Abadie|  /u, x[c]);
    const attendu = { 'Concurrent au repos': 4, 'Plus expérimenté': 12, 'Jugé meilleur': 12 }[cause] ?? 8;
    assert.equal(new Set(l.map(x => x[1])).size, attendu, cause + ' : phrases différentes');
    assert.equal(new Set(l.map(x => x[2])).size, attendu, cause + ' : phrases courtes différentes');
    for (let k = 1; k < l.length; k++) assert.notEqual(l[k][1], l[k - 1][1], cause + ' : deux semaines de suite');
    for (const x of l) assert.ok(x[2].length <= 27, 'phrase courte trop longue : ' + x[2]);
  }
  assert.ok(lignes.some(l => l[1] === 'Plus frais qu’Abadie') && lignes.some(l => l[1] === '33 ans, Abadie 24') && lignes.some(l => l[3] === 'Condition : Le Goff 94 %, Abadie 71 %.'));
});

// « Personne de disponible au poste » (alerte-postes.cjs, décision de Léo du 30/12/2026) : l'arrêt de « Continuer » ne revient
// que si la liste des postes sans personne change, puis la veille du match. Carrière Monde pour la mémoire, règle pure pour le texte.
{
const C = require('../native/engine/continuer.cjs');
const A = require('../native/engine/alerte-postes.cjs');
const h = { run: code => (courante ??= setup()).run(code), checkpoint: () => (courante ??= setup()).checkpoint(), restore: b => courante.restore(b) };
let courante = null;
// Suite de matins : [date, date du match, postes manquants] ; rend les jours où l'alerte part, et la mémoire finale.
const jouer = (matins, ancien = false) => JSON.parse(h.run(`(()=>{
 const orig=nativeSystems.domain,out=[],etat={...S,live:null,phase:'league',worldMode:{...S.worldMode,day:1}};delete etat.alertePostes;delete etat.preseason;
 const zero=Date.parse(CDWorldCareer.calendarToday({...etat,round:0,worldMode:{...etat.worldMode,day:0}}));let m=null;const alerte=orig.call(nativeSystems,'alertePostes');
 nativeSystems.domain=n=>n==='espoirsMatch'?{shortage:()=>m&&m[2].length?{fixtureId:'f-'+m[1],date:m[1],slots:m[2].map((l,i)=>({slot:i,number:1,label:l})),youth:1}:null}:orig.call(nativeSystems,n);
 globalThis.nativeAncienAlertePostes=${ancien};
 try{for(m of ${JSON.stringify(matins)}){const n=Math.round((Date.parse(m[0])-zero)/864e5);etat.round=Math.floor(n/7);etat.worldMode.day=n%7;alerte.jour(etat);if(etat.alertePostes)alerte.validate(etat);out.push(alerte.lire(etat)?.date===m[0]);}}
 finally{nativeSystems.domain=orig;delete globalThis.nativeAncienAlertePostes;}
 return JSON.stringify({out,memoire:etat.alertePostes??null})})()`));
const semaine = (lundi, postes) => [0, 1, 2, 3, 4, 5].map(k => {
  const jour = n => new Date(Date.parse(lundi) + n * 864e5).toISOString().slice(0, 10);
  return [jour(k), jour(5), postes];
});

test('même poste vide quatre semaines : une alerte, puis seulement les veilles', () => {
  const matins = ['2026-11-02', '2026-11-09', '2026-11-16', '2026-11-23'].flatMap(l => semaine(l, ['Pilier droit']));
  const { out, memoire } = jouer(matins);
  assert.deepEqual(out.flatMap((x, i) => x ? [i] : []), [0, 4, 10, 16, 22]);
  assert.deepEqual([memoire.c, memoire.v], [1, 4]);
});

test('la liste change : nouvelle alerte ; poste couvert puis vide : annoncé de nouveau', () => {
  const s = semaine('2026-11-02', ['Pilier droit']);
  s[2] = [s[2][0], s[2][1], ['Pilier droit', 'Talonneur']]; s[3] = [s[3][0], s[3][1], ['Talonneur', 'Pilier droit']];
  assert.deepEqual(jouer(s).out, [true, false, true, false, true, false], 'l’ordre des postes ne compte pas ; mercredi en compte un de plus');
  const t = semaine('2026-11-02', ['Pilier droit']); t[1] = [t[1][0], t[1][1], []];
  assert.deepEqual(jouer(t).out, [true, false, true, false, true, false]);
});

test('match lointain : rien avant la dernière semaine', () => {
  assert.deepEqual(jouer([['2026-11-02', '2026-11-14', ['Ailier']], ['2026-11-07', '2026-11-14', ['Ailier']]]).out, [false, true]);
});

test('ligne de journal d’avant : rien n’est écrit', () => assert.equal(jouer(semaine('2026-11-02', ['Ailier']), true).memoire, null));

test('la vraie carrière avance de la même façon avec et sans la mémoire', () => {
  const base = h.checkpoint();
  const avancer = ancien => {
    h.restore(base);
    return JSON.parse(h.run(`(()=>{globalThis.nativeAncienAlertePostes=${ancien};const d=nativeSystems.domain('alertePostes');
      for(let k=0;k<3;k++)d.jour(S);delete globalThis.nativeAncienAlertePostes;const {alertePostes,...reste}=S;return JSON.stringify(reste)})()`));
  };
  assert.deepEqual(avancer(false), avancer(true));
  h.restore(base);
});

const base = { matchReady: false, canAdvance: true, ended: false, live: false, meeting: null, press: false, pressIds: [], sceneActive: null, sceneIds: [],
  serial: 3, inbox: [], national: [], nationalTitles: {}, fixtures: 'f', starters: ['t1'], injured: [], names: {}, tired: [], squad: 't1', window: null, preseason: false,
  round: 5, season: 1, leagueId: 'champ', phases: {}, longInjured: [], injuryWeeks: {}, missions: [], next: { date: '2026-11-07', opponent: 'Rivaux' } };
const signal = (today, avis) => ({ ...base, today, court: { date: '2026-11-07', fixtureId: 'f1', youth: 1, slots: [{ slot: 15, label: 'Talonneur', number: 2 }], ...(avis ? { avis } : {}) } });
const alerte = (avant, apres) => C.arrets(avant, apres, {}, null);
const dit = r => [r.stop, ...(r.queue || [])].filter(Boolean).flatMap(x => [x, ...(x.items || [])]).find(x => x.type === 'effectif_court')?.detail ?? null;

test('« Continuer » suit la mémoire de la carrière', () => {
  assert.equal(A.factory().JOURS_AVANT, require('../native/engine/continuer-arrets.json').types.effectif_court.joursAvant);
  assert.ok(dit(alerte(signal('2026-11-02'), signal('2026-11-03', { date: '2026-11-03', c: 1, v: 0 }))), 'liste nouvelle : arrêt');
  assert.equal(dit(alerte({ ...signal('2026-11-01'), court: null }, signal('2026-11-02', { date: '2026-10-26', c: 1, v: 1 }))), null, 'nouveau match, même liste : rien');
  assert.match(dit(alerte(signal('2026-11-05'), signal('2026-11-06', { date: '2026-11-06', c: 1, v: 1 }))), /demain|veille|ce soir|à un jour|coup d’envoi/iu);
});

test('huit tournures par moment, toutes différentes, sans trou ni accord faux', () => {
  for (const veille of [false, true]) for (const places of [1, 2]) for (const jeunes of [0, 2]) {
    const vus = Array.from({ length: 16 }, (_, rang) => A.texte({ match: 'le match contre Rivaux du 07/11', liste: places > 1 ? '2 places de talonneur' : 'la place de talonneur (n°2)', places, jeunes, veille, rang }));
    assert.equal(new Set(vus.slice(0, 8)).size, 8);
    for (let k = 1; k < vus.length; k++) assert.notEqual(vus[k], vus[k - 1]);
    for (const x of vus) { assert.doesNotMatch(x, /[{}]|undefined|\.\.|  /u, x); assert.match(x, /[.]$/u); }
  }
});
}

// Bilan court d'une séance (bilan-seance.cjs, décision de Léo du 30/12/2026) : seulement des progrès réels et des joueurs
// vraiment fatigués, rien quand rien n'a bougé. Carrière Monde.
{
const P = require('../native/engine/calendar-planning.cjs');
const h = { run: code => (courante ??= setup()).run(code), checkpoint: () => (courante ??= setup()).checkpoint(), restore: b => courante.restore(b) };
let courante = null;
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
}
