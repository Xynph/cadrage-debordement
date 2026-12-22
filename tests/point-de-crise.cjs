'use strict';
// Point de crise (choix C de Léo, 16/12/2026) : après la 3e défaite officielle de suite, une fois par série, Gabi écrit
// dans la Réception ce qui cloche (chiffres réels des matchs de la série) et une ligne par levier existant, à la place
// du débrief du match. Carrière Monde ; la série est posée dans S.history et les fiches de match, puis le courrier du
// lendemain est reçu comme en jeu (réception du jour). Sans le marqueur `pointCrise` (ancien journal) : rien ne change.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');

const JOUR = 86400000;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * JOUR).toISOString().slice(0, 10);
const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const SEUILS = DATA.types.point_crise?.seuils || { plaquages: {}, xv: {}, fraicheur: {}, moral: {} };

const partie = fn => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    // Composition au manager : le levier « Le XV » n'est pas confié au staff.
    jeu.brut('set_delegation', { key: 'feuille', mode: 'manuel' });
    jeu.brut('set_delegation', { key: 'lineup', enabled: false });
    jeu.brut('set_delegation', { key: 'training', enabled: false });
    const c = json(jeu, `(()=>{const lid=CDWorldCareer.leagueId(S);const adv=(S.worldMode.leagues[lid].members||[]).map(Number).filter(x=>x!==S.club);
      if(!S.lineup.slice(0,15).every(Boolean))autoLineup();return {aujourdhui:CDWorldCareer.calendarToday(S),adv,xv:S.lineup.slice(0,15)};})()`);
    // Groupe frais et moral correct : seuls les chiffres des matchs décident (cas réglés plus bas au besoin).
    vm(jeu, 'S.clubs[S.club].players.forEach(p=>{p.condition=95;});S.morale=75');
    // Première réception : mémoire seule, aucun mail (comme en jeu).
    vm(jeu, `nativeSystems.domain('clubMail').recevoir(S,'${plus(c.aujourdhui, -30)}')`);
    return fn(jeu, c);
  } finally { jeu.fermer(); }
};

// Un match officiel joué : entrée de S.history (stats des deux côtés) et fiches de nos titulaires.
// fiche : { [index dans le XV]: [plaquages manqués, ballons perdus, pénalités] } ; les autres titulaires : 1 manqué.
let numero = 0;
function jouer(jeu, c, { date, adv, us, them, pen = [8, 8], touche = [8, 10, 8, 10], melee = [6, 8, 6, 8], fiche = {} }) {
  const id = 'crise-' + (++numero), semaine = numero;
  const stats = (p, lw, l, sw, sc) => ({ possession: 50, territory: 50, scrums: sc, scrumsWon: sw, lineouts: l, lineoutsWon: lw, lineoutThrows: l, penalties: p, yellows: 0, conversions: 0, conversionAttempts: 0, goals: 0, goalAttempts: 0 });
  vm(jeu, `(()=>{const xv=${JSON.stringify(c.xv)},fiche=${JSON.stringify(fiche)},adv=${adv};
    S.history.push({pair:[S.club,adv],score:[${us},${them}],tries:[0,0],stats:[${JSON.stringify(stats(pen[0], touche[0], touche[1], melee[0], melee[1]))},${JSON.stringify(stats(pen[1], touche[2], touche[3], melee[2], melee[3]))}],
      fixtureId:'${id}',competitionId:'elite',leagueId:'elite',season:S.season,round:${semaine},week:${semaine},date:'${date}',phase:'league'});
    S.matchNotes=S.matchNotes||{version:2,saison:S.season,joueurs:{},detail:{},passees:{},confiance:{},semaine:null,recompenses:[],dernier:null,reg:{},regJ:{},equipes:{},saisons:[]};const d=S.matchNotes.detail;
    xv.forEach((pid,i)=>{const f=fiche[i]||[1,0,0];(d[pid]=d[pid]||[]).push([${semaine},adv,'elite',80,60,0,8,20,0,5,5,0,f[0],0,0,0,f[1],0,f[2],${us},${them}]);});})()`);
  return id;
}
const recevoir = (jeu, d) => vm(jeu, `nativeSystems.domain('clubMail').recevoir(S,'${d}')`);
const boite = jeu => jeu.call('snapshot').clubLife.clubMail;
const crises = jeu => boite(jeu).mails.filter(m => m.type === 'point_crise');

test('Données : le point de crise est un courrier d’information de Gabi, sans réponse, avec ses répliques', () => {
  const t = DATA.types.point_crise;
  assert.equal(t.nature, 'info');
  assert.deepEqual(t.reponses, []);
  assert.ok(t.expediteur.startsWith('Gabi'));
  for (const [situation, tons] of Object.entries(DATA.avisGabi.crise)) for (const [ton, lignes] of Object.entries(tons)) {
    assert.ok(lignes.length >= 2, situation + '/' + ton + ' : plusieurs variantes');
    for (const l of lignes) assert.ok(l.split(/[.!?](\s|$)/).filter(x => x && x.trim()).length <= 2 && l.length <= 110, 'deux phrases courtes : ' + l);
    // Seules les répliques « tete » disent que la forme et le moral vont bien.
    if (ton !== 'tete') for (const l of lignes) assert.doesNotMatch(l, /ni la forme|la tête|moral tien|frais|jambes et/i, l);
  }
});

test('Déclenchement à la 3e défaite (pas avant), une seule fois par série, débrief remplacé, chiffres de la série', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui, adv = c.adv;
  jouer(jeu, c, { date: plus(j0, -22), adv: adv[0], us: 10, them: 30, pen: [12, 6], touche: [6, 10, 9, 10], melee: [5, 8, 6, 8], fiche: { 6: [7, 1, 2] } });
  jouer(jeu, c, { date: plus(j0, -15), adv: adv[1], us: 13, them: 25, pen: [11, 7], touche: [7, 10, 8, 10], melee: [6, 8, 5, 8], fiche: { 6: [6, 2, 1] } });
  recevoir(jeu, plus(j0, -14));
  assert.equal(crises(jeu).length, 0, 'deux défaites : pas de point de crise');
  const id3 = jouer(jeu, c, { date: plus(j0, -1), adv: adv[2], us: 6, them: 41, pen: [13, 5], touche: [7, 10, 9, 10], melee: [6, 8, 6, 8], fiche: { 6: [8, 3, 1] } });
  recevoir(jeu, j0);
  const liste = crises(jeu);
  assert.equal(liste.length, 1, 'point de crise le lendemain de la 3e défaite');
  const m = liste[0], brut = json(jeu, `S.clubMail.mails.find(x=>x.id==='${m.id}')`);
  assert.equal(m.date, j0);
  assert.equal(m.status, 'info');
  assert.deepEqual(m.reponses, []);
  assert.match(m.sujet, /^Trois défaites/);
  assert.equal(m.crise.defaites, 3);
  assert.ok(m.crise.gabi && m.corps.startsWith(m.crise.gabi), 'la réplique de Gabi ouvre le courrier');
  // Débrief du match remplacé : sa clé est prise le jour du point de crise, aucun débrief ce jour-là.
  assert.equal(json(jeu, `S.clubMail.sent['bilan_match:${id3}']`), j0);
  assert.equal(boite(jeu).mails.filter(x => x.type === 'bilan_match' && x.date === j0).length, 0);
  // Chiffres : moyennes par match de la série (S.history des deux côtés, fiches de nos joueurs).
  const ind = Object.fromEntries(m.crise.indicateurs.map(x => [x.id, x]));
  const plaq = Math.round(((7 + 14) + (6 + 14) + (8 + 14)) / 3);
  assert.equal(ind.plaquages.affiche, String(plaq));
  assert.equal(ind.plaquages.eux, null);
  assert.equal(ind.penalites.affiche, '12');
  assert.equal(ind.penalites.eux, '6');
  assert.equal(ind.penalites.etat, 'rouge');
  assert.equal(ind.touche.affiche, '67 %');
  assert.equal(ind.touche.eux, '87 %');
  assert.equal(ind.touche.etat, 'rouge');
  assert.ok(ind.penalites.repere > 0 && ind.penalites.repere < ind.penalites.ratio);
  const g = (x, o, r) => (x - o) / (r - o), etat = v => v >= 1 ? 'rouge' : v >= 0 ? 'orange' : 'vert';
  assert.equal(ind.plaquages.etat, etat(g(plaq, SEUILS.plaquages.orange, SEUILS.plaquages.rouge)));
  if (ind.melee) assert.equal(ind.melee.etat, 'vert', 'mêlée au niveau de l’adversaire (71 % contre 71 %)');
  const etatS = json(jeu, `{c:Math.round(S.clubs[S.club].players.filter(p=>!(p.injury>0)).reduce((a,p)=>a+Math.round(p.condition??100),0)/S.clubs[S.club].players.filter(p=>!(p.injury>0)).length),m:Math.round(S.morale)}`);
  if (ind.fraicheur) assert.equal(ind.fraicheur.affiche, etatS.c + ' %');
  if (ind.moral) assert.equal(ind.moral.affiche, String(etatS.m));
  // Pire d'abord, tous les problèmes montrés, quatre lignes au moins.
  const rang = { rouge: 2, orange: 1, vert: 0 };
  for (let i = 1; i < m.crise.indicateurs.length; i++) assert.ok(rang[m.crise.indicateurs[i - 1].etat] >= rang[m.crise.indicateurs[i].etat]);
  assert.ok(m.crise.indicateurs.length >= 4);
  assert.deepEqual(brut.crise.indicateurs, m.crise.indicateurs, 'photo gardée sur le courrier');
  // Gabi ne contredit pas les chiffres : « ni la forme ni la tête » seulement si les deux sont au vert.
  const tete = etatS.c >= SEUILS.fraicheur.orange && etatS.m >= SEUILS.moral.orange;
  const situation = brut.crise.probleme, pool = DATA.avisGabi.crise[situation];
  assert.ok((tete && pool.tete ? pool.tete : pool.defaut).includes(m.crise.gabi), situation + ' : ' + m.crise.gabi);
  assert.ok(['discipline', 'touche', 'defense_discipline', 'defense', 'conquete'].includes(situation), situation);
  // Série signalée pour les répliques de Gabi à l'écran.
  const modele = jeu.call('snapshot');
  assert.deepEqual(modele.clubLife.clubMail.pointCrise, { mail: m.id, defaites: 3, gabi: m.crise.gabi });

  // 4e défaite : même série, pas de second point de crise ; le débrief revient.
  jouer(jeu, c, { date: plus(j0, 6), adv: adv[3], us: 3, them: 20 });
  recevoir(jeu, plus(j0, 7));
  assert.equal(crises(jeu).length, 1, 'une seule fois par série');
  assert.equal(boite(jeu).pointCrise.defaites, 4);
  // Une victoire ferme la série ; trois nouvelles défaites en ouvrent une autre.
  jouer(jeu, c, { date: plus(j0, 13), adv: adv[4], us: 30, them: 10 });
  recevoir(jeu, plus(j0, 14));
  assert.equal(boite(jeu).pointCrise, null, 'série close par la victoire');
  for (const k of [20, 27]) { jouer(jeu, c, { date: plus(j0, k), adv: adv[5], us: 10, them: 20 }); recevoir(jeu, plus(j0, k + 1)); }
  assert.equal(crises(jeu).length, 1, 'deux défaites de la nouvelle série : rien');
  jouer(jeu, c, { date: plus(j0, 34), adv: adv[6], us: 10, them: 20 });
  recevoir(jeu, plus(j0, 35));
  assert.equal(crises(jeu).length, 2, 'nouvelle série : nouveau point de crise');
}));

test('Le XV : échange proposé seulement si l’entrant est au moins du niveau du titulaire ; sinon aucun', { timeout: 600000 }, () => partie((jeu, c) => {
  // Poste où un joueur hors du XV est au niveau du titulaire (note du staff au maillot).
  const paire = json(jeu, `(()=>{const club=S.clubs[S.club],xv=S.lineup.slice(0,15),j=staffSheetJudges(club),note=(p,s)=>staffSlotNote(j,p,s);
    for(let s=0;s<15;s++){const t=club.players.find(p=>p.id===xv[s]);if(!t)continue;const n=note(t,s);
     const e=club.players.filter(p=>!xv.includes(p.id)&&!(p.injury>0)&&!(p.suspension>0)&&clubMatchEligible(p)&&slotEligible(p,s)).map(p=>({id:p.id,n:note(p,s)})).sort((a,b)=>b.n-a.n)[0];
     if(e&&e.n>=n-${SEUILS.xv.ecart})return {slot:s,sort:t.id,entre:e.id};}return null;})()`);
  assert.ok(paire, 'un poste avec un remplaçant de niveau');
  const j0 = c.aujourdhui, fiche = { [paire.slot]: [12, 1, 0] };
  for (const [k, a] of [[-22, 0], [-15, 1], [-1, 2]]) jouer(jeu, c, { date: plus(j0, k), adv: c.adv[a], us: 3, them: 40, fiche });
  recevoir(jeu, j0);
  const m = crises(jeu)[0], brut = json(jeu, `S.clubMail.mails.find(x=>x.type==='point_crise').crise`);
  assert.equal(brut.indicateurs[0].id, 'plaquages', 'problème principal : la défense');
  const xv = m.crise.actions.find(a => a.id === 'xv');
  assert.ok(xv, 'échange proposé');
  assert.equal(brut.xv.sort, paire.sort);
  assert.equal(brut.xv.slot, paire.slot);
  const niveaux = json(jeu, `(()=>{const club=S.clubs[S.club],j=staffSheetJudges(club),p=id=>club.players.find(x=>x.id===id);return [staffSlotNote(j,p('${brut.xv.entre}'),${paire.slot}),staffSlotNote(j,p('${paire.sort}'),${paire.slot})];})()`);
  assert.ok(niveaux[0] >= niveaux[1] - SEUILS.xv.ecart, 'entrant au niveau : ' + niveaux.join(' / '));
  assert.match(xv.texte, / pour .* · 36 plaquages manqués$/);
  assert.equal(xv.etat, 'libre');
  assert.deepEqual(xv.commande, { name: 'set_lineup', payload: { slot: paire.slot, playerId: brut.xv.entre } });
  // Composition confiée au staff : « Voir », vers la composition, sans commande.
  vm(jeu, "S.manager.delegation.feuille='staff';S.manager.delegation.lineup=true");
  const confie = crises(jeu)[0].crise.actions.find(a => a.id === 'xv');
  assert.deepEqual([confie.etat, confie.bouton, confie.ecran, confie.commande], ['delegue', 'Voir', 'Composition', null]);
  vm(jeu, "S.manager.delegation.feuille='manuel';S.manager.delegation.lineup=false");
  // Un fait change : l'entrant se blesse, la ligne le dit au lieu de proposer.
  vm(jeu, `S.clubs[S.club].players.find(p=>p.id==='${brut.xv.entre}').injury=2`);
  const blesse = crises(jeu)[0].crise.actions.find(a => a.id === 'xv');
  assert.equal(blesse.etat, 'indisponible');
  assert.match(blesse.motif, /blessé/);
  assert.equal(blesse.commande, null);
}));

test('Le XV : aucun remplaçant de niveau (tous indisponibles) : pas d’échange', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  // Tous les joueurs hors du XV sont blessés : personne pour entrer.
  vm(jeu, `S.clubs[S.club].players.forEach(p=>{if(!S.lineup.slice(0,15).includes(p.id))p.injury=3;})`);
  for (const [k, a] of [[-22, 0], [-15, 1], [-1, 2]]) jouer(jeu, c, { date: plus(j0, k), adv: c.adv[a], us: 3, them: 40, fiche: { 6: [6, 1, 0], 10: [5, 0, 0] } });
  recevoir(jeu, j0);
  const m = crises(jeu)[0];
  assert.ok(m);
  assert.equal(m.crise.actions.some(a => a.id === 'xv'), false);
  assert.equal(json(jeu, `S.clubMail.mails.find(x=>x.type==='point_crise').crise.xv`), null);
  assert.equal(m.crise.actions.at(-1).id, 'vestiaire', 'le vestiaire toujours');
}));

test('Vraie carrière : point de crise après la 3e défaite jouée, chiffres de l’historique, leviers libres puis faits par les vraies commandes, sauvegarde valide', { timeout: 1500000 }, () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, internationalCareer: false });
  try {
    // Club faible (Vannes) : la série de défaites arrive dès le début de saison.
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 13 }));
    jeu.brut('set_delegation', { key: 'feuille', mode: 'manuel' });
    jeu.brut('set_delegation', { key: 'lineup', enabled: false });
    jeu.brut('set_delegation', { key: 'training', enabled: false });
    let m = null;
    for (let k = 0; k < 12 && !m; k++) {
      model = M.jusquAuMatch(jeu, model); model = M.jouerLeMatch(jeu, model, { delegue: true });
      model = M.jusquALaSemaineSuivante(jeu, model);
      const serie = json(jeu, `(()=>{const r=S.history.filter(h=>h.pair.includes(S.club)&&h.season===S.season);let n=0;for(let i=r.length-1;i>=0;i--){const k=r[i].pair.indexOf(S.club);if(r[i].score[k]<r[i].score[1-k])n++;else break;}return n;})()`);
      const liste = crises(jeu);
      if (serie < 3) { assert.equal(liste.length, 0, 'pas de point de crise avant la 3e défaite'); continue; }
      assert.equal(liste.length, 1, 'point de crise après la 3e défaite');
      m = liste[0];
    }
    assert.ok(m, 'une série de trois défaites');
    const brut = json(jeu, `S.clubMail.mails.find(x=>x.id==='${m.id}').crise`);
    const attendu = json(jeu, `(()=>{const ids=${JSON.stringify(brut.matchs)},h=S.history.filter(r=>ids.includes(String(r.fixtureId)));
      const k=r=>r.pair.indexOf(S.club),som=(f,cote)=>h.reduce((a,r)=>a+(cote?r.stats[1-k(r)]:r.stats[k(r)])[f],0);
      let manques=0,n=0;for(const r of h){let t=0,vu=false;for(const rows of Object.values(S.matchNotes.detail))for(const row of rows)if(row[1]===r.pair[1-k(r)]&&row[19]===r.score[k(r)]&&row[20]===r.score[1-k(r)]&&row[0]===r.week){t+=row[12];vu=true;}if(vu){manques+=t;n++;}}
      return {n:h.length,plaq:n?Math.round(manques/n):null,pen:som('penalties',0)/h.length,penEux:som('penalties',1)/h.length,
        touche:Math.round(som('lineoutsWon',0)/som('lineouts',0)*100),toucheEux:Math.round(som('lineoutsWon',1)/som('lineouts',1)*100),
        melee:Math.round(som('scrumsWon',0)/som('scrums',0)*100),meleeEux:Math.round(som('scrumsWon',1)/som('scrums',1)*100),
        bilan:S.clubMail.sent['bilan_match:'+h.at(-1).fixtureId],date:h.at(-1).date};})()`);
    console.log('série', attendu, JSON.stringify(m.crise.indicateurs), m.crise.gabi, JSON.stringify(m.crise.actions.map(a => [a.id, a.texte, a.etat, a.motif])));
    assert.equal(attendu.n, 3);
    assert.equal(attendu.bilan, m.date, 'débrief du 3e match remplacé');
    assert.equal(boite(jeu).mails.filter(x => x.type === 'bilan_match' && x.date === m.date).length, 0);
    const ind = Object.fromEntries(m.crise.indicateurs.map(x => [x.id, x])), v = x => String(Math.round(x * 10) / 10).replace('.', ',');
    if (ind.plaquages) assert.equal(ind.plaquages.affiche, String(attendu.plaq));
    if (ind.penalites) assert.deepEqual([ind.penalites.affiche, ind.penalites.eux], [v(attendu.pen), v(attendu.penEux)]);
    if (ind.touche) assert.deepEqual([ind.touche.affiche, ind.touche.eux], [attendu.touche + ' %', attendu.toucheEux + ' %']);
    if (ind.melee) assert.deepEqual([ind.melee.affiche, ind.melee.eux], [attendu.melee + ' %', attendu.meleeEux + ' %']);
    // Tout problème est montré ; un chiffre absent est au vert.
    if (!ind.plaquages && attendu.plaq !== null) assert.ok(attendu.plaq < SEUILS.plaquages.orange, 'plaquages au vert');
    assert.ok(m.crise.indicateurs.length >= 4);

    // Leviers : chacun libre, puis fait par sa commande.
    vm(jeu, 'S.trained=false');
    const ligne = id => crises(jeu)[0].crise.actions.find(a => a.id === id);
    for (const a of crises(jeu)[0].crise.actions) assert.deepEqual(Object.keys(a).sort(), ['bouton', 'commande', 'ecran', 'etat', 'id', 'motif', 'texte', 'titre']);
    assert.equal(crises(jeu)[0].crise.actions.at(-1).id, 'vestiaire');
    if (ligne('entrainement')) {
      jeu.call('set_delegation', { key: 'training', enabled: true });
      assert.equal(ligne('entrainement').etat, 'delegue');
      assert.equal(ligne('entrainement').bouton, 'Voir');
      jeu.call('set_delegation', { key: 'training', enabled: false });
      vm(jeu, 'S.collectiveFocus="aucune";S.trained=true');
      assert.equal(ligne('entrainement').motif, 'Séance déjà faite');
      vm(jeu, 'S.trained=false');
    }
    vm(jeu, 'S.defence="equilibre"');
    for (const id of ['xv', 'entrainement', 'plan', 'vestiaire']) {
      const a = ligne(id); if (!a) continue;
      assert.equal(a.etat, 'libre', id + ' : ' + a.motif);
      let r = jeu.call(a.commande.name, a.commande.payload);
      // Réunion du groupe : le capitaine parle, première réponse.
      for (let i = 0; id === 'vestiaire' && i < 3; i++) {
        const cg = r.clubLife.conversationsGroupe, choix = cg?.courante && !cg.courante.fini ? cg.courante.phrases?.[0] : null;
        if (!choix) break;
        r = jeu.call('conversation_groupe_dire', { context: cg.context, id: cg.courante.id, phrase: choix.id });
      }
      assert.equal(ligne(id).etat, 'fait', id);
      assert.equal(ligne(id).commande, null);
    }
    assert.ok(ligne('vestiaire'), 'le vestiaire toujours');
    // Lecture seule à l'affichage ; sauvegarde valide.
    const avant = vm(jeu, 'JSON.stringify(S.clubMail)');
    jeu.call('snapshot');
    assert.equal(vm(jeu, 'JSON.stringify(S.clubMail)'), avant);
    assert.equal(vm(jeu, `(()=>{try{validateCareer(S);nativeSystems.validate(S);return '';}catch(e){return String(e.message)+' | '+String(e.cause?.message||'');}})()`), '', 'carrière valide');
    const r = jeu.brut('save', {});
    assert.equal(r.ok, true, r.error);
    assert.equal(vm(jeu, 'JSON.stringify(S.clubMail)'), avant);
  } finally { jeu.fermer(); }
});

test('Sans le marqueur pointCrise (ancien journal) : débrief comme avant, rien d’écrit ; la marque entre dans le journal', { timeout: 600000 }, () => partie((jeu, c) => {
  vm(jeu, 'globalThis.nativeAncienPointCrise=true');
  const j0 = c.aujourdhui;
  let id3;
  for (const [k, a] of [[-22, 0], [-15, 1], [-1, 2]]) id3 = jouer(jeu, c, { date: plus(j0, k), adv: c.adv[a], us: 3, them: 40, pen: [14, 6] });
  recevoir(jeu, j0);
  assert.equal(crises(jeu).length, 0);
  assert.doesNotMatch(vm(jeu, 'JSON.stringify(S.clubMail)'), /point_crise|"crise"/);
  const debrief = json(jeu, `S.clubMail.sent['bilan_match:${id3}']`);
  assert.equal(debrief, j0, 'débrief du 3e match envoyé comme avant');
  assert.equal(boite(jeu).mails.filter(x => x.type === 'bilan_match' && x.date === j0).length, 1);
  assert.equal(boite(jeu).pointCrise, null);
  const worker = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/engine/worker.cjs'), 'utf8');
  assert.equal(worker.match(/pointCrise:true/g)?.length, 2, 'marque écrite pour les commandes et pour les jours avancés');
  assert.ok(require('../native/engine/journal-marques.cjs').MARQUES.some(m => m.ancien === 'nativeAncienPointCrise' && m.marque === 'pointCrise'), 'marque au registre du rejeu');
  assert.match(worker, /journalMarques\.remettre\(ctx\)/);
}));

// Plafond du jour (marque criseQuota, 22/12/2026) : le point de crise passe toujours mais prend une des places du jour ;
// les mails qu'il prive de place cèdent dans l'ordre des priorités, une blessure privée de place arrive le lendemain.
const jourDeCrise = (ancien) => partie((jeu, c) => {
  if (ancien) vm(jeu, 'globalThis.nativeAncienCriseQuota=true');
  const j0 = c.aujourdhui;
  for (const [k, a] of [[-22, 0], [-15, 1], [-1, 2]]) jouer(jeu, c, { date: plus(j0, k), adv: c.adv[a], us: 3, them: 40, pen: [14, 6] });
  // Trois blessés du dernier match (hors XV) : trois courriers d'infirmerie possibles le même jour.
  const blesses = json(jeu, `(()=>{const xv=new Set(${JSON.stringify(c.xv)});return S.clubs[S.club].players.filter(p=>!xv.has(p.id)&&!(p.injury>0)).slice(0,3).map(p=>{
    p.injury=3;p.injuryType='hamstring';p.injuryDate='${plus(j0, -1)}';return String(p.id);});})()`);
  recevoir(jeu, j0);
  const brut = () => json(jeu, 'S.clubMail.mails');
  const jour = brut().filter(m => m.date === j0);
  recevoir(jeu, plus(j0, 1));
  const lendemain = brut().filter(m => m.date === plus(j0, 1));
  return { blesses, jour: jour.map(m => m.type), blessuresJour: jour.filter(m => m.type === 'blessure').map(m => String(m.player)),
    blessuresLendemain: lendemain.filter(m => m.type === 'blessure').map(m => String(m.player)) };
});
test('Jour d’un point de crise : il prend une des places du plafond, la blessure privée de place arrive le lendemain', { timeout: 900000 }, () => {
  const neuf = jourDeCrise(false), avant = jourDeCrise(true);
  assert.ok(avant.jour.includes('point_crise') && avant.jour.length > DATA.cadence.maxParJour, 'règle d’avant : point de crise en plus des autres : ' + avant.jour.join(', '));
  assert.ok(neuf.jour.includes('point_crise'), 'le point de crise passe toujours');
  assert.ok(neuf.jour.length <= DATA.cadence.maxParJour, 'plafond du jour tenu : ' + neuf.jour.join(', '));
  assert.ok(neuf.blessuresJour.length < neuf.blesses.length, 'une blessure cède sa place : ' + neuf.jour.join(', '));
  assert.deepEqual([...neuf.blessuresJour, ...neuf.blessuresLendemain].sort(), [...neuf.blesses].sort(), 'aucune blessure perdue : reportée au lendemain ' + JSON.stringify(neuf));
});
