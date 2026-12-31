'use strict';
// Dilemmes de gestion branchés dans la carrière Monde (native/engine/dilemmes-carriere.cjs) : actifs seulement avec la
// marque posée à la création ; l'avance s'arrête à l'ouverture, la décision applique ses effets, les suites arrivent par courrier.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const FORCER = 'CDDilemmes.REGLES.plafonds.probaParJour=1';
function avancer(jeu, m, fini, limite = 60) {
  for (let n = 0; n < limite && !fini(m); n++) {
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    m = jeu.regler(m);
    if (fini(m)) break;
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  return m;
}

test('Carrière sans marque (parties déjà commencées) : aucun dilemme, aucun bloc ajouté', () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, mandatoryPress: false });
  try {
    let m = M.creer(jeu);
    const vm = code => jeu.bridge.vm.run(code);
    vm(FORCER);
    m = avancer(jeu, m, x => x.clubLife.dilemmes?.ouvert, 30);
    assert.equal(vm('S.dilemmesVersion'), undefined);
    assert.equal(vm('S.dilemmes'), undefined);
    assert.equal(m.clubLife.dilemmes, null);
  } finally { jeu.fermer(); }
});

test('Carrière marquée : un dilemme s’ouvre sur la situation, « Continuer » s’arrête, le choix agit et le courrier suit', () => {
  const jeu = M.ouvrir({ testVm: true, dilemmes: true, simulation: true, mandatoryPress: false });
  try {
    let m = M.creer(jeu);
    const vm = code => jeu.bridge.vm.run(code);
    assert.equal(vm('S.dilemmesVersion'), 1);
    assert.equal(vm('CDDilemmes.semaine(S)'), vm('S.clubs[S.club].players.reduce((n,p)=>n+p.salary,0)'), 'une semaine de salaires, comme aux Finances');
    assert.ok(vm('4*CDDilemmes.semaine(S)<S.clubs[S.club].cash'), 'le dilemme le plus cher tient dans la caisse de départ');
    vm(FORCER);
    m = avancer(jeu, m, x => x.clubLife.dilemmes?.ouvert);
    const o = m.clubLife.dilemmes.ouvert;
    assert.ok(o, 'un dilemme s’est ouvert');
    assert.ok(o.options.length >= 2 && o.options.every(x => x.benefice.mot && x.cout.mot));
    assert.doesNotMatch(JSON.stringify(o), /"(effets|immediat|suites|sem)"/);
    // Un seul à la fois : l'avance ne rouvre rien tant qu'il est ouvert.
    assert.equal(vm('S.dilemmes.dossiers.filter(d=>d.etat==="ouvert"||d.etat==="grace").length'), 1);
    const sans = o.options.find(x => x.marge === 0) || o.options[0];
    const avant = JSON.parse(vm('JSON.stringify({cash:S.clubs[S.club].cash,moral:S.morale,fans:S.pressRelations.fanTrust,presse:S.pressRelations.mediaTrust,conseil:S.pressRelations.boardPressure,joueurs:S.clubs[S.club].players.map(p=>[p.condition,p.injury,p.satisfaction?.score,p.contractEnd])})'));
    assert.equal(jeu.brut('dilemme_decider', { id: o.id, choix: 'inconnu' }).ok, false);
    m = jeu.call('dilemme_decider', { id: o.id, choix: sans.id });
    const apres = JSON.parse(vm('JSON.stringify({cash:S.clubs[S.club].cash,moral:S.morale,fans:S.pressRelations.fanTrust,presse:S.pressRelations.mediaTrust,conseil:S.pressRelations.boardPressure,joueurs:S.clubs[S.club].players.map(p=>[p.condition,p.injury,p.satisfaction?.score,p.contractEnd])})'));
    assert.notDeepEqual(apres, avant, 'la décision a un effet visible sur le club');
    assert.equal(m.clubLife.dilemmes.ouvert, null);
    assert.equal(jeu.brut('dilemme_decider', { id: o.id, choix: sans.id }).ok, false, 'déjà tranché');
    // Les suites arrivent plus tard, en Réception.
    const avantCourrier = JSON.parse(vm('JSON.stringify(S.clubMail?.mails?.filter(x=>x.type==="dilemme_suite").length||0)'));
    m = avancer(jeu, m, () => false, 50);
    const dossier = JSON.parse(vm('JSON.stringify(S.dilemmes.dossiers[0])'));
    const courriers = JSON.parse(vm('JSON.stringify(S.clubMail.mails.filter(x=>x.type==="dilemme_suite").length)'));
    if (dossier.suites.length) {
      assert.ok(dossier.suites.every(x => x.fait), 'suites arrivées à leur date');
      assert.ok(courriers > avantCourrier, 'courrier de suite');
    }
  } finally { jeu.fermer(); }
});

test('Carrière marquée : le temps s’arrête une fois à l’ouverture, et le défaut s’applique sans réponse', () => {
  const jeu = M.ouvrir({ testVm: true, dilemmes: true, simulation: true, mandatoryPress: false });
  try {
    let m = M.creer(jeu);
    const vm = code => jeu.bridge.vm.run(code);
    vm(FORCER);
    let arret = null;
    for (let n = 0; n < 60 && !arret; n++) {
      if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
      const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday });
      assert.equal(r.ok, true, r.error);
      m = jeu.regler(r.model);
      if (m.clubLife.dilemmes?.ouvert) arret = r.stop || r.model?.meta?.stop || true;
    }
    assert.ok(arret, 'l’avance s’est arrêtée sur le dilemme');
    const id = m.clubLife.dilemmes.ouvert.id;
    m = avancer(jeu, m, x => !x.clubLife.dilemmes?.ouvert, 20);
    assert.equal(m.clubLife.dilemmes?.ouvert ?? null, null, 'à l’échéance le temps tranche');
    assert.equal(vm(`S.dilemmes.dossiers.find(d=>d.id===${JSON.stringify(id)}).choisi.parDefaut`), true);
  } finally { jeu.fermer(); }
});

// La sauvegarde n'accepte qu'une satisfaction de 20 à 95 (dist/saves.js) : un dilemme ne doit jamais l'en faire sortir.
for (const [titre, modele, choix, depart, attendu] of [
  ['au-dessus de 95', 'alerte_medicale', 'jouer', 93, 95],
  ['sous 20', 'jeune_temps_de_jeu', 'patienter', 22, 20],
  // +12 puis -3 (cadres) sur le même joueur : dans la plage à l'arrivée, résultat inchangé (rejeu des anciens journaux).
  ['passage au-dessus de 95 puis retour', 'prodige_convoite', 'prime', 84, 93]
]) {
  test('Satisfaction et sauvegarde, ' + titre + ' : la décision est acceptée', () => {
    // Sans le mode simulation : chaque commande valide la carrière, comme dans le jeu.
    const jeu = M.ouvrir({ testVm: true, dilemmes: true, mandatoryPress: false });
    try {
      M.creer(jeu);
      const vm = code => jeu.bridge.vm.run(code);
      // Sans marge de revirement : les effets tombent dans la commande de décision.
      vm(`for(const x of CDDilemmes.REGLES.modeles)for(const o of x.options)o.grace=0`);
      const id = vm(`(()=>{const L=[...S.clubs[S.club].players].sort((a,b)=>b.rating-a.rating),j=L[0],t=L[20];
        for(const [p,n] of [[j,${depart}],[t,65]])ensureSatisfaction(p).score=n;
        const a=p=>({id:p.id,name:p.name,age:p.age});
        return CDDilemmes.ouvrir(S,'${modele}',{acteurs:{joueur:a(j),autre:a(t)},faits:{}},CDWorldCareer.calendarToday(S)).id;})()`);
      const joueur = vm('S.dilemmes.dossiers[0].acteurs.joueur.id');
      const r = jeu.brut('dilemme_decider', { id, choix });
      assert.equal(r.ok, true, JSON.stringify(r.error || r).slice(0, 300));
      assert.equal(vm(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(joueur)}).satisfaction.score`), attendu);
    } finally { jeu.fermer(); }
  });
}

test('Carrière commencée la veille : aucun dilemme avant le premier match, puis il arrive dès qu’un sujet se présente', () => {
  const jeu = M.ouvrir({ testVm: true, dilemmes: true, simulation: true, mandatoryPress: false });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const vm = code => jeu.bridge.vm.run(code);
    vm(FORCER);
    assert.equal(vm('S.dilemmesApresMatch'), 1);
    for (let n = 0; n < 5 && !m.meta.calendarCadence.matchReady; n++) m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
    assert.equal(vm('S.dilemmes'), undefined, 'rien avant le premier match');
    assert.equal(m.clubLife.dilemmes?.ouvert ?? null, null);
    m = M.jouerLeMatch(jeu, m);
    for (let n = 0; n < 6 && !m.clubLife.dilemmes?.ouvert; n++) m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
    assert.equal(vm('S.dilemmesApresMatch'), undefined);
    assert.ok(m.clubLife.dilemmes.ouvert, 'le dilemme suit le premier match');
    assert.ok(m.clubLife.dilemmes.ouvert.options.length >= 2);
  } finally { jeu.fermer(); }
});
