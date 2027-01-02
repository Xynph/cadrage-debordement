'use strict';
// node mes/attente.cjs <racine du code> <etat> <clics> <sortie.json> [--saison] [--prof dossier]
// Vrai moteur (processus à part, mêmes options que le jeu), « Continuer » comme l'envoie l'interface ; le reste est réglé entre deux clics.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), zlib = require('node:zlib'), { spawn, execFileSync } = require('node:child_process');
const [racine, etat, clics, sortie, ...reste] = process.argv.slice(2), R = path.resolve(racine);
const prof = reste.includes('--prof') ? path.resolve(reste[reste.indexOf('--prof') + 1]) : null; if (prof) fs.mkdirSync(prof, { recursive: true });
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-att-'));
const { createEncoder } = require(R + '/native/engine/model-delta.cjs'), delta = createEncoder();
const { settleClubMeetings } = require(R + '/tests/helpers/club-meetings.cjs');
const env = { ...process.env, CD_ENGINE_TIMING: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_GODOT_SEED: '7', ...(prof ? { CD_PROF_DIR: prof } : {}) };
const args = ['--max-old-space-size=2048', '--max-semi-space-size=32', ...(prof ? ['-r', path.join(__dirname, 'prof.cjs')] : []), R + '/native/engine/worker.cjs', '--events', '--data-dir', path.join(tmp, 'PrototypeGodot')];
const p = spawn(process.execPath, args, { env, stdio: ['pipe', 'pipe', 'pipe'] });
let model = null, rev = -1, id = 0, attente = null, morceaux = [], persist = null, derniere = 0, signalPret = null;
p.stderr.setEncoding('utf8'); p.stderr.on('data', t => { for (const l of t.split('\n')) { if (l.startsWith('CD_PROF')) { signalPret?.(); continue; } const m = /^CD_EVENT (.*)/.exec(l); if (m) { const e = JSON.parse(m[1]); if (e.event === 'persist') { if (e.state === 'started') persist = { d: performance.now() }; else { persist = { ...persist, f: performance.now(), etat: e.state }; } } } else if (l) process.stderr.write(l + '\n'); } });
p.stdout.on('data', b => { const k = b.indexOf(10); if (k < 0) { morceaux.push(b); return; } morceaux.push(b.subarray(0, k)); const t = Buffer.concat(morceaux); morceaux = [b.subarray(k + 1)]; attente?.(t); });
p.on('exit', c => { if (attente) { console.error('moteur arrêté', c); process.exit(1); } });
const dormir = ms => new Promise(r => setTimeout(r, ms));
async function echange(command, payload) {
  const t0 = performance.now(), fini = new Promise(r => { attente = r; });
  p.stdin.write(JSON.stringify({ id: ++id, command, payload, base: rev }) + '\n');
  const b = await fini; attente = null; const t1 = performance.now(), r = JSON.parse(b.toString()), t2 = performance.now();
  if (r.patch) { model = delta.apply(model, r.patch); rev = r.patch.rev; } else if (r.model) model = r.model;
  return { r, ms: t1 - t0, analyse: t2 - t1, octets: b.length };
}
const call = async (c, x = {}) => { const e = await echange(c, x); if (!e.r.ok) throw Error(c + ' : ' + e.r.error); return model; };
const presse = reste.includes('--presse') ? Number(reste[reste.indexOf('--presse') + 1]) : null;
const calme = async () => { if (presse !== null) return; for (let i = 0; i < 400; i++) { await dormir(50); if (!persist || persist.f) break; } await dormir(1300); };
async function reunions() { // settleClubMeetings est synchrone : rejoué pas à pas
  for (let n = 0; n < 200; n++) { let demande = null; const stop = Symbol(); try { settleClubMeetings(model, (c, x) => { demande = [c, x]; throw stop; }); } catch (e) { if (e !== stop) throw e; } if (!demande) return; await call(...demande); }
}
async function regler() {
  for (let n = 0; n < 30; n++) {
    await reunions(); const L = model.clubLife || {}, avant = id;
    for (const d of [...(L.reprise?.due || [])]) await call('reprise_decide', { decision: d, option: 'staff' });
    const c = L.press?.conference; if (c?.available && c.questions?.length && (L.press.mandatoryMail || L.press.context?.slot === 'apres')) await call('press_conference', { context: L.press.context, answers: c.questions.map(q => ({ questionId: q.id, answerId: (q.answers.find(a => a.tone === 'cautious') || q.answers[0]).id })), ...(typeof c.invitationId === 'string' ? { invitationId: c.invitationId } : {}) });
    const im = L.imprevus?.enCours ?? L.imprevus?.attente ?? L.imprevus; if (im?.id && im.choix?.length) { const e = await echange('imprevu_decider', { id: im.id, choix: (im.choix.find(x => x.conseille) || im.choix[0]).id }); if (!e.r.ok) console.log('imprevu', e.r.error); }
    const di = L.dilemmes?.enCours ?? L.dilemmes?.attente ?? L.dilemmes?.courant ?? L.dilemmes?.ouvert ?? L.dilemmes; if (di?.id && di.options?.length && di.etat === 'ouvert') { const e = await echange('dilemme_decider', { id: di.id, choix: di.options[0].id }); if (!e.r.ok) console.log('dilemme', e.r.error); }
    const ar = L.semaineDoublon?.arret; if (ar) { const e = ar.raison === 'retour' ? await echange('doublon_retour', { staff: true }) : await echange('doublon_staff', { fixtureId: ar.fixtureId ?? null }); if (!e.r.ok) console.log('doublon', e.r.error); }
    if (id === avant) return;
  }
}
const vu = []; let T0 = Date.now();
(async () => {
  // Carrière de l'état : exportée par un moteur de test, puis importée comme le ferait le joueur.
  if (etat === 'neuf') { await echange('snapshot', {}); await call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }); }
  else {
  const etatTexte = zlib.brotliDecompressSync(Buffer.concat(fs.readdirSync(path.dirname(etat)).filter(f => f.startsWith(path.basename(etat) + '.br')).sort().map(f => fs.readFileSync(path.join(path.dirname(etat), f)))));
  fs.writeFileSync(tmp + '/etat.json', etatTexte);
  execFileSync(process.execPath, ['--max-old-space-size=4000', '-e', `const {ouvrir}=require(${JSON.stringify(R + '/tests/helpers/carriere-monde.cjs')}),fs=require('fs');const j=ouvrir({testVm:true,partieJoueur:true,seed:7});j.call('new_career',{mode:'world-champ',club:29,feuille:'staff'});j.bridge.vm.reprendre(JSON.parse(fs.readFileSync(${JSON.stringify(tmp + '/etat.json')},'utf8')));const e=j.brut('export',{proof:true});if(!e.ok)throw Error(e.error);fs.writeFileSync(${JSON.stringify(tmp + '/export.json')},e.model.meta.exportText);j.fermer();`], { env: { ...process.env, CD_HARNAIS_FEUILLE_HISTORIQUE: '0' }, stdio: 'inherit' });
  if (reste.includes('--export')) fs.copyFileSync(tmp + '/export.json', reste[reste.indexOf('--export') + 1]);
  await echange('snapshot', {}); const im = await echange('import', { text: fs.readFileSync(tmp + '/export.json', 'utf8'), confirmed: true }); if (!im.r.ok) throw Error(im.r.error);
  console.log('import', Math.round(im.ms), 'ms', model.meta.calendarToday, model.club?.name);
  }
  await calme(); await regler(); await calme();
  const noter = async (type, c, x) => {
    persist = null; if (prof) { const pret = new Promise(r => { signalPret = r; }); p.kill('SIGUSR2'); await pret; }
    const de = model.meta.calendarToday, phase = model.meta.phase, tr = []; let e, charge = x, cumul = 0;
    const t0 = performance.now();
    for (;;) { e = await echange(c, charge); tr.push({ ms: Math.round(e.ms), t: e.r.timing }); { const c = JSON.stringify(model?.clubLife?.interclubMarket?.candidates ?? null); console.log('   entre clubs :', c.length, c === noter.der ? 'identique' : 'différent', JSON.stringify(e.r.timing?.memo), '\n   DIFF', e.r.timing?.diff ?? '', '\n   JOURS', vu.length === 12 || vu.length === 16 ? e.r.timing?.jours : ''); noter.der = c; } cumul += e.ms; if (!e.r.ok || !e.r.progress || e.r.patch) break; charge = { ...x, fromDate: e.r.progress.today }; }
    const a = model.meta.advanceUntilEvent, fin = performance.now(); if (presse !== null) await dormir(presse); else await calme();
    const l = { type, de, au: model.meta.calendarToday, phase, jours: a?.days ?? null, arret: a?.stop?.kind ?? null, sujet: a?.stop?.type ?? null, ok: e.r.ok, erreur: e.r.ok ? undefined : e.r.error, attente: Math.round(cumul), analyseNode: Math.round(e.analyse), octets: e.octets, sections: e.r.patch ? Object.entries({ ...e.r.patch.set, ...Object.fromEntries(Object.entries(e.r.patch.sub).flatMap(([k, v]) => Object.entries(v.set).map(([n, y]) => [k + '.' + n, y]))) }).map(([k, v]) => [k, JSON.stringify(v).length]).sort((p, q) => q[1] - p[1]).slice(0, 14) : [], tranches: tr, apres: persist?.f ? Math.round(persist.f - fin) : 0 };
    vu.push(l); console.log(type, l.de, '→', l.au, l.jours + ' j', l.arret + '/' + l.sujet, l.attente + ' ms', Math.round(l.octets / 1024) + ' Ko', 'après', l.apres, l.ok ? '' : l.erreur); return e.r.ok;
  };
  for (let n = 0, tours = 0; n < Number(clics) && tours < Number(clics) * 3; tours++) {
    await regler(); await calme();
    if (model.meta.phase === 'ended' && model.meta.canAdvanceSeason) { await noter('saison suivante', 'next_season', { confirmed: true }); n++; continue; }
    const cad = model.meta.calendarCadence;
    if (model.next && cad?.matchReady) {
      if (model.next.competitionId === 'amical') { await call('advance_day', { fromDate: model.meta.calendarToday }); continue; }
      if (!model.selection.valid) await call('auto_lineup'); if (!model.selection.valid) await call('promote_cover', { confirmed: true });
      let e = await echange('begin_match', {}); if (!e.r.ok) { console.log('begin', e.r.error); await regler(); await call('auto_lineup'); await call('begin_match'); }
      const passer = async () => { const s = model.clubLife?.matchTalks?.scene; if (s) await call('match_talk_continue', { key: s.key, phase: s.phase, skip: true }); };
      await passer(); await call('delegate'); await passer(); if (model.live) { await call('finish_round'); await passer(); } continue;
    }
    if (!await noter('continuer', 'advance_until_event', { fromDate: model.meta.calendarToday, budgetMs: 700, partial: true, stops: { messages: 'importants', blessures: 'titulaires', courrier: true, dejaLu: true } })) {
      const e = await echange('advance_day', { fromDate: model.meta.calendarToday }); console.log('  jour suivant', e.r.ok, e.r.error || ''); }
    n++;
  }
  // Empreinte de la carrière : la même partie doit donner le même état avec les deux codes.
  const x = await echange('export', { proof: true }); const { createHash } = require('node:crypto'); let t = x.r.model?.meta?.exportText ?? model.meta.exportText ?? ''; try { const d = JSON.parse(t); t = d.compression === 'gzip' ? zlib.gunzipSync(Buffer.from(d.data, 'base64')).toString() : JSON.stringify(d.state ?? d); } catch {}
  fs.writeFileSync(sortie, JSON.stringify({ racine, etat, empreinte: createHash('sha256').update(t).digest('hex').slice(0, 16), taille: t.length, clics: vu }));
  console.log('empreinte', createHash('sha256').update(t).digest('hex').slice(0, 16), t.length);
  p.stdin.write(JSON.stringify({ id: ++id, command: 'shutdown' }) + '\n'); await new Promise(r => p.on('exit', r)); fs.rmSync(tmp, { recursive: true, force: true });
})().catch(e => { console.error(e); fs.writeFileSync(sortie, JSON.stringify({ erreur: String(e), clics: vu })); p.kill(); process.exit(1); });
