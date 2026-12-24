'use strict';
// « Les débuts d'un jeune » (maquette B du 14/12/2026) : journal par joueur des premiers moments (première convocation,
// première titularisation, premier essai) dans la mémoire des joueurs, courrier « formation » qui les annonce, et
// compatibilité (journal d'avant, carrière d'avant sans journal). Carrière Monde (club 32), match fabriqué : la même
// fonction que la fin d'un match officiel (match-notes.cjs, enregistrer) l'appelle avec la feuille, le score et le journal.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Débuts d’un jeune : journal des premiers moments, courrier, journal d’avant', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    const ids = json('S.clubs[S.club].players.slice(0,23).map(p=>String(p.id))');
    assert.ok(ids.length >= 23, 'un effectif de 23');
    const [jeune, autre, ancien] = [ids[18], ids[19], ids[20]];
    // Deux jeunes formés au club, un joueur recruté (jamais au journal).
    // `autre` est un Espoir appelé du centre (hors effectif pro) qui reste sur le banc : son annonce ne doit jamais se perdre.
    run(`for(const id of [${JSON.stringify(jeune)},${JSON.stringify(autre)}]){const p=S.clubs[S.club].players.find(p=>String(p.id)===id);p.trainingOrigin={clubId:S.club};if(id===${JSON.stringify(autre)})p.espoirLoan=true;}
      S.matchNotes=S.matchNotes||{};'' `);
    const match = (initial, score, essais, minute, avant = false) => run(`(()=>{
      // Notes de match comme les écrit enregistrer() : totaux de la saison des joueurs qui ont joué.
      S.matchNotes=S.matchNotes||{saison:S.season,joueurs:{}};S.matchNotes.joueurs=S.matchNotes.joueurs||{};
      for(const id of ${JSON.stringify(essais)}){const j=S.matchNotes.joueurs[id]||(S.matchNotes.joueurs[id]={s:Array(14).fill(0),f:[]});j.s[0]++;j.s[2]+=80;j.s[3]++;}
      const l={pair:[S.club,S.club===0?1:0],score:${JSON.stringify(score)},sheets:[{initial:${JSON.stringify(initial.slice(0, 15))},bench:${JSON.stringify(initial.slice(15))},nominated:${JSON.stringify(initial)}},{initial:[]}]};
      const notes={joueurs:${JSON.stringify(Object.fromEntries(essais.map(id => [id, { essais: 1, minutes: 80 }])))}};
      const journal=${JSON.stringify(essais.map(id => ({ min: minute, scene: { kind: 'try', team: 0, actor: id } })))};
      const vierges=new Set(${JSON.stringify(initial)}.map(String));
      return nativeSystems.domain('memoireJoueurs').noterDebuts(S,l,notes,0,vierges,journal,${avant});})()`);
    const debuts = () => json("nativeSystems.domain('memoireJoueurs').project().debuts");
    // Journal d'avant la règle : rien d'écrit.
    run('globalThis.nativeAncienDebuts=true;\'\'');
    assert.equal(match(ids.slice(0, 23), [20, 10], [], 0), false);
    assert.deepEqual(debuts(), [], 'ancien journal : rien');
    run('delete globalThis.nativeAncienDebuts;\'\'');

    const nombre = () => run('(S.clubMail?.mails||[]).filter(m=>m.type==="debut_jeune").length');
    const observer = commande => run(`nativeSystems.domain('clubMail').observe(${commande ? `'${commande}'` : ''});''`);
    // 1er match : le jeune est sur le banc (convocation), le joueur ordinaire n'entre pas au journal.
    const feuille1 = [...ids.slice(0, 15).filter(id => id !== jeune && id !== autre), ids[15], ids[16], ids[17], jeune, autre, ...ids.slice(20, 23)].slice(0, 23);
    assert.equal(match(feuille1, [20, 10], [], 0), true);
    let d = debuts();
    assert.deepEqual(d.map(x => [x[0], x[1]]).sort(), [[autre, 1], [jeune, 1]].sort(), 'deux premières convocations, jamais l’ancien');
    assert.ok(d.every(x => x[5] === 20 && x[6] === 10 && Number.isInteger(x[7]) && x[8] > 0), 'score du club, adversaire, Niveau');
    // Même feuille : pas de doublon.
    match(feuille1, [20, 10], [], 0);
    assert.equal(debuts().length, 2, 'une seule fois');

    // Le courrier suit chaque commande : un pour la convocation de chaque jeune, avant le match suivant.
    observer();
    assert.equal(nombre(), 2, 'une convocation annoncée par jeune');

    // 2e match : le jeune est titulaire et marque à la 63e minute.
    const feuille2 = [jeune, ...ids.slice(0, 14).filter(id => id !== jeune && id !== autre), ...ids.slice(14, 23).filter(id => id !== jeune)].slice(0, 23);
    run(`S.worldMode.week=14;''`);
    assert.equal(match(feuille2, [17, 10], [jeune], 63), true);
    d = debuts().filter(x => x[0] === jeune);
    assert.deepEqual(d.map(x => x[1]), [1, 2, 3], 'convocation, titularisation, essai');
    const essai = d.find(x => x[1] === 3), titu = d.find(x => x[1] === 2);
    assert.equal(essai[4], 63, 'minute de l’essai');
    assert.deepEqual([essai[2], essai[3], essai[5], essai[6]], [run('S.season'), 14, 17, 10], 'saison, semaine, score');
    assert.equal(titu[4], null);
    assert.equal(debuts().filter(x => x[0] === autre).length, 1, 'l’autre jeune reste au banc');
    // Totaux de la saison gardés dans le journal (l'écran ne les lit plus des notes de match de l'effectif pro).
    const totaux = () => json("nativeSystems.domain('memoireJoueurs').project().totaux");
    assert.deepEqual(totaux().filter(x => x[0] === jeune), [[jeune, run('S.season'), 1, 1, 80]], 'un match, un essai, 80 minutes');
    assert.deepEqual(totaux().filter(x => x[0] === autre), [], 'resté au banc : aucun match joué');
    match(feuille2, [30, 0], [jeune], 12);
    assert.equal(debuts().filter(x => x[0] === jeune).length, 3, 'premier essai seulement');

    // Sauvegarde valide.
    assert.equal(run("nativeSystems.domain('memoireJoueurs').validate(S)"), true);

    // Courrier : un seul, le plus fort moment, une fois ; rien pour un journal d'avant ou un réglage tactique.
    run('globalThis.nativeAncienDebuts=true;\'\'');
    observer();
    assert.equal(nombre(), 2, 'ancien journal : pas de nouveau courrier');
    run('delete globalThis.nativeAncienDebuts;\'\'');
    observer('set_tactics');
    assert.equal(nombre(), 2, 'réglage tactique : pas de nouveau courrier');
    observer();
    const model = jeu.regler(jeu.call('snapshot'));
    const courriers = model.clubLife.clubMail.mails.filter(m => m.type === 'debut_jeune');
    assert.equal(courriers.length, 3, 'convocation des deux jeunes, puis un seul courrier pour le 2e match du premier');
    const pourLui = courriers.filter(m => m.joueur === jeune);
    assert.ok(pourLui.some(m => m.sujet.includes('Première convocation')) && pourLui.some(m => m.sujet.includes('Premier essai')), pourLui.map(m => m.sujet).join(' / '));
    assert.ok(courriers.find(m => m.joueur === autre).sujet.includes('Première convocation'), 'Espoir appelé resté sur le banc : courrier de convocation');
    assert.ok(json('nativeSystems.domain("memoireJoueurs").project().fiches').some(f => f[0] === autre), 'identité de l’Espoir appelé connue');
    assert.ok(courriers.every(m => !m.corps.includes('suit de près')), 'texte du courrier');
    assert.ok(courriers.every(m => m.status === 'info' && !/\{/.test(m.sujet + m.corps)));
    observer();
    assert.equal(nombre(), 3, 'jamais deux fois');
    assert.equal(run("nativeSystems.domain('clubMail').validate(S)"), true, 'boîte valide');

    // Joueur déjà vu sur une feuille de match d'une saison passée (effectif des saisons gardé) : jamais une fausse « première ».
    const revenant = ids[21];
    run(`S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(revenant)}).trainingOrigin={clubId:S.club};S.memoireJoueurs.saisons=[{saison:1,club:S.club,matchs:1,joueurs:[[${JSON.stringify(revenant)},49,null]]}];''`);
    match([...ids.slice(0, 15), ids[15], ids[16], ids[17], ids[18], ids[19], ids[20], revenant, ids[22]], [20, 10], [], 0);
    assert.equal(debuts().filter(x => x[0] === revenant).length, 0, 'déjà joué en saison passée : aucune première convocation');
    run('S.memoireJoueurs.saisons=[];\'\'');

    // Le manager change de club : au nouveau club l'histoire d'avant est inconnue, donc aucune « première » (suivi par club).
    const ancienClub = json('S.club'), nouveauClub = ancienClub === 0 ? 1 : 0;
    run(`S.club=${nouveauClub};for(const p of S.clubs[S.club].players){p.trainingOrigin={clubId:S.club};}''`);
    const ids2 = json('S.clubs[S.club].players.slice(0,23).map(p=>String(p.id))');
    assert.equal(match(ids2, [20, 10], [], 0, true), true);
    assert.deepEqual(debuts(), [], 'nouveau club : aucune première inventée');
    assert.deepEqual(json('S.memoireJoueurs.suivi'), { [ancienClub]: 1, [nouveauClub]: 0 }, 'suivi par club');
    run(`S.club=${ancienClub};''`);

    // Plusieurs débuts le même jour : jamais deux courriers à la suite avec la même formulation (22/12/2026, marque
    // formulationDepots). Ligne de journal d'avant : formulation tirée sans regarder la précédente.
    const avantDebuts = run('JSON.stringify({debuts:S.memoireJoueurs.debuts,clubMail:S.clubMail})');
    const formulations = ancien => {
      run(`(()=>{const x=${avantDebuts};S.memoireJoueurs.debuts=${JSON.stringify(ids.slice(0, 6))}.map(id=>[id,1,S.season,15,null,20,10,1,60,S.club]);S.clubMail=x.clubMail;})();${ancien ? 'globalThis.nativeAncienFormulationDepots=true;' : ''}''`);
      const n = nombre();
      observer();
      run('delete globalThis.nativeAncienFormulationDepots;\'\'');
      const l = json('S.clubMail.mails.filter(m=>m.type==="debut_jeune").map(m=>m.f)');
      assert.equal(l.length - n, 6, 'un courrier par début');
      return l.slice(n);
    };
    const repetitions = l => l.filter((x, i) => i && x === l[i - 1]).length;
    const avantRegle = formulations(true), apresRegle = formulations(false);
    assert.ok(repetitions(avantRegle) > 0, 'ligne d’avant : textes répétés à la suite ' + avantRegle.join(','));
    assert.equal(repetitions(apresRegle), 0, 'jamais le même texte deux fois de suite : ' + apresRegle.join(','));
    run(`(()=>{const x=${avantDebuts};S.memoireJoueurs.debuts=x.debuts;S.clubMail=x.clubMail;})();''`);

    // Carrière d'avant : aucun journal, projection vide, rien ne casse.
    run('delete S.memoireJoueurs.debuts;\'\'');
    assert.deepEqual(debuts(), []);
    assert.equal(run("nativeSystems.domain('memoireJoueurs').validate(S)"), true);
  } finally { jeu.fermer(); }
});

test('Débuts d’un jeune : un vrai match joué (feuille du manager, fin de match officielle) écrit le journal et le courrier', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 7 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
    // Tout l'effectif est passé par l'académie du club (historique de formation) et n'a encore aucun match officiel.
    run(`for(const p of S.clubs[S.club].players){p.trainingOrigin={clubId:99,clubName:'Amateur',union:'x',region:'x',joinedSeason:1,history:[{season:1,club:S.club,phase:'academy'}]};}''`);
    for (let i = 0; i < 6 && json('(S.memoireJoueurs?.debuts||[]).length') === 0; i++) {
      model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    }
    const d = json('S.memoireJoueurs.debuts');
    // Vraie feuille du moteur : `initial` = le XV, remplaçants dans `bench`, les 23 dans `nominated`. Les 23 sont convoqués,
    // seuls les 15 de départ sont titularisés (aucun remplaçant exclu du journal).
    assert.equal(d.filter(x => x[1] === 1).length, 23, 'les 23 de la feuille sont convoqués, remplaçants compris');
    assert.equal(d.filter(x => x[1] === 2).length, 15, 'les 15 de départ sont titulaires');
    assert.ok(d.every(x => x[9] === json('S.club')), 'club du manager');
    assert.equal(json('nativeSystems.domain("memoireJoueurs").project().debuts').length, d.length);
    // Totaux du journal = notes de match de l'effectif pro (même saison) pour tous les joueurs suivis qui ont joué.
    const t = json('nativeSystems.domain("memoireJoueurs").project().totaux');
    assert.ok(t.length >= 15, 'totaux des joueurs qui ont joué : ' + t.length);
    for (const [id, saison, matchs, essais, minutes] of t) {
      const j = json(`S.matchNotes.joueurs[${JSON.stringify(id)}]?.s`);
      assert.deepEqual([saison, matchs, essais, minutes], [json('S.season'), j[0], j[3], j[2]], 'totaux de ' + id);
    }
    assert.equal(json('S.memoireJoueurs.suivi[S.club]'), 1, 'journal actif depuis le premier match');
    assert.equal(run("nativeSystems.domain('memoireJoueurs').validate(S)"), true);
    run("nativeSystems.domain('clubMail').observe();''"); // la tournée du worker, après la commande
    assert.ok(json('(S.clubMail?.mails||[]).filter(m=>m.type==="debut_jeune").length') >= 1, 'courrier des débuts');
    assert.equal(run("nativeSystems.domain('clubMail').validate(S)"), true);
  } finally { jeu.fermer(); }
});

test('Débuts d’un jeune : carrière commencée avant le journal — aucune « première » inventée, totaux exacts', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 7 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
    run(`for(const p of S.clubs[S.club].players){p.trainingOrigin={clubId:99,clubName:'Amateur',union:'x',region:'x',joinedSeason:1,history:[{season:1,club:S.club,phase:'academy'}]};}''`);
    // Premier match comme sur main (moteur d'avant : ligne de journal sans la marque debutsJeune).
    run("globalThis.nativeAncienDebuts=true;''");
    for (let i = 0; i < 6 && !json('Object.keys(S.matchNotes?.detail||{}).length'); i++) model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model)); // jusqu'à un match officiel (hors amical)
    assert.ok(json('Object.keys(S.matchNotes.detail).length') > 0, 'un match officiel joué avant la reprise du journal');
    run("delete globalThis.nativeAncienDebuts;''");
    assert.equal(run('S.memoireJoueurs?.suivi===undefined'), true, 'rien d’écrit par un journal d’avant');
    model = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model));
    assert.equal(json('S.memoireJoueurs.suivi[S.club]'), 0, 'carrière déjà en cours à la reprise du journal');
    assert.deepEqual(json('S.memoireJoueurs.debuts||[]'), [], 'aucune première convocation, titularisation ou essai inventé');
    run("nativeSystems.domain('clubMail').observe();''");
    assert.equal(json('(S.clubMail?.mails||[]).filter(m=>m.type==="debut_jeune").length'), 0, 'aucun courrier');
    // Totaux exacts : ceux des notes de match, y compris le match joué avant la reprise du journal.
    const t = json('nativeSystems.domain("memoireJoueurs").project().totaux');
    assert.ok(t.length >= 15, 'totaux des joueurs qui ont joué : ' + t.length);
    for (const [id, saison, matchs, essais, minutes] of t) {
      const j = json(`S.matchNotes.joueurs[${JSON.stringify(id)}].s`);
      assert.deepEqual([saison, matchs, essais, minutes], [json('S.season'), j[0], j[3], j[2]], 'totaux de ' + id);
    }
    assert.ok(t.some(x => x[2] === 2), 'un joueur qui a joué les deux matchs en compte deux');
    assert.equal(run("nativeSystems.domain('memoireJoueurs').validate(S)"), true);
  } finally { jeu.fermer(); }
});
