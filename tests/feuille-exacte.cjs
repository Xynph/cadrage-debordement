'use strict';
// Feuille de match toujours exacte (24/12/2026, restes de #2017 et #2029), sur des matchs de carrière Monde de trois graines :
//  - contrôle général : les points de la feuille font le score, essais de pénalité (loi 8 : 7 points, ni marqueur ni
//    transformation) et drops compris, dans la feuille du match, les lignes de statistiques et le rapport du match ;
//  - tout ballon perdu a un joueur nommé, sur le terrain, le même pour le récit, la feuille et la note (marque
//    `perteNommee`) ; sans la marque, journal d'avant et match identique ;
//  - brassard : capitaine, vice puis suppléants, à chaque minute, sur carton jaune, rouge, blessure et en seconde période.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { worldYouth } = require('./helpers/youth-world-harness.cjs');
const nativeModel = require('../native/engine/model.cjs');
const nativeDecisions = require('../native/engine/decisions.cjs');
const MS = require('../native/engine/match-stats.cjs');
const { moteur } = require('../native/engine/match-notes.cjs');

const GRAINES = [[827381, 0], [61227, 7], [99173, 21]], PAR_GRAINE = 22;
const SANS_NOM = s => s.kind === 'turnover' || s.loi === 'injouable';

// Un match par rencontre du calendrier, chacun depuis le même état et son propre tirage.
function jouer(t, i, ancien, seed) {
  t.setSeed((seed + 7919 * (i + 1)) >>> 0);
  t.run(`globalThis.nativeAncienPerteNommee=${ancien};{const L=CDWorldCareer.fixtures(S),f=L[(${i}*7)%L.length],pair=[f.homeId,f.awayId];for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
   S.club=pair[${i}%2];const l=createRugbyMatch(pair,null,false);for(let n=0;!l.finished;n++){if(n>4000)throw Error('boucle');l.paused=false;advanceRugby(l)}S.live=l}`);
  return JSON.parse(t.run(`(()=>{const l=S.live,joueurs={};for(const ci of l.pair)for(const p of S.clubs[ci].players)joueurs[p.id]={skills:p.skills};
   return JSON.stringify({version:l.perteVersion??null,events:l.events,score:l.score,tries:l.tries,stats:l.stats,joueurs})})()`));
}

const MATCHS = [], ANCIENS = [], LIGNES = [], RAPPORTS = [];
for (const [seed, club] of GRAINES) {
  const t = worldYouth({ seed, club }), depart = t.checkpoint();
  let projetes = 0;
  for (let i = 0; i < PAR_GRAINE; i++) {
    t.restore(depart);
    const m = { cle: seed + ':' + i, ...jouer(t, i, false, seed) };
    MATCHS.push(m);
    if (m.stats.some(s => s.penaltyTries || s.drops) && projetes < 4) {
      projetes++;
      t.prepareNativeProjection();
      LIGNES.push([m, JSON.parse(t.run(`JSON.stringify((${nativeModel.toString()})().live.statsRows)`))]);
      RAPPORTS.push([m, JSON.parse(t.run(`JSON.stringify((${nativeDecisions.toString()})().report)`))]);
    }
    if (i < 6) { t.restore(depart); ANCIENS.push([m, jouer(t, i, true, seed)]); }
  }
  t.close();
}
const scenes = m => m.events.map(e => e.scene).filter(Boolean);
const penalites = (m, s) => m.events.filter(e => e.scene?.loi === 'essai-penalite' && e.scene.team === s);

test('Contrôle général : les points de la feuille font le score', () => {
  let vus = 0;
  for (const m of MATCHS) {
    const f = MS.feuilleStatistiques(m.events, { cle: m.cle, joueurs: m.joueurs });
    for (const s of [0, 1]) {
      const attendus = penalites(m, s);
      vus += attendus.length;
      assert.equal(f.equipes[s].points, m.score[s], m.cle + ' : points de la feuille');
      assert.equal(f.equipes[s].essais, m.tries[s], m.cle + ' : essais de la feuille');
      const joueurs = Object.values(f.joueurs).filter(j => j.camp === s).reduce((a, j) => a + j.points, 0);
      assert.equal(joueurs + 7 * attendus.length, m.score[s], m.cle + ' : aucun joueur crédité de l’essai de pénalité');
      assert.deepEqual(f.essaisPenalite.filter(e => e.camp === s), attendus.map(e => ({ camp: s, minute: e.min, points: 7 })), m.cle + ' : équipe, minute, 7 points');
    }
  }
  assert.ok(vus >= 3, 'essais de pénalité observés : ' + vus);
});

test('Lignes de statistiques : essais, essais de pénalité, transformations, pénalités et drops font le score', () => {
  let penalitesVues = 0;
  for (const [m, lignes] of LIGNES) {
    const lire = (label, cote) => Number(String(lignes.find(l => l.label === label)?.[cote] ?? 0).split(' / ')[0]);
    ['home', 'away'].forEach((cote, s) => {
      const pt = lire('Dont essais de pénalité', cote);
      assert.equal(pt, penalites(m, s).length, m.cle);
      penalitesVues += pt;
      assert.equal(5 * (lire('Essais', cote) - pt) + 7 * pt + 2 * lire('Transformations', cote) + 3 * lire('Tirs de pénalité', cote) + 3 * lire('Drops réussis', cote), m.score[s], m.cle + ' : somme des lignes');
    });
    const detail = lignes.find(l => l.label === 'Dont essais de pénalité')?.detail || [];
    assert.equal(detail.length, penalites(m, 0).length + penalites(m, 1).length, m.cle + ' : une ligne datée par essai de pénalité');
  }
  assert.ok(penalitesVues >= 2, 'essais de pénalité projetés : ' + penalitesVues);
});

test('Rapport du match : l’essai de pénalité est nommé, les autres ont leur marqueur', () => {
  for (const [m, rapport] of RAPPORTS) {
    const attendu = m.events.filter(e => e.type === 'try').map(e => e.scene.loi === 'essai-penalite');
    assert.deepEqual(rapport.essais.map(e => e.penalite === true), attendu, m.cle);
    assert.ok(rapport.essais.every(e => e.penalite === true || e.name), m.cle + ' : marqueurs');
  }
});

test('Ballons perdus : toujours un joueur nommé, le même pour le récit, la feuille et la note', () => {
  let vite = 0, injouables = 0;
  for (const m of MATCHS) {
    const attendu = {};
    m.events.forEach(e => {
      const s = e.scene; if (!s || !SANS_NOM(s) && s.kind !== 'hand-fault') return;
      const perdant = s.kind === 'hand-fault' ? s.team : 1 - s.team;
      assert.ok(s.offender != null && s.on[perdant].includes(s.offender), m.cle + ' : perdant nommé, sur le terrain · ' + e.text);
      if (/pénalité jouée vite/.test(e.text)) vite++;
      if (s.loi === 'injouable') injouables++;
      attendu[s.offender] = (attendu[s.offender] || 0) + 1;
    });
    const f = MS.feuilleStatistiques(m.events, { cle: m.cle, joueurs: m.joueurs });
    const lu = Object.fromEntries(Object.entries(f.joueurs).filter(([, j]) => j.ballonsPerdus).map(([id, j]) => [id, j.ballonsPerdus]));
    assert.deepEqual(lu, attendu, m.cle + ' : feuille');
    const n = moteur().noter(m.events, { cotes: Object.fromEntries(Object.entries(f.joueurs).map(([id, j]) => [id, j.camp])), feuille: f, apports: MS.apportsNote(f) }).joueurs;
    for (const [id, x] of Object.entries(attendu)) assert.equal(n[id]?.pertes, x, m.cle + ' : note');
  }
  assert.ok(vite >= 3 && injouables >= 20, `pénalités jouées vite perdues ${vite}, ballons injouables ${injouables}`);
});

test('Sans la marque « perteNommee » : journal d’avant, même match', () => {
  const nu = m => m.events.map(e => {
    if (!e.scene || !SANS_NOM(e.scene)) return e;
    const { offender, ...scene } = e.scene;
    return { ...e, text: /pénalité jouée vite/.test(e.text) ? '' : e.text, scene };
  });
  for (const [neuf, ancien] of ANCIENS) {
    assert.deepEqual([neuf.version, ancien.version], [1, null]);
    assert.ok(ancien.events.every(e => e.scene?.loi !== 'injouable' || !('offender' in e.scene)), 'aucun champ nouveau');
    assert.deepEqual([neuf.score, neuf.tries, neuf.stats], [ancien.score, ancien.tries, ancien.stats], neuf.cle + ' : résultat');
    assert.deepEqual(nu(neuf), nu(ancien), neuf.cle + ' : déroulé');
  }
});

test('Brassard : relais sur carton jaune, rouge, blessure et en seconde période, à domicile et à l’extérieur', () => {
  // Premier match des clubs 0 (à domicile) et 29 (à l'extérieur), au vrai coup d'envoi du manager.
  for (const [cote, club] of [[0, 0], [1, 29]]) {
    const t = worldYouth({ seed: 4242, club });
    t.toMatch(); t.run('beginMatch()');
    const r = JSON.parse(t.run(`(()=>{
     const l=S.live,u=l.userSide,sh=l.sheets[u];
     const ordre=[7,3,11,12,13,14].map(i=>sh.on[i]);
     l.pilotage.brassard={capitaine:ordre[0],vice:ordre[1],suppleants:ordre.slice(2)};
     const fautes=[],faits=[],fait={};let periode2=0;
     const lire=()=>{const actifs=activePlayers(l,u).map(p=>p.id),attendu=ordre.find(id=>actifs.includes(id)),b=pilotageProjection(l).brassard;
      if(b.porteur!==CDBrassard.porteur(l)||attendu!==undefined&&b.porteur!==attendu||!actifs.includes(b.porteur))fautes.push([l.minute,b.porteur,attendu]);
      if(b.vice!==null&&(b.vice===b.porteur||b.vice!==ordre[1]||!actifs.includes(b.vice)))fautes.push([l.minute,'vice',b.vice]);
      return b.porteur};
     const noter=(nom,agir)=>{if(fait[nom])return;const avant=lire();if(!agir(avant))return;fait[nom]=true;faits.push([nom,l.minute,avant,lire()])};
     for(let n=0;!l.finished;n++){if(n>4000)throw Error('boucle');l.paused=false;
      if(l.minute>=12)noter('jaune',id=>id===ordre[0]&&giveMatchCard(l,u,id,'yellow'));
      if(l.minute>=30)noter('retour',id=>id===ordre[0]);
      if(l.minute>=45)noter('rouge',id=>id===ordre[0]&&giveMatchCard(l,u,id,'red'));
      if(l.minute>=55)noter('blessure',id=>{const slot=sh.on.indexOf(id);if(slot<0)return false;const p=matchPlayer(l,u,id);p.injury=3;
       const q=sh.bench.map(b=>matchPlayer(l,u,b)).find(b=>slotEligible(b,slot)&&!b.injury&&makeSub(l,u,slot,b.id));if(!q)sh.on[slot]=null;return true});
      advanceRugby(l);lire();if(l.flow?.period===2)periode2++;}
     return JSON.stringify({u,ordre,fautes,faits,periode2});})()`));
    assert.equal(r.u, cote);
    assert.deepEqual(r.fautes, [], 'le porteur est toujours le premier de l’ordre présent sur le terrain');
    assert.ok(r.periode2 > 20, 'seconde période suivie');
    // Vrai match du manager, avec ballons injouables nommés : la sauvegarde l'accepte.
    assert.ok(t.run("S.live.events.some(e=>e.scene?.loi==='injouable'&&e.scene.offender)"), 'ballon injouable nommé dans le match du manager');
    t.run('validateActionScenes(S.live,S)');
    const par = Object.fromEntries(r.faits.map(([nom, , avant, apres]) => [nom, [avant, apres]]));
    for (const nom of ['jaune', 'retour', 'rouge', 'blessure']) assert.ok(par[nom], nom + ' joué');
    assert.notEqual(par.jaune[1], r.ordre[0], 'jaune : le brassard passe au suivant');
    assert.equal(par.retour[0], r.ordre[0], 'fin de l’exclusion : il revient au capitaine');
    assert.notEqual(par.rouge[1], r.ordre[0], 'rouge : le brassard passe au suivant');
    assert.notEqual(par.blessure[1], par.blessure[0], 'blessure : le brassard passe au suivant');
    t.close();
  }
});
