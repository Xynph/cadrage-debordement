'use strict';
// MESURE TEMPORAIRE (retirée avant relecture) : textes vus par le joueur sur une demi-saison Monde jouée jour par jour.
const zlib = require('node:zlib');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
if (!process.env.CD_VARIETE_CLUB) {
  const { spawn } = require('node:child_process'); let reste = 3, code = 0;
  for (const c of [29, 102, 60]) { const e = spawn(process.execPath, [__filename], { env: { ...process.env, CD_VARIETE_CLUB: String(c) }, stdio: 'inherit' });
    e.on('exit', k => { code = code || k; if (!--reste) process.exit(code); }); }
  return;
}
const CLUB = Number(process.env.CD_VARIETE_CLUB);
const debut = Date.now(), LIMITE = Number(process.env.CD_VARIETE_MIN || 27) * 60000;
const out = { jours: [], presse: [], causeries: [], matchs: [], conversations: [] };
const copie = x => JSON.parse(JSON.stringify(x ?? null));
const petit = m => { // ce que lisent Gabi et « Ce soir »
  const own = m.club.id, f = x => x && (x.home?.id === own || x.away?.id === own);
  const cote = c => c && ({ id: c.id, name: c.name, abbr: c.abbr, rank: c.rank, played: c.played, standingsOpen: c.standingsOpen });
  const fix = x => x && ({ ...x, home: cote(x.home), away: cote(x.away) });
  const s = m.selection || {}, cs = m.clubLife?.clubStrategy || {};
  return copie({ club: { id: own, name: m.club.name, rank: m.club.rank, cash: m.club.cash }, meta: m.meta, next: fix(m.next), gabi: m.gabi, finance: { cash: m.finance?.cash },
    calendar: (m.calendar || []).filter(f).map(fix).slice(0, 60), calendarPlanning: { today: m.calendarPlanning?.today },
    history: (m.history || []).filter(h => h.pair?.includes(own)).slice(-12),
    league: (m.league || []).map(r => ({ id: r.id, name: r.name, abbr: r.abbr, played: r.played, points: r.points, rank: r.rank })),
    selection: { valid: s.valid, slots: s.slots, fatigue: s.fatigue, advice: s.advice, quota: s.quota, vacant: s.vacant }, decisions: { recruitment: { places: m.decisions?.recruitment?.places, needs: m.decisions?.recruitment?.needs } },
    squad: (m.squad || []).map(p => ({ id: p.id, name: p.name, age: p.age, injury: p.injury, condition: p.condition, suspension: p.suspension, contractEnd: p.contractEnd, rating: p.rating, physicalLoad: p.physicalLoad, position: p.position, pos: p.pos, family: p.family })),
    clubLife: { clubMail: { pointCrise: m.clubLife?.clubMail?.pointCrise }, doublons: { applies: false }, matchNotes: { joueurs: Object.fromEntries(Object.entries(m.clubLife?.matchNotes?.joueurs || {}).map(([k, v]) => [k, { forme: v.forme }])) },
      clubStrategy: { board: { risks: cs.board?.risks }, finance: { facility: cs.finance?.facility, weeklyIncome: cs.finance?.weeklyIncome, weeklyCosts: cs.finance?.weeklyCosts, weeklyWages: cs.finance?.weeklyWages } } } });
};
const jeu = ouvrir({ testVm: true, simulation: true, seed: 4242 + CLUB });
const vrai = jeu.call;
let dernier = null, fin = '';
const presse = m => { const p = m?.clubLife?.press, c = p?.conference; if (!c?.available || !c.questions?.length) return;
  const cle = JSON.stringify([m.meta.calendarToday, p.context?.slot, c.invitationId]); if (out.presse.some(x => x.cle === cle)) return;
  out.presse.push({ cle, date: m.meta.calendarToday, contexte: p.context, questions: c.questions.map(q => ({ id: q.id, theme: q.theme, question: q.question, joueur: q.player, relance: !!q.followUp, answers: q.answers.map(a => a.text) })) }); };
try {
  const poignee = jeu.bridge.handle.bind(jeu.bridge); jeu.bridge.handle = x => { const r = poignee(x); if (r.ok && r.model) presse(r.model); return r; };
  let m = creer(jeu, CLUB), matchs = 0, jour = '';
  const voir = x => { m = x; dernier = m; presse(m); };
  voir(m);
  const parler = () => {
    for (let k = 0; k < 4; k++) {
      const s = m.clubLife?.matchTalks?.scene; if (!s) return;
      const o = s.options.find(x => x.gabi) || s.options[(matchs + k) % 6];
      const l = m.live;
      voir(vrai('match_talk_decide', { key: s.key, phase: s.phase, choiceId: o.id, audience: 'group', playerIds: [] }));
      const d = m.clubLife.matchTalks.scene?.decision;
      out.causeries.push({ date: m.meta.calendarToday, key: s.key, phase: s.phase, contexte: s.context, options: s.options, choix: o.id, dit: d?.text, reactions: (d?.reactions || []).map(r => r.etat), meteo: l?.meteo, minute: l?.minute });
      voir(vrai('match_talk_continue', { key: s.key, phase: s.phase }));
    }
  };
  while (matchs < 15 && Date.now() - debut < LIMITE) {
    voir(jeu.reglerSaufPresse(m)); voir(jeu.regler(m));
    if (m.meta.phase === 'ended') break;
    if (m.meta.calendarToday !== jour) { jour = m.meta.calendarToday; out.jours.push({ match: false, m: petit(m) }); }
    if (!(m.meta.calendarCadence?.matchReady && m.next)) { voir(vrai('advance_day', { fromDate: jour })); continue; }
    if (!m.selection.valid) voir(vrai('auto_lineup'));
    if (!m.selection.valid) voir(vrai('promote_cover', { confirmed: true }));
    const avantCoup = m; const d = jeu.brut('begin_match'); if (!d.ok) { fin = 'begin ' + d.error; if (!jeu.bridge.vm.run('S.trained')) voir(vrai('train')); voir(jeu.regler(vrai('snapshot'))); voir(vrai('auto_lineup')); voir(vrai('begin_match')); } else voir(d.model);
    const m0 = avantCoup; const rec = { date: jour, fixture: copie(m.next)?.id, pair: null, fil: [], avis: [], pourquoi: null, recit: null, journal: null };
    const vus = new Set(), avis = new Set();
    const lire = () => { const D = m.live?.direct || {}; rec.camp = D.camp;
      for (const x of [...(D.fil || []), ...(D.reperes || [])]) { const k = x.i + '|' + (x.phrase || x.texte || ''); if (!vus.has(k)) { vus.add(k); rec.fil.push([x.i, x.kind, x.minute ?? x.horloge, x.texte || '', x.phrase || '']); } }
      for (const p of m.live?.pilotage?.staff?.propositions || []) { const k = p.axe + p.valeurLabel + p.raison; if (!avis.has(k)) { avis.add(k); rec.avis.push([m.live.minute, p.axe, p.valeurLabel, p.raison]); } }
      if (D.pourquoi) rec.pourquoi = copie(D.pourquoi); if (D.recit) rec.recit = copie(D.recit); };
    rec.motGabi = copie(m0.clubLife?.avantMatch?.gabi); rec.cles = [Object.keys(m.live || {}), Object.keys(m.live?.direct || {}), Object.keys(m.live?.pilotage || {})];
    for (let t = 0; t < 600 && m.live && !m.live.finished; t++) {
      if (m.clubLife?.matchTalks?.scene) { parler(); continue; }
      if (m.live.paused) voir(vrai('pause', { paused: false }));
      const r = jeu.brut('tick', { steps: 8 }); if (!r.ok) { voir(vrai('delegate')); break; }
      voir(r.model); lire();
    }
    lire(); parler(); lire();
    if (m.live) { voir(vrai('finish_round')); parler(); }
    rec.cesoir = petit(m); out.matchs.push(rec); matchs++;
    console.log(CLUB + ' match ' + matchs + ' ' + jour + ' ' + Math.round((Date.now() - debut) / 1000) + ' s, ticks ok, fil ' + rec.fil.length);
  }
} catch (e) { fin = String(e && e.stack || e).slice(0, 1500); }
console.log(CLUB + ' FIN ' + (fin || 'ok') + ' jours ' + out.jours.length + ' matchs ' + out.matchs.length + ' presse ' + out.presse.length);
const b = zlib.brotliCompressSync(Buffer.from(JSON.stringify(out)), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9, [zlib.constants.BROTLI_PARAM_LGWIN]: 24 } });
const dossier = process.env.CD_VARIETE_SORTIE || process.env.RUNNER_TEMP + '/resultats';
require('node:fs').mkdirSync(dossier, { recursive: true });
for (let i = 0; i * 900000 < b.length; i++) require('node:fs').writeFileSync(dossier + '/variete-' + CLUB + '-' + i + '.br', b.subarray(i * 900000, (i + 1) * 900000));
console.log('octets ' + b.length);
jeu.fermer();
