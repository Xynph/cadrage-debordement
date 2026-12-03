'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const ventes = require('../native/engine/vente-joueurs.json');
const mutations = require('../native/engine/calendrier-mutations.json');

const VIDE = Array(23).fill(null);
const run = (jeu, code) => jeu.bridge.vm.run(code);
const lire = (jeu, code) => JSON.parse(run(jeu, 'JSON.stringify(' + code + ')'));
const feuille = jeu => lire(jeu, '[...S.lineup,...S.reserves]');
const jeunes = jeu => lire(jeu, 'club().players.filter(p=>p.espoirLoan||p.id.startsWith("academy-")).map(p=>p.id)');
const creer = (jeu, mode, club = 102) => jeu.regler(jeu.call('new_career', {
  mode: 'world-champ', club, ...(mode === undefined ? {} : { feuille: mode }),
}));

function monde(options, scenario) {
  const jeu = M.ouvrir({ testVm: true, leanModel: true, ...options });
  try { scenario(jeu); } finally { jeu.fermer(); }
}

test('Manuel : création vide et validateur de sauvegarde', () => monde({ hebdomadaire: true }, jeu => {
  const model = creer(jeu, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE, 'le manager reçoit 23 places vides');
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false);
  assert.equal(run(jeu, '!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
  assert.throws(() => run(jeu, 'validateCareer({...S, manager:{...S.manager, delegation:{...S.manager.delegation, feuille:"autre"}}})'));
  assert.equal(jeu.brut('set_delegation', { key: 'feuille', mode: 'autre' }).ok, false);
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : la séance, la clôture et la vente laissent seulement les places touchées vides', () => monde({ hebdomadaire: true }, jeu => {
  creer(jeu, 'manuel');
  jeu.call('auto_lineup');
  const attendu = feuille(jeu);
  run(jeu, 'player(S.lineup[0]).injury=4;');
  attendu[0] = null;
  const entrainement = jeu.call('train', { mode: 'repos' });
  assert.equal(entrainement.meta.trained, true);
  jeu.regler(entrainement);
  assert.deepEqual(feuille(jeu), attendu, 'séance : seulement le blessé sort');
  assert.equal(jeu.call('snapshot').next, null, 'semaine sans match du club');
  const vendu = attendu[10];
  const ancienCalendrier = mutations.clubsGeres.calendrier, anciennesPeriodes = ventes.fenetres.periodes;
  try {
    mutations.clubsGeres.calendrier = 'semaines';
    ventes.fenetres.periodes = [{ debut: '01-01', fin: '12-31' }];
    run(jeu, `{
      const buyer=S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=2000000).id;
      S.economy.offers.push({id:'fm-vente',playerId:${JSON.stringify(vendu)},buyer,fee:200000,expires:S.economy.week+1});
    }`);
    const model = jeu.call('sale_answer', { offerId: 'fm-vente', action: 'accept', confirmed: true });
    assert.ok(!model.squad.some(p => p.id === vendu), 'vente immédiate');
  } finally {
    mutations.clubsGeres.calendrier = ancienCalendrier;
    ventes.fenetres.periodes = anciennesPeriodes;
  }
  attendu[10] = null;
  assert.deepEqual(feuille(jeu), attendu, 'vente : seulement le vendu sort');
  jeu.call('finish_round');
  assert.deepEqual(feuille(jeu), attendu, 'clôture : les trous restent vides');
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : Continuer et les deux coups d’envoi signalent une feuille incomplète', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  run(jeu, `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`);
  const model = jeu.call('snapshot');
  assert.equal(model.meta.calendarCadence.matchReady, true);
  assert.deepEqual(model.meta.feuille, { complete: false, compte: 0, requis: 23 });
  assert.deepEqual(model.meta.calendarCadence.feuille, model.meta.feuille);
  const pause = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
  assert.equal(pause.meta.advanceUntilEvent.stop.kind, 'match');
  assert.match(pause.meta.advanceUntilEvent.stop.detail, /Feuille 0\/23/u);
  const direct = jeu.brut('begin_match');
  const delegue = jeu.brut('begin_match', { delegated: true, composition: true });
  for (const reponse of [direct, delegue]) {
    assert.equal(reponse.ok, false);
    assert.match(reponse.error, /Complète la feuille\./u);
  }
  assert.equal(direct.error, delegue.error);
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : le blessé du jour sort de la feuille et la séance reste faite', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  jeu.call('auto_lineup');
  const attendu = feuille(jeu);
  const joueur = lire(jeu, 'player(S.lineup[0]).name');
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      const result=seance();
      if(!deja){player(S.lineup[0]).injury=3;repairSheet();}
      return result;
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.equal(r.model.live, null);
  assert.equal(r.model.meta.trained, true);
  assert.equal(r.model.meta.feuilleMessage, joueur + ' blessé à la séance. Complète la feuille.');
  attendu[0] = null;
  assert.deepEqual(feuille(jeu), attendu);
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : le centre ouvre une sortie lorsqu’aucune feuille professionnelle n’est possible', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  jeu.call('auto_lineup');
  run(jeu, `for(const p of club().players)if(p.pos==='Pilier gauche')p.injury=4;S.trained=true;`);
  assert.ok(lire(jeu, 'buildSheet(club()).lineup').some(id => !id), 'aucun XV pro possible');
  run(jeu, `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.impasse, true, 'impasse signalée : coup d’envoi ouvert');
  assert.equal(statut.complete, true);
  const model = jeu.call('begin_match');
  assert.ok(model.live, 'coup d’envoi possible');
  assert.ok(jeunes(jeu).length > 0, 'le centre couvre le poste manquant');
}));

const JOUR_DU_MATCH = `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`;
const SANS_PILIER_GAUCHE = `for(const p of club().players)if(p.pos==='Pilier gauche')p.injury=4;`;

test('Manuel, impasse : feuille vide non déclarée complète, rien n’est écrit, le jeune ne couvre que le poste impossible', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;');
  run(jeu, JOUR_DU_MATCH);
  assert.deepEqual(feuille(jeu), VIDE);
  const model = jeu.call('snapshot');
  assert.equal(model.meta.calendarCadence.matchReady, true);
  assert.equal(model.meta.feuille.complete, false, 'impasse : les autres places restent au manager');
  const pause = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
  assert.equal(pause.meta.advanceUntilEvent.stop.kind, 'match');
  assert.equal(pause.meta.advanceUntilEvent.stop.ecran, 'Composition');
  const refus = jeu.brut('begin_match');
  assert.equal(refus.ok, false);
  assert.match(refus.error, /Complète la feuille\./u);
  assert.deepEqual(feuille(jeu), VIDE, 'rien n’est écrit');
  assert.deepEqual(jeunes(jeu), []);
  // Le refus rend la carrière de la dernière écriture (copie d'annulation) : la mise en situation est reposée.
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  const trous = pros.flatMap((id, i) => id ? [] : [i]);
  assert.ok(trous.length > 0 && trous.length < 23, 'seules les places sans pro apte restent vides : ' + trous);
  // Recours d'impasse appelé sur la feuille vide, puis carrière remise telle quelle : un jeune aux seules places impossibles.
  const recours = lire(jeu, `(()=>{const t=JSON.stringify(S);try{const ids=nativeSystems.domain("espoirsMatch").emergencyOwnSheet(S);return {ids,feuille:[...S.lineup,...S.reserves]};}finally{S=JSON.parse(t);}})()`);
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
  assert.equal(recours.ids.length, trous.length);
  recours.feuille.forEach((id, i) => trous.includes(i) ? assert.ok(recours.ids.includes(id), 'jeune à la place ' + i) : assert.equal(id, null, 'place ' + i + ' laissée au manager'));
  // Le manager remplit toutes les places tenables par un pro.
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true);
  assert.equal(statut.impasse, true);
  const coup = jeu.call('begin_match');
  assert.ok(coup.live, 'coup d’envoi');
  const apres = feuille(jeu), appeles = jeunes(jeu);
  assert.equal(appeles.length, trous.length, 'un jeune par place impossible');
  pros.forEach((id, i) => id ? assert.equal(apres[i], id, 'place du manager intacte') : assert.ok(appeles.includes(apres[i])));
  assert.equal(lire(jeu, 'S.manager.inbox.some(m=>m.title==="Renfort du centre")'), true, 'message court de l’adjoint');
}));

// Témoin hors de S (il survit à la copie d'annulation d'un refus) : messages de l'adjoint et jeunes en feuille à cet instant.
const TEMOIN_MESSAGES = `globalThis.rl27Temoin=[];{const m=managerMessage;managerMessage=function(titre,...reste){
    globalThis.rl27Temoin.push({titre,jeunes:club().players.filter(p=>p.espoirLoan).length});return m.call(this,titre,...reste);};}`;

test('Manuel, impasse partielle : le coup d’envoi refusé ne place aucun jeune ni n’envoie de message (simulation rapide intacte)', () => monde({ hebdomadaire: true, rapide: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  run(jeu, TEMOIN_MESSAGES);
  assert.equal(jeu.call('snapshot').meta.feuille.complete, false, 'des places tenables par un pro restent vides');
  const refus = jeu.brut('begin_match');
  assert.equal(refus.ok, false);
  assert.match(refus.error, /Complète la feuille\./u);
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin'), [], 'refus d’abord : aucun renfort, aucun message');
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
  // La simulation rapide n'est pas arrêtée : le manager remplit les places tenables, le centre couvre la place impossible.
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'coup d’envoi');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre']);
}));

test('Manuel, League One : impasse de quota, feuille déclarée complète et le staff complète au coup d’envoi', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 70));
  assert.equal(lire(jeu, 'CDWorldJapanQuota.activeClub(S,S.club)'), true, 'club qui inscrit ses joueurs');
  run(jeu, JOUR_DU_MATCH + 'S.trained=true;');
  // A-1 disponibles ramenés à 13 (première ligne épargnée) : la feuille en exige 14 au moins, 6 B/C au plus.
  run(jeu, `{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    const a1=c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1');
    for(const p of a1.filter(p=>!['Pilier gauche','Pilier droit','Talonneur'].includes(p.pos)).slice(0,Math.max(0,a1.length-13)))p.injury=4;}`);
  assert.equal(lire(jeu, `(()=>{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    return c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1').length})()`), 13);
  assert.equal(lire(jeu, 'nativeSystems.domain("espoirsMatch").impasse(S)'), true, 'aucune feuille professionnelle possible');
  // Le manager met la meilleure feuille professionnelle possible ; des places restent ouvertes, aucune n'est impossible.
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  assert.ok(pros.some(id => !id), 'quota : places ouvertes');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  run(jeu, TEMOIN_MESSAGES);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true, 'impasse de quota : feuille déclarée complète');
  assert.equal(statut.impasse, true);
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'jamais de carrière bloquée : coup d’envoi');
  assert.equal(lire(jeu, 'sheetErrors().length'), 0, 'feuille du match réglementaire');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre'], 'message court de l’adjoint');
  assert.ok(lire(jeu, 'globalThis.rl27Temoin[0].jeunes') > 0, 'des jeunes complètent la feuille');
}));

test('Manuel, League One : impasse de quota et poste impossible ensemble, jamais de carrière bloquée', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 70));
  run(jeu, JOUR_DU_MATCH + 'S.trained=true;');
  run(jeu, `{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    const a1=c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1');
    for(const p of a1.filter(p=>!['Pilier gauche','Pilier droit','Talonneur'].includes(p.pos)).slice(0,Math.max(0,a1.length-13)))p.injury=4;}`);
  // En plus : aucun talonneur disponible (place 2 et remplaçant 16 impossibles).
  run(jeu, 'for(const p of club().players)if(slotEligible(p,1)||benchEligible(p,0))p.injury=4;');
  assert.equal(lire(jeu, 'club().players.filter(p=>!p.injury&&(slotEligible(p,1)||benchEligible(p,0))).length'), 0);
  // Le manager remplit toutes les places qu'il peut avec les pros disponibles (feuille hors quota).
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  run(jeu, `{const ids=CDWorldJapanQuota.registrationIds(S,club()),pris=new Set([...S.lineup,...S.reserves]);
    const libres=club().players.filter(p=>!p.injury&&!(p.suspension>0)&&ids.has(p.id)&&!pris.has(p.id));
    for(const [l,o] of [[S.lineup,0],[S.reserves,15]])for(let i=0;i<l.length;i++)if(!l[i]){const k=libres.findIndex(p=>o?benchEligible(p,i):slotEligible(p,i));if(k>=0)l[i]=libres.splice(k,1)[0].id;}}`);
  run(jeu, TEMOIN_MESSAGES);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true, 'impasse de quota : feuille déclarée complète');
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'jamais de carrière bloquée : coup d’envoi');
  assert.equal(lire(jeu, 'sheetErrors().length'), 0, 'feuille du match réglementaire');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre'], 'message court de l’adjoint');
}));

test('Manuel → staff en cours de saison : le staff compose dès le choix', () => monde({ hebdomadaire: true }, jeu => {
  creer(jeu, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE);
  let model = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.ok(feuille(jeu).every(Boolean), 'feuille complète aussitôt');
  assert.equal(model.selection.valid, true);
  // Même choix par la délégation « sélection des 23 ».
  jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
  run(jeu, 'S.lineup=Array(15).fill(null);S.reserves=Array(8).fill(null);');
  model = jeu.call('set_delegation', { key: 'lineup', enabled: true });
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.ok(feuille(jeu).every(Boolean), 'feuille complète aussitôt');
}));

test('Staff : impasse née de la séance d’avant-match, le staff appelle un jeune et le match part', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'staff', 0));
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      const result=seance();
      if(!deja){${SANS_PILIER_GAUCHE}}
      return result;
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model.live, 'le staff complète : coup d’envoi');
  assert.equal(r.model.meta.feuilleMessage, undefined, 'pas de « Complète la feuille » au manager qui ne compose pas');
  assert.ok(jeunes(jeu).length > 0, 'un jeune du centre couvre le poste');
  assert.equal(lire(jeu, 'S.manager.inbox.some(m=>m.title==="Renfort du centre")'), true, 'le staff le dit');
}));

test('Manuel : un match délégué avec la composition confiée laisse la délégation durable fausse et la feuille suivante au manager', () => monde({ hebdomadaire: true }, jeu => {
  let model = M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  model = jeu.call('auto_lineup'); // le manager compose lui-même
  assert.equal(model.selection.valid, true);
  assert.equal(model.decisions.delegation.lineup, false);
  const composee = feuille(jeu);
  // Match délégué, case « composition » cochée (matchLineup), joué jusqu'au bout.
  model = skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: true }), jeu.call);
  assert.ok(model.live, 'coup d’envoi délégué');
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  model = jeu.regler(jeu.call('finish_round'));
  assert.equal(model.live ?? null, null, 'match terminé');
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false, 'délégation durable toujours fausse');
  assert.equal(run(jeu, 'S.manager.delegation.lineup'), false);
  // Jusqu'au match suivant (séances et clôtures comprises) : le staff n'écrit rien, seuls des indisponibles sortent.
  model = M.jusquAuMatch(jeu, model);
  const suivante = feuille(jeu);
  suivante.forEach((id, i) => assert.ok(id === null || id === composee[i], 'place ' + i + ' : ' + composee[i] + ' → ' + id));
  assert.deepEqual(jeunes(jeu), []);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false);
}));

test('Manuel : la saison suivante commence avec une feuille vide', () => monde({ hebdomadaire: true, simulation: true }, jeu => {
  creer(jeu, 'manuel');
  // Joue l’échéance de saison dans la VM sans produire de projection à chaque semaine.
  for (let semaine = 0; semaine < 48 && run(jeu, 'S.phase!=="ended"'); semaine++) run(jeu, 'finishRound()');
  assert.equal(run(jeu, 'S.phase'), 'ended');
  const model = jeu.call('next_season', { confirmed: true });
  assert.equal(model.meta.season, 2);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE);
}));

test('Vides : le moteur utilise le comblement dès qu’il est disponible', () => monde({ hebdomadaire: true }, jeu => {
  let model = creer(jeu, 'vides');
  assert.equal(model.meta.feuilleMode, 'vides');
  assert.equal(model.decisions.delegation.lineup, false);
  if (!run(jeu, 'typeof nativePositionAptitudes.comblerFeuille==="function"')) {
    assert.deepEqual(feuille(jeu), VIDE, 'le lot moteur attend le comblement');
    jeu.call('train', { mode: 'repos' });
    assert.deepEqual(feuille(jeu), VIDE);
    return;
  }
  assert.equal(model.selection.valid, true);
  const avant = feuille(jeu);
  const couverture = lire(jeu, 'S.reserves.find(id=>slotEligible(player(id),0))');
  // Titulaire blessé et retiré : sinon, resté apte hors des 23, il revient légitimement compléter le banc.
  run(jeu, 'player(S.lineup[0]).injury=4;S.lineup[0]=null;');
  model = jeu.call('train', { mode: 'repos' });
  assert.equal(model.selection.valid, true);
  const apres = feuille(jeu), banc = avant.indexOf(couverture);
  assert.equal(apres[0], couverture);
  assert.ok(!avant.includes(apres[banc]));
  assert.ok(avant.every((id, i) => i === 0 || i === banc || id === apres[i]));
}));

test('Staff : la délégation permanente compose au départ et au coup d’envoi', () => monde({ hebdomadaire: true }, jeu => {
  let model = creer(jeu, 'staff');
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.equal(model.decisions.delegation.lineup, true);
  assert.equal(model.selection.valid, true);
  model = jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
  assert.equal(model.decisions.delegation.lineup, false);
  model = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
  assert.equal(model.decisions.delegation.lineup, true);
  M.jusquAuMatch(jeu, model);
  run(jeu, 'S.lineup[0]=null;');
  model = jeu.call('begin_match', { delegated: true, composition: false });
  assert.ok(model.live, 'la délégation permanente s’applique au coup d’envoi');
  assert.ok(feuille(jeu).every(Boolean));
}));

test('Vides : un blessé à la séance est remplacé et le match part', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'vides'));
  const blesse = lire(jeu, 'S.lineup[0]');
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      if(!deja)player(S.lineup[0]).injury=3;
      return seance();
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model.live, 'le staff a comblé le poste : coup d’envoi');
  assert.ok(!feuille(jeu).includes(blesse));
  assert.equal(r.model.meta.feuilleMessage, undefined);
}));

test('Partie reprise par le joueur : sans réglage, elle passe en manuel, feuille intacte', () => {
  const dossier = require('node:fs').mkdtempSync(require('node:path').join(require('node:os').tmpdir(), 'rl27-compofm-reprise-'));
  try {
    let avant, avantStaff;
    monde({ hebdomadaire: true, dataDir: dossier }, jeu => {
      creer(jeu);
      run(jeu, 'S.lineup[3]=null;');
      jeu.call('save'); // commande du jeu : écriture réelle (save() de la VM est différé en simulation)
      avant = feuille(jeu);
      assert.equal(run(jeu, 'S.manager.delegation.feuille'), undefined);
    });
    // Carrière de test rouverte sans partieJoueur : reste historique (sur une copie : sa réparation du chargement
    // comble la feuille et l'enregistre, comme avant la composition « comme FM »).
    const copie = dossier + '-historique';
    require('node:fs').cpSync(dossier, copie, { recursive: true });
    try {
      monde({ hebdomadaire: true, dataDir: copie }, jeu => {
        assert.equal(jeu.call('snapshot').meta.feuilleMode, 'historique');
      });
    } finally { require('node:fs').rmSync(copie, { recursive: true, force: true }); }
    monde({ hebdomadaire: true, dataDir: dossier, partieJoueur: true }, jeu => {
      const model = jeu.call('snapshot');
      assert.equal(model.meta.feuilleMode, 'manuel');
      assert.deepEqual(feuille(jeu), avant, 'feuille ni vidée ni modifiée');
      assert.equal(run(jeu, '!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
      run(jeu, 'S.manager.delegation.lineup=true;delete S.manager.delegation.feuille;');
      jeu.call('save');
      avantStaff = feuille(jeu);
    });
    monde({ hebdomadaire: true, dataDir: dossier, partieJoueur: true }, jeu => {
      assert.equal(jeu.call('snapshot').meta.feuilleMode, 'staff', 'composition déjà confiée au staff : gardée');
      assert.deepEqual(feuille(jeu), avantStaff);
    });
  } finally { require('node:fs').rmSync(dossier, { recursive: true, force: true }); }
});

test('Manuel : un international retenu le jour du match est refusé dès le choix', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  const choix = lire(jeu, `(()=>{
    const date=CDWorldCareer.userFixture(S).date,sheet=new Set([...S.lineup,...S.reserves]);
    const p=club().players.find(p=>!p.injury&&!sheet.has(p.id)&&slotEligible(p,10));
    return {id:p.id,date};
  })()`);
  // Convocation couvrant le jour du match (même forme que la carrière internationale).
  const appel = `S.national=S.national||{};S.national.career=S.national.career||{};S.national.career.callups=S.national.career.callups||[];
    S.national.career.callups.push({from:${JSON.stringify(choix.date)},through:${JSON.stringify(choix.date)},playerIds:[${JSON.stringify(choix.id)}]});`;
  run(jeu, appel);
  assert.ok(run(jeu, `!!CDWorldCareer.clubReleaseOn(S,${JSON.stringify(choix.id)})`), 'convocation prise en compte');
  const r = jeu.brut('set_lineup', { slot: 10, playerId: choix.id });
  assert.equal(r.ok, false, 'joueur retenu en sélection refusé');
  assert.match(r.error, /absent/u);
}));

test('Historique : même feuille octet par octet pour le même rejeu', () => monde({ hebdomadaire: true }, jeu => {
  const model = creer(jeu);
  assert.equal(run(jeu, 'S.manager.delegation.feuille'), undefined);
  assert.equal(model.meta.feuilleMode, 'historique');
  assert.equal(model.meta.feuille, undefined);
  const etapes = [feuille(jeu)];
  run(jeu, 'S.lineup[0]=null;');
  jeu.call('train', { mode: 'repos' });
  etapes.push(feuille(jeu));
  jeu.call('finish_round');
  etapes.push(feuille(jeu));
  M.jusquAuMatch(jeu, jeu.call('snapshot'));
  jeu.call('begin_match', { delegated: true, composition: true });
  etapes.push(feuille(jeu));
  const empreinte = createHash('sha256').update(JSON.stringify(etapes)).digest('hex');
  assert.equal(empreinte, '7e5726325f7381ee2f7c31f6cf38c83b927ac04c50dbaf35d4b11e0adc7f1b0c');
}));
