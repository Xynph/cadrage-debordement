'use strict';
// Après un match, aucun courrier de la Réception ne propose une réponse que le moteur refuse ensuite
// (chantier du 15/12/2026 : « Intégrer » un jeune du centre, semaine de doublon « jeunes », séance de la semaine).
// Carrière Monde jouée match après match ; à chaque état, chaque réponse annoncée possible est essayée sur une copie
// de la carrière (la carrière jouée n'est pas touchée).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

// Essai à blanc : la réponse est jouée sur une copie de S, restituée ensuite (graine comprise).
const ESSAI = (id, choix) => `(()=>{const keep=S;let out;try{S=JSON.parse(JSON.stringify(keep));nativeSystems.execute('club_mail_reply',{id:${JSON.stringify(id)},choice:${JSON.stringify(choix)}});out='OK'}catch(e){out='REFUS '+e.message}finally{S=keep}return out})()`;

test('Après un match : toute réponse proposée par un courrier est acceptée par le moteur', { timeout: 900000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-courriers-apres-match-'));
  try {
    const jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false, journal: true, savePolicy: 'semaine' });
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const vm = jeu.bridge.vm, vus = new Set(), refus = [];
    let essais = 0;
    const controler = (etat, model) => {
      const jour = vm.run('(S.live?(S.live.finished?"match fini":"match"):"-")+"/séance "+S.trained');
      for (const mail of model.clubLife.clubMail.mails.filter(x => x.status === 'nouveau')) {
        for (const r of mail.reponses) {
          if (!r.disponible || r.ouvrir) continue;
          const cle = mail.type + '/' + r.id + ' (' + jour + ')';
          if (vus.has(cle)) continue;
          vus.add(cle);
          essais++;
          const verdict = vm.run(ESSAI(mail.id, r.id));
          if (verdict !== 'OK') refus.push(etat + ' · ' + cle + ' : ' + verdict);
        }
      }
    };
    for (let k = 0; k < 5; k++) {
      m = M.jusquAuMatch(jeu, m);
      controler('avant le match', m);
      m = M.jouerLeMatch(jeu, m);
      controler('après le match', m);
      m = M.jusquALaSemaineSuivante(jeu, m);
    }
    assert.ok(essais >= 40, 'au moins 40 réponses essayées : ' + essais);
    assert.deepEqual(refus, [], 'réponses proposées puis refusées :\n' + refus.join('\n'));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Après un match : « Intégrer » un jeune du centre n\'est proposé qu\'une fois la journée close', { timeout: 600000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-courriers-integrer-'));
  try {
    const jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false, journal: true, savePolicy: 'semaine' });
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const vm = jeu.bridge.vm;
    m = M.jusquAuMatch(jeu, m);
    m = M.jouerLeMatch(jeu, m);
    assert.equal(vm.run('!!S.live'), true, 'journée encore ouverte après le match');
    // Courrier « pépite » posé sur un jeune du centre, comme à la réception.
    const posé = vm.run(`(()=>{const y=(S.development.academy||[])[0];if(!y)return null;const st=S.clubMail;const id='mail-'+(++st.seq);
      st.mails.push({id,type:'pepite',date:CDWorldCareer.calendarToday(S),f:0,vars:{},player:y.id,status:'nouveau',choice:null});return id})()`);
    assert.ok(posé, 'un jeune au centre');
    const lire = () => JSON.parse(vm.run(`JSON.stringify(nativeSystems.domain('clubMail').project().mails.find(x=>x.id===${JSON.stringify(posé)}).reponses.find(r=>r.id==='integrer'))`));
    assert.equal(lire().disponible, false, 'journée ouverte : « Intégrer » indisponible');
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});
