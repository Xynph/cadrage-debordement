'use strict';
// Semaine de doublon (native/engine/semaine-doublon.cjs), carrière Monde (world-champ, club 0 = Top 14).
//   - sans la marque de journal `semaineDoublon` : rien (projection fermée, commandes refusées, aucune écriture) ;
//   - absents poste par poste, relais proposé et autres choix, pose sur la feuille, « Choix du staff », arrêt obligatoire ;
//   - bilan de retour : minutes (même calcul qu'international-native.cjs), état, XV / banc / repos, blessé en sélection ;
//   - crédit de 2 feuilles JIFF par joueur JIFF de la liste des 33 qui souffle ;
//   - marque écrite sur les lignes du journal seulement quand l'option d'essai est active.
const assert = require('node:assert/strict');
const test = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const { context } = require('./monde-harness.cjs');
const module_ = require('../native/engine/semaine-doublon.cjs');

let shared = null, base = null;
test.after(() => shared?.close());
function world(on = true) {
 if (!shared) {
  shared = context(827381, { selections: true, bridge: { semaineDoublon: true } });
  shared.run(`while (!CDWorldCareer.userFixture(S)) CDWorldCareer.finishWeek();
   nativeSystems.domain('doublons').observe();`);
  base = shared.checkpoint();
 }
 shared.restore(base);
 shared.ctx.nativeSemaineDoublon = on;
 shared.run(`var fixture = CDWorldCareer.userFixture(S), SD = nativeSystems.domain('semaineDoublon');
  var shift = (d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
  var today = CDWorldCareer.calendarToday(S) || fixture.date;`);
 return shared;
}
// Convocation de la France à la date du match du club : les `n` mieux notés (titulaires du XV type) partent.
const call = (h, n) => JSON.parse(h.run(`JSON.stringify((()=>{const club=S.clubs[S.club];
  const gone=club.players.filter(p=>!p.injury).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,${n}).map(p=>p.id);
  S.national.career.callups.push({nation:'FRA',competitionId:'nations-championship-2026',from:fixture.date,through:fixture.date,playerIds:gone});
  return gone;})())`));
const project = h => JSON.parse(h.run('JSON.stringify(SD.project())'));

test('sans la marque : rien n’est actif, rien n’est écrit', () => {
 const h = world(false);
 call(h, 6);
 assert.deepEqual(project(h), { available: false });
 assert.equal(h.run('SD.arret(S)'), null);
 assert.throws(() => h.command('doublon_staff', { fixtureId: h.run('fixture.id') }), /pas encore disponible/);
 h.run('SD.observe();SD.noterBlessures(S,{fixtureId:"x",nation:"FRA",date:fixture.date},[{id:S.clubs[S.club].players[0].id,semaines:2}])');
 assert.equal(h.run('S.semaineDoublon===undefined'), true, 'aucune section créée');
 // Crédit JIFF : le comptage de la semaine est celui d'avant ce lot.
 assert.equal(h.run('CDJiff.beforeWeek.__semaineDoublon===true'), true, 'crochet posé mais muet');
});

test('absents poste par poste : relais proposé, autres choix, arrêt tant que la semaine n’est pas traitée', () => {
 const h = world();
 const gone = call(h, 6);
 const p = project(h);
 assert.equal(p.available, true);
 assert.equal(p.fixtureId, h.run('fixture.id'));
 assert.equal(p.absents.length, 6);
 assert.ok(p.titulaires >= 1);
 assert.deepEqual(p.arret, { raison: 'absents', fixtureId: p.fixtureId });
 const surFeuille = p.absents.filter(a => a.surFeuille);
 assert.ok(surFeuille.length >= 1, 'des absents sont sur la feuille');
 for (const a of p.absents.filter(x => x.slot !== null)) {
  assert.ok(a.propose, 'un relais proposé par poste');
  assert.ok(!gone.includes(a.propose) && !a.autres.some(x => gone.includes(x)), 'jamais un absent');
  assert.ok(a.autres.length <= 3 && !a.autres.includes(a.propose));
 }
 const props = p.absents.map(a => a.propose).filter(Boolean);
 assert.equal(new Set(props).size, props.length, 'un relais ne sert qu’une fois');

 // Un autre choix posé à la main : sur la feuille à la place de l'absent (la rencontre est la prochaine).
 const first = surFeuille[0], choix = first.autres[0] || first.propose;
 h.command('doublon_relais', { fixtureId: p.fixtureId, sortant: first.id, playerId: choix });
 assert.equal(h.run(`[...S.lineup,...S.reserves][${first.slot}]`), choix);
 assert.equal(h.run(`[...S.lineup,...S.reserves].includes(${JSON.stringify(first.id)})`), false);
 const apres = project(h);
 if (surFeuille.length > 1) assert.equal(apres.arret?.raison, 'absents', 'des absents restent sur la feuille sans relais');
 // Un joueur qui ne peut pas tenir la place est refusé.
 assert.throws(() => h.command('doublon_relais', { fixtureId: p.fixtureId, sortant: first.id, playerId: gone[gone.length - 1] }), /ne peut pas tenir/);

 // « Choix du staff » règle tout : plus aucun absent sur la feuille, plus d'arrêt.
 h.command('doublon_staff', { fixtureId: p.fixtureId });
 assert.equal(h.run(`[...S.lineup,...S.reserves].some(id=>${JSON.stringify(gone)}.includes(id))`), false);
 const fin = project(h);
 assert.equal(fin.traitee, true);
 assert.equal(fin.arret, null);
 assert.doesNotThrow(() => h.run('validateCareer(S)'));
 // Une fois le match joué, les relais sont oubliés.
 h.run('S.history.push({fixtureId:fixture.id,pair:[fixture.homeId,fixture.awayId],score:[10,10]});SD.observe();');
 assert.equal(h.run('S.semaineDoublon.relais.length'), 0);
});

test('XV type au poste : une 3e ligne et un centre partis avant toute feuille ne sont pas dits 2e lignes', () => {
 // Saison jouée du 25/12/2026 : la feuille faite pendant leur sélection ne les contient pas, seule la place du XV type compte.
 const places = ancien => {
  const h = world();
  h.ctx.nativeAncienDoublonPostes = ancien;
  try {
   return JSON.parse(h.run(`JSON.stringify((()=>{const club=S.clubs[S.club],best=f=>club.players.filter(p=>p.fam===f&&!p.injury).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1))[0];
    const partis=[best(3),best(7)];
    for(const p of partis){p.rating=95;S.lineup=S.lineup.map(x=>x===p.id?null:x);S.reserves=S.reserves.map(x=>x===p.id?null:x);}
    S.national.career.callups.push({nation:'FRA',competitionId:'nations-championship-2026',from:fixture.date,through:fixture.date,playerIds:partis.map(p=>p.id)});
    return SD.project().absents.map(a=>({fam:club.players.find(p=>p.id===a.id).fam,slot:a.slot,titulaire:a.titulaire}));})())`));
  } finally { h.ctx.nativeAncienDoublonPostes = false; }
 };
 const familles = [0, 1, 0, 2, 2, 3, 3, 3, 4, 5, 6, 7, 7, 6, 8];
 const nouveau = places(false);
 assert.equal(nouveau.length, 2);
 for (const a of nouveau) { assert.equal(a.titulaire, true); assert.equal(familles[a.slot], a.fam, `famille ${a.fam} en ${a.slot + 1}`); }
 // Ligne de journal d'avant la marque : l'ancienne place, à l'identique.
 assert.ok(places(true).some(a => familles[a.slot] !== a.fam), 'ancien XV type gardé au rejeu');
});

test('relais choisi à l’avance : posé seulement la semaine de son match', () => {
 const h = world();
 call(h, 4);
 const p = project(h);
 const a = p.absents.find(x => x.surFeuille);
 // Comme si un autre match venait d'abord : le relais attend.
 h.run(`S.semaineDoublon={version:1,relais:[{fixtureId:'autre-rencontre',slot:${a.slot},playerId:${JSON.stringify(a.propose)},sortant:${JSON.stringify(a.id)}}],traites:{},retours:{},blessures:{},jiff:{season:S.season,used:{}}};SD.observe();`);
 assert.equal(h.run(`[...S.lineup,...S.reserves][${a.slot}]`), a.id, 'feuille intacte pour le match d’avant');
 h.run(`S.semaineDoublon.relais[0].fixtureId=fixture.id;SD.observe();`);
 assert.equal(h.run(`[...S.lineup,...S.reserves][${a.slot}]`), a.propose);
});

test('bilan de retour : minutes, état, XV / banc / repos, blessé en sélection', () => {
 const h = world();
 const ids = JSON.parse(h.run(`JSON.stringify((()=>{const club=S.clubs[S.club];const all=club.players.map(p=>p.id);
  const a=S.lineup.find(Boolean),b=S.lineup.filter(Boolean)[1],d=S.lineup.filter(Boolean)[2],c=club.players.find(p=>![...S.lineup,...S.reserves].includes(p.id)&&!p.injury&&!p.suspension&&p.age>=18).id;
  const others=Array.from({length:20},(_,i)=>'renfort-'+i);
  S.national.career.callups.push({nation:'FRA',competitionId:'x',from:shift(today,-9),through:shift(today,-1),playerIds:[a,b,c,d]});
  S.national.career.appearances.push({fixtureId:'test-1',date:shift(today,-3),nation:'FRA',playedIds:[a,b,...others.slice(0,13),c,...others.slice(13,17)],completed:true});
  S.national.career.appearances.push({fixtureId:'test-0',date:shift(today,-12),nation:'FRA',playedIds:[a,...others.slice(0,14)],completed:true});
  const P=id=>club.players.find(p=>p.id===id);
  P(a).condition=90;P(c).condition=60;P(b).injury=3;P(d).injury=0;P(d).suspension=2;
  SD.noterBlessures(S,{fixtureId:'test-1',nation:'FRA',date:shift(today,-3)},[{id:b,semaines:3}]);
  return {a,b,c,d,seed:S.national.career.seed};})())`));
 // La carrière internationale du moteur (international-native.cjs) réécrit S.national après une commande : le rassemblement
 // inventé ici est lu directement dans la VM.
 const retour = (playerId, choix) => h.run(`SD.execute('doublon_retour',${JSON.stringify({ playerId, choix })})`);
 const p = project(h), r = Object.fromEntries(p.retours.map(x => [x.id, x]));
 assert.deepEqual(Object.keys(r).sort(), [ids.a, ids.b, ids.c, ids.d].sort());
 // Minutes : seul le test du rassemblement compte (pas celui d'avant), même calcul qu'international-native.cjs.
 const row = { fixtureId: 'test-1', playedIds: JSON.parse(h.run('JSON.stringify(S.national.career.appearances.find(r=>r.fixtureId==="test-1").playedIds)')) };
 const attendu = new Map(module_.factory().minutesSelection(row, 'selection|' + ids.seed + '|test-1|FRA'));
 assert.equal(r[ids.a].minutes, attendu.get(ids.a));
 assert.equal(r[ids.c].minutes, attendu.get(ids.c));
 assert.equal(r[ids.a].matchs, 1);
 assert.equal(r[ids.a].etat, 'frais');
 assert.equal(r[ids.c].etat, 'use');
 assert.equal(r[ids.b].etat, 'blesse');
 assert.equal(r[ids.b].blesseEnSelection, true);
 assert.deepEqual(r[ids.b].choixPossibles, ['repos']);
 assert.equal(h.run(`SD.blesseEnSelection(S,${JSON.stringify(ids.b)}).fixtureId`), 'test-1');
 assert.deepEqual(p.blessesEnSelection, [ids.b]);
 // Rien n'est imposé : aucun choix par défaut ; seul le blessé arrête l'avance.
 assert.equal(r[ids.a].choix, null);
 assert.deepEqual(p.arret, { raison: 'retour', playerIds: [ids.b] });
 assert.throws(() => retour(ids.b, 'xv'), /blessé/);
 retour(ids.b, 'repos');
 assert.equal(project(h).arret, null);
 assert.equal(h.run(`[...S.lineup,...S.reserves].includes(${JSON.stringify(ids.b)})`), false, 'repos : hors de la feuille');
 // XV : le joueur hors feuille entre parmi les titulaires ; banc : parmi les remplaçants.
 retour(ids.c, 'xv');
 assert.equal(h.run(`S.lineup.includes(${JSON.stringify(ids.c)})`), true);
 retour(ids.c, 'banc');
 assert.equal(h.run(`S.reserves.includes(${JSON.stringify(ids.c)})&&!S.lineup.includes(${JSON.stringify(ids.c)})`), true);
 assert.equal(project(h).retours.find(x => x.id === ids.c).choix, 'banc');
 // Suspendu pendant le rassemblement : seulement le repos, jamais sur la feuille ; il n'arrête pas l'avance.
 assert.equal(r[ids.d].etat, 'suspendu');
 assert.deepEqual(r[ids.d].choixPossibles, ['repos']);
 assert.throws(() => retour(ids.d, 'xv'), /indisponible/);
 assert.throws(() => retour(ids.d, 'banc'), /indisponible/);
 assert.ok(!p.arret.playerIds.includes(ids.d));
 retour(ids.d, 'repos');
 assert.equal(h.run(`[...S.lineup,...S.reserves].includes(${JSON.stringify(ids.d)})`), false, 'suspendu : hors de la feuille');
 // Le XV type ignore les suspendus : un suspendu absent n'est jamais compté titulaire manquant.
 const titulaire = h.run(`(()=>{const c=S.national.career.callups;c.push({nation:'FRA',competitionId:'y',from:'2099-01-01',through:'2099-01-02',playerIds:[${JSON.stringify(ids.d)}]});
  try{return SD.absents(S,{id:'x',date:'2099-01-01'}).joueurs.find(j=>j.id===${JSON.stringify(ids.d)}).titulaire;}finally{c.pop();}})()`);
 assert.equal(titulaire, false);
 assert.doesNotThrow(() => h.run('validateCareer(S)'));
});

test('choix du staff : aucun maillot vide tant qu’un joueur peut le porter, un arrière en 15', () => {
 const etat = h => JSON.parse(h.run(`JSON.stringify((()=>{const club=S.clubs[S.club],slots=[...S.lineup,...S.reserves],on=new Set(slots.filter(Boolean));
  const libres=club.players.filter(p=>!on.has(p.id)&&!p.injury&&!(p.suspension>0)&&(p.age||18)>=18&&!CDWorldCareer.clubReleaseOn(S,p.id,fixture.date)&&clubMatchEligible(p));
  const vides=[...Array(23).keys()].filter(k=>!slots[k]&&libres.some(p=>k<15?slotEligible(p,k):benchEligible(p,k-15)));
  const n15=club.players.find(p=>p.id===slots[14]);
  const arriere=club.players.some(p=>p.fam===8&&!p.injury&&!(p.suspension>0)&&!CDWorldCareer.clubReleaseOn(S,p.id,fixture.date)&&clubMatchEligible(p));
  return {vides,n15:n15?.fam,arriere};})())`));
 for (const mode of ['staff', 'frais', 'jeunes']) {
  const h = world();
  call(h, 6);
  // Feuille laissée presque vide, arrière sur le banc : le cas vu en jeu.
  h.run(`(()=>{const fb=S.clubs[S.club].players.filter(p=>p.fam===8&&!p.injury&&!CDWorldCareer.clubReleaseOn(S,p.id,fixture.date))[0];
   S.lineup=S.lineup.map(()=>null);S.reserves=S.reserves.map(()=>null);if(fb)S.reserves[7]=fb.id;})()`);
  h.command('doublon_staff', { fixtureId: h.run('fixture.id'), mode });
  const e = etat(h);
  assert.deepEqual(e.vides, [], mode + ' : aucun maillot vide');
  if (e.arriere) assert.equal(e.n15, 8, mode + ' : un arrière en 15');
  assert.doesNotThrow(() => h.run('validateCareer(S)'));
 }
});

test('retour : un choix « XV » ou « Banc » n’est jamais chassé par le suivant ni par « Suivre le staff »', () => {
 const h = world();
 // Deux deuxièmes ligne reviennent : un seul maillot de leur poste sur le banc (19).
 const ids = JSON.parse(h.run(`JSON.stringify((()=>{const gone=S.clubs[S.club].players.filter(p=>p.fam===2&&!p.injury&&!p.suspension).slice(0,3).map(p=>p.id);
  S.national.career.callups.push({nation:'FRA',competitionId:'nations-championship-2026',from:shift(today,-14),through:shift(today,-1),playerIds:gone});
  const on=new Set(gone);S.lineup=S.lineup.map(x=>on.has(x)?null:x);S.reserves=S.reserves.map(x=>on.has(x)?null:x);
  return gone;})())`));
 const banc = () => JSON.parse(h.run('JSON.stringify(S.reserves)'));
 h.command('doublon_retour', { playerId: ids[0], choix: 'banc' });
 h.command('doublon_retour', { playerId: ids[1], choix: 'banc' });
 assert.ok(banc().includes(ids[0]) && banc().includes(ids[1]), 'les deux restent au banc');
 h.command('doublon_retour', { staff: true });
 assert.ok(banc().includes(ids[0]) && banc().includes(ids[1]), '« Suivre le staff » respecte les deux choix');
 assert.doesNotThrow(() => h.run('validateCareer(S)'));
});

test('minutes recalculées à l’identique d’international-native.cjs', () => {
 const source = fs.readFileSync(path.join(__dirname, '../native/engine/international-native.cjs'), 'utf8');
 const empreinte = /const empreinte = (text => \{[^\n]*\});/.exec(source)[1];
 const corps = /function minutesSelection\(row, cle\) \{([\s\S]*?)\n  \}/.exec(source)[1];
 const original = new Function('row', 'cle', `const empreinte = ${empreinte};${corps}`);
 const ours = module_.factory().minutesSelection;
 for (let n = 15; n <= 23; n++) for (let k = 0; k < 6; k++) {
  const row = { playedIds: Array.from({ length: n }, (_, i) => `j${k}-${i}`) }, cle = `selection|${k * 7919}|fx-${k}|FRA`;
  assert.deepEqual(ours(row, cle), original(row, cle));
 }
});

test('liste des 33 : 2 feuilles JIFF au plus par joueur JIFF qui souffle', () => {
 const credit = on => {
  const h = world(on);
  return JSON.parse(h.run(`JSON.stringify((()=>{const club=S.clubs[S.club],J=CDJiff,D=nativeSystems.domain('doublons');
   const sheet=new Set([...S.lineup,...S.reserves]);
   const p=club.players.find(q=>!sheet.has(q.id)&&!q.injury&&!q.suspension&&J.isJiff(S,q)&&clubMatchEligible(q));
   S.doublons.ids=[p.id,...S.doublons.ids.filter(x=>x!==p.id)].slice(0,33);
   const totals=[];
   for(let i=0;i<3;i++){S.jiff.lastCount=null;J.beforeWeek(S);totals.push(S.jiff.counts[S.club][1]);}
   return {totals,used:S.semaineDoublon?.jiff?.used?.[p.id]??0};})())`));
 };
 const off = credit(false), on = credit(true);
 const step = t => t.map((x, i) => x - (i ? t[i - 1] : 0));
 assert.equal(off.used, 0);
 assert.deepEqual(step(on.totals).map((x, i) => x - step(off.totals)[i]), [1, 1, 0], 'deux feuilles créditées, pas une troisième');
 assert.equal(on.used, 2);
 const h = world(true);
 h.run('S.jiff.lastCount=null;CDJiff.beforeWeek(S)');
 assert.doesNotThrow(() => h.run('validateCareer(S)'));
});

test('marque du journal : écrite seulement avec l’option d’essai', () => {
 const h = world(true);
 const journal = () => { const lines = []; const walk = d => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const f = path.join(d, e.name); if (e.isDirectory()) walk(f); else if (e.name === 'journal-actions.jsonl') lines.push(...fs.readFileSync(f, 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => typeof l.c === 'string')); } }; walk(h.dataDir); return lines; };
 const before = journal().length;
 h.command('set_player_role', { playerId: h.run('S.clubs[S.club].players[0].id'), roleId: null });
 const lines = journal();
 if (lines.length > before) {
  assert.equal(lines.at(-1).semaineDoublon, true);
  h.ctx.nativeSemaineDoublon = false;
  h.command('set_player_role', { playerId: h.run('S.clubs[S.club].players[0].id'), roleId: null });
  const last = journal().at(-1);
  assert.equal(last.semaineDoublon, undefined, 'le jeu n’écrit pas la marque');
 }
 // Option absente (le jeu) : la marque est éteinte.
 const { createBridge } = require('../native/engine/worker.cjs');
 const os = require('node:os');
 const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-doublon-'));
 const bridge = createBridge({ dataDir: dir, seed: 1, testVm: true });
 try { assert.equal(bridge.vm.ctx.nativeSemaineDoublon, false); }
 finally { bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); }
});
