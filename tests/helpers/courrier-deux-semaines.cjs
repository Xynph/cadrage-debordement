'use strict';
// Deux semaines de courrier (marque `courrierDeuxSemaines`, club-mail.cjs ranger) : la même carrière jouée avec et sans la règle, et ce
// qui doit rester identique au bit près : toutes les lettres envoyées, et toute la carrière hors du contenu des boîtes.
const assert = require('node:assert/strict'), { createHash } = require('node:crypto');
const M = require('./carriere-monde.cjs');
const empreinte = t => createHash('sha256').update(String(t)).digest('hex').slice(0, 16);

// Joue `jours` journées (ou jusqu'à la fin de la saison) ; `chaque(jeu, model, n)` après chaque journée.
function jouer({ graine, regle, jours = 400, club = 29, chaque = null, options = {} }) {
  const jeu = M.ouvrir({ testVm: true, rapide: true, seed: graine, partieJoueur: true, arriveeClub: true, courrierDeuxSemaines: regle, ...options });
  const run = src => jeu.bridge.vm.run(src), lettres = new Map();
  let model = M.creer(jeu, club), n = 0;
  const relever = () => {
    for (const m of JSON.parse(run(`JSON.stringify((S.clubMail?.mails??[]).map(m=>[m.id,m.type,m.date,m.f,m.t??null,m.player,m.club??null,m.affaire??null,m.vars]))`))) if (!lettres.has(m[0])) lettres.set(m[0], JSON.stringify(m));
    for (const m of JSON.parse(run('JSON.stringify(S.national?.mail??[])'))) lettres.set(m.id, JSON.stringify(m)); // dernier texte vu de chaque courrier de sélection
  };
  for (; n < jours && run('S.phase') !== 'ended'; n++) {
    model = jeu.regler(model); relever();
    if (model.meta.calendarCadence?.matchReady && model.next) model = M.jouerLeMatch(jeu, model);
    else {
      const r = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
      if (!r.ok && run('S.phase') === 'ended') break;
      assert.equal(r.ok, true, model.meta.calendarToday + ' : ' + r.error);
      model = r.model;
    }
    relever();
    if (chaque) chaque(jeu, model, n);
  }
  return { jeu, model, run, lettres, journees: n };
}

// Empreinte de chaque section de la carrière ; boîtes : seulement ce qui n'est pas la liste des lettres.
function sections(run) {
  const brut = JSON.parse(run(`JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>{
    if(k==='clubMail'){const {mails,anciens,...reste}=S.clubMail;reste.memo={...reste.memo,calendar:undefined};return [k,JSON.stringify(reste)];}
    if(k==='national'&&S.national)return [k,JSON.stringify({...S.national,mail:undefined})];
    if(k==='calendarMail'&&S.calendarMail)return [k,JSON.stringify({...S.calendarMail,messages:undefined})];
    return [k,JSON.stringify(S[k])];})))`));
  return { ...Object.fromEntries(Object.entries(brut).map(([k, v]) => [k, empreinte(v)])) };
}

function comparer(avec, sans, quoi) {
  assert.deepEqual([...avec.lettres.values()], [...sans.lettres.values()], quoi + ' : mêmes lettres, aux mêmes dates, avec les mêmes mots');
  const a = sections(avec.run), b = sections(sans.run), ecarts = [...new Set([...Object.keys(a), ...Object.keys(b)])].filter(k => a[k] !== b[k]);
  assert.deepEqual(ecarts, [], quoi + ' : sections différentes');
  assert.equal(avec.jeu.bridge.vm.seed(), sans.jeu.bridge.vm.seed(), quoi + ' : hasard');
  return Object.keys(a).length;
}

module.exports = { jouer, sections, comparer, empreinte };
