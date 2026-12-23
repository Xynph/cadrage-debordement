'use strict';
// Carrière sans limite de courriers par jour : aucun courrier à décision ne se perd (décision du 23/12/2026).
// Sans limite par jour, les courriers du lundi remplissaient le plafond de la semaine (cadence.semaine) avant la veille du match :
// le plan adverse n'arrivait que 3 fois sur 9, une convocation de discipline jamais. Dans ces carrières, un courrier à décision
// (réponses à donner, nature « action », ou offre à régler sur son écran) n'est donc plus soumis à ce plafond (club-mail.cjs receive, aDecision).
// Une seule carrière Monde par graine, jouée jour par jour ; chaque jour, deux boîtes à part reçoivent le courrier du même monde,
// l'une avec la limite, l'autre sans. Recevoir un courrier ne change rien au monde : seule la règle distingue les deux boîtes.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { cadence, types: TYPES } = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

// Graine 4242 : jusqu'au lendemain de la convocation de discipline (sixième carton jaune, 08/11). Les autres : trois matchs.
const GRAINES = [[4242, '2026-11-09'], [7, '2026-10-11'], [99, '2026-10-11']];
const aDecision = type => (TYPES[type].reponses || []).length > 0 || TYPES[type].nature === 'action' || TYPES[type].aRegler === true;
// Types à délai de repos (cadence.intervalle, ou repos des joueurs ménagés) : sans limite, la lettre part plus tôt, sous une autre clé.
const aRepos = type => TYPES[type].intervalle > 0 || type === 'gene' || type === 'surcharge';
// Postés par la réception mais hors de la tournée du jour.
const HORS_TOURNEE = new Set(['point_crise', 'defaite_recit']);
const lundi = iso => { const d = new Date(iso + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7); return d.toISOString().slice(0, 10); };

// Courrier du jour `d` dans les deux boîtes, puis la carrière reprend la sienne.
const RECEVOIR = d => `(()=>{
  const boite=S.clubMail,memoire=S.memoireClub,marque=S.courrierSansLimite,copie=x=>x===undefined?undefined:JSON.parse(JSON.stringify(x)),
    poser=(cle,v)=>{if(v===undefined)delete S[cle];else S[cle]=v;},ombres=globalThis.boitesDuTest??={},out={};
  try{for(const nom of ['avec','sans']){
    poser('clubMail',ombres[nom]);poser('memoireClub',copie(memoire));poser('courrierSansLimite',nom==='sans'?{version:1}:undefined);
    const dernier=S.clubMail?.seq??0;nativeSystems.domain('clubMail').recevoir(S,'${d}');ombres[nom]=S.clubMail;
    const cles=Object.keys(S.clubMail.sent).filter(k=>S.clubMail.sent[k]==='${d}');
    out[nom]=S.clubMail.mails.filter(m=>Number(m.id.slice(5))>dernier).map(m=>({jour:'${d}',type:m.type,cles:cles.filter(k=>k.startsWith(m.type+':'))}));
  }}finally{poser('clubMail',boite);poser('memoireClub',memoire);poser('courrierSansLimite',marque);}
  return JSON.stringify(out);})()`;

function suivre(graine, fin) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, rapide: true, seed: graine });
  const recus = { avec: [], sans: [] }, matchs = [];
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' })), vu = null;
    const releve = () => {
      const d = m.meta.calendarToday;
      if (d === vu) return;
      vu = d;
      const jour = JSON.parse(jeu.bridge.vm.run(RECEVOIR(d)));
      for (const nom of ['avec', 'sans']) recus[nom].push(...jour[nom]);
    };
    releve();
    for (let i = 0; i < 400 && m.meta.calendarToday < fin; i++) {
      m = jeu.regler(m);
      if (m.meta.calendarCadence?.matchReady && m.next) { matchs.push({ id: m.next.id, jour: m.meta.calendarToday }); m = M.jouerLeMatch(jeu, m); }
      else if (m.live) m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
      else m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
      releve();
    }
    assert.ok(m.meta.calendarToday >= fin, 'carrière arrêtée le ' + m.meta.calendarToday);
  } finally { jeu.fermer(); }
  return { recus, matchs };
}

for (const [graine, fin] of GRAINES) test(`Graine ${graine} : sans limite, tous les courriers à décision reçus avec la limite arrivent aussi`, { timeout: 1500000 }, () => {
  const { recus: { avec, sans }, matchs } = suivre(graine, fin);
  const decisions = l => l.filter(x => aDecision(x.type)), combien = (l, type, jour) => l.filter(x => x.type === type && x.jour <= jour).length;
  const plans = l => matchs.filter(r => l.some(x => x.cles.includes('plan_adverse:' + r.id))).length;
  console.log(`Graine ${graine}, ${matchs.length} matchs : ${decisions(avec).length} courriers à décision avec la limite, ${decisions(sans).length} sans ; plan adverse ${plans(avec)} → ${plans(sans)}`);
  assert.ok(matchs.length >= 3, 'au moins trois matchs du manager : ' + matchs.length);

  const cles = new Set(sans.flatMap(x => x.cles));
  const perdus = decisions(avec).filter(x => aRepos(x.type) ? combien(sans, x.type, x.jour) < combien(avec, x.type, x.jour) : !x.cles.every(k => cles.has(k)));
  assert.deepEqual(perdus.map(x => x.jour + ' ' + x.type), [], 'courriers à décision perdus sans la limite');
  assert.equal(plans(sans), matchs.length, 'un plan adverse avant chaque match');

  // Le plafond de la semaine a bien été dépassé par ces courriers (sinon le test ne dirait rien), et il tient pour les autres.
  const semaines = {}, plafond = cle => cadence.semaine[cle.slice(11)] ?? 2;
  for (const x of sans) {
    const t = TYPES[x.type], s = semaines[lundi(x.jour) + ' ' + t.categorie] ??= { decisions: 0, autres: 0 };
    if (aDecision(x.type)) s.decisions++; else if (!t.horsPlafond && t.declencheur !== 'suite' && !HORS_TOURNEE.has(x.type)) s.autres++;
  }
  assert.ok(Object.entries(semaines).some(([cle, s]) => s.decisions > plafond(cle)), 'au moins une semaine au-delà du plafond de sa catégorie');
  for (const [cle, s] of Object.entries(semaines)) assert.ok(s.autres <= plafond(cle), 'plafond de la semaine tenu pour les courriers sans décision : ' + cle + ', ' + s.autres);
});
