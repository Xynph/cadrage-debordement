'use strict';
// « Continuer » plus rapide (02/01/2027) : ce qui n'a pas pu changer n'est pas recalculé, et rien de montré ni d'enregistré ne change.
//   1. state-versions.cjs : valeur dérivée (suit un résultat, pas la date), santé des autres clubs à part, lecture interdite vérifiée.
//   2. Vraie carrière Monde, une seule de bout en bout : après chaque décision (rallonges, virement, vente, achat, pré-contrat, prêt,
//      prolongation, négociation, refus), chaque journée, un changement de club, un rechargement et une autre carrière, la liste « Entre
//      clubs » gardée est, au caractère près, celle d'un calcul complet.
//   3. Joueur pressé ou non : même carrière, même hasard. Moteur lancé comme dans le jeu : deux appuis collés puis arrêt brutal.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), { spawn } = require('node:child_process');
const vm = require('node:vm');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { SOURCE } = require('../native/engine/state-versions.cjs');

test('Mémoire des écrans : recalcul seulement quand le résultat peut changer', () => {
  const c = vm.createContext({}), r = code => vm.runInContext(code, c);
  r('var S;' + SOURCE);
  const S = c.S = { club: 0, season: 1, clubs: [{ id: 0, players: [{ id: 'a', injury: 0 }] }, { id: 1, cash: 1, players: [{ id: 'b', injury: 0, rating: 5 }] }], worldMode: { day: 1, week: 1 } };
  const lire = (corps, verifier = false) => { r('nativeStateVersions.refresh([],' + verifier + ',[])'); return r('nativeStateVersions.memoText("x",s=>' + corps + ',JSON.stringify,{sansSante:true})') + '/' + r('nativeStateVersions.computed().x'); };
  const calcul = 's.clubs[1].players[0].rating+(nativeStateVersions.derive("ouverte",()=>S.worldMode.day>3)?100:0)';
  assert.equal(lire(calcul), '5/1');
  S.worldMode.day = 2; assert.equal(lire(calcul), '5/1', 'la date avance, la réponse est la même');
  S.clubs[1].players[0].injury = 3; S.clubs[1].players[0].commotion = { jour: 2 }; assert.equal(lire(calcul), '5/1', 'blessé ailleurs');
  S.worldMode.day = 4; assert.equal(lire(calcul), '105/2', 'la fenêtre s’ouvre');
  S.worldMode.day = 1; assert.equal(lire(calcul), '5/3', 'retour en arrière');
  S.clubs[1].players[0].rating = 6; assert.equal(lire(calcul), '6/4');
  S.clubs[1].cash = 2; assert.equal(lire(calcul), '6/5');
  S.clubs[0].players[0].injury = 1; assert.equal(lire(calcul), '6/5', 'notre club n’est pas lu');
  // Calcul club par club : reprise partielle seulement si la santé des autres clubs est le seul changement de toute la liste.
  S.clubs.push({ id: 2, players: [{ id: 'c', injury: 0, rating: 7 }] }); r('globalThis.faits=[];globalThis.cache=0');
  const passe = (partielle, extra = '0', verifier = false) => { r('nativeStateVersions.refresh([],' + verifier + ',[]);faits.length=0'); return r('(()=>{const t=nativeStateVersions.trace(S),vrai=S;S=t.proxy;try{return JSON.stringify(nativeStateVersions.passeListe("y",' + partielle + ',()=>S.clubs.flatMap((c,i)=>i===0?[]:nativeStateVersions.parClub(i,()=>{faits.push(i);return [c.players[0].rating-c.players[0].injury+cache+(' + extra + ')];}))));}finally{S=vrai;t.done();}})()') + ' ' + r('faits.join()'); };
  assert.equal(passe(false), '[3,7] 1,2');
  S.clubs[2].players[0].injury = 4; assert.equal(passe(true), '[3,3] 2', 'seul le club du blessé');
  assert.equal(passe(false), '[3,3] 1,2', 'autre changement : tout est refait');
  assert.equal(passe(true, '0', true), '[3,3] 1,2', 'vérification : lignes gardées recalculées');
  r('cache=1'); assert.throws(() => passe(true, '0', true), /périmée : lignes du club 1/, 'entrée non relevée vue par la vérification');
  r('cache=0'); passe(false); assert.throws(() => passe(false, 'S.clubs[3-i].players[0].injury', true), /indépendant de la santé/, 'santé d’un autre club lue');
  c.S = JSON.parse(JSON.stringify(S)); assert.match(lire(calcul), /^6\//, 'carrière relue');
  c.S.clubs[1].players[0].injury = 9;
  assert.throws(() => lire('s.clubs[1].players[0].injury', true), /indépendant de la santé|périmée/, 'lecture interdite vue par la vérification');
});

test('Décisions, journées, changement de club, rechargement, autre carrière : liste gardée = calcul complet', { timeout: 840000 }, () => {
  const jeu = M.ouvrir({ testVm: true, partieJoueur: true, deferredCommits: true, journal: true, seed: 7 });
  const run = c => jeu.bridge.vm.run(c), lire = c => JSON.parse(run('JSON.stringify((' + c + ')??null)')), vus = {}, faits = [];
  // Ce que le joueur a reçu (texte gardé par le moteur) contre un calcul complet sur la carrière du moment.
  const verifier = quoi => {
    const etat = lire('nativeSystems.memoStats().interclubMarket'), garde = run("nativeSystems.memoTexte('interclubMarket')"), frais = run("JSON.stringify(nativeSystems.domain('interclubMarket').project())");
    if (garde !== frais) { let k = 0; while (garde[k] === frais[k]) k++; assert.fail(quoi + ' (' + etat + ') : ' + garde.slice(Math.max(0, k - 200), k + 120) + ' <> ' + frais.slice(Math.max(0, k - 30), k + 120)); }
    (vus[etat.startsWith('périmé') && etat !== 'périmé:clubs~sante' ? 'refaite' : etat] ??= []).push(quoi); faits.push(quoi); return JSON.parse(garde);
  };
  const faire = (quoi, commande, charge) => { const x = jeu.brut(commande, charge); assert.equal(x.ok, true, quoi + ' : ' + x.error); return [x.model, verifier(quoi)]; };
  // Situation posée pour l'essai, relue en entier avant la décision à contrôler.
  const poser = code => { run(code + ';nativeSectionsFresh=false;nativeStateVersions.reset();nativeSystems.clearMemo();0'); const m = jeu.call('snapshot'); return [m, verifier('situation')]; };
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'veille' })); verifier('création');
    m = jeu.regler(M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, m))); verifier('match');
    while (run('!!S.live')) { m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })); verifier('journée ' + m.meta.calendarToday); }
    let liste;
    // Rechargement de la même carrière.
    const sauvegarde = jeu.call('export').meta.exportText;
    faire('rechargement', 'import', { text: sauvegarde, confirmed: true });
    // Rallonge de transferts : un joueur hors budget devient possible tout de suite.
    [m, liste] = poser('vedetteRefus=()=>"";club().cash=3e7;S.trust=95;{const e=budgetTransfertsEtat(true);e.depense=Math.max(0,e.enveloppe-300000)}');
    const hors = liste.candidates.filter(c => /^Hors budget de transferts/.test(c.reason) && !c.releaseReason).sort((a, b) => a.fee - b.fee)[0];
    assert.ok(hors, 'joueur hors budget');
    const b = m.finance.transferBudget, demande = Math.ceil((hors.fee - b.reste) / b.rallongeArrondi) * b.rallongeArrondi;
    [m, liste] = faire('rallonge de transferts', 'transfer_budget_extension', { amount: demande, confirmed: true });
    assert.ok(m.finance.transferBudget.reste > b.reste, 'rallonge accordée : ' + JSON.stringify(m.meta.transferBudgetExtension ?? null));
    assert.doesNotMatch(liste.candidates.find(c => c.id === hors.id).reason, /^Hors budget de transferts/, 'offre ouverte tout de suite');
    const pasV = require('../native/engine/budget-salaires.json').pasVirement;
    faire('virement vers les salaires', 'salary_budget_shift', { amount: pasV, confirmed: true });
    faire('rallonge de salaires', 'salary_budget_extension', { amount: pasV * 4, confirmed: true });
    assert.equal(jeu.brut('transfer_budget_extension', { amount: 1500, confirmed: true }).ok, false); jeu.call('snapshot'); verifier('décision refusée');
    // Achat entre clubs.
    [m, liste] = poser('S.budgetTransferts.enveloppe=8e6;S.budgetTransferts.depense=0;club().cash=3e7');
    const offre = c => ({ playerId: c.id, sellerId: c.clubId, fee: c.fee, salary: c.sourceSalary * 1.05 > c.salary ? c.salary : Math.max(1000, Math.ceil(c.sourceSalary * 1.05 / 100) * 100), sourceSalary: c.sourceSalary, contractEnd: c.contractEnd, context: liste.context, confirmed: true });
    let achat = null; for (const c of liste.candidates.filter(x => x.available).slice(0, 12)) { const x = jeu.brut('interclub_transfer', offre(c)); if (x.ok) { achat = c; break; } }
    if (!achat) { const c = liste.candidates.filter(x => x.available).sort((x, y) => x.fee - y.fee)[0]; const a = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).meta.affaire; verifier('offre au club vendeur'); assert.ok(a, 'affaire ouverte'); achat = c; }
    jeu.call('snapshot'); liste = verifier('achat'); assert.ok(achat, 'achat ou affaire ouverte');
    // Vente d'un de nos joueurs.
    const vendu = jeu.call('snapshot').squad.find(p => p.sale && !p.sale.blocked && !p.sale.pending && !p.preContract), acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=2e6).id');
    poser(`S.economy.offers.push({id:'essai-vente',playerId:${JSON.stringify(vendu.id)},buyer:${acheteur},fee:20000,expires:S.economy.week+1})`);
    faire('vente', 'sale_answer', { offerId: 'essai-vente', action: 'accept', confirmed: true });
    // Prêt, rappel si possible.
    const feuille = jeu.call('prets_sheet').pretsSheet; let prete = null;
    for (const [id, par] of Object.entries(feuille.reponses)) { for (const [club, x] of Object.entries(par)) if (!x.blocage && !prete && jeu.brut('pret_pro_conclure', { playerId: id, club: Number(club) }).ok) prete = id; if (prete) break; }
    assert.ok(prete, 'prêt conclu'); jeu.call('snapshot'); verifier('prêt');
    if (jeu.brut('pret_pro_rappeler', { playerId: prete }).ok) verifier('rappel du prêt');
    // Prolongation, négociation avec l'agent, suivi d'un joueur d'un autre club.
    const cadre = jeu.call('snapshot').squad.find(p => p.renewal?.available && !p.sale?.pending && p.id !== prete);
    faire('ouverture de négociation', 'nego_ouvrir', { playerId: cadre.id, kind: 'renew' });
    jeu.brut('nego_echange', { cle: 'renew:' + cadre.id, donne: [], demande: { salaire: 100 } }); jeu.call('snapshot'); verifier('échange avec l’agent');
    faire('joueur suivi', 'interclub_follow', { playerId: liste.candidates[3].id, follow: true });
    // Journées ordinaires : un blessé ailleurs chaque jour (le seul changement qui permet une reprise partielle).
    m = jeu.regler(jeu.call('snapshot'));
    for (let j = 0; j < 9; j++) {
      m = jeu.regler(m); if (m.meta.calendarCadence?.matchReady && m.next) { m = jeu.regler(M.jouerLeMatch(jeu, m)); verifier('match'); continue; }
      run(`(()=>{const c=S.clubs[(S.club+${j}+3)%S.clubs.length],p=c.players.find(x=>!x.injury&&!x.commotion);p.injury=3+${j};})()`);
      m = jeu.call('advance_day', { fromDate: m.meta.calendarToday }); verifier('journée ' + m.meta.calendarToday);
    }
    assert.ok(vus['périmé:clubs~sante']?.length >= 2, 'reprises partielles essayées : ' + JSON.stringify(vus));
    // Une autre carrière à la suite, puis retour à la première.
    m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, feuille: 'staff', start: 'veille', confirmed: true })); assert.equal(lire('S.club'), 102); verifier('autre carrière');
    faire('retour à la première carrière', 'import', { text: sauvegarde, confirmed: true }); assert.equal(lire('S.club'), 29);
    // Changement de club : même bascule que le jeu (manager-mobility.js), puis une journée.
    const cible = lire(`(()=>{const phase=S.phase;S.phase='ended';managerMobilityEnable();const c=S.clubs.filter(c=>c.id!==S.club&&CDWorldCareer.leagueId(S,c.id)===CDWorldCareer.leagueId(S,S.club)).map(c=>managerMobilityDecision(c.id)).filter(Boolean).find(c=>c.accepted)?.clubId;
      managerMobilityApply(c);managerMobilityAccept('job-'+S.season+'-'+c);advanceSeason();return c;})()`);
    assert.equal(lire('S.club'), cible, 'nouveau club');
    m = jeu.regler(jeu.call('snapshot')); const x = jeu.brut('advance_day', { fromDate: m.meta.calendarToday }); assert.equal(x.ok, true, x.error); verifier('changement de club');
    console.log('listes comparées : ' + faits.length + ' · ' + Object.entries(vus).map(([k, v]) => k + ' ' + v.length).join(', '));
  } finally { jeu.fermer(); }
});

test('Clic pressé ou non : même carrière, même hasard', { timeout: 840000 }, () => {
  const ouvrir = () => M.ouvrir({ testVm: true, partieJoueur: true, deferredCommits: true, journal: true, seed: 7 });
  const calme = ouvrir(), presse = ouvrir(), vmDe = (j, code) => j.bridge.vm.run(code);
  const jouer = (jeu, apres) => {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' })); const dates = [];
    for (let n = 0, matchs = 0; n < 60 && matchs < 1 && dates.length < 12; n++) {
      m = jeu.regler(m);
      if (m.meta.calendarCadence?.matchReady && m.next) {
        if (m.next.competitionId === 'amical') { m = jeu.call('advance_day', { fromDate: m.meta.calendarToday }); continue; }
        m = M.jouerLeMatch(jeu, m); matchs++; continue;
      }
      const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, stops: { messages: 'importants', blessures: 'titulaires', courrier: true, dejaLu: true } });
      m = r.ok ? r.model : jeu.call('advance_day', { fromDate: m.meta.calendarToday });
      dates.push(m.meta.calendarToday); apres(jeu);
    }
    jeu.bridge.flush();
    return { dates, graine: jeu.bridge.vm.seed(), S: vmDe(jeu, 'JSON.stringify(S)'), sauvegarde: jeu.call('export', {}).meta.exportText.length };
  };
  try {
    const a = jouer(calme, jeu => {
      jeu.bridge.flush();
      assert.equal(vmDe(jeu, 'JSON.stringify(S)===nativeSaveSections.whole'), true, 'carrière sérialisée après la réponse');
    });
    const b = jouer(presse, () => {});
    assert.deepEqual(a.dates, b.dates); assert.equal(a.graine, b.graine, 'même hasard'); assert.equal(a.S, b.S, 'même carrière');
  } finally { calme.fermer(); presse.fermer(); }
});

// Moteur lancé comme dans le jeu (processus à part). Renvoie la dernière réponse à chaque ligne envoyée.
function moteur(dossier) {
  const p = spawn(process.execPath, ['--max-old-space-size=2048', path.join(__dirname, '../native/engine/worker.cjs'), '--events', '--data-dir', dossier], { stdio: ['pipe', 'pipe', 'ignore'], env: { ...process.env, CD_GODOT_SEED: '7', CD_HARNAIS_FEUILLE_HISTORIQUE: '0' } });
  let morceaux = [], id = 0; const attente = new Map(), fini = new Promise(r => p.on('exit', r));
  p.stdout.on('data', b => { for (let k; (k = b.indexOf(10)) >= 0; b = b.subarray(k + 1)) { morceaux.push(b.subarray(0, k)); const r = JSON.parse(Buffer.concat(morceaux).toString()); morceaux = []; if (r.id === null) for (const f of attente.values()) f(r); else attente.get(r.id)?.(r); } morceaux.push(b); });
  return { envoyer: (command, payload = {}) => new Promise(r => { attente.set(++id, r); p.stdin.write(JSON.stringify({ id, command, payload }) + '\n'); }), tuer: () => { p.kill('SIGKILL'); return fini; } };
}
test('Deux appuis collés puis arrêt brutal juste après la réponse : rien de perdu à la relance', { timeout: 600000 }, async () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-presse-')), jour = m => m.model.meta.calendarToday;
  const resume = m => JSON.stringify([jour(m), m.model.finance?.cash ?? null, m.model.squad.map(p => [p.id, p.condition, p.injury]), m.model.clubLife.clubMail.mails.map(x => x.id), m.model.clubLife.interclubMarket.candidates.length]);
  try {
    const finir = async (dossier, couper) => {
      let e = moteur(dossier);
      try {
        let r = await e.envoyer('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' }); assert.equal(r.ok, true, r.error);
        // Rendez-vous du jour réglés par l'outil commun (synchrone), une commande à la fois.
        const regler = async () => { for (let n = 0; n < 60; n++) { let demande = null; const arret = {}; try { settleClubMeetings(r.model, (c, x) => { demande = [c, x]; throw arret; }); } catch (x) { if (x !== arret) throw x; } if (!demande) break; r = await e.envoyer(...demande); assert.equal(r.ok, true, r.error); } };
        await regler();
        const un = jour(r), lendemain = new Date(Date.parse(un + 'T00:00:00Z') + 864e5).toISOString().slice(0, 10);
        // Deux appuis collés : le second part avant la réponse du premier (il passe, ou un rendez-vous du lendemain le refuse).
        const [a, b] = await Promise.all([e.envoyer('advance_day', { fromDate: un }), e.envoyer('advance_day', { fromDate: lendemain })]);
        assert.equal(a.ok, true, a.error); r = b;
        if (couper) { await e.tuer(); fs.rmSync(path.join(dossier, 'profil.lock'), { force: true }); e = moteur(dossier); r = await e.envoyer('snapshot'); assert.equal(r.ok, true, r.error); }
        const t = resume(r); await regler();
        r = await e.envoyer('advance_day', { fromDate: jour(r) }); assert.equal(r.ok, true, r.error);
        return [b.ok, t, resume(r)];
      } finally { await e.tuer(); }
    };
    assert.deepEqual(await finir(path.join(racine, 'coupe'), true), await finir(path.join(racine, 'entier'), false), 'même jour, mêmes joueurs, même courrier, et la suite identique (hasard compris)');
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
