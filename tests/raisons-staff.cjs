'use strict';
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
      for(let k=0;k<16;k++){S.round=k;out.push([label,...staffReasonWords([{[x.id]:label}])[0][x.id]]);}
    S.round=r;S.lineup=sheet;return JSON.stringify(out)})()`));
  const parCause = Map.groupBy(lignes, l => l[0]);
  for (const [cause, l] of parCause) {
    for (const c of [1, 2, 3]) for (const x of l) assert.doesNotMatch(x[c], /[{}]|undefined|NaN|que Abadie|  /u, x[c]);
    const attendu = cause === 'Concurrent au repos' ? 4 : 8;
    assert.equal(new Set(l.map(x => x[1])).size, attendu, cause + ' : phrases différentes');
    assert.equal(new Set(l.map(x => x[2])).size, attendu, cause + ' : phrases courtes différentes');
    for (let k = 1; k < l.length; k++) assert.notEqual(l[k][1], l[k - 1][1], cause + ' : deux semaines de suite');
    for (const x of l) assert.ok(x[2].length <= 27, 'phrase courte trop longue : ' + x[2]);
  }
  assert.ok(lignes.some(l => l[1] === 'Plus frais qu’Abadie') && lignes.some(l => l[1] === '33 ans, Abadie 24') && lignes.some(l => l[3] === 'Condition : Le Goff 94 %, Abadie 71 %.'));
});
