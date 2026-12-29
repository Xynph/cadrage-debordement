'use strict';
// Consignes de match gardées et brassard (consignes-capitaine.cjs, 22/12/2026) : les consignes choisies avant ou pendant un
// match sont celles du coup d'envoi suivant, « Revenir au neutre » les vide ; capitaine, vice puis joueur le plus capé ;
// effet du Leadership sur nos pénalités ; sans la marque `consignesCapitaine` (carrières d'avant) : rien, match au neutre.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { jourDeMatchPret } = require('./helpers/situation.cjs');

const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const vue = jeu => json(jeu, "nativeSystems.domain('consignesCapitaine').project()");
const enPlace = jeu => json(jeu, 'S.live.pilotage.consignes');
const neutres = jeu => json(jeu, 'CONSIGNES_NEUTRES');

function carriere(env) {
  const avant = process.env.CD_CONSIGNES_CAPITAINE;
  if (env === undefined) delete process.env.CD_CONSIGNES_CAPITAINE; else process.env.CD_CONSIGNES_CAPITAINE = env;
  try {
    const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
    return { jeu, model: M.creer(jeu, 29) };
  } finally { if (avant === undefined) delete process.env.CD_CONSIGNES_CAPITAINE; else process.env.CD_CONSIGNES_CAPITAINE = avant; }
}

test('Consignes gardées d’un match à l’autre, réglables avant et pendant, retour au neutre', { timeout: 900000 }, () => {
  let { jeu, model } = carriere();
  try {
    assert.equal(vue(jeu).neutre, true);
    assert.equal(vue(jeu).axes.length, 11, 'les onze consignes collectives');
    // Avant le match.
    jeu.call('consignes_match', { axe: 'rythme', valeur: 'rapide' });
    assert.equal(jeu.brut('consignes_match', { axe: 'rythme', valeur: 'inconnu' }).ok, false);
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    assert.deepEqual(enPlace(jeu), { ...neutres(jeu), rythme: 'rapide' }, 'coup d’envoi avec la consigne d’avant-match');
    assert.equal(vm(jeu, 'S.live.pilotage.depuis.rythme'), 0);
    // Pendant le match : retenue une fois posée ; celles du staff (match confié) ne le sont pas.
    jeu.call('set_consignes', { axe: 'rucks', valeur: 'agressive' });
    vm(jeu, "setConsigne(S.live,'touche','sure','staff')");
    assert.equal(enPlace(jeu).touche, 'sure');
    assert.equal(jeu.brut('consignes_match', { axe: 'maul', valeur: 'souvent' }).ok, false, 'en match : set_consignes');
    model = jeu.regler(finir(jeu));
    assert.deepEqual(json(jeu, 'S.consignesCapitaine.clubs[S.club].consignes'), { rythme: 'rapide', rucks: 'agressive' });
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    assert.deepEqual(enPlace(jeu), { ...neutres(jeu), rythme: 'rapide', rucks: 'agressive' }, 'deuxième match : mêmes consignes');
    // Retour au neutre, ballon mort (coup d'envoi) : tout de suite, et pour les matchs suivants.
    jeu.call('consignes_match', { neutre: true });
    assert.deepEqual(enPlace(jeu), neutres(jeu));
    assert.equal(vue(jeu).neutre, true);
    vm(jeu, 'validateCareer(S)');
  } finally { jeu.fermer(); }
});

test('Sur pénalité : choisi avant le match, appliqué au coup d’envoi (dirigé ou confié), le changement en match vaut pour ce match', { timeout: 900000 }, () => {
  let { jeu, model } = carriere();
  try {
    const enMatch = () => vm(jeu, 'S.live.penaltyPolicies[S.live.userSide]');
    // Ce que fait vraiment le capitaine sur une pénalité à 30 m : les poteaux, oui ou non.
    const poteaux = () => vm(jeu, 'wantsPosts(S.live,S.live.userSide,30)');
    assert.equal(vue(jeu).surPenalite.valeur, 'auto');
    assert.equal(jeu.brut('consignes_match', { axe: 'penalites', valeur: 'inconnu' }).ok, false);
    jeu.call('consignes_match', { axe: 'penalites', valeur: 'touch' });
    assert.deepEqual([vue(jeu).surPenalite.valeur, vue(jeu).neutre], ['touch', false]);
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    assert.deepEqual([enMatch(), poteaux()], ['touch', false], 'coup d’envoi : pénaltouche, pas les poteaux');
    assert.deepEqual(json(jeu, 'S.live.pilotage.consignes'), neutres(jeu), 'les autres consignes restent au neutre');
    if (!vm(jeu, 'S.live.paused')) jeu.call('pause');
    jeu.call('set_penalty_policy', { policy: 'points' });
    assert.deepEqual([enMatch(), poteaux()], ['points', true]);
    model = jeu.regler(finir(jeu));
    vm(jeu, 'validateCareer(S)');
    const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
    model = jourDeMatchPret(jeu, M.jusquAuMatch(jeu, model));
    skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: false }), jeu.call);
    assert.deepEqual([enMatch(), poteaux()], ['touch', false], 'match confié : le choix d’avant-match');
    model = jeu.regler(finir(jeu));
    jeu.call('consignes_match', { axe: 'penalites', valeur: 'auto' });
    assert.deepEqual([vue(jeu).surPenalite.valeur, vue(jeu).neutre], ['auto', true]);
    assert.equal(vm(jeu, 'S.consignesCapitaine.clubs[S.club]'), undefined);
  } finally { jeu.fermer(); }
});

function finir(jeu) {
  const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
  skipMatchTalk(jeu.call('delegate'), jeu.call);
  return jeu.call('finish_round');
}

test('Brassard : capitaine, vice, suppléants dans l’ordre, puis le plus capé ; Leadership sur nos pénalités', { timeout: 900000 }, () => {
  let { jeu, model } = carriere();
  try {
    // Séance faite et groupe au complet : aucun des joueurs désignés ne peut quitter la feuille avant le coup d'envoi.
    model = jourDeMatchPret(jeu, M.jusquAuMatch(jeu, model));
    assert.equal(vue(jeu).porteur, null, 'sans désignation : personne');
    const lead = id => vm(jeu, `CDBrassard.leadership(player(${JSON.stringify(id)}))`);
    const xv = vue(jeu).candidats.filter(c => c.xv).sort((a, b) => lead(b.id) - lead(a.id) || (a.id < b.id ? -1 : 1)), cap = xv[0].id, vice = xv[1].id;
    assert.equal(xv.length, 15, 'les quinze titulaires');
    assert.ok(vue(jeu).candidats.every(c => !('leadership' in c)), 'aucune qualité exacte dans la projection (fourchettes du staff)');
    assert.ok(xv[0].penalites < 0 && xv[0].penalites >= -8 && xv.at(-1).penalites > 0 && xv.at(-1).penalites <= 4, 'discipline : −8 % à +4 % selon le Leadership');
    assert.ok(vue(jeu).candidats.every(c => ['relais', 'cadre', 'jeune', 'groupe'].includes(c.hierarchie) && typeof c.trait === 'string'), 'hiérarchie et caractère du Vestiaire');
    jeu.call('brassard', { role: 'capitaine', playerId: vice });
    jeu.call('brassard', { role: 'vice', playerId: cap });
    // Le vice promu capitaine : échange.
    jeu.call('brassard', { role: 'capitaine', playerId: cap });
    assert.deepEqual([vue(jeu).capitaine, vue(jeu).vice, vue(jeu).porteur], [cap, vice, cap]);
    assert.deepEqual(vue(jeu).discipline, { penalites: xv[0].penalites, min: -8, max: 4 }, 'discipline du porteur du jour');
    // Suppléants : liste ordonnée, sans doublon, ni le capitaine ni le vice ; un suppléant promu quitte la liste.
    const s1 = xv[2].id, s2 = xv[3].id, s3 = xv[4].id;
    jeu.call('brassard', { role: 'suppleants', playerIds: [s1, s2, s3] });
    assert.deepEqual(vue(jeu).suppleants, [s1, s2, s3]);
    assert.equal(jeu.brut('brassard', { role: 'suppleants', playerIds: [s1, s1] }).ok, false, 'doublon refusé');
    assert.equal(jeu.brut('brassard', { role: 'suppleants', playerIds: [cap] }).ok, false, 'le capitaine n’est pas suppléant');
    assert.equal(jeu.brut('brassard', { role: 'suppleants', playerIds: ['personne'] }).ok, false);
    jeu.call('brassard', { role: 'vice', playerId: s3 });
    assert.deepEqual([vue(jeu).vice, vue(jeu).suppleants], [s3, [s1, s2]], 'suppléant promu vice');
    jeu.call('brassard', { role: 'vice', playerId: vice });
    jeu.call('brassard', { role: 'suppleants', playerIds: [s2, s1] });
    assert.equal(jeu.brut('brassard', { role: 'capitaine', playerId: 'personne' }).ok, false);
    // Il parle au nom du groupe (courriers, réunion, presse), le vice s'il est blessé.
    assert.equal(vm(jeu, 'CDRelationsV70.leader(S).id'), cap);
    assert.equal(vm(jeu, `(()=>{const p=player(${JSON.stringify(cap)}),b=p.injury;p.injury=3;try{return CDRelationsV70.leader(S).id}finally{p.injury=b}})()`), vice);

    model = M.jouerLeMatch(jeu, model, { delegue: false });
    assert.equal(jeu.brut('brassard', { role: 'capitaine', playerId: vice }).ok, false, 'pas pendant le match');
    const r = json(jeu, `(()=>{
      const l=S.live,u=l.userSide,sh=l.sheets[u],on=sh.on.slice(),minute=l.minute,out={};
      const mesure=()=>({porteur:CDBrassard.porteur(l),nous:pilotageFoul(l,u,'jeu'),eux:pilotageFoul(l,1-u,'jeu')});
      out.capitaine=mesure();
      out.direct=pilotageProjection(l).brassard;
      const b=l.pilotage.brassard;l.pilotage.brassard={capitaine:null,vice:null,suppleants:[]};l.minute+=.001;out.personne=mesure();
      const faible=activePlayers(l,u).slice().sort((a,b)=>CDBrassard.leadership(a)-CDBrassard.leadership(b))[0].id;
      l.pilotage.brassard={capitaine:faible,vice:null,suppleants:[]};l.minute+=.001;out.faible=mesure();
      l.pilotage.brassard=b;sh.on[on.indexOf(b.capitaine)]=null;out.sansCap=mesure();
      sh.on[on.indexOf(b.vice)]=null;out.sansVice1=mesure();
      sh.on[on.indexOf(b.suppleants[0])]=null;out.sansSuppleant1=mesure();
      sh.on[on.indexOf(b.suppleants[1])]=null;
      const reste=activePlayers(l,u),matchs=p=>(p.dev?.history||[]).reduce((a,h)=>a+(h.appearances||0),0)+(p.dev?.appearances||0);
      reste[4].dev.appearances=(reste[4].dev.appearances||0)+900;out.attendu=reste[4].id;out.sansVice=mesure();reste[4].dev.appearances-=900;
      sh.on=on;l.minute=minute;return out;})()`);
    assert.equal(r.capitaine.porteur, cap);
    assert.equal(r.personne.porteur, null);
    assert.ok(r.capitaine.nous < r.personne.nous, 'un meneur : moins de pénalités');
    assert.ok(r.capitaine.nous >= r.personne.nous * .919, 'effet modeste, 8 % au plus');
    assert.ok(r.faible.nous > r.personne.nous && r.faible.nous <= r.personne.nous * 1.041, 'un capitaine sans voix : un peu plus, 4 % au plus');
    assert.equal(r.capitaine.eux, r.personne.eux, 'rien pour l’adversaire');
    assert.deepEqual(r.direct, { porteur: cap, vice }, 'direct : C et V');
    assert.equal(r.sansCap.porteur, vice);
    assert.equal(r.sansVice1.porteur, s2, 'capitaine et vice sortis : premier suppléant');
    assert.equal(r.sansSuppleant1.porteur, s1, 'puis le suivant');
    assert.equal(r.sansVice.porteur, r.attendu, 'plus aucun désigné sur le terrain : le plus capé');
    vm(jeu, 'validateCareer(S)');
    assert.throws(() => vm(jeu, "nativeSystems.domain('consignesCapitaine').validate({consignesCapitaine:{version:1,clubs:{29:{consignes:{rythme:'normal'},capitaine:null,vice:null,suppleants:[]}}}})"));
    assert.throws(() => vm(jeu, "nativeSystems.domain('consignesCapitaine').validate({consignesCapitaine:{version:1,clubs:{29:{consignes:{},capitaine:'a',vice:null,suppleants:['a']}}}})"));
  } finally { jeu.fermer(); }
});

test('Carrière d’avant (sans la marque) : aucun état, commandes refusées, chaque match repart au neutre', { timeout: 900000 }, () => {
  let { jeu, model } = carriere('0');
  try {
    assert.equal(vue(jeu), null);
    assert.equal(jeu.brut('consignes_match', { axe: 'rythme', valeur: 'rapide' }).ok, false);
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    jeu.call('set_consignes', { axe: 'rucks', valeur: 'agressive' });
    assert.equal(vm(jeu, "'brassard' in S.live.pilotage"), false);
    assert.equal(vm(jeu, "CDBrassard.facteur(S.live,S.live.userSide)"), 1);
    model = jeu.regler(finir(jeu));
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model), { delegue: false });
    assert.deepEqual(enPlace(jeu), neutres(jeu));
    assert.equal(vm(jeu, 'S.consignesCapitaine'), undefined);
  } finally { jeu.fermer(); }
});

test('Match confié au staff : consignes du manager et brassard au coup d’envoi, les réglages du staff ne sont pas gardés', { timeout: 900000 }, () => {
  let { jeu, model } = carriere();
  try {
    // Un adjoint très compétent, et avant chaque match un groupe au complet avec le capitaine désigné sur la feuille : une blessure
    // ou une rotation des matchs d'avant ne change rien à ce que ce test regarde.
    vm(jeu, 'niveauStaff=()=>99');
    const pret = (m, cap) => {
      m = jourDeMatchPret(jeu, m);
      if (vm(jeu, `S.lineup.includes(${JSON.stringify(cap)})`)) return m;
      return jeu.call('set_lineup', { slot: posteDuCap, playerId: cap });
    };
    let posteDuCap;
    const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
    const lead = id => vm(jeu, `CDBrassard.leadership(player(${JSON.stringify(id)}))`);
    const memoire = () => json(jeu, 'S.consignesCapitaine.clubs[S.club]');
    const duManager = { rythme: 'rapide', rucks: 'agressive' }, attendues = { ...neutres(jeu), ...duManager };
    const coupDEnvoi = cap => {
      assert.equal(vm(jeu, 'S.live.minute'), 0);
      assert.deepEqual(enPlace(jeu), attendues, 'coup d’envoi : consignes du manager');
      assert.deepEqual(json(jeu, 'S.live.pilotage.depuis'), { rythme: 0, rucks: 0 }, 'posées à la minute 0');
      assert.equal(json(jeu, 'S.live.pilotage.brassard').capitaine, cap);
      assert.equal(vm(jeu, 'CDBrassard.porteur(S.live)'), cap, 'le capitaine désigné porte le brassard');
      const f = vm(jeu, 'CDBrassard.facteur(S.live,S.live.userSide)');
      assert.ok(f < 1 && f >= .92, 'un meneur : nos pénalités baissent, de 8 % au plus (' + f + ')');
      assert.equal(vm(jeu, 'CDBrassard.facteur(S.live,1-S.live.userSide)'), 1, 'rien pour l’adversaire');
    };
    model = jourDeMatchPret(jeu, M.jusquAuMatch(jeu, model));
    const cap = vue(jeu).candidats.filter(c => c.xv).sort((a, b) => lead(b.id) - lead(a.id) || (a.id < b.id ? -1 : 1))[0].id;
    posteDuCap = vm(jeu, `S.lineup.indexOf(${JSON.stringify(cap)})`);
    jeu.call('consignes_match', { axe: 'rythme', valeur: 'rapide' });
    jeu.call('consignes_match', { axe: 'rucks', valeur: 'agressive' });
    jeu.call('brassard', { role: 'capitaine', playerId: cap });
    const avant = memoire();
    assert.deepEqual(avant, { consignes: duManager, capitaine: cap, vice: null, suppleants: [] });
    // Deux matchs confiés du coup d'envoi au coup de sifflet : par « confier » après le coup d'envoi, puis par le coup
    // d'envoi délégué (begin_match { delegated }, feuille du manager gardée).
    let duStaff = 0, surNosAxes = 0;
    for (const depart of [{}, { delegated: true, composition: false }]) {
      model = pret(model, cap);
      skipMatchTalk(jeu.call('begin_match', depart), jeu.call);
      coupDEnvoi(cap);
      // Arbitre très sévère au sol : dès la 5e minute, l'adjoint passe les rucks sur « prudente », contre le choix du manager.
      vm(jeu, 'S.live.pilotage.arbitre.rucks=5');
      skipMatchTalk(jeu.call('delegate'), jeu.call);
      assert.equal(vm(jeu, 'S.live.finished'), true);
      duStaff += vm(jeu, "S.live.pilotage.journal.filter(j=>j.auteur==='staff').length");
      surNosAxes += Object.keys(duManager).filter(axe => enPlace(jeu)[axe] !== duManager[axe]).length;
      assert.deepEqual(memoire(), avant, 'les consignes du staff ne remplacent pas celles du manager');
      model = M.jusquAuMatch(jeu, jeu.regler(jeu.call('finish_round')));
    }
    assert.ok(duStaff > 0, 'le staff a réglé des consignes pendant les matchs confiés');
    assert.ok(surNosAxes > 0, 'dont une consigne choisie par le manager');
    // Troisième match, confié par le geste habituel des suites (M.jouerLeMatch, delegue par défaut) : mémoire intacte,
    // et le suivant repart encore des consignes du manager.
    model = M.jouerLeMatch(jeu, model);
    assert.deepEqual(memoire(), avant);
    model = M.jouerLeMatch(jeu, pret(M.jusquAuMatch(jeu, model), cap), { delegue: false });
    coupDEnvoi(cap);
    vm(jeu, 'validateCareer(S)');
  } finally { jeu.fermer(); }
});
