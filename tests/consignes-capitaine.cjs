'use strict';
// Consignes de match gardées et brassard (consignes-capitaine.cjs, 22/12/2026) : les consignes choisies avant ou pendant un
// match sont celles du coup d'envoi suivant, « Revenir au neutre » les vide ; capitaine, vice puis joueur le plus capé ;
// effet du Leadership sur nos pénalités ; sans la marque `consignesCapitaine` (carrières d'avant) : rien, match au neutre.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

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

function finir(jeu) {
  const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
  skipMatchTalk(jeu.call('delegate'), jeu.call);
  return jeu.call('finish_round');
}

test('Brassard : capitaine, vice, puis le plus capé ; Leadership sur nos pénalités', { timeout: 900000 }, () => {
  let { jeu, model } = carriere();
  try {
    model = M.jusquAuMatch(jeu, model);
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    assert.equal(vue(jeu).porteur, null, 'sans désignation : personne');
    const xv = vue(jeu).candidats.filter(c => c.xv), cap = xv[0].id, vice = xv[1].id;
    assert.ok(xv[0].leadership > xv.at(-1).leadership, 'candidats classés au Leadership');
    jeu.call('brassard', { role: 'capitaine', playerId: vice });
    jeu.call('brassard', { role: 'vice', playerId: cap });
    // Le vice promu capitaine : échange.
    jeu.call('brassard', { role: 'capitaine', playerId: cap });
    assert.deepEqual([vue(jeu).capitaine, vue(jeu).vice, vue(jeu).porteur], [cap, vice, cap]);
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
      const b=l.pilotage.brassard;l.pilotage.brassard={capitaine:null,vice:null};l.minute+=.001;out.personne=mesure();
      const faible=activePlayers(l,u).slice().sort((a,b)=>CDBrassard.leadership(a)-CDBrassard.leadership(b))[0].id;
      l.pilotage.brassard={capitaine:faible,vice:null};l.minute+=.001;out.faible=mesure();
      l.pilotage.brassard=b;sh.on[on.indexOf(b.capitaine)]=null;out.sansCap=mesure();
      sh.on[on.indexOf(b.vice)]=null;
      const reste=activePlayers(l,u),matchs=p=>(p.dev?.history||[]).reduce((a,h)=>a+(h.appearances||0),0)+(p.dev?.appearances||0);
      reste[4].dev.appearances=(reste[4].dev.appearances||0)+900;out.attendu=reste[4].id;out.sansVice=mesure();reste[4].dev.appearances-=900;
      sh.on=on;l.minute=minute;return out;})()`);
    assert.equal(r.capitaine.porteur, cap);
    assert.equal(r.personne.porteur, null);
    assert.ok(r.capitaine.nous < r.personne.nous, 'un meneur : moins de pénalités');
    assert.ok(r.capitaine.nous >= r.personne.nous * .919, 'effet modeste, 8 % au plus');
    assert.ok(r.faible.nous > r.personne.nous && r.faible.nous <= r.personne.nous * 1.041, 'un capitaine sans voix : un peu plus, 4 % au plus');
    assert.equal(r.capitaine.eux, r.personne.eux, 'rien pour l’adversaire');
    assert.equal(r.sansCap.porteur, vice);
    assert.equal(r.sansVice.porteur, r.attendu, 'ni capitaine ni vice : le plus capé');
    vm(jeu, 'validateCareer(S)');
    assert.throws(() => vm(jeu, "nativeSystems.domain('consignesCapitaine').validate({consignesCapitaine:{version:1,clubs:{29:{consignes:{rythme:'normal'},capitaine:null,vice:null}}}})"));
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
