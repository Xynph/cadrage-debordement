'use strict';
// Défis du conseil (defis-conseil.cjs) : déclencheurs `derby`, `infirmerie` et `tresorerie`, chacun avec son cas qui
// déclenche et ses cas qui ne déclenchent pas, puis la coche (tenu / manqué) mesurée par un fait visible.
// Même cadre que tests/defis-conseil.cjs : carrière Monde (club 29), situation posée dans S (résultats officiels,
// blessés, trésorerie), puis le relevé du moteur est appelé comme après une commande.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const observe = jeu => vm(jeu, "nativeSystems.domain('defisConseil').observe()");
const etat = jeu => json(jeu, 'S.defisConseil ?? null');
const vue = jeu => json(jeu, "nativeSystems.domain('defisConseil').project()");
// Lettres de clôture du président (déposées ou en attente) : variables du courrier.
const bilans = jeu => json(jeu, "[...(S.clubMail?.mails||[]).filter(m=>m.type==='defi_conseil_bilan').map(m=>m.vars),...(S.defisConseil?.attente||[]).filter(c=>c.type==='defi_conseil_bilan').map(c=>c.vars)]");
const genres = jeu => etat(jeu).actifs.map(d => d.genre);

function carriere() {
  const jeu = M.ouvrir({ testVm: true, rapide: true });
  M.creer(jeu, 29);
  return jeu;
}
const rencontres = jeu => json(jeu, `S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).sort((a,b)=>a.week-b.week||(a.date<b.date?-1:1))
  .map(f=>({id:f.id,week:f.week,phase:f.phase,competitionId:f.competitionId,homeId:f.homeId,awayId:f.awayId,date:f.date}))`);
function jouer(jeu, f, gagne) {
  vm(jeu, `(()=>{const f=${JSON.stringify(f)},nous=f.homeId===S.club?0:1,score=[0,0],essais=[0,0];score[nous]=${gagne ? 30 : 10};score[1-nous]=${gagne ? 10 : 30};
    essais[nous]=${gagne ? 4 : 1};essais[1-nous]=${gagne ? 1 : 4};
    S.history.push({pair:[f.homeId,f.awayId],score,tries:essais,fixtureId:f.id,competitionId:f.competitionId,leagueId:f.competitionId,season:S.season,week:f.week,date:f.date,phase:f.phase});})()`);
}
const semaine = (jeu, w) => vm(jeu, 'S.worldMode.week=' + w);
// Trois victoires de suite (aucune série de défaites : le redressement ne prend pas la place) ; semaine posée juste après.
function troisVictoires(jeu) {
  const fx = rencontres(jeu), ligue = fx.filter(f => f.phase === 'league');
  ligue.slice(0, 3).forEach(f => jouer(jeu, f, true));
  const w = ligue[2].week + 1;
  semaine(jeu, w);
  vm(jeu, "S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
  return { fx, ligue, w };
}
// Aucun derby sauf ceux qu'on désigne : on remplace le test de derby du jeu (déterministe, indépendant des tensions).
const derbys = (jeu, ids) => vm(jeu, `isDerby=(s,a,b)=>${JSON.stringify(ids)}.includes(b)`);
// Joueurs : exactement n blessés (les autres valides).
const blesser = (jeu, n) => vm(jeu, `S.clubs[S.club].players.forEach((p,i)=>{p.injury=i<${n}?3:0;})`);
const nbBlesses = jeu => vm(jeu, 'S.clubs[S.club].players.filter(p=>p.injury>0).length');
const masse = jeu => vm(jeu, 'S.clubs[S.club].players.reduce((n,p)=>n+(Number(p.salary)||0),0)');
const tresor = (jeu, c) => vm(jeu, `S.clubs[S.club].cash=${c}`);
// Prépare le terrain : saison à mi-parcours, rien d'autre qui puisse déclencher un défi (ni derby, ni blessés, ni jeunes).
function terrain(jeu) {
  const s = troisVictoires(jeu);
  derbys(jeu, []);
  blesser(jeu, 0);
  vm(jeu, 'S.clubs[S.club].players.forEach(p=>{if(p.age<=21)p.age=24;})'); // pas de défi « jeunes » en second
  return s;
}

test('Derby : un derby dans la fenêtre donne « Battre X dans le derby », étape unique, tenu si victoire', { timeout: 900000 }, () => {
  const jeu = carriere();
  try {
    const { fx, w } = terrain(jeu);
    const prochains = fx.filter(f => f.week >= w && f.phase === 'league');
    const derby = prochains[1], adv = derby.homeId === vm(jeu, 'S.club') ? derby.awayId : derby.homeId;
    derbys(jeu, [adv]);
    observe(jeu);
    const st = etat(jeu);
    assert.deepEqual(genres(jeu), ['derby']);
    const d = st.actifs[0];
    assert.equal(d.titre, 'Battre ' + vm(jeu, `S.clubs[${adv}].name`) + ' dans le derby');
    assert.equal(d.fixture, String(derby.id));
    assert.equal(d.adversaire, adv);
    assert.equal(d.cible, 1);
    assert.ok(d.echeance > derby.week, 'la fenêtre contient la rencontre');
    assert.ok(d.echeance - d.debut >= 4 && d.echeance - d.debut <= 6);
    const v = vue(jeu).actif[0];
    assert.equal(v.etapes.length, 1, 'étape unique');
    assert.equal(v.etapes[0], 'prochain');
    assert.equal(v.progres.texte, 'À jouer');
    // Une victoire dans le derby : tenu aussitôt.
    jouer(jeu, derby, true); semaine(jeu, derby.week + 1); observe(jeu);
    const apres = etat(jeu);
    assert.equal(apres.actifs.length, 0);
    assert.equal(apres.clos[0].genre, 'derby');
    assert.equal(apres.clos[0].etat, 'tenu');
    assert.equal(apres.clos[0].progres.texte, 'Gagné');
    const lettre = bilans(jeu).at(-1);
    assert.match(lettre.sujet, /^Cap tenu : Battre /);
    assert.match(lettre.texte, /^Coach, victoire dans le derby contre .+\. Le conseil en prend note\. Merci\.$/);
    assert.equal(vm(jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
  } finally { jeu.fermer(); }
});

test('Derby : défaite = manqué dès le coup de sifflet ; pas de derby = pas de défi derby', { timeout: 900000 }, () => {
  const jeu = carriere(), sans = carriere();
  try {
    // Sans derby dans la période : aucun défi derby.
    terrain(sans); observe(sans);
    assert.ok(!genres(sans).includes('derby'));
    // Défaite.
    const { fx, w } = terrain(jeu);
    const derby = fx.filter(f => f.week >= w && f.phase === 'league')[1];
    const adv = derby.homeId === vm(jeu, 'S.club') ? derby.awayId : derby.homeId;
    derbys(jeu, [adv]); observe(jeu);
    assert.deepEqual(genres(jeu), ['derby']);
    jouer(jeu, derby, false); semaine(jeu, derby.week + 1); observe(jeu);
    const c = etat(jeu).clos[0];
    assert.equal(c.genre, 'derby');
    assert.equal(c.etat, 'manque');
    assert.equal(c.progres.texte, 'Perdu');
    assert.equal(c.effet, -2);
    assert.match(bilans(jeu).at(-1).texte, /^Coach, le derby contre .+ n’a pas été gagné\. Le conseil en prend note\. On repart\.$/);
  } finally { jeu.fermer(); sans.fermer(); }
});

test('Derby trop loin : un derby au-delà de la durée maximale ne déclenche rien', { timeout: 900000 }, () => {
  const jeu = carriere();
  try {
    const { fx, w } = terrain(jeu);
    const loin = fx.filter(f => f.week >= w + 7 && f.phase === 'league')[0];
    if (!loin) return; // calendrier trop court : rien à vérifier
    const adv = loin.homeId === vm(jeu, 'S.club') ? loin.awayId : loin.homeId;
    derbys(jeu, [adv]); observe(jeu);
    assert.ok(!genres(jeu).includes('derby'));
  } finally { jeu.fermer(); }
});

test('Infirmerie : 5 blessés ou plus déclenchent le défi ; 4 non ; tenu quand le nombre redescend', { timeout: 900000 }, () => {
  const quatre = carriere(), cinq = carriere();
  try {
    terrain(quatre); blesser(quatre, 4); observe(quatre);
    assert.ok(!genres(quatre).includes('infirmerie'), '4 blessés : rien');
    const { w } = terrain(cinq); blesser(cinq, 5);
    assert.equal(nbBlesses(cinq), 5);
    observe(cinq);
    const d = etat(cinq).actifs.find(x => x.genre === 'infirmerie');
    assert.ok(d, 'infirmerie proposée : ' + genres(cinq));
    assert.equal(d.cible, 3);
    assert.equal(d.titre, 'Ramener l’infirmerie à 3 blessés au plus');
    assert.ok(d.echeance - d.debut >= 4 && d.echeance - d.debut <= 6);
    assert.equal(d.debut, w);
    // Fait visible : nombre de blessés affiché, tel que l'effectif le montre.
    assert.equal(vue(cinq).actif.find(x => x.genre === 'infirmerie').progres.texte, '5 blessés · 3 au plus');
    // Les blessés guérissent (2 restent) : à l'échéance, tenu, le texte dit le chiffre réel.
    blesser(cinq, 2);
    semaine(cinq, d.echeance); observe(cinq);
    const c = etat(cinq).clos.find(x => x.genre === 'infirmerie');
    assert.ok(c, 'défi clos à l’échéance');
    assert.equal(c.etat, 'tenu');
    assert.equal(c.progres.texte, '2 blessés · 3 au plus');
    assert.equal(c.effet, 2);
    assert.match(bilans(cinq).at(-1).texte, /^Coach, 2 blessés à l’infirmerie pour 3 au plus\. /);
  } finally { quatre.fermer(); cinq.fermer(); }
});

test('Infirmerie : toujours pleine à l’échéance = manqué (rien avant l’échéance)', { timeout: 900000 }, () => {
  const jeu = carriere();
  try {
    terrain(jeu); blesser(jeu, 6); observe(jeu);
    const d = etat(jeu).actifs.find(x => x.genre === 'infirmerie');
    assert.ok(d);
    assert.equal(d.cible, 4);
    // Tant que l'échéance n'est pas là, rien n'est coché même si le chiffre baisse.
    blesser(jeu, 1); semaine(jeu, d.echeance - 1); observe(jeu);
    assert.ok(etat(jeu).actifs.some(x => x.genre === 'infirmerie'));
    blesser(jeu, 7); semaine(jeu, d.echeance); observe(jeu);
    const c = etat(jeu).clos.find(x => x.genre === 'infirmerie');
    assert.equal(c.etat, 'manque');
    assert.equal(c.progres.texte, '7 blessés · 4 au plus');
  } finally { jeu.fermer(); }
});

test('Trésorerie : positive mais sous 4 semaines de salaires déclenche ; négative, nulle ou confortable non', { timeout: 900000 }, () => {
  const bas = carriere(), neg = carriere(), nul = carriere(), ok = carriere(), pile = carriere();
  try {
    const m = terrain(bas) && masse(bas);
    assert.ok(m > 0);
    // Cas qui déclenche : 2 semaines de salaires.
    const cash = Math.round(2 * m);
    tresor(bas, cash); observe(bas);
    const d = etat(bas).actifs.find(x => x.genre === 'tresorerie');
    assert.ok(d, 'trésorerie proposée : ' + genres(bas));
    assert.equal(d.cible, Math.floor(cash * 0.9 / 10000) * 10000);
    assert.match(d.titre, /^Garder la trésorerie au-dessus de /);
    assert.ok(d.echeance - d.debut >= 4 && d.echeance - d.debut <= 6);
    assert.match(vue(bas).actif.find(x => x.genre === 'tresorerie').progres.texte, /^Trésorerie .* · seuil /);
    // Cas qui ne déclenchent pas.
    terrain(neg); tresor(neg, -500000); observe(neg);
    assert.ok(!genres(neg).includes('tresorerie'), 'négative : rien');
    terrain(nul); tresor(nul, 0); observe(nul);
    assert.ok(!genres(nul).includes('tresorerie'), 'nulle : rien');
    const m2 = masse(ok) || (terrain(ok), masse(ok));
    terrain(ok); tresor(ok, Math.round(4.5 * m2)); observe(ok);
    assert.ok(!genres(ok).includes('tresorerie'), 'plus de 4 semaines : rien');
    terrain(pile); tresor(pile, Math.round(4 * masse(pile))); observe(pile);
    assert.ok(!genres(pile).includes('tresorerie'), 'exactement 4 semaines : rien');
  } finally { bas.fermer(); neg.fermer(); nul.fermer(); ok.fermer(); pile.fermer(); }
});

test('Trésorerie : tenue si elle reste au-dessus du seuil à l’échéance, manquée sinon', { timeout: 900000 }, () => {
  const a = carriere(), b = carriere();
  try {
    for (const [jeu, final, attendu] of [[a, 3, 'tenu'], [b, 0.5, 'manque']]) {
      terrain(jeu);
      const m = masse(jeu); tresor(jeu, Math.round(3 * m)); observe(jeu);
      const d = etat(jeu).actifs.find(x => x.genre === 'tresorerie');
      assert.ok(d);
      tresor(jeu, Math.round(final * m)); // 3 semaines ≥ 90 % de 3 semaines ; 0,5 semaine en dessous
      semaine(jeu, d.echeance); observe(jeu);
      const c = etat(jeu).clos.find(x => x.genre === 'tresorerie');
      assert.equal(c.etat, attendu, 'cash final ' + final + ' semaines de salaires');
      assert.match(bilans(jeu).at(-1).texte, /^Coach, la trésorerie est à .+ € pour un seuil de .+ €\. /);
      assert.ok(!/·/.test(bilans(jeu).at(-1).texte), 'phrase, pas le compteur de l’écran');
    }
  } finally { a.fermer(); b.fermer(); }
});
