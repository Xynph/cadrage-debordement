'use strict';
// Moral du vestiaire sur une vraie saison Monde, avant et après la règle « le moral suit les résultats » (moral-vestiaire.cjs).
// Jour par jour, règles de la vraie partie, matchs confiés au staff, conférences tenues selon --presse. Lecture seule : aucun
// tirage de la carrière ajouté. Usage (≈ 1,5 Go, une à la fois sur 8 Go) :
//   node --max-old-space-size=3000 scripts/sonde-moral-vestiaire.cjs --graine 7 --club 29 [--ancien] [--sans-plafond] [--presse prudent|hasard|moral] [--sortie m.json]
//   node scripts/sonde-moral-vestiaire.cjs --tableau m1.json m2.json …
const fs = require('node:fs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const moyenne = v => v.length ? v.reduce((a, b) => a + b, 0) / v.length : 0, r1 = x => Math.round(x * 10) / 10;

function resume(r) {
  const S = r.semaines.filter(s => s.joues > 0), m = S.map(s => s.moral), ia = S.flatMap(s => s.ligue);
  const favoris = r.matchs.filter(x => Math.abs(x.ecart) >= 1), gagne = favoris.filter(x => Math.sign(x.marge) === Math.sign(x.ecart)).length;
  const F = r.semaines.at(-1);
  return { graine: r.graine, club: r.nom, regle: r.ancien ? 'avant' : 'après', presse: r.presse, bilan: F.bilan.join('-'), rang: F.rang, moralMoyen: r1(moyenne(m)), moyenJours: r1(moyenne(r.jours ?? [])), a100: r1(100 * moyenne((r.jours ?? []).map(x => +(x >= 100)))), des95: r1(100 * moyenne((r.jours ?? []).map(x => +(x >= 95)))), bas: Math.min(...m), haut: Math.max(...m),
    autresMoyen: r1(moyenne(ia)), autresBas: Math.min(...ia), autresHaut: Math.max(...ia), favori: r1(100 * gagne / favoris.length), confiance: F.trust, confianceBasse: Math.min(...S.map(s => s.trust)),
    conseil: r.renvoi, departs: r.departs, progression: Math.round(100 * (r.fin.niveau - r.debut.niveau)) / 100, blessures: r.blessures, finie: r.finie };
}
if (args[0] === '--tableau') {
  console.table(args.slice(1).map(f => resume(JSON.parse(fs.readFileSync(f, 'utf8')))));
  process.exit(0);
}

const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const GRAINE = Number(opt('--graine', 7)), CLUB = Number(opt('--club', 29)), PRESSE = opt('--presse', 'prudent'), ANCIEN = args.includes('--ancien'), SORTIE = opt('--sortie', null), SEMAINES = Number(opt('--semaines', Infinity));
const jeu = ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: GRAINE });
const run = src => jeu.bridge.vm.run(src), lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
if (args.includes('--sans-plafond')) run('globalThis.nativeAncienPlafondMoral=true;0');
if (ANCIEN) run('globalThis.nativeAncienMoralResultats=true;0');
let x = (GRAINE * 7919) >>> 0;
const alea = () => (x = (Math.imul(x, 1664525) + 1013904223) >>> 0) / 4294967296;
const poids = a => Object.values(a.effects || {}).reduce((n, v) => n + (Number.isFinite(v) ? Math.abs(v) : 0), 0);
const choix = q => PRESSE === 'hasard' ? q.answers[Math.floor(alea() * q.answers.length)]
  : PRESSE === 'moral' ? [...q.answers].sort((a, b) => (b.effects?.morale ?? 0) - (a.effects?.morale ?? 0))[0] : [...q.answers].sort((a, b) => poids(a) - poids(b))[0];
let conferences = 0;
const presse = model => {
  const p = model?.clubLife?.press, c = p?.conference;
  if (!c?.available || !c.questions?.length) return null;
  conferences++;
  return jeu.call('press_conference', { context: p.context, answers: c.questions.map(q => ({ questionId: q.id, answerId: choix(q).id })), ...(typeof c.invitationId === 'string' ? { invitationId: c.invitationId } : {}) });
};
// Rendez-vous du jour ; les conférences, elles, suivent --presse.
const regler = model => {
  for (let n = 0; n < 40; n++) {
    model = jeu.reglerSaufPresse(model);
    const scene = model?.clubLife?.clubMeetings?.scene, tenue = (scene?.kind === 'press' && !scene.completed) || model?.clubLife?.press?.context?.slot === 'apres' ? presse(model) : null;
    if (tenue) { model = tenue; const s = model?.clubLife?.clubMeetings?.scene; if (s?.completed) model = jeu.call('club_meeting_continue', { meetingId: s.id }); continue; }
    return jeu.regler(model);
  }
  throw Error('rendez-vous sans fin');
};
const veritable = jeu.regler, partie = { ...jeu, regler: m => regler(m) };
let model = veritable(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
const NIVEAUX = `(()=>{const o={},l=CDWorldCareer.leagueId(S,S.club);for(const c of S.clubs)if(CDWorldCareer.leagueId(S,c.id)===l){const n=c.players.map(p=>roleNote(p)*(p.injury>0?0:1)).sort((a,b)=>b-a).slice(0,20);o[c.id]=[n.reduce((a,b)=>a+b,0)/n.length,c.base];}return o;})()`;
const SEMAINE = `(()=>{const l=CDWorldCareer.leagueId(S,S.club),t=CDWorldCareer.rows(S,l),r=t.find(r=>r.clubId===S.club)||{};return {semaine:S.worldMode.week,date:CDWorldCareer.calendarToday(S),club:S.club,moral:S.morale,trust:S.trust,rang:t.findIndex(r=>r.clubId===S.club)+1,
 joues:S.history.filter(h=>h.pair.includes(S.club)).length,bilan:S.history.filter(h=>h.pair.includes(S.club)).reduce((n,h)=>{const i=h.pair.indexOf(S.club),d=h.score[i]-h.score[1-i];n[d>0?0:d<0?2:1]++;return n;},[0,0,0]),ligue:S.clubs.filter(c=>c.id!==S.club&&CDWorldCareer.leagueId(S,c.id)===l).map(c=>c.morale??75),
 blesses:S.clubs[S.club].players.filter(p=>p.injury>0).map(p=>p.id),cause:nativeSystems.domain('relationships').project?.()?.moraleCause?.texte??null};})()`;
const NIVEAU = `(()=>{const c=S.clubs[S.club],n=c.players.map(p=>roleNote(p)).sort((a,b)=>b-a).slice(0,23);return {niveau:n.reduce((a,b)=>a+b,0)/n.length,base:c.base};})()`;
const rapport = { graine: GRAINE, club: CLUB, nom: run('S.clubs[S.club].abbr'), ancien: ANCIEN, presse: PRESSE, semaines: [], jours: [], matchs: [], departs: 0, blessures: 0, debut: lire(NIVEAU) };
const t0 = Date.now(), vus = new Set(); let niveaux = lire(NIVEAUX), lus = 0, semaine = run('S.worldMode.week'), blesses = new Set();
const types = {};
const releve = () => {
  const s = lire(SEMAINE); rapport.semaines.push(s);
  for (const id of s.blesses) if (!blesses.has(id)) rapport.blessures++;
  blesses = new Set(s.blesses);
  for (const h of lire(`S.history.slice(${lus}).map(h=>({p:h.pair,s:h.score,n:!!h.neutral,ph:h.phase}))`)) {
    lus++; const a = niveaux[h.p[0]], b = niveaux[h.p[1]];
    if (a && b) rapport.matchs.push({ pair: h.p, ecart: a[0] - b[0], base: a[1] - b[1], marge: h.s[0] - h.s[1], neutre: h.n });
  }
  for (const m of lire('(S.clubMail?.mails||[]).map(m=>[m.id,m.type])')) if (!vus.has(m[0])) { vus.add(m[0]); types[m[1]] = (types[m[1]] ?? 0) + 1; }
  niveaux = lire(NIVEAUX);
};
const ecrire = () => {
  rapport.fin = lire(NIVEAU); rapport.renvoi = run("(S.renvoi?.etape??'aucun')+' / '+(S.renvoi?.renvois?.length??0)+' renvoi'"); rapport.courriers = types; rapport.conferences = conferences;
  rapport.departs = Object.entries(types).filter(([t]) => /depart|transfert_demande|envie/.test(t)).reduce((n, [, v]) => n + v, 0);
  rapport.finie = run('S.phase') === 'ended'; if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport));
};
for (let garde = 0; garde < 500 && run('S.phase') !== 'ended' && semaine < SEMAINES; garde++) {
  model = regler(model);
  if (run('S.phase') === 'ended') break;
  if (model.meta.calendarCadence?.matchReady && model.next) model = jouerLeMatch(partie, model);
  else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  rapport.jours.push(run('S.morale'));
  const w = run('S.worldMode.week');
  if (w !== semaine) { semaine = w; releve(); if (w % 5 === 0) { ecrire(); process.stderr.write(`g${GRAINE} c${CLUB} sem. ${w}, moral ${run('S.morale')}, ${Math.round((Date.now() - t0) / 1000)} s\n`); } }
}
releve(); ecrire();
console.log(JSON.stringify(resume(rapport)));
jeu.fermer();
