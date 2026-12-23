'use strict';
// Défis de période du conseil (defis-conseil.cjs, 19/12/2026) : défi lié à la situation (série de défaites → redressement,
// classement + jeunes), déterministe, 4 à 6 semaines, suivi et coche (tenu, manqué), confiance du conseil ±2 bornée, pause
// d'une semaine, courrier du président, validation ; sans la marque `defisConseil` : rien d'écrit, S identique au bit près.
// Carrière Monde ; la situation est posée dans S (semaine, résultats officiels, fiches de match), puis le relevé du moteur
// est appelé comme après une commande.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const observe = jeu => vm(jeu, "nativeSystems.domain('defisConseil').observe()");
const etat = jeu => json(jeu, 'S.defisConseil ?? null');
const vue = jeu => json(jeu, "nativeSystems.domain('defisConseil').project()");
// Lettres du président : déposées dans la boîte, ou en attente quand la boîte du jour est pleine (plafond par jour).
const mails = jeu => json(jeu, "[...(S.clubMail?.mails||[]).filter(m=>/^defi_conseil/.test(m.type)).map(m=>({type:m.type,vars:m.vars})),...(S.defisConseil?.attente||[]).map(c=>({type:c.type,vars:c.vars}))]");

function carriere(env, options = {}) {
  const avant = process.env.CD_DEFIS_CONSEIL;
  if (env === undefined) delete process.env.CD_DEFIS_CONSEIL; else process.env.CD_DEFIS_CONSEIL = env;
  try {
    const jeu = M.ouvrir({ testVm: true, rapide: true, ...options });
    M.creer(jeu, 29);
    return jeu;
  } finally { if (avant === undefined) delete process.env.CD_DEFIS_CONSEIL; else process.env.CD_DEFIS_CONSEIL = avant; }
}
// Nos rencontres de la saison, dans l'ordre du calendrier.
const rencontres = jeu => json(jeu, `S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).sort((a,b)=>a.week-b.week||(a.date<b.date?-1:1))
  .map(f=>({id:f.id,week:f.week,phase:f.phase,competitionId:f.competitionId,homeId:f.homeId,awayId:f.awayId,date:f.date}))`);
// Résultat officiel enregistré comme le monde le fait (S.history) : victoire 30-10 ou défaite 10-30.
function jouer(jeu, f, gagne) {
  vm(jeu, `(()=>{const f=${JSON.stringify(f)},nous=f.homeId===S.club?0:1,score=[0,0],essais=[0,0];score[nous]=${gagne ? 30 : 10};score[1-nous]=${gagne ? 10 : 30};
    essais[nous]=${gagne ? 4 : 1};essais[1-nous]=${gagne ? 1 : 4};
    S.history.push({pair:[f.homeId,f.awayId],score,tries:essais,fixtureId:f.id,competitionId:f.competitionId,leagueId:f.competitionId,season:S.season,week:f.week,date:f.date,phase:f.phase});})()`);
}
const semaine = (jeu, w) => vm(jeu, 'S.worldMode.week=' + w);
// Mi-saison : `n` journées de championnat jouées avec les issues données ; la semaine posée juste après la dernière.
function miSaison(jeu, issues) {
  const fx = rencontres(jeu), ligue = fx.filter(f => f.phase === 'league');
  ligue.slice(0, issues.length).forEach((f, i) => jouer(jeu, f, issues[i]));
  const w = ligue[issues.length - 1].week + 1;
  semaine(jeu, w);
  // Boîte du club ouverte comme après le premier jour joué (première réception : mémoire seule, aucun mail).
  vm(jeu, "S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
  return { fx, ligue, w };
}
const confiance = (jeu, t) => vm(jeu, `(()=>{if(!S.nativeBoardCalendar||S.nativeBoardCalendar.season!==S.season)S.nativeBoardCalendar=CDBoardCalendar.create('club-'+S.club,S.season);S.nativeBoardCalendar.trust=${t};return S.nativeBoardCalendar.trust;})()`);
const trust = jeu => vm(jeu, 'S.nativeBoardCalendar.trust');
const TEXTE_INTERDIT = /fictif|test|généré|\bIA\b/i;

test('Sans la marque : aucun état, aucun courrier, S identique au bit près et générateur intact', { timeout: 600000 }, () => {
  const jeu = carriere('0');
  try {
    assert.equal(etat(jeu), null);
    miSaison(jeu, [false, false, false]);
    const avant = vm(jeu, 'JSON.stringify(S)'), graine = jeu.bridge.vm.seed();
    for (let k = 0; k < 3; k++) observe(jeu);
    assert.equal(vue(jeu), null);
    assert.equal(vm(jeu, 'JSON.stringify(S)'), avant, 'S inchangé octet pour octet');
    assert.equal(jeu.bridge.vm.seed(), graine, 'générateur de la carrière non consommé');
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
  } finally { jeu.fermer(); }
});

test('Carrière neuve : marque au journal, état vide, pas de défi pendant la préparation', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    const st = etat(jeu);
    assert.deepEqual({ ...st, semaine: null, saison: null }, { version: 1, seq: 0, semaine: null, saison: null, actifs: [], clos: [], saisons: {} });
    observe(jeu);
    assert.deepEqual(etat(jeu).actifs, [], 'préparation : aucun défi');
    assert.deepEqual(vue(jeu), { actif: [], clos: [], saison: { proposes: 0, tenus: 0, manques: 0 } });
    // Validation complète de la carrière (valideur de S, domaines compris) avec le nouveau champ.
    vm(jeu, 'validateCareer(S)');
    // La ligne new_career du journal porte la marque (comme visagesClub).
    const fichiers = [];
    const fouiller = d => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) fouiller(p); else if (e.name === 'journal-actions.jsonl') fichiers.push(p); } };
    fouiller(jeu.dataDir);
    const lignes = fichiers.flatMap(f => fs.readFileSync(f, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)));
    const creation = lignes.find(l => l.c === 'new_career');
    if (creation) assert.equal(creation.defisConseil, true, 'marque defisConseil sur la ligne de création');
  } finally { jeu.fermer(); }
});

function redressement(jeu) {
  const s = miSaison(jeu, [true, false, false]);
  confiance(jeu, 99);
  observe(jeu);
  return s;
}

test('Série de défaites : défi de redressement, déterministe, 4 à 6 semaines, un seul, courrier du président', { timeout: 900000 }, () => {
  const a = carriere(), b = carriere();
  try {
    const { ligue, w } = redressement(a);
    redressement(b);
    const st = etat(a);
    assert.deepEqual(st, etat(b), 'même carrière, même défi');
    assert.deepEqual(mails(a), mails(b));
    assert.equal(st.actifs.length, 1);
    const d = st.actifs[0];
    assert.equal(d.genre, 'redressement');
    assert.equal(d.debut, w);
    assert.ok(d.echeance - d.debut >= 4 && d.echeance - d.debut <= 6, 'durée ' + (d.echeance - d.debut));
    assert.ok(d.echeance - 1 <= Math.max(...ligue.map(f => f.week)), 'jamais au-delà de la saison régulière');
    assert.match(d.titre, /^\d victoires? sur les \d prochains matchs$/);
    assert.ok(d.cible >= 2 && d.cible <= d.matchs);
    const v = vue(a).actif[0];
    assert.equal(v.etat, 'en-cours');
    assert.equal(v.progres.texte, '0 victoire sur ' + d.cible + ' · 0/' + d.matchs + ' matchs');
    assert.equal(v.etapes.length, d.matchs);
    assert.equal(v.etapes[0], 'prochain');
    // Journées de championnat couvertes, comme la frise du Bureau (journée de la rencontre + 1).
    const tours = json(a, `S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.phase==='league'&&f.week>=${d.debut}&&f.week<${d.echeance}).map(f=>f.round+1)`);
    assert.ok(tours.length >= 1);
    assert.deepEqual([v.journeeDebut, v.journeeFin], [Math.min(...tours), Math.max(...tours)]);
    const m = mails(a);
    assert.equal(m.length, 1);
    assert.equal(m[0].type, 'defi_conseil');
    assert.ok(!TEXTE_INTERDIT.test(m[0].vars.sujet + m[0].vars.texte), m[0].vars.texte);
    // Relevé répété la même semaine : rien de plus.
    const avant = vm(a, 'JSON.stringify(S)');
    observe(a);
    assert.equal(vm(a, 'JSON.stringify(S)'), avant);
    assert.equal(vm(a, "nativeSystems.domain('defisConseil').validate(S)"), true);
  } finally { a.fermer(); b.fermer(); }
});

test('Suivi et coche : progrès lisibles, tenu dès la cible atteinte, confiance +2 bornée à 100, une semaine de pause', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    const { fx, w } = redressement(jeu);
    const d = etat(jeu).actifs[0];
    const fenetre = fx.filter(f => f.week >= d.debut && f.week < d.echeance);
    jouer(jeu, fenetre[0], true); semaine(jeu, fenetre[0].week + 1); observe(jeu);
    assert.equal(vue(jeu).actif[0].progres.texte, '1 victoire sur ' + d.cible + ' · 1/' + d.matchs + ' matchs');
    assert.equal(vue(jeu).actif[0].etapes[0], 'V');
    for (let i = 1; i < d.cible; i++) jouer(jeu, fenetre[i], true);
    const fin = fenetre[d.cible - 1].week + 1;
    semaine(jeu, fin); observe(jeu);
    const st = etat(jeu);
    assert.equal(st.actifs.length, 0, 'tenu avant l’échéance');
    assert.equal(st.clos[0].etat, 'tenu');
    assert.equal(st.clos[0].effet, 1, '99 + 2 borné à 100');
    assert.equal(trust(jeu), 100);
    assert.deepEqual(vue(jeu).saison, { proposes: 1, tenus: 1, manques: 0 });
    assert.equal(vue(jeu).clos[0].etat, 'tenu');
    const bilan = mails(jeu).find(m => m.type === 'defi_conseil_bilan');
    assert.ok(bilan && /^Cap tenu : /.test(bilan.vars.sujet), 'courrier de clôture');
    // Boîte valide avec les lettres du président (variables sur une ligne, comme tout courrier).
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').validate(S)"), true);
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
    // Pause : la semaine suivante, aucun défi ; la d'après, un nouveau (situation ordinaire), deux au plus.
    semaine(jeu, fin + 1); observe(jeu);
    assert.equal(etat(jeu).actifs.length, 0, 'une semaine de pause');
    semaine(jeu, fin + 2); observe(jeu);
    const n = etat(jeu).actifs.length;
    assert.ok(n <= 1, n + ' défi(s)');
    assert.ok(etat(jeu).actifs.every(x => x.genre !== 'redressement'), 'plus de série de défaites');
    assert.ok(w < fin);
  } finally { jeu.fermer(); }
});

test('Manqué : clos dès que la cible n’est plus atteignable, confiance −2 bornée à 0, conséquence douce', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    const { fx } = redressement(jeu);
    confiance(jeu, 1);
    const d = etat(jeu).actifs[0];
    const fenetre = fx.filter(f => f.week >= d.debut && f.week < d.echeance);
    let k = 0;
    for (; k < fenetre.length && etat(jeu).actifs.length; k++) { jouer(jeu, fenetre[k], false); semaine(jeu, fenetre[k].week + 1); observe(jeu); }
    assert.ok(k <= d.matchs - d.cible + 1, 'clos dès que c’est impossible (' + k + ' matchs)');
    const c = etat(jeu).clos[0];
    assert.equal(c.etat, 'manque');
    assert.equal(c.effet, -1, '1 − 2 borné à 0');
    assert.equal(trust(jeu), 0);
    assert.equal(vm(jeu, 'S.manager?.sacked??null'), null);
    assert.match(mails(jeu).find(m => m.type === 'defi_conseil_bilan').vars.sujet, /^Cap manqué : /);
  } finally { jeu.fermer(); }
});

test('Situation ordinaire : un seul défi à la fois (« jeunes » avant le classement), jeunes comptés par leurs matchs joués', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    // Deux jeunes de 21 ans ou moins, valides et sans match récent.
    vm(jeu, `(()=>{const ps=S.clubs[S.club].players;let n=ps.filter(p=>p.age<=21&&!(p.injury>0)).length;for(const p of ps){if(n>=2)break;if(p.age>21&&!(p.injury>0)){p.age=20;n++;}}})()`);
    vm(jeu, `S.matchNotes&&(S.matchNotes.detail={})`);
    miSaison(jeu, [true, true, false, true]);
    observe(jeu);
    const st = etat(jeu);
    assert.deepEqual(st.actifs.map(d => d.genre), ['jeunes'], 'un seul défi actif, jamais deux');
    assert.equal(st.actifs[0].titre, 'Faire jouer 2 joueurs de 21 ans ou moins');
    assert.equal(vue(jeu).actif.length, 1);
    assert.equal(vue(jeu).actif[0].progres.texte, '0 jeune sur 2 aligné');
    // Deux jeunes alignés dans la fenêtre (fiches de match) : défi tenu sans attendre l'échéance.
    vm(jeu, `(()=>{const S_=S,ids=S.clubs[S.club].players.filter(p=>p.age<=21).slice(0,2).map(p=>p.id);S.matchNotes=S.matchNotes||{version:2,saison:S.season,joueurs:{},detail:{},passees:{},confiance:{},semaine:null,recompenses:[],dernier:null,reg:{},regJ:{},equipes:{},saisons:[]};
      S.matchNotes.saison=S.season;for(const id of ids)(S.matchNotes.detail[id]=S.matchNotes.detail[id]||[]).push([S.worldMode.week,0,'elite',60,60,0,5,20,0]);})()`);
    observe(jeu);
    const apres = etat(jeu);
    assert.deepEqual(apres.actifs.map(d => d.genre), []);
    assert.equal(apres.clos[0].genre, 'jeunes');
    assert.equal(apres.clos[0].etat, 'tenu');
    assert.equal(apres.clos[0].progres.texte, '2 jeunes sur 2 alignés');
  } finally { jeu.fermer(); }
});

test('Validation : état optionnel, un seul défi à la fois, durée de 6 semaines au plus, bilan cohérent', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    redressement(jeu);
    const v = cas => vm(jeu, `(()=>{const st=JSON.parse(JSON.stringify(S.defisConseil));${cas};try{nativeSystems.domain('defisConseil').validate({defisConseil:st});return 'ok';}catch(e){return e.message;}})()`);
    assert.equal(v(''), 'ok');
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate({})"), true, 'absent : carrière d’avant');
    assert.match(v("st.actifs.push({...st.actifs[0],id:'defi-8'})"), /état invalide/);
    assert.match(v('st.actifs[0].echeance=st.actifs[0].debut+7'), /défi invalide/);
    assert.match(v('st.actifs[0].genre="serie"'), /défi invalide/);
    assert.match(v('st.saisons[S.season].tenus=5'), /bilan de saison invalide/);
    assert.match(v('st.version=2'), /état invalide/);
  } finally { jeu.fermer(); }
});

test('Courrier : jamais plus de lettres par jour que le plafond de la boîte, la lettre attend le lendemain', { timeout: 600000 }, () => {
  const jeu = carriere();
  try {
    const max = json(jeu, 'nativeClubMailData.cadence.maxParJour');
    vm(jeu, "S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
    // Boîte du jour pleine : la lettre de proposition attend.
    vm(jeu, `(()=>{const d=CDWorldCareer.calendarToday(S),st=S.clubMail;let n=st.mails.filter(m=>m.date===d).length;
      while(n<${max}){st.mails.push({id:'mail-'+(++st.seq),type:'meteo',date:d,f:0,vars:{},player:null,status:'info',choice:null});n++;}})()`);
    redressement(jeu);
    const jour = vm(jeu, 'CDWorldCareer.calendarToday(S)');
    assert.equal(json(jeu, `S.clubMail.mails.filter(m=>m.date==='${jour}').length`), max, 'plafond du jour respecté');
    assert.equal(etat(jeu).attente.length, 1, 'lettre en attente');
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
    // Place libérée (lendemain) : la lettre part, une seule fois.
    vm(jeu, `S.clubMail.mails=S.clubMail.mails.filter(m=>m.type!=='meteo'||m.date!=='${jour}')`);
    observe(jeu); observe(jeu);
    assert.equal(etat(jeu).attente, undefined);
    assert.equal(json(jeu, "S.clubMail.mails.filter(m=>m.type==='defi_conseil').length"), 1);
  } finally { jeu.fermer(); }
});

// Décision de Léo (22/12/2026) : « on peut retirer la limite ». Carrière créée depuis (S.courrierSansLimite) : la lettre n'attend plus.
test('Carrière sans limite de courriers : boîte du jour déjà pleine, la lettre du président part le jour même', { timeout: 600000 }, () => {
  const jeu = carriere(undefined, { courrierSansLimite: true });
  try {
    assert.deepEqual(json(jeu, 'S.courrierSansLimite'), { version: 2 });
    const max = json(jeu, 'nativeClubMailData.cadence.maxParJour');
    vm(jeu, "S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
    vm(jeu, `(()=>{const d=CDWorldCareer.calendarToday(S),st=S.clubMail;let n=st.mails.filter(m=>m.date===d).length;
      while(n<${max}){st.mails.push({id:'mail-'+(++st.seq),type:'meteo',date:d,f:0,vars:{},player:null,status:'info',choice:null});n++;}})()`);
    redressement(jeu);
    const jour = vm(jeu, 'CDWorldCareer.calendarToday(S)');
    assert.equal(json(jeu, `S.clubMail.mails.filter(m=>m.date==='${jour}').length`), max + 1, 'la lettre s’ajoute aux mails du jour');
    assert.equal(etat(jeu).attente, undefined, 'rien en attente');
    assert.equal(json(jeu, "S.clubMail.mails.filter(m=>m.type==='defi_conseil').length"), 1);
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
  } finally { jeu.fermer(); }
});

// Une seule confiance du conseil (jauge-conseil.cjs, marque `jaugeConseil`, 22/12/2026) : S.trust, celle que le jeu affiche.
const affichee = jeu => vm(jeu, 'S.trust');
// Bilans du conseil enchaînés sur le même bulletin (matchs joués, gagnés), avec la règle courante ou celle d'avant.
function revoir(jeu, { joues, gagnes, fois = 3, ancien = false }) {
  vm(jeu, `(()=>{const c=club();c.played=${joues};c.won=${gagnes};c.drawn=0;c.lost=${joues - gagnes};
    globalThis.nativeAncienJaugeConseil=${ancien};S.careerManagement.lastBoardRound=-1;S.careerManagement.boardHistory=[];
    try{for(let i=0;i<${fois};i++){S.round=i;careerBoardWeekReview();}}finally{delete globalThis.nativeAncienJaugeConseil;S.round=S.worldMode.week;}})()`);
  return affichee(jeu);
}

test('Confiance affichée : un défi tenu la monte de 2, et les bilans suivants ne l’effacent pas ; ligne d’avant : rien', { timeout: 900000 }, () => {
  const jouerDefi = ancien => {
    const jeu = carriere();
    try {
      const { fx } = redressement(jeu), d = etat(jeu).actifs[0];
      const fenetre = fx.filter(f => f.week >= d.debut && f.week < d.echeance);
      for (let i = 0; i < d.cible; i++) jouer(jeu, fenetre[i], true);
      semaine(jeu, fenetre[d.cible - 1].week + 1);
      const avant = affichee(jeu);
      vm(jeu, 'globalThis.nativeAncienJaugeConseil=' + ancien);
      observe(jeu);
      vm(jeu, 'delete globalThis.nativeAncienJaugeConseil');
      assert.equal(etat(jeu).clos[0].etat, 'tenu');
      const gain = affichee(jeu) - avant;
      const avec = revoir(jeu, { joues: 3, gagnes: 1 });
      assert.equal(vm(jeu, "nativeSystems.domain('jaugeConseil').validate(S)"), true);
      vm(jeu, `S.trust=${avant};delete S.jaugeConseil`);
      return { gain, reste: avec - revoir(jeu, { joues: 3, gagnes: 1 }) };
    } finally { jeu.fermer(); }
  };
  assert.deepEqual(jouerDefi(false), { gain: 2, reste: 2 });
  assert.deepEqual(jouerDefi(true), { gain: 0, reste: 0 }, 'ligne de journal sans marque : règle d’avant');
});

test('Résultats jugés face à l’objectif : le petit club qui se maintient garde la confiance, le favori en retard la perd', { timeout: 900000 }, () => {
  const jeu = carriere();
  try {
    // Barème : saison complète à 14 clubs (taux de victoires, place visée, place réelle).
    const note = (taux, cible, rang, joues = 26) => vm(jeu, `nativeSystems.domain('jaugeConseil').note({taux:${taux},joues:${joues},cible:${cible},rang:${rang},taille:14})`);
    assert.ok(note(0.35, 12, 12) >= 55, 'maintien tenu à 35 % de victoires : ' + note(0.35, 12, 12));
    assert.ok(note(0.65, 1, 4) < 45, 'favori 4e à 65 % : ' + note(0.65, 1, 4));
    assert.ok(note(0.65, 6, 4) > 65, 'même bilan, objectif 6e : ' + note(0.65, 6, 4));
    assert.equal(note(0.5, 7, 14, 3), 50, 'trois matchs : le tableau ne compte pas encore');
    // Dans la carrière : même bulletin, même rang ; seule la place visée change.
    const viser = cible => vm(jeu, `S.trust=60;S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=${cible}`);
    const rang = json(jeu, 'CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).findIndex(r=>r.clubId===S.club)+1');
    assert.ok(rang >= 6, 'club loin du sommet : ' + rang);
    viser(rang);
    const tenu = revoir(jeu, { joues: 21, gagnes: 7 });
    viser(rang);
    const avant = revoir(jeu, { joues: 21, gagnes: 7, ancien: true });
    viser(1);
    const rate = revoir(jeu, { joues: 21, gagnes: 7 });
    assert.ok(tenu >= 50 && tenu > avant + 5, `place tenue à 7 victoires sur 21 : ${tenu}, règle d’avant ${avant}`);
    assert.ok(rate < 40, `titre demandé, ${rang}e à 7 victoires sur 21 : ${rate}`);
  } finally { jeu.fermer(); }
});

test('Objectif du président : +10 tenu, −8 raté de deux places, −16 de trois, sur la confiance affichée à l’échéance, moitié gardée la saison suivante ; jalon du manager : rien', { timeout: 900000 }, () => {
  // Retard : places entre le rang du verdict et la place visée.
  for (const [id, retard, effet, attendus] of [['pres:1:29:rank', 0, 10, [10, 5, 2]], ['pres:1:29:rank', 2, -8, [-8, -4, -2]], ['pres:1:29:rank', 3, -16, [-15, -7, -3]], ['goal:1:29:rank', 0, 0]]) {
    const jeu = carriere(undefined, { hebdomadaire: true });
    try {
      const rang = jeu.regler(jeu.call('snapshot')).clubLife.clubStrategy.board.metrics.rank, cible = rang - retard;
      assert.ok(cible > 0, 'rang de départ : ' + rang);
      vm(jeu, `S.nativeBoardCalendar=CDBoardCalendar.objective(CDBoardCalendar.create('club-'+S.club,S.season),{id:'${id}',type:'rank',target:${cible},deadline:S.worldMode.week+1,weight:2})`);
      const avant = affichee(jeu);
      jeu.call('finish_round');
      assert.equal(json(jeu, 'S.nativeBoardCalendar.objectives[0].status'), retard ? 'missed' : 'met');
      assert.equal(affichee(jeu) - avant, effet, id + ', retard ' + retard);
      if (!effet) { assert.equal(json(jeu, 'S.jaugeConseil??null'), null); continue; }
      const gardes = json(jeu, `(()=>{const d=nativeSystems.domain('jaugeConseil'),s=S.season,n=[d.acquis()];S.season++;n.push(d.acquis());S.season++;n.push(d.acquis());S.season=s;return n;})()`);
      assert.deepEqual(gardes, attendus);
      // Sauvegarde d’avant la règle, puis sauvegarde avec acquis : même confiance à l’ouverture.
      const relue = jeu.call('import', { text: jeu.call('export').meta.exportText });
      assert.equal(relue.meta.trust, avant + effet);
      vm(jeu, 'delete S.jaugeConseil');
      assert.equal(jeu.call('import', { text: jeu.call('export').meta.exportText }).meta.trust, avant + effet);
    } finally { jeu.fermer(); }
  }
});
