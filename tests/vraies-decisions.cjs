'use strict';
// Gênes d'une saison jouée avec de vraies décisions (27/12/2026), club de Pro D2, carrière Monde en calendrier journalier :
//  - marque `seanceAvantMatch` : le matin du match, la séance de la semaine est faite avant la feuille, une seule fois ;
//  - marque `repriseArrivee` : un club déjà au travail le 13 juillet laisse au manager ses amicaux et son stage ;
//  - marque `vraiesDecisions` : le conseil de Gabi suit la vidéo, élision devant une voyelle ;
//  - la feuille et les consignes se règlent même quand la conférence de presse attend.
// Chaque marque absente (ligne de journal d'avant) rend l'ancien comportement.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const DAX = 26;
const jeu = M.ouvrir({ testVm: true, rapide: true, seed: 7 });
after(() => jeu.fermer());
const vm = code => jeu.bridge.vm.run(code), json = code => JSON.parse(vm(`JSON.stringify(${code})`));

test('arrivée : amicaux et stage restent à décider le 13 juillet', { timeout: 200000 }, () => {
  const creer = ancien => {
    vm(`globalThis.nativeAncienneRepriseArrivee=${ancien}`);
    jeu.call('new_career', { mode: 'world-champ', club: DAX, start: 'premiers-clubs' });
    const r = { program: vm('S.reprise.program'), jours: json('CDReprise.project().decisions.map(d=>[d.due,d.editable])') };
    vm('delete globalThis.nativeAncienneRepriseArrivee');
    return r;
  };
  assert.ok(creer(true).program, 'ligne d’avant : le staff avait déjà arrêté le programme');
  const neuf = creer(false);
  assert.equal(neuf.program, null, 'rien n’est arrêté à la place du manager');
  assert.equal(neuf.jours.length, 2);
  for (const [du, libre] of neuf.jours) { assert.ok(du >= '2026-07-13', du); assert.equal(libre, true); }
});

test('la feuille se compose pendant que la conférence de presse attend', { timeout: 200000 }, () => {
  jeu.call('new_career', { mode: 'world-champ', club: DAX, start: 'premiers-clubs' });
  // Un rendez-vous du club posé à la main : seule la garde des commandes est regardée.
  vm("S.clubMeetings.current={id:'essai',kind:'press',completed:false}");
  const garde = commande => json(`(()=>{try{return nativeSystems.domain('clubMeetings').guard(${JSON.stringify(commande)},{})===true}catch(e){return String(e.message||e)}})()`);
  assert.notEqual(garde('advance_day'), true, 'le rendez-vous reste dû avant d’avancer');
  for (const commande of ['auto_lineup', 'set_lineup', 'set_tactics', 'finisseurs_plan', 'espoir_appeler', 'playbook_combo']) assert.equal(garde(commande), true, commande);
  vm('S.clubMeetings.current=null');
});

test('matin du match : la séance est faite avant la feuille, une seule fois', { timeout: 300000 }, () => {
  const model = M.creer(jeu, DAX);
  vm("reglerFeuille('manuel')"); // le réglage d’une vraie partie : la feuille est au manager
  M.jusquAuMatch(jeu, model);
  assert.equal(vm('S.trained'), true, 'séance faite dès le matin');
  const etat = () => json('S.clubs[S.club].players.map(p=>[p.id,p.condition])');
  const matin = etat();
  jeu.regler(jeu.call('auto_lineup'));
  assert.deepEqual(etat(), matin, 'composer ne refait pas la séance');
});

test('vidéo d’avant-match : le conseil de Gabi suit la faiblesse annoncée, « d’ » devant une voyelle', () => {
  const videos = json("S.clubMail.mails.filter(m=>m.vars&&m.vars.faiblesse&&m.vars.adversaire)");
  assert.ok(videos.length, 'une vidéo reçue avant le premier match');
  for (const m of videos) assert.equal(m.vars.avis, /mêlée|touche/.test(m.vars.faiblesse) ? 'conquete' : 'plan', JSON.stringify(m.vars));
  const corps = ancien => json(`(()=>{const m=S.clubMail.mails.find(m=>m.vars&&m.vars.faiblesse&&m.vars.adversaire),nom=m.vars.adversaire;m.vars.adversaire='Aurillac';globalThis.nativeAnciennesDecisions=${ancien};
    try{const x=nativeSystems.domain('clubMail').project().mails.find(x=>x.id===m.id);return x.sujet+' '+x.corps}finally{delete globalThis.nativeAnciennesDecisions;m.vars.adversaire=nom}})()`);
  assert.doesNotMatch(corps(false), /\bde Aurillac/);
});

test('rumeur de départ et prolongation : jamais sur un joker médical ou un joueur prêté', () => {
  const rumeur = (joker, ancien) => json(`(()=>{const s=nativeJsonCopy(S),c=s.clubs[s.club];s.round=6;s.clubMail.mails=[];
    for(const p of c.players)p.contractEnd=s.season+2;const p=[...c.players].sort((a,b)=>b.rating-a.rating)[0];p.contractEnd=s.season;
    const est=globalThis.jokerMedicalEst;globalThis.jokerMedicalEst=id=>${joker}&&id===p.id;globalThis.nativeAnciennesDecisions=${ancien};
    try{let d=CDWorldCareer.calendarToday(s);for(let i=0;i<7;i++){d=new Date(Date.parse(d)+864e5).toISOString().slice(0,10);nativeSystems.domain('clubMail').recevoir(s,d)}
      return s.clubMail.mails.some(m=>['rumeur','prolongation'].includes(m.type)&&m.player===p.id)}
    finally{globalThis.jokerMedicalEst=est;delete globalThis.nativeAnciennesDecisions}})()`);
  assert.equal(rumeur(false, false), true, 'fin de contrat ordinaire : la presse ou son agent en parle');
  assert.equal(rumeur(true, false), false, 'joker médical : rien');
  assert.equal(rumeur(true, true), true, 'ligne d’avant la marque : ancien comportement');
});
