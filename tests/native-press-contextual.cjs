'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const press = require('../native/engine/press.cjs');

const context = vm.createContext({
  libelleSaison: require('../dist/season-label.js').libelleSaison,
  CDNativeHeadless: true,
  save() {},
  render() {},
  Math: Object.assign(Object.create(Math), {
    random() { throw Error('La conférence doit être déterministe'); },
  }),
  CDFranceCompetition: {
    userFixture(state) { return state.franceMode.fixture ?? null; },
    ranked(state, id) {
      return state.clubs.filter(club => state.franceMode.leagues[id]?.members.includes(club.id));
    },
  },
});
const run = expression => vm.runInContext(expression, context);
const read = expression => JSON.parse(run('JSON.stringify(' + expression + ')'));

for (const file of press.files) {
  run(fs.readFileSync(path.join(__dirname, '../dist', file), 'utf8'));
}

run(`
  const api = (${press.factory.toString()})();
  const clubs = Array.from({length:30},(_,id)=>({id,name:'Club '+id,players:[]}));
  clubs[26].name='Saint-Lys';
  clubs[28].name='Béziers';
  clubs[29].name='Le Stade des Pins';
  const initial = JSON.stringify({
    season:2, round:12, club:29, morale:68, trust:65, live:null, phase:'league',
    clubs, history:[],
    franceMode:{version:1,week:12,leagues:{elite:{members:[29,28,26],schedule:[]},accession:{members:[0,1],schedule:[]}}}
  });
  let S = JSON.parse(initial);
`);

const conference = () => read('api.project().conference.questions');
const theme = (questions, name) => {
  const question = questions.find(q => q.theme === name);
  assert.ok(question, 'Question attendue sur ' + name);
  return question;
};
const factsText = q => [q.question, ...q.answers.map(a => a.text)].join('\n');
const identity = qs => qs.map(q => [
  q.id, q.journalist.id, q.answers.map(a => [a.id, a.tone, a.effects]),
]);

const generic = conference();
assert.doesNotMatch(factsText(theme(generic, 'avant_match')), /Saint-Lys|Béziers/);
assert.doesNotMatch(factsText(theme(generic, 'attaque')), /gagnent la ligne|12[–-]17/);

// A bank prompt about a youngster is not a recorded breakthrough event.
run(`S.clubs[29].players=[{id:'young-own',name:'Mathis du Club',age:19}];
  S.clubs[28].players=[{id:'young-away',name:'Jules Adverse',age:18}];`);
const youth = theme(conference(), 'joueurs');
assert.match(youth.question, /place|jeunes|formation/i);
assert.doesNotMatch(factsText(youth), /Mathis du Club|Jules Adverse|éclosion|sujet|thème|imperfections/i,
  'Le simple âge d’un joueur ne prouve pas une éclosion et ne doit pas lui attribuer l’événement');
assert.match(youth.answers.find(a=>a.id==='r0').text, /réception|passe|défense|soutien/i);
assert.doesNotMatch(youth.answers.map(a=>a.text).join('\n'), /sera titulaire|il jouera|je le titulariserai/i);
run('S=JSON.parse(initial)');

// The native projection receives canonical questions for each reachable topic.
// Topic eligibility remains the existing engine's responsibility.
run('const normalPreparation=CDV60RichPress;');
for(const requestedTheme of ['avant_match','attaque','defense','joueurs','supporters','calendrier','carriere',
 'direction','crise','vestiaire','rotation','blessures','classement','phase_finale','formation']){
 context.requestedTheme=requestedTheme;
 run(`CDV60RichPress={...normalPreparation,prepare(s){return CDPressQuestionBank.pick({season:s.season,
   week:s.franceMode.week,seed:s.club,count:2,context:{themes:[requestedTheme]}});}};`);
 const prepared=read('CDV60RichPress.prepare(S)'),presented=conference();
 const choices=questions=>questions.map(q=>[q.id,q.journalist.id,q.answers.map(a=>[a.id,a.tone])]);
 assert.deepEqual(choices(presented),choices(prepared),'Les libellés conservent les choix et leurs tons');
 for(const q of presented){
  assert.equal(new Set(q.answers.map(a=>a.text)).size,5);
  for(const answer of q.answers){
   assert.ok(answer.text.length>30&&answer.text.length<=600);
   assert.doesNotMatch(answer.text,/sur «|sujet [«"]|thème [«"]|chantier «/i,requestedTheme+' / '+answer.id);
  }
 }
}
run('CDV60RichPress=normalPreparation;');

// Every training-bank variant must remain a general policy question when no
// individual training event is available, including the arrival invitation.
const trainingBank=read("CDPressQuestionBank.questions.filter(q=>q.theme==='formation')");
assert.equal(trainingBank.length,20);
let trainingVariants=0;
for(const source of trainingBank){
 for(let variant=0;variant<source.variants.length;variant++){
  context.trainingSource=source;
  context.trainingVariant=variant;
  run(`CDV60RichPress={...normalPreparation,prepare(s){
   const samples=CDPressQuestionBank.pick({season:s.season,week:s.franceMode.week,seed:s.club,
    count:2,context:{themes:['formation']}});
   return [{...trainingSource,question:trainingSource.variants[trainingVariant],
    variant:trainingVariant,journalist:samples[0].journalist},samples[1]];
  }};`);
  const q=conference()[0];
  assert.match(q.question,/jeunes|formation/i,source.id+' / variante '+variant);
  assert.doesNotMatch(q.question,/\bson\b|\bsa\b|\bses\b|\bcet\b|\bil\b|premier match|titularisation|espoir|prêt|«/i,
   source.id+' / variante '+variant+' : aucun joueur ou événement ne doit être présupposé');
  assert.deepEqual([q.id,q.answers.map(a=>[a.id,a.tone])],
   [source.id,source.answers.map(a=>[a.id,a.tone])]);
  assert.equal(q.answers.length,5);
  trainingVariants++;
 }
}
assert.equal(trainingVariants,20);
run('CDV60RichPress=normalPreparation;');

run(`
  S.franceMode.fixture={pair:[26,29],phase:'barrage',week:12};
  S.history=[
    {season:2,week:11,pair:[28,29],score:[17,12]},
    {season:2,week:12,pair:[0,1],score:[55,54]},
    {season:2,week:13,pair:[26,29],score:[91,90]},
    {season:1,week:11,pair:[26,29],score:[88,89]},
  ];
`);
const snapshot = run('JSON.stringify(S)');
const grounded = conference();
assert.deepEqual(identity(grounded), identity(generic), 'Les faits ne modifient ni les choix disponibles ni leurs effets');
assert.deepEqual(conference(), grounded);
assert.equal(run('JSON.stringify(S)'), snapshot, 'La projection ne modifie pas la carrière');
const next = theme(grounded, 'avant_match');
assert.match(next.answers.map(a => a.text).join('\n'), /Saint-Lys/);
assert.match(factsText(next), /barrage/i);
const attack = theme(grounded, 'attaque');
assert.match(attack.answers.find(a => a.id === 'r1').text, /Béziers/);
assert.match(factsText(attack), /12[–-]17/);
assert.doesNotMatch(factsText(attack), /17[–-]12|55[–-]54|90[–-]91|89[–-]88/);
assert.match(attack.answers.find(a => a.id === 'r1').text, /j.assume/i);
assert.equal(new Set(attack.answers.map(a => a.text)).size, 5);
assert.match(attack.answers.find(a => a.id === 'r1').text, /sortir au pied/i);
run('S.history[0].score=[12,17]');
assert.match(theme(conference(), 'attaque').answers.find(a=>a.id==='r1').text, /vérifier les soutiens/i);
run('S.history[0].score=[12,12]');
assert.match(theme(conference(), 'attaque').answers.find(a=>a.id==='r1').text, /transformer les possessions/i);
run('S=' + snapshot);

run('S.franceMode.fixture=null');
assert.doesNotMatch(factsText(theme(conference(), 'avant_match')), /Saint-Lys|barrage/i);
run('S=' + snapshot);
run('S.club=0; S.history = S.history.filter(r=>r.pair.includes(29))');
assert.doesNotMatch(factsText(theme(conference(), 'attaque')), /Béziers|12[–-]17/);

run(`
  S=JSON.parse(initial);
  S.morale=35;
  S.clubs[29].players=[
    {id:'a',name:'Mathis Rétabli',injury:0},
    {id:'b',name:'Élodie Soubeyran',injury:2},
  ];
  S.clubs[28].players=[{id:'c',name:'Baptiste Adverse',injury:3}];
`);
const injury = theme(conference(), 'blessures');
assert.match(injury.answers.map(a => a.text).join('\n'), /Élodie Soubeyran/);
assert.doesNotMatch(factsText(injury), /Mathis Rétabli|Baptiste Adverse|2 semaines|deux semaines/);
run('S.clubs[29].players[1].injury=0');
assert.doesNotMatch(factsText(theme(conference(), 'blessures')), /Élodie Soubeyran/);

run('S=' + snapshot);
const individual=theme(grounded,'joueurs');
context.oldYouthReply='Le sujet « éclosion d’un jeune » révèle des imperfections qu’il faut accepter de travailler.';
context.oldYouthSource=read('CDPressQuestionBank.questions').find(q=>q.theme==='joueurs'&&q.id!==individual.id).id;
context.oldYouthReporter=individual.journalist;
run(`S.pressConference={version:1,history:[{id:oldYouthSource,season:2,week:11,club:29,answerId:'r1',
  questionText:'Quel rôle pour les jeunes ?',answerText:oldYouthReply,
  journalist:{id:oldYouthReporter.id,name:oldYouthReporter.name,outlet:oldYouthReporter.outlet}}]};api.validate(S);`);
const oldYouthFollow=theme(conference(),'joueurs');
assert.equal(oldYouthFollow.followUp.quote,context.oldYouthReply,'Une ancienne réponse citée reste littérale');
assert.ok(oldYouthFollow.question.includes(context.oldYouthReply));
assert.doesNotMatch(oldYouthFollow.answers.map(a=>a.text).join('\n'),/sujet|éclosion|imperfections/i);
run('S=' + snapshot);
context.payload = {
  context: read('api.project().context'),
  answers: grounded.map(q => ({questionId:q.id, answerId:'r1'})),
};
context.tones = context.payload.answers.map(a => a.answerId);
run('const canonical=JSON.parse(JSON.stringify(S)); CDV60RichPress.apply(canonical,tones);');
run("api.execute('press_conference',payload); api.validate(S)");
for (const key of ['pressPeople', 'pressRelations', 'morale', 'trust']) {
  assert.deepEqual(read('S.' + key), read('canonical.' + key));
}
const saved = run('JSON.stringify(S)');
run('S=JSON.parse(' + JSON.stringify(saved) + '); api.validate(S);');
for (const q of grounded) {
  const history = read('api.project().history').find(h => h.id === q.id);
  assert.equal(history.question, q.question);
  assert.equal(history.answer, q.answers.find(a => a.id === 'r1').text);
}
run('S.pressConference.history.forEach(h=>{delete h.questionText;delete h.answerText}); api.validate(S)');
assert.ok(read('api.project().history').every(h => h.answer === null && h.question === null));
// Idée FM27 n° 27 (choix de Léo, 23/11/2026) : chaque question vise un vrai joueur choisi selon l'actualité, jamais au
// hasard, et la réponse agit sur le moral (satisfaction) de CE joueur, pas de Gabi.
run('S=' + snapshot);
run(`S.satisfactionVersion=1;
  globalThis.ensureSatisfaction=p=>p.satisfaction||(p.satisfaction={version:1,score:65,season:S.season,baseline:0,promise:null,history:[]});
  S.clubs[29].players=[
   {id:'cadre',name:'Paul Cadre',age:29,rating:80,pos:'Centre'},
   {id:'forme',name:'Hugo Forme',age:26,rating:70},
   {id:'recrue',name:'Léo Recrue',age:25,rating:72,joinedSeason:2},
   {id:'jeune',name:'Tom Jeune',age:20,rating:60},
   {id:'meforme',name:'Max Méforme',age:27,rating:68},
   {id:'blesse',name:'Noé Blessé',age:28,rating:75,injury:3}];
  S.matchNotes={joueurs:{forme:{s:[],f:[80,82,85]},jeune:{s:[],f:[62,66]},meforme:{s:[],f:[50,55,52]}}};`);
const visees = conference();
assert.ok(visees.length >= 2 && visees.every(q => q.player && q.player.name), 'Chaque question vise un joueur');
assert.equal(new Set(visees.map(q => q.player.id)).size, visees.length, 'Un joueur différent par question');
for (const q of visees) {
  assert.ok(['blesse','forme','recrue','jeune','meforme','cadre'].includes(q.player.news));
  assert.equal(q.player.id, q.player.news, 'Joueur choisi selon son actualité : ' + q.player.id);
  // Le joueur n'est nommé que si la question parle de lui (blessé nommé, jeune sur une question de jeunes).
  const parle = q.theme === 'blessures' && q.player.news === 'blesse' || q.player.news === 'jeune' && (q.theme === 'formation' || q.id.startsWith('joueurs-0-'));
  if (parle) assert.ok(q.question.includes(q.player.name), 'La question nomme le joueur');
  else assert.ok(!q.question.includes(q.player.name), 'Pas d’accroche sans rapport : ' + q.question);
  assert.ok(q.answers.every(a => Number.isInteger(a.effects.player)), 'Effet sur le moral du joueur projeté');
}
const avant = Object.fromEntries(visees.map(q => [q.player.id, read(`S.clubs[29].players.find(p=>p.id==='${q.player.id}').satisfaction?.score??65`)]));
context.payload = {context: read('api.project().context'), answers: visees.map(q => ({questionId:q.id, answerId:'r2'}))};
run("api.execute('press_conference',payload); api.validate(S)");
const bilan = read('S.pressConference.lastOutcome.players');
assert.equal(bilan.length, visees.length);
for (const q of visees) {
  const e = bilan.find(x => x.id === q.player.id), apres = read(`S.clubs[29].players.find(p=>p.id==='${q.player.id}').satisfaction.score`);
  assert.equal(e.before, avant[q.player.id]);
  assert.equal(apres - avant[q.player.id], q.answers.find(a => a.id === 'r2').effects.player, 'Moral du joueur = effet projeté');
  assert.ok(e.delta < 0, 'Réponse agressive : moral du joueur en baisse');
}
run('delete globalThis.ensureSatisfaction');

console.log('Presse contextuelle : calendrier, résultat orienté, indisponibilité, effets et archives exactes PASS.');
