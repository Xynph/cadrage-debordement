'use strict';
// Enfants du pays (lot 2 des origines, 22/12/2026, native/engine/enfants-pays.cjs), carrière Monde :
// 1. Territoires : un jeune d'outre-mer ou du Pacifique porte un nom et un portrait de son territoire ; sans la règle, non.
//    Les autres jeunes ne changent pas. 2. Derby : chaque enfant du pays sur la feuille relève le moral d'un point, trois au
//    plus, pour les deux clubs ; rien hors derby. 3. Bassin visé : la génération suivante en vient davantage, dans tous les
//    pays ; les jeunes déjà là ne changent pas. 4. Défi du conseil « enfants du pays ». 5. Courrier de la veille du derby.
// 6. Sauvegarde : rien par joueur ; carrière d'avant : ni repère, ni effet.
const assert = require('node:assert/strict');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');
const table = require(path.join(__dirname, '../native/engine/berceaux.json'));

const ouvrir = ancienne => {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  if (ancienne) jeu.bridge.vm.run('globalThis.nativeAncienEnfantsPays = true;');
  jeu.call('new_career', { mode: 'world-champ', club: 0 });
  if (ancienne) jeu.bridge.vm.run('delete globalThis.nativeAncienEnfantsPays;');
  return jeu;
};
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify((()=>{' + code + '})())'));
const jeunesDe = (jeu, club, n, saison = 'S.season') => lire(jeu, `const out=[];for(let i=0;i<${n};i++){const p=academyPlayer(${club},i%15,${saison},5000+i,false,S.clubs[${club}]);
  const o=nativeBerceaux.origineDe(S,p),t=nativeBerceaux.territoireDe(S,p);
  out.push({id:p.id,name:p.name,look:p.appearanceId??p.id,teinte:PORTRAIT_TONES[youthHash(p.appearanceId??p.id)%160],bassin:o?.bassin??null,club:o?.club??null,territoire:t?.id??null,rating:p.rating,potential:p.dev.potential});}return out;`);

// Données : territoires cohérents avec les bassins et leurs clubs amateurs.
{
  const vus = new Set();
  for (const [cle, liste] of Object.entries(table.territoires)) {
    const bassin = table.pays[cle.slice(0, 3)].bassins.find(b => cle === cle.slice(0, 4) + b.id);
    assert.ok(bassin, 'bassin inconnu ' + cle);
    for (const c of bassin.clubs) assert.ok(liste.some(t => t.clubs.includes(c)), 'club sans territoire : ' + c);
    for (const t of liste) {
      assert.ok(!vus.has(t.id), 'territoire en double ' + t.id); vus.add(t.id);
      assert.ok(t.clubs.length && t.clubs.every(c => bassin.clubs.includes(c)), 'club hors du bassin : ' + t.id);
      assert.equal(t.teintes.reduce((n, x) => n + x[1], 0), 100, 'teintes ' + t.id);
      assert.ok(t.teintes.length >= 3, 'jamais une seule teinte ' + t.id);
      assert.equal(t.noms.reduce((n, g) => n + g[0], 0), 100, 'groupes de noms ' + t.id);
      for (const [, prenoms, noms] of t.noms) for (const l of [prenoms.split('|'), noms.split('|')]) {
        assert.equal(new Set(l).size, l.length, 'nom en double ' + t.id);
        assert.ok(l.every(x => /^[\p{Lu}][\p{L}’'-]+$/u.test(x)), 'forme d’un nom ' + t.id);
      }
      assert.ok(t.noms.reduce((n, g) => n + g[1].split('|').length * g[2].split('|').length, 0) - (t.exclus ?? []).length >= 200, 'liste trop courte ' + t.id); // 200 depuis la seconde relecture : dans le doute un nom est retiré, et rien n'est ajouté après elle
    }
  }
}

const neuve = ouvrir(false), avant = ouvrir(true);
try {
  // 1. Territoires.
  const N = 2500, A = jeunesDe(neuve, 0, N), B = jeunesDe(avant, 0, N);
  const territoires = Object.values(table.territoires).flat(), parId = new Map(territoires.map(t => [t.id, t]));
  const deLaListe = (nom, t) => t.noms.some(([, p, n]) => n.split('|').some(f => nom.endsWith(' ' + f) && nom.slice(0, -f.length - 1).split('-').every(x => p.split('|').includes(x))));
  const loin = A.filter(j => ['FRA:outremer', 'FRA:pacifique'].includes(j.bassin));
  assert.ok(loin.length >= 40, 'jeunes d’outre-mer et du Pacifique ' + loin.length);
  for (const j of loin) {
    const t = parId.get(j.territoire);
    assert.ok(t && t.clubs.includes(j.club), 'territoire du jeune ' + JSON.stringify(j));
    assert.ok(deLaListe(j.name, t), 'nom hors du territoire : ' + j.name + ' ' + t.id);
    assert.ok(t.teintes.some(x => x[0] === j.teinte), 'teinte hors du territoire ' + t.id);
  }
  assert.equal(new Set(loin.map(j => j.territoire)).size, territoires.length, 'tous les territoires représentés');
  assert.ok(new Set(loin.map(j => j.teinte)).size >= 3, 'des visages variés');
  assert.deepEqual(B.filter(j => j.territoire), [], 'territoire dans une carrière d’avant');
  const memes = B.filter((j, i) => loin.includes(A[i]) && deLaListe(j.name, parId.get(A[i].territoire))).length;
  assert.ok(memes < loin.length / 4, 'sans la règle, les noms ne sont pas ceux du territoire');
  assert.deepEqual(A.filter(j => !j.territoire), B.filter((j, i) => !A[i].territoire), 'les autres jeunes ne changent pas');
  const notes = l => l.map(j => [j.id, j.rating, j.potential, j.bassin, j.club]);
  assert.deepEqual(notes(A), notes(B), 'mêmes niveaux, mêmes berceaux');
  assert.equal(lire(neuve, `return nativeBerceaux.projeter({id:${JSON.stringify(loin[0].id)}},S).territoire`), parId.get(loin[0].territoire).nom, 'territoire projeté');

  // 2. Derby : vrais jeunes placés dans les deux effectifs, feuille réelle.
  const derby = (jeu, n, m, estDerby = true) => lire(jeu, `const garde=JSON.stringify(S);try{
    const adv=9,mettre=(ci,k)=>{const c=S.clubs[ci],b=nativeBerceaux.duClub(c.id),out=[];for(let i=0;out.length<k&&i<900;i++){const p=academyPlayer(ci,i%15,S.season,7000+i,false,c);if(nativeBerceaux.origineDe({...S,berceauxVersion:1},p)?.bassin===b)out.push(p);}
      c.players.push(...out);return out.map(p=>p.id);};
    S.morale=70;S.clubs[adv].morale=70;const a=mettre(0,${n}),b=mettre(adv,${m}),reste=(ci,l)=>S.clubs[ci].players.filter(p=>!l.includes(p.id)).slice(0,23-l.length).map(p=>p.id);
    const feuille=(ci,l)=>{const t=[...l,...reste(ci,l)];return {initial:t.slice(0,15),bench:t.slice(15)};};
    const l={pair:[adv,0],sheets:[feuille(adv,b),feuille(0,a)]${estDerby ? ',derbyVersion:1' : ''}};
    const points=nativeSystems.domain('enfantsPays').coupDEnvoi(S,l);return {points,nous:S.morale,eux:S.clubs[adv].morale};}finally{S=JSON.parse(garde);}`);
  assert.deepEqual(derby(neuve, 2, 1), { points: [1, 2], nous: 72, eux: 71 }, 'un point par enfant du pays');
  assert.deepEqual(derby(neuve, 6, 0), { points: [0, 3], nous: 73, eux: 70 }, 'trois points au plus');
  assert.deepEqual(derby(neuve, 6, 6, false), { points: [0, 0], nous: 70, eux: 70 }, 'rien hors derby');
  assert.deepEqual(derby(avant, 6, 6), { points: [0, 0], nous: 70, eux: 70 }, 'rien dans une carrière d’avant');

  // 3. Bassin visé.
  const part = (l, b) => { const pays = l.filter(j => j.bassin?.startsWith(b.slice(0, 4))); return pays.filter(j => j.bassin === b).length / pays.length; };
  const refuse = (jeu, bassin, motif) => assert.match(lire(jeu, `try{nativeSystems.execute('bassin_recrutement',{bassin:${JSON.stringify(bassin)}});return 'accepté'}catch(e){return e.message}`), motif, 'choix refusé ' + bassin);
  const mesurer = club => {
    lire(neuve, `S.club=${club};return 1`);
    const vue = lire(neuve, "return nativeSystems.domain('enfantsPays').project()"), chezNous = vue.bassin, autre = vue.bassins.filter(b => b.id !== chezNous).at(-1).id;
    const executer = bassin => lire(neuve, `return nativeSystems.execute('bassin_recrutement',{bassin:${JSON.stringify(bassin)}})`);
    const ici = jeunesDe(neuve, club, 600), libre = jeunesDe(neuve, club, 600, 'S.season+1');
    assert.ok(vue.vise === null && vue.bassins.every(b => ['club', 'pays', 'lointain'].includes(b.palier) && b.cout >= 1000));
    executer(autre);
    const la = jeunesDe(neuve, club, 600, 'S.season+1');
    assert.ok(part(la, autre) >= .37 && part(la, autre) > part(libre, autre) + .2, club + ' : bassin visé ' + part(la, autre) + ' / ' + part(libre, autre));
    assert.ok(part(la, chezNous) < part(libre, chezNous) - .15, club + ' : moins de jeunes d’ici');
    assert.deepEqual(jeunesDe(neuve, club, 600), ici, 'jeunes déjà là inchangés');
    assert.deepEqual(la.filter(j => j.bassin?.slice(0, 4) !== chezNous.slice(0, 4)).map(j => [j.id, j.bassin]), libre.filter(j => j.bassin?.slice(0, 4) !== chezNous.slice(0, 4)).map(j => [j.id, j.bassin]), 'jeunes des autres pays inchangés');
    executer(chezNous);
    assert.ok(part(jeunesDe(neuve, club, 600, 'S.season+1'), chezNous) >= .68, club + ' : viser chez soi');
    assert.equal(lire(neuve, 'return S.enfantsPays.choix.length'), 1, 'un seul choix par génération');
    assert.equal(lire(neuve, "return nativeSystems.domain('enfantsPays').project().change"), true);
    executer(null);
    assert.deepEqual(lire(neuve, 'return S.enfantsPays.choix'), [], 'retour à tout le pays : rien à garder');
    assert.deepEqual(jeunesDe(neuve, club, 600, 'S.season+1'), libre);
  };
  const etrangers = ['ENG', 'NZL', 'RSA'].map(code => Number(Object.keys(table.clubs).find(id => table.clubs[id].startsWith(code + ':'))));
  for (const club of [0, ...etrangers]) mesurer(club);
  lire(neuve, 'S.club=0;return 1');
  // Par la vraie commande, sauvegarde comprise.
  neuve.regler(neuve.call('snapshot'));
  refuse(neuve, 'NZL:auckland', /bassin inconnu/); refuse(neuve, 'FRA:nulle-part', /bassin inconnu/); refuse(avant, 'FRA:landes', /indisponible/);
  const annonce = lire(neuve, "return nativeSystems.domain('enfantsPays').project()"), caisse = lire(neuve, 'return S.clubs[0].cash');
  const prixDe = id => annonce.bassins.find(b => b.id === id).cout;
  neuve.call('bassin_recrutement', { bassin: 'FRA:pacifique' });
  assert.deepEqual(lire(neuve, 'return S.enfantsPays'), { version: 1, choix: [{ club: 0, saison: 2, bassin: 'FRA:pacifique', cout: prixDe('FRA:pacifique') }] });
  assert.ok(annonce.bassins.every(b => Number.isInteger(b.cout) && b.cout >= 1000 && b.cout <= 60000) && annonce.coutVise === 0, 'coût modeste, annoncé avant le choix');
  // Prix en trois paliers d'éloignement : notre bassin, un autre bassin du pays, un bassin lointain. Rien d'autre n'est annoncé
  // (ni vivier ni qualité : l'origine d'un jeune ne joue jamais sur sa valeur).
  assert.deepEqual(annonce.bassins.map(b => Object.keys(b).join()), annonce.bassins.map(() => 'id,nom,palier,cout'));
  assert.deepEqual(annonce.bassins.filter(b => b.palier === 'club').map(b => b.id), [annonce.bassin]);
  assert.deepEqual(annonce.bassins.filter(b => b.palier === 'lointain').map(b => b.id), ['FRA:outremer', 'FRA:pacifique']);
  assert.ok(prixDe(annonce.bassin) < prixDe('FRA:landes') && prixDe('FRA:landes') < prixDe('FRA:pacifique'), 'notre bassin < autre bassin < bassin lointain');
  assert.ok(prixDe(annonce.bassin) <= 0.6 * prixDe('FRA:landes'), 'notre bassin : environ la moitié');
  assert.ok(prixDe('FRA:pacifique') <= 0.01 * caisse, 'le plus cher sous 1 % de la trésorerie de départ');
  // Aucun bassin n'est le meilleur pour tous les clubs : le moins cher et le plus riche en enfants du pays est celui du club,
  // et il change d'un club à l'autre ; chaque bassin est plus cher que le sien pour au moins un club du pays.
  {
    const clubs = lire(neuve, `const garde=S.club,out=[];try{for(let i=0;i<S.clubs.length;i++){S.club=i;const p=nativeSystems.domain('enfantsPays').project();
      if(p&&p.bassin)out.push({club:S.clubs[i].name,cash:S.clubs[i].cash,bassin:p.bassin,prix:p.bassins.map(b=>[b.id,b.palier,b.cout])});}}finally{S.club=garde;}return out;`);
    assert.ok(clubs.length >= 40, 'clubs mesurés ' + clubs.length);
    for (const c of clubs) {
      const min = Math.min(...c.prix.map(x => x[2]));
      assert.equal(c.prix.find(x => x[0] === c.bassin)[2], min, 'notre bassin : le moins cher ' + c.club);
    }
    const france = clubs.filter(c => c.bassin.startsWith('FRA:'));
    assert.ok(new Set(france.map(c => c.bassin)).size >= 5, 'bassins des clubs français');
    for (const b of annonce.bassins) assert.ok(france.some(c => c.bassin !== b.id && c.prix.find(x => x[0] === b.id)[2] > c.prix.find(x => x[0] === c.bassin)[2]), 'jamais le meilleur partout : ' + b.id);
    assert.deepEqual([annonce.parts.club[0] > annonce.parts.pays[1], annonce.parts.autre[1] < annonce.parts.pays[1]], [true, true], 'enfants du pays : plus en visant son bassin, moins en visant ailleurs');
    if (process.env.CD_BASSINS_TABLE) { const tri = [...france].sort((a, b) => b.cash - a.cash), pick = [tri[0], tri[tri.length >> 1], tri.at(-1)];
      for (const c of pick) console.log('TABLE', c.club, Math.round(c.cash), c.bassin, JSON.stringify(Object.fromEntries(['club', 'pays', 'lointain'].map(k => [k, c.prix.find(x => x[1] === k)?.[2] ?? null])))); }
  }
  assert.equal(lire(neuve, 'return S.clubs[0].cash'), caisse, 'rien n’est payé au moment du choix'); assert.deepEqual(annonce.parts, { pays: [0, 55, 45], autre: [45, 25, 30], club: [75, 0, 25] }, 'parts des jeunes lues par l’écran');

  // 3 bis. Coût de saison, au vrai passage de génération.
  const generations = (jeu, choix, caisseClub, n = 1, club = 0) => lire(jeu, `const garde=JSON.stringify(S);try{
    if(${JSON.stringify(choix)}!=='aucun')nativeSystems.execute('bassin_recrutement',{bassin:${JSON.stringify(choix)}});
    const prix=nativeSystems.domain('enfantsPays').project()?.coutVise??null,out=[];S.club=${club};S.clubs[${club}].cash=${caisseClub};
    for(let i=0;i<${n};i++){S.season++;S.clubs[S.club].base+=5;const avant=S.clubs[S.club].cash,l=S.ledger.length;CDNativeAcademyGroups.afterSeason(S,S.club);
     out.push({paye:avant-S.clubs[S.club].cash,ligne:S.ledger.length>l||S.ledger[0]?.title?.startsWith('Recruteurs des jeunes')?S.ledger[0]:null,vise:nativeBerceaux.paysActif(S)?nativeBerceaux.bassinVise(S,0,S.season):null,
      part:S.academyIntake.players.filter(p=>nativeBerceaux.origineDe(S,p)?.bassin===${JSON.stringify(choix)}).length});}
    const valide=nativeSystems.domain('enfantsPays').validate(S);return {prix,out,valide,news:S.news.some(x=>/tout le pays/.test(JSON.stringify(x)))};}finally{S=JSON.parse(garde);}`);
  const paye = generations(neuve, 'FRA:landes', 5e6, 2);
  assert.ok(paye.prix >= 1000 && paye.valide === true);
  for (const g of paye.out) { assert.equal(g.paye, paye.prix, 'prix annoncé, payé chaque saison'); assert.equal(g.vise, 'FRA:landes'); assert.ok(g.part >= 1, 'jeunes du bassin visé'); }
  assert.deepEqual(paye.out[0].ligne, { title: 'Recruteurs des jeunes : Landes-Adour', amount: -paye.prix }, 'écriture de trésorerie');
  const chezNous = generations(neuve, 'FRA:toulousain', 5e6).out[0].paye;
  assert.ok(chezNous >= 1000 && chezNous < paye.prix, 'viser son propre bassin coûte aussi, moins cher');
  assert.equal(generations(neuve, null, 5e6).out[0].paye, 0, 'tout le pays : gratuit');
  const court = generations(neuve, 'FRA:landes', 500);
  assert.deepEqual([court.out[0].paye, court.out[0].vise, court.news, court.valide], [0, null, true, true], 'caisse trop courte : tout le pays, dit au manager');
  const parti = generations(neuve, 'FRA:landes', 5e6, 1, 5);
  assert.deepEqual([parti.out[0].paye, parti.out[0].vise], [0, null], 'club quitté : ni coût ni bassin visé');
  assert.equal(generations(avant, 'aucun', 5e6).out[0].paye, 0, 'aucun coût dans une carrière d’avant');

  // 3 ter. Prévision de la saison : la somme du bassin visé est comptée avant l'arrivée de la génération, une seule fois.
  {
    const fin = jeu => jeu.call('snapshot').clubLife.clubStrategy.finance;
    neuve.call('bassin_recrutement', { bassin: null });
    const libre = fin(neuve);
    assert.equal(libre.recruteursJeunes, undefined, 'tout le pays : rien d’engagé');
    neuve.call('bassin_recrutement', { bassin: 'FRA:landes' });
    const vise = fin(neuve), prix = neuve.call('snapshot').clubLife.enfantsPays.coutVise;
    assert.ok(prix >= 1000);
    assert.equal(vise.recruteursJeunes, prix, 'somme engagée annoncée');
    assert.equal(vise.finPrevue, libre.finPrevue - prix, 'fin de saison prévue : le coût du bassin en moins');
    assert.equal(vise.baseForecast, libre.baseForecast, 'prévision du budget inchangée');
    if (vise.previsionSaison) assert.equal(vise.previsionSaison.semaines.at(-1).cash, vise.finPrevue);
    assert.equal(lire(neuve, "const d=nativeSystems.domain('enfantsPays'),c=S.clubs[S.club];S.enfantsPays.choix.push({club:c.id,saison:S.season,bassin:'FRA:landes',cout:" + prix + "});try{return d.engagement(S)}finally{S.enfantsPays.choix.pop()}"), 0, 'saison déjà payée : rien compté deux fois');
    neuve.call('bassin_recrutement', { bassin: null });
    assert.equal(fin(neuve).finPrevue, libre.finPrevue, 'retour à tout le pays : prévision d’avant');
    assert.equal(fin(avant).recruteursJeunes, undefined);
    neuve.call('bassin_recrutement', { bassin: 'FRA:pacifique' });
  }

  // 1 bis. Combinaisons exclues (personnes réelles relevées à la relecture) : le tirage ne les donne jamais.
  {
    const tirer = (t, n) => lire(neuve, `const vrai=nativeBerceaux.territoireDe,t=${JSON.stringify(t)};nativeBerceaux.territoireDe=()=>t;
      try{const out=[];for(let i=0;i<${n};i++)out.push(nativeNomsNationalite.joueur('youth-0-9-'+i+'-essai'));return out;}finally{nativeBerceaux.territoireDe=vrai;}`);
    // Le tirage lui-même : deux combinaisons sur quatre interdites, jamais tirées ; sans la liste, elles sortent.
    const jouet = { id: 'essai-exclus', noms: [[100, 'Aaa|Bbb', 'Ccc|Ddd']], exclus: ['Aaa Ccc', 'Bbb Ddd'] };
    const avec = new Set(tirer(jouet, 300)), sansListe = new Set(tirer({ ...jouet, id: 'essai-libre', exclus: [] }, 300));
    assert.ok(avec.has('Aaa Ddd') && avec.has('Bbb Ccc') && !avec.has('Aaa Ccc') && !avec.has('Bbb Ddd'), 'combinaisons exclues jamais tirées : ' + [...avec]);
    assert.ok(sansListe.has('Aaa Ccc') && sansListe.has('Bbb Ddd'), 'sans la liste, elles sortent');
    // Personnes réelles relevées à la vérification : exclues de leur territoire (la boucle suivante vérifie qu'elles ne sortent pas).
    for (const [id, nom] of [['mayotte', 'Salim Boina'], ['wallis-et-futuna', 'Visesio Tuulaki']]) assert.ok(Object.values(table.territoires).flat().find(t => t.id === id).exclus?.includes(nom), 'à exclure : ' + nom);
    for (const t of Object.values(table.territoires).flat()) {
      const exclus = t.exclus ?? [];
      assert.equal(new Set(exclus).size, exclus.length, 'exclusion en double ' + t.id);
      // Chaque exclusion vise une combinaison que les listes peuvent former (sinon elle ne protège de rien).
      for (const e of exclus) assert.ok(t.noms.some(([, p, n]) => p.split('|').some(x => n.split('|').some(y => x + ' ' + y === e))), 'exclusion sans objet ' + t.id + ' : ' + e);
      const tires = tirer(t, 4000), interdits = tires.filter(x => exclus.includes(x));
      assert.deepEqual(interdits, [], 'combinaison exclue tirée ' + t.id);
      assert.ok(new Set(tires).size >= 150, 'noms variés ' + t.id + ' ' + new Set(tires).size);
    }
  }

  // 4. Défi du conseil : sur la première semaine où il sort, deux enfants du pays dans l'effectif.
  const defi = jeu => lire(jeu, `const garde=JSON.stringify(S),derbyAvant=isDerby;try{
    const fx=S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.phase==='league').sort((a,b)=>a.week-b.week);
    const c=S.clubs[S.club],b=nativeBerceaux.duClub(c.id);let n=0;for(let i=0;n<2&&i<900;i++){const p=academyPlayer(0,i%15,S.season,7000+i,false,c);if(nativeBerceaux.origineDe(S,p)?.bassin===b){c.players.push(p);n++;}}
    for(const f of fx.slice(0,3))S.history.push({pair:[f.homeId,f.awayId],score:f.homeId===S.club?[30,10]:[10,30],tries:[1,1],fixtureId:f.id,competitionId:f.competitionId,season:S.season,week:f.week,date:f.date,phase:'league'});
    isDerby=()=>true;const D=nativeSystems.domain('defisConseil'),base=JSON.stringify(S),genres=[];let vu=null;
    for(let w=fx[2].week+1;w<fx[2].week+10;w++){S=JSON.parse(base);S.worldMode.week=w;D.observe();const d=S.defisConseil.actifs[0];genres.push(d?.genre??null);
     if(d?.genre==='pays'&&!vu){const texte=S.defisConseil.attente?.[0]?.vars.texte??S.clubMail?.mails.find(m=>m.type==='defi_conseil')?.vars.texte??null;
      const f=S.worldMode.fixtures.find(x=>String(x.id)===d.fixture),e=nativeSystems.domain('enfantsPays').effectif(S);
      const fin=k=>{const etat=JSON.stringify(S);S.history.push({pair:[f.homeId,f.awayId],score:[10,20],tries:[1,1],fixtureId:f.id,competitionId:f.competitionId,season:S.season,week:f.week,date:f.date,phase:'league'});
       S.matchNotes={...(S.matchNotes||{}),saison:S.season,detail:Object.fromEntries(e.slice(0,k).map(p=>[p.id,[[f.week,0,6,40]]]))};S.worldMode.week=f.week+1;D.observe();const r=S.defisConseil.clos.at(-1);S=JSON.parse(etat);return [r?.etat,r?.progres.texte];};
      vu={cible:d.cible,titre:d.titre,valide:D.validate(S),tuiles:D.project().actif[0].tuiles,deux:fin(2),un:fin(1)};}}
    return {genres,vu};}finally{S=JSON.parse(garde);isDerby=derbyAvant;}`);
  const d = defi(neuve);
  assert.ok(d.genres.includes('pays') && d.genres.includes('derby'), 'défis variés ' + d.genres);
  assert.equal(d.vu.cible, 2); assert.equal(d.vu.valide, true);
  assert.match(d.vu.titre, /^Faire jouer 2 enfants du pays contre /);
  assert.equal(d.vu.tuiles[0].v, '2 du pays');
  assert.deepEqual(d.vu.deux, ['tenu', '2 enfants du pays sur 2']);
  assert.deepEqual(d.vu.un, ['manque', '1 enfant du pays sur 2']);
  assert.ok(!defi(avant).genres.includes('pays'), 'aucun défi du pays dans une carrière d’avant');

  // 6. Sauvegarde.
  assert.equal(lire(neuve, 'try{validateCareer(S);return true}catch(e){return String(e.message||e)}'), true, 'carrière valide');
  assert.equal(lire(neuve, "const e=S.enfantsPays.choix;e.push({club:0,saison:9,bassin:null,cout:0});try{validateCareer(S);return 'accepté'}catch(x){return 'refusé'}finally{e.pop()}"), 'refusé');
  const champs = jeu => lire(jeu, "return [...new Set([...S.development.academy,...S.aiRoster.academies.flatMap(a=>a.players)].flatMap(p=>Object.keys(p)))].sort()");
  assert.deepEqual(champs(neuve), champs(avant), 'aucun champ de plus par joueur');
  assert.equal(lire(avant, 'return S.enfantsPays??null'), null, 'aucun repère dans une carrière d’avant');
  assert.equal(lire(avant, "return nativeSystems.domain('enfantsPays').project()"), null);

  // 2 bis. Vrai coup d'envoi : même match, avec et sans enfants du pays reconnus sur la feuille.
  const vrai = n => {
    const jeu = ouvrir(false);
    try {
      let model = M.jusquAuMatch(jeu, jeu.regler(jeu.call('snapshot')));
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      jeu.bridge.vm.run(`isDerby=()=>true;derbyTension=()=>80;(()=>{const vrai=nativeBerceaux.origineDe,ids=S.lineup.slice(0,${n});nativeBerceaux.origineDe=(s,p)=>ids.includes(p?.id)?{bassin:nativeBerceaux.duClub(S.clubs[S.club].id)}:vrai(s,p);})()`);
      jeu.call('begin_match');
      return lire(jeu, 'return {direct:!!S.live,derby:S.live?.derbyVersion??null,moral:S.morale}');
    } finally { jeu.fermer(); }
  };
  const sans = vrai(0), avec = vrai(2);
  assert.ok(sans.direct && sans.derby === 1, 'derby lancé');
  assert.equal(avec.moral, Math.min(98, sans.moral + 2), 'moral au coup d’envoi');
} finally { neuve.fermer(); avant.fermer(); }

// 5. Courrier de la veille : Gabi parle de l'enfant du pays de la feuille.
{
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu, 0);
    const lettre = lire(jeu, `const jour=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*864e5).toISOString().slice(0,10),D=nativeSystems.domain('clubMail');isDerby=()=>true;
      const auj=CDWorldCareer.calendarToday(S),f=S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.date>jour(auj,3)).sort((a,b)=>a.date<b.date?-1:1)[0];
      if(!S.lineup.filter(Boolean).length)autoLineup();const p=player(S.lineup.find(Boolean)),vrai=nativeBerceaux.origineDe;
      nativeBerceaux.origineDe=(s,x)=>x?.id===p.id?{bassin:nativeBerceaux.duClub(S.clubs[S.club].id)}:vrai(s,x);
      for(let d=auj;d<=jour(f.date,-1);d=jour(d,1))D.recevoir(S,d);
      return {nom:p.name,gabi:S.clubMail.mails.filter(m=>m.type==='veille_derby').at(-1)?.vars.gabi??null};`);
    assert.ok(lettre.gabi?.includes(lettre.nom) && !lettre.gabi.includes('{'), 'Gabi nomme l’enfant du pays : ' + JSON.stringify(lettre));
  } finally { jeu.fermer(); }
}
console.log('ok enfants-pays');
