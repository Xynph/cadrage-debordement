'use strict';
// Sonde jetable v3 : une saison jouée à « Continuer » comme un joueur ; contrôles par arrêt et par jour. Sortie JSONL.
// usage : node temp/sonde-saison.cjs <club> <passif|actif> <sortie.jsonl> [graine] [maxStops]
const fs = require('node:fs');
const M = require('../tests/helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('../tests/helpers/scene-match-talks.cjs');
const club = +process.argv[2], politique = process.argv[3], sortie = process.argv[4], graine = +process.argv[5] || 0, maxStops = +process.argv[6] || 900;
const log = o => fs.appendFileSync(sortie, JSON.stringify(o) + '\n');
fs.writeFileSync(sortie, '');
const jeu = M.ouvrir({ testVm: true, deferredCommits: true, mandatoryPress: false, ...(graine ? { seed: graine } : {}) });
const vm = jeu.bridge.vm, js = e => JSON.parse(vm.run('JSON.stringify(' + e + ')'));
let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
log({ t: 'debut', club, politique, graine, date: m.meta.calendarToday });
const vus = new Map(); // anomalies uniques
const anom = (kind, key, o) => { const k = kind + '|' + key; if (vus.has(k)) return; vus.set(k, 1); log({ t: 'ANOM', kind, ...o }); };

function controles(m, ctx) {
  const date = m.meta.calendarToday;
  // 1. blessé dans la feuille de match
  const bl = js('S.lineup.map(id=>S.clubs[S.club].players.find(p=>p.id===id)).filter(p=>p&&p.injury>0).map(p=>[p.id,p.name,p.injury])');
  if (bl.length) anom('blesse_dans_feuille', date + bl.map(x => x[0]).join(), { date, ctx, bl, valid: m.selection.valid });
  // 2. feuille invalide hors cas annoncé
  if (m.selection.valid === false && m.meta.calendarCadence?.matchReady) anom('feuille_invalide_jour_match', date, { date, errors: m.selection.errors });
  // 3. courrier : doublons (même type + joueur + sujet), 'nouveau' sans réponse disponible, corps vide
  const mails = m.clubLife?.clubMail?.mails || js('S.clubMail.mails');
  const nouv = mails.filter(x => x.status === 'nouveau');
  const cle = {};
  for (const x of nouv) { const k = (x.type || '') + '|' + (x.joueur || x.player || '') + '|' + (x.sujet || ''); (cle[k] = cle[k] || []).push(x.id); }
  for (const [k, ids] of Object.entries(cle)) if (ids.length > 1) anom('courrier_double_non_traite', k, { date, k, ids });
  for (const x of nouv) {
    if (x.nature === 'action' && !(x.reponses || []).some(r => r.disponible)) anom('courrier_action_sans_reponse_possible', x.id, { date, id: x.id, type: x.type, sujet: x.sujet, reponses: (x.reponses || []).map(r => [r.id, r.disponible, r.raison]) });
    if (!x.corps || !String(x.corps).trim()) anom('courrier_sans_corps', x.id, { date, id: x.id, type: x.type });
  }
  // 4. joueur sous contrat échu encore dans l'effectif après la fin de saison
  // 5. classements : cohérence des tables
  for (const lg of (m.leagues || [])) {
    const rows = lg.rows || []; if (!rows.length) continue;
    let w = 0, d = 0, l = 0, pf = 0, pa = 0;
    for (const r of rows) { w += r.won || 0; d += r.drawn || 0; l += r.lost || 0; pf += r.pointsFor ?? r.for ?? 0; pa += r.pointsAgainst ?? r.against ?? 0;
      if (r.played !== undefined && (r.won + r.drawn + r.lost) !== r.played) anom('classement_joues_incoherents', lg.id + r.id + date, { date, lg: lg.id, club: r.name, played: r.played, wdl: [r.won, r.drawn, r.lost] }); }
    if (w !== l) anom('classement_victoires_defaites', lg.id + date, { date, lg: lg.id, w, l });
    if (d % 2) anom('classement_nuls_impairs', lg.id + date, { date, lg: lg.id, d });
    if (pf !== pa && (rows[0].pointsFor !== undefined || rows[0].for !== undefined)) anom('classement_points_marques_encaisses', lg.id + date, { date, lg: lg.id, pf, pa });
    for (let i = 1; i < rows.length; i++) if ((rows[i - 1].points < rows[i].points) && lg.phase === 'league' && rows[i - 1].rank < rows[i].rank) { anom('classement_ordre', lg.id + date, { date, lg: lg.id, a: [rows[i - 1].name, rows[i - 1].points, rows[i - 1].rank], b: [rows[i].name, rows[i].points, rows[i].rank] }); break; }
  }
}

const precedent = { key: null, n: 0 };
const t0 = Date.now();
let nStops = 0, fin = false;
for (let i = 0; i < maxStops && !fin; i++) {
  m = jeu.regler(m);
  if (m.meta.calendarCadence?.matchReady && m.next) {
    controles(m, 'avant_match');
    m = M.jouerLeMatch(jeu, m); log({ t: 'match', date: m.meta.calendarToday }); controles(m, 'apres_match'); continue;
  }
  if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
  const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, stops: {} });
  if (!r.ok) { log({ t: 'REFUS', date: m.meta.calendarToday, error: r.error, phase: vm.run('S.phase') }); break; }
  m = r.model; nStops++;
  const a = m.meta.advanceUntilEvent, s = a.stop;
  const key = [m.meta.calendarToday, s.kind, s.type, s.detail].join('|');
  if (key === precedent.key) { precedent.n++; if (precedent.n >= 2) anom('arret_repete', key, { date: m.meta.calendarToday, stop: s, n: precedent.n }); } else { precedent.key = key; precedent.n = 0; }
  log({ t: 'arret', date: m.meta.calendarToday, kind: s.kind, type: s.type, label: s.label, detail: String(s.detail || '').slice(0, 200), nature: s.nature, ecran: s.ecran, mail: s.mail, jours: a.days, file: a.queued, S: m.meta.week });
  controles(m, 'arret');
  if (s.kind === 'blocage') { log({ t: 'BLOCAGE', stop: s }); fin = /terminée|saison/.test(s.detail || ''); if (!fin) break; }
  if (politique === 'actif') {
    m = jeu.regler(m);
    const mails = (m.clubLife?.clubMail?.mails || []).filter(x => x.status === 'nouveau' && (x.reponses || []).length);
    for (const x of mails) {
      const choix = x.reponses.find(r => r.disponible && !r.ouvrir);
      if (!choix) continue;
      const rep = jeu.brut('club_mail_reply', { id: x.id, choice: choix.id });
      if (!rep.ok) anom('courrier_reponse_refusee', x.id, { date: m.meta.calendarToday, id: x.id, type: x.type, choix: choix.id, error: rep.error });
      else m = rep.model;
    }
  }
  const scene = vm.run('S.sceneInvitations?.activeId||null');
  if (scene) m = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
  if (vm.run('S.phase') === 'ended') { log({ t: 'saison_close', date: m.meta.calendarToday }); break; }
}
// bilan fin de saison : contrats échus, classement final
try {
  const ech = js('S.clubs[S.club].players.filter(p=>p.contractEnd<=S.season).map(p=>[p.id,p.name,p.contractEnd])');
  const ctrMails = (js('S.clubMail.mails')).filter(x => /prolong|contrat/i.test(x.type)).map(x => [x.type, x.date, x.status]);
  log({ t: 'fin_saison', date: m.meta.calendarToday, phase: vm.run('S.phase'), effectif: vm.run('S.clubs[S.club].players.length'), contratsEchus: ech, mailsContrat: ctrMails, rang: m.league?.find?.(r => r.id === m.club?.id)?.rank, leagues: (m.leagues || []).map(l => [l.id, l.phase, l.champion]) });
} catch (e) { log({ t: 'erreur_bilan', e: String(e) }); }
log({ t: 'fin', arrets: nStops, secondes: ((Date.now() - t0) / 1000) | 0 });
jeu.fermer();
