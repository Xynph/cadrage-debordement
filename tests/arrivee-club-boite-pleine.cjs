'use strict';
// Boîte de courrier pleine avec des lettres d'arrivée (02/01/2027) : la carrière reste enregistrable et les lettres restent lisibles.
// Avant : la place, lue une seule fois, ne suivait pas le retrait d'une lettre d'arrivée ; « boîte invalide » dès l'automne de la
<<<<<<< HEAD
// 1re saison. Une saison entière : tests/arrivee-club-saison-entiere.cjs.
=======
// 1re saison. Carrière jouée jusqu'en novembre : tests/arrivee-club-octobre.cjs.
>>>>>>> claude/j02-continuer
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Boîte pleine : journées enregistrables, lettres d’arrivée gardées ; boîte déjà trop pleine remise à sa taille', () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true, seed: 7 }), vm = c => jeu.bridge.vm.run(c), lire = c => JSON.parse(vm('JSON.stringify(' + c + ')'));
  const jour = m => m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical' ? M.jouerLeMatch(jeu, m) : jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  const arrivees = statut => lire('S.clubMail.mails.filter(m=>m.arrivee!==undefined' + (statut ? '&&m.status' + statut : '') + ').map(m=>m.id)');
<<<<<<< HEAD
  const remplir = n => vm(`(()=>{const t=S.clubMail,base=t.mails.find(m=>m.status==='info'&&m.arrivee===undefined),place=${n}+160+t.mails.filter(m=>m.arrivee!==undefined).length;while(t.mails.length<place)t.mails.push({...JSON.parse(JSON.stringify(base)),id:'mail-'+(++t.seq)});})()`);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' }));
    // Lettres déjà réglées et lettre qui attend une réponse (promesse au président), plus un courrier ordinaire.
    for (let j = 0; j < 60 && !(arrivees("!=='nouveau'").length >= 4 && arrivees("==='nouveau'").length && lire("S.clubMail.mails.some(m=>m.status==='info'&&m.arrivee===undefined)")); j++) m = jour(m);
    const lettres = arrivees(); assert.ok(arrivees("!=='nouveau'").length >= 4 && arrivees("==='nouveau'").length >= 1, 'lettres réglées et en attente : ' + lettres.length);
    remplir(0); vm('validateCareer(S)');
    const dernier = lire('S.clubMail.seq');
    for (let j = 0; j < 12; j++) {
      m = jour(m);
=======
  // Boîte remplie par le jeu lui-même (courrier d'information « jeune parti ») ; n > 0 : n copies de trop, comme l'ancien moteur en laissait.
  const deposer = () => vm("nativeSystems.domain('clubMail').deposerJeuneParti(S,'essai-'+S.clubMail.seq,{joueur:'Paul Essai',poste:'Ailier',age:18,rival:'Club voisin',indemnite:20000},1)");
  const place = () => 160 + arrivees().length, remplir = n => {
    for (let k = 0; k < 200 && lire('S.clubMail.mails.length') < place(); k++) deposer();
    for (let k = 0; k < n; k++) vm("(()=>{const t=S.clubMail,b=t.mails.find(m=>m.type==='jeune_parti');t.mails.push({...JSON.parse(JSON.stringify(b)),id:'mail-'+(++t.seq)});})()");
    assert.equal(lire('S.clubMail.mails.length'), place() + n);
  };
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' }));
    // Lettres déjà réglées et lettre qui attend une réponse (promesse au président).
    for (let j = 0; j < 20 && !(arrivees("!=='nouveau'").length >= 2 && arrivees("==='nouveau'").length); j++) m = jour(m);
    const lettres = arrivees(); assert.ok(arrivees("!=='nouveau'").length >= 2 && arrivees("==='nouveau'").length >= 1, 'lettres réglées et en attente : ' + lettres.length);
    remplir(0); vm('validateCareer(S)');
    const dernier = lire('S.clubMail.seq');
    for (let j = 0; j < 12; j++) {
      m = jour(m); deposer();
>>>>>>> claude/j02-continuer
      assert.doesNotThrow(() => vm('validateCareer(S)'), 'carrière enregistrable le ' + m.meta.calendarToday);
      const reste = arrivees(); for (const id of lettres) assert.ok(reste.includes(id), 'lettre gardée : ' + id);
      assert.ok(lire('S.clubMail.mails.length') <= 160 + reste.length, 'boîte bornée');
    }
    assert.ok(lire('S.clubMail.seq') > dernier, 'du courrier est arrivé dans la boîte pleine');
    // Carrière déjà bloquée : trop pleine d'une unité, acceptée et remise à sa taille ; elle repart le lendemain.
    remplir(1); const trop = lire('S.clubMail.mails.length'), avant = arrivees();
    assert.doesNotThrow(() => vm('validateCareer(S)'), 'boîte trop pleine reprise');
    assert.equal(lire('S.clubMail.mails.length'), trop - 1); assert.deepEqual(arrivees(), avant);
    m = jour(m); vm('validateCareer(S)');
    // Sans lettres d'arrivée dans la carrière : même refus qu'avant.
    assert.throws(() => vm("(()=>{const s=JSON.parse(JSON.stringify(S));delete s.arriveeClub;s.clubMail.mails=s.clubMail.mails.filter(m=>m.arrivee===undefined);const b=s.clubMail.mails.find(m=>m.status==='info');while(s.clubMail.mails.length<161)s.clubMail.mails.push({...b,id:'mail-'+(++s.clubMail.seq)});nativeSystems.domain('clubMail').migrerSignaturesLibres(s);nativeSystems.domain('clubMail').validate(s);})()"), /boîte invalide/);
  } finally { jeu.fermer(); }
});
