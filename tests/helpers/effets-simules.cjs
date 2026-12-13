'use strict';
// Outils communs aux preuves des effets de match simulé (lot F1, 05/12/2026) : empreinte de l'état des joueurs, relevé
// en lecture seule des matchs suivis de loin, avance de la carrière. Utilisés tels quels par le générateur de la base
// figée sur main (scripts/generer-effets-simules-main.cjs) et par tests/effets-simules-*.cjs.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const J = require('../../native/engine/action-journal.cjs');
const { STOPS } = require('../../native/engine/continuer.cjs');
const M = require('./carriere-monde.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const lignes = dir => { const f = path.join(profil(dir), J.FILE); return fs.existsSync(f) ? fs.readFileSync(f, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)) : []; };
const ignorer = Object.keys(STOPS).filter(k => !STOPS[k].mandatory);
const ouvrir = (dataDir, extra = {}) => M.ouvrir({ dataDir, journal: true, deferredCommits: true, testVm: true, ...extra });

// Empreinte de tous les joueurs de tous les clubs (condition, blessure, charge, minutes, commotion) et de la graine.
function empreinte(jeu) {
  const texte = jeu.bridge.vm.run(`JSON.stringify({date:CDWorldCareer.calendarToday(S),season:S.season,round:S.round,
   clubs:S.clubs.map(c=>c.players.map(p=>[p.id,p.condition,p.injury||0,p.physicalLoad??null,p.managerLoad??null,p.dev?.minutes??null,
    p.dev?.appearances??null,p.commotion??null,p.injuryOrigin??null]))})`);
  return { date: JSON.parse(texte).date, graine: jeu.bridge.vm.seed(), sha: crypto.createHash('sha256').update(texte).digest('hex') };
}

// Relevé des matchs suivis de loin : état de chaque joueur avant la rencontre (crochet __mesureRapide, lu avant tout effet)
// puis après les effets de son club (enveloppe de commotion.quickMatch, appelée juste après, avec les minutes jouées).
function poserReleve(jeu) {
  return jeu.bridge.vm.run(`(()=>{
   const A=globalThis.__F1={teamMatches:0,app:0,minutes:0,inj:0,injWeeks:0,condDrop:0,fatAdd:0};
   const snap=id=>new Map(S.clubs[id].players.map(p=>[p.id,{c:p.condition,i:p.injury||0,f:p.physicalLoad?.fatigue??0}]));
   const rap=new Map();
   globalThis.__mesureRapide=f=>{rap.set(f.id,{[f.homeId]:snap(f.homeId),[f.awayId]:snap(f.awayId)});};
   const cs=nativeSystems.domain('clubSupport'),cm=cs.commotion,q=cm.quickMatch;
   cs.commotion={...cm,quickMatch:function(s,f,id,minutes){const r=q.apply(cm,arguments);const e=rap.get(f.id)?.[id];
    if(e){A.teamMatches++;for(const p of S.clubs[id].players){const b=e.get(p.id),m=minutes.get(p.id)||0;if(!b||!m)continue;
     A.app++;A.minutes+=m;A.condDrop+=b.c-p.condition;A.fatAdd+=(p.physicalLoad?.fatigue??0)-b.f;
     if((p.injury||0)>0&&b.i===0){A.inj++;A.injWeeks+=p.injury;}}}
    return r;}};
   return cs.commotion.quickMatch!==q;})()`);
}
const lireReleve = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(globalThis.__F1)'));
// Taux comparables : blessures pour 100 joueurs alignés, condition perdue pour 80 minutes, charge par joueur aligné.
const taux = r => ({ teamMatches: r.teamMatches, app: r.app, blessures100: r.app ? 100 * r.inj / r.app : 0, condition80: r.minutes ? 80 * r.condDrop / r.minutes : 0, charge: r.app ? r.fatAdd / r.app : 0 });

// Un pas d'avance comme le manager : match du jour joué (délégué), sinon jour suivant ou « Continuer ».
function avancer(jeu, model, continuer = false) {
  model = jeu.regler(model);
  // Amical du jour : laissé au staff par « Jour suivant » (« Continuer » le refuse).
  const amical = !!model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical';
  if (!amical && model.meta.calendarCadence?.matchReady && model.next) return jeu.regler(M.jouerLeMatch(jeu, model));
  if (continuer && !amical) return jeu.regler(jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer } }));
  return jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
}

// Copie du disque au moment d'une coupure brutale (avant la sauvegarde complète suivante).
function couper(source, cible) {
  fs.rmSync(cible, { recursive: true, force: true });
  fs.cpSync(source, cible, { recursive: true });
  fs.rmSync(path.join(profil(cible), 'profil.lock'), { force: true });
}

module.exports = { profil, lignes, ouvrir, empreinte, poserReleve, lireReleve, taux, avancer, couper, ignorer };
