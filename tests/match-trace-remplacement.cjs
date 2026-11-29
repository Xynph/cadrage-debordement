'use strict';
// Trace d'un remplacement dans le déroulé : le texte de l'événement 'sub' dit AU POSTE de qui le remplaçant entre
// (« au poste de talonneur », « au poste d’ailier »), avec « (hors poste) » s'il n'est pas de la famille. Carrière
// Monde (world-champ, club 102), match IA contre IA à tirage fixe, remplacements imposés à la 30e minute.
const test = require('node:test');
const assert = require('node:assert/strict');
const {context} = require('./monde-harness.cjs');

const shared = context(827381, {club: 102, console: false}).toMatch(), base = shared.checkpoint();
test.after(() => shared.close());
const setup = () => shared.restore(base);

const PREPARER = `var affiche=k=>{const fx=S.worldMode.fixtures.filter(f=>f.competitionId==='elite'&&f.phase==='league'&&f.homeId!==S.club&&f.awayId!==S.club);return fx[(k*7)%fx.length]};
var jouer=(k,graine,avant)=>{const f=affiche(k),pair=[f.homeId,f.awayId],rng=Math.random;S.round=f.week;for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
 const snap=pair.flatMap(id=>S.clubs[id].players.map(p=>[p,p.condition,p.injury,p.rating]));for(const id of pair)S.clubs[id].players.forEach(p=>{p.condition=100});
 let x=graine>>>0;Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296};
 try{const l=createRugbyMatch(pair,null,true);if(typeof initPilotageIA==='function')initPilotageIA(l,f);let n=0;
  while(!l.finished){if(++n>5000)throw Error('boucle');if(avant&&avant(l))break;l.paused=false;advanceRugby(l)}return l}
 finally{Math.random=rng;retablir=()=>{for(const [p,c,j,r] of snap){p.condition=c;p.injury=j;p.rating=r}}}};
var retablir=()=>{};`;

// Un changement par poste testé (même famille, premier remplaçant libre) à la 30e minute ; rend le texte du fil.
const CHANGEMENTS = `${PREPARER}
var essais=()=>{const R=[];for(const slot of [0,1,5,8,9,10,11,13,14]){const l=jouer(3,12345,l=>l.minute>=30);
  const sh=l.sheets[0],out=matchPlayer(l,0,sh.on[slot]);
  const id=sh.bench.find(b=>!sh.used.includes(b)&&matchPlayer(l,0,b)?.fam===out?.fam&&!matchPlayer(l,0,b).injury&&legalChange(l,0,slot,b));
  if(id==null){retablir();continue}
  const p=matchPlayer(l,0,id),natural=naturalSlot(p,slot),ok=!!makeSub(l,0,slot,id),ev=l.events.filter(e=>e.type==='sub').at(-1);
  R.push({slot,poste:POS[slot],ok,natural,texte:ev?.text||'',sortant:out.name,entrant:p.name});retablir()}
 return R};`;

test('le fil dit au poste de qui le remplaçant entre', () => {
  setup();
  const R = JSON.parse(shared.run(CHANGEMENTS + 'JSON.stringify(essais())'));
  assert.ok(R.length >= 4, `trop peu de remplacements réalisés : ${JSON.stringify(R)}`);
  for (const r of R) {
    assert.ok(r.ok, `remplacement refusé : ${JSON.stringify(r)}`);
    const nom = r.poste.toLowerCase(), debut = r.entrant + ' remplace ' + r.sortant + ' au poste d';
    assert.ok(r.texte.includes(debut) && (r.texte.includes(debut + 'e ' + nom) || r.texte.includes(debut + '’' + nom)), `le poste manque dans le fil : ${JSON.stringify(r)}`);
    assert.equal(/hors poste/.test(r.texte), !r.natural, `« hors poste » incohérent : ${JSON.stringify(r)}`);
  }
  assert.ok(R.some(r => [10, 13].includes(r.slot) && /au poste d’ailier/.test(r.texte)) || R.some(r => r.slot === 14 && /au poste d’arrière/.test(r.texte)), `élision attendue (ailier ou arrière) : ${JSON.stringify(R)}`);
});

test('un remplaçant qui entre hors de sa famille de poste est signalé « (hors poste) »', () => {
  setup();
  const r = JSON.parse(shared.run(`${PREPARER}(()=>{for(const slot of [3,4,5,6,7]){const l=jouer(0,12345,l=>l.minute>=30),sh=l.sheets[0];
   const id=sh.bench.find(b=>{const p=matchPlayer(l,0,b);return p&&!sh.used.includes(b)&&!naturalSlot(p,slot)&&legalChange(l,0,slot,b)});
   if(id!=null){const ok=!!makeSub(l,0,slot,id),texte=l.events.filter(e=>e.type==='sub').at(-1).text;retablir();return JSON.stringify({ok,slot,poste:POS[slot],texte})}retablir()}
   return JSON.stringify(null)})()`));
  assert.ok(r && r.ok, `aucun remplacement hors poste possible dans ce match : ${JSON.stringify(r)}`);
  assert.match(r.texte, /remplace .+ au poste d(e |’)\S.* \(hors poste\)\.$/, `« hors poste » manque : ${JSON.stringify(r)}`);
});
