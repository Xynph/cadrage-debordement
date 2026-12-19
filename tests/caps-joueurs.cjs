'use strict';
// Caps des joueurs (chantier « progrès visibles », 19/12/2026) : un cap = un palier de lettre franchi par la seule note
// d'un joueur de NOTRE club (caps-joueurs.cjs), vu dans le relevé hebdomadaire ; courrier « à savoir » rare, jamais deux
// fois pour le même cap, jamais pour un adversaire ; rien d'écrit dans la carrière par la détection ; journal d'avant :
// aucun courrier. Carrière Monde (club 32), relevés fabriqués semaine par semaine.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Caps : aucun manqué, aucun doublé, courrier rare, adversaire exclu, journal d’avant', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    run(`(()=>{if(!S.releveQualites)nativeSystems.domain('releveQualites')._tests.releverTous(true);})();''`);
    const ids = json('S.clubs[S.club].players.map(p=>String(p.id))');
    assert.ok(ids.length >= 20);
    const lundi = json('(()=>{const d=CDWorldCareer.calendarToday(S),t=Date.parse(d+"T00:00:00Z"),w=(new Date(t).getUTCDay()+6)%7;return new Date(t-w*86400000).toISOString().slice(0,10);})()');
    const decaler = (d, k) => new Date(Date.parse(d + 'T00:00:00Z') + 7 * k * 86400000).toISOString().slice(0, 10);
    const caps = () => json('CDCapsJoueurs.pourClub(S,true)');
    // Repart d'un relevé vierge pour les joueurs choisis ; fixe la semaine du relevé du club.
    const poser = (id, depart, rampe) => run(`(()=>{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)});
      const R=nativeSystems.domain('releveQualites')._tests,CLES=CDReleveQualites.CLES;delete p.rh;
      const rampe=${JSON.stringify(rampe)};let l=${JSON.stringify(depart)};
      for(let k=0;k<rampe.length;k++){for(const c of CLES)p.attributesV2[c]=Math.max(20,Math.min(99,p.attributesV2[c]+rampe[k]));
        R.relever(p,l,R.SEMAINE);l=R.lundiSuivant(l);}
      return 0;})();''`);
    const fin = depart => decaler(depart, 4);

    // 1. Rien ne bouge : aucun cap.
    const [a, b, c, d] = [ids[1], ids[2], ids[3], ids[4]];
    const depart = decaler(lundi, -4);
    for (const id of [a, b, c, d]) poser(id, depart, [0, 0, 0, 0, 0]);
    run(`S.releveQualites={m:S.releveQualites.m,s:${JSON.stringify(fin(depart))}};''`);
    assert.deepEqual(Object.keys(caps()), [], 'aucun cap sans progrès');

    // 2. Rampe nette sur les semaines 3-4 : cap vers le haut, le lundi où la lettre est atteinte, une seule fois.
    for (const id of [a, b]) poser(id, depart, [0, 0, 6, 6, 6]);
    poser(c, depart, [0, 0, -6, -6, -6]);
    const avant = run('JSON.stringify(S)'), hasardAvant = run('Math.random()');
    let r = caps();
    assert.equal(run('JSON.stringify(S)'), avant, 'la détection n’écrit rien dans la carrière');
    assert.deepEqual(caps(), r, 'même résultat à chaque lecture');
    assert.ok(r[a] && r[a].sens === 1 && r[a].crans >= 1 && r[a].de !== r[a].vers, 'cap vers le haut');
    assert.ok(r[c] && r[c].sens === -1, 'baisse reconnue, sans courrier');
    assert.equal(r[d], undefined, 'joueur stable : aucun cap');
    assert.ok(r[a].depuis >= decaler(depart, 2) && r[a].depuis <= fin(depart), 'lundi où la lettre est atteinte, dans la rampe');
    assert.equal(run('Math.random()') === hasardAvant, false, 'le flux de hasard avance normalement, la détection n’y touche pas');
    // Adversaire : même rampe chez un autre club, aucun cap (le module ne juge que notre effectif).
    run(`(()=>{const q=S.clubs[S.club===0?1:0].players[0],R=nativeSystems.domain('releveQualites')._tests;delete q.rh;const o={...q.attributesV2};let l=${JSON.stringify(depart)};for(let k=0;k<5;k++){if(k>=2)for(const c of CDReleveQualites.CLES)q.attributesV2[c]=Math.min(99,q.attributesV2[c]+8);R.relever(q,l,R.SEMAINE);l=R.lundiSuivant(l);}q.attributesV2={...o};})();''`);
    assert.ok(Object.keys(caps()).every(id => ids.includes(id)), 'jamais un joueur d’un autre club');

    // 3. Courrier : un seul cap annoncé (le plus net), l'autre jamais plus tard ; baisse jamais.
    const observer = commande => run(`nativeSystems.domain('clubMail').observe(${commande ? `'${commande}'` : ''});''`);
    const mails = () => json('(S.clubMail?.mails||[]).filter(m=>m.type==="cap_joueur").map(m=>({p:String(m.player),l:m.vars.lettre,j:m.vars.joueur}))');
    // Journal d'avant : rien.
    run(`globalThis.nativeAncienCaps=true;''`);
    observer();
    assert.deepEqual(mails(), [], 'journal d’avant : aucun courrier');
    run(`delete globalThis.nativeAncienCaps;''`);
    observer();
    let m = mails();
    assert.equal(m.length, 1, 'rare : un seul courrier même si deux joueurs franchissent un cap');
    assert.ok([a, b].includes(m[0].p) && m[0].l === r[m[0].p].vers && m[0].j, 'courrier du cap, lettre atteinte');
    observer(); observer('advance_day');
    assert.equal(mails().length, 1, 'jamais deux fois pour le même cap');
    assert.ok(!mails().some(x => x.p === c), 'jamais pour une baisse');
    // L'autre joueur a été marqué : quinze jours plus tard il ne revient pas.
    run(`S.clubMail.sent['cap:dernier']=new Date(Date.parse(S.clubMail.sent['cap:dernier']+'T00:00:00Z')-20*86400000).toISOString().slice(0,10);''`);
    observer();
    assert.equal(mails().length, 1, 'un cap laissé de côté n’est jamais annoncé après coup');
    // Un cap nouveau, la quinzaine passée : annoncé.
    poser(d, depart, [0, 0, 8, 8, 8]);
    observer();
    m = mails();
    assert.equal(m.length, 2, 'nouveau cap après la quinzaine');
    assert.equal(m[1].p, d);
    observer();
    assert.equal(mails().length, 2);
    run('validateCareer(S)');

    // 4. Aucun cap manqué ni doublé le long d'une montée de 14 semaines : la fenêtre signale un cap exactement quand
    //    la lettre d'il y a 4 semaines n'est plus celle d'aujourd'hui, et chaque lettre atteinte ne s'annonce qu'une fois.
    const e = ids[5];
    const lettres = [], fenetres = [];
    let l = decaler(lundi, -10);
    const etape = k => run(`(()=>{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(e)});
      const R=nativeSystems.domain('releveQualites')._tests,CLES=CDReleveQualites.CLES;
      if(${k}===0)delete p.rh;
      for(const c of CLES)p.attributesV2[c]=Math.min(99,p.attributesV2[c]+${k < 14 ? 1.1 : 0});
      R.relever(p,${JSON.stringify(l)},R.SEMAINE);
      S.releveQualites={m:S.releveQualites.m,s:${JSON.stringify(l)}};
      return 0;})();''`);
    const annonces = new Set();
    for (let k = 0; k < 14; k++) {
      etape(k);
      const w = json(`(()=>{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(e)});
        const t=CDCapsJoueurs._tests,C=nativeSystems.domain('capsJoueurs')._tests;
        const ref=C.referenceClub(S,S.clubs[S.club].players),sem=CDReleveQualites.semaines(p);
        const L=sem.map(w=>{const a=Object.fromEntries(CDReleveQualites.CLES.map((q,i)=>[q,w.dix[i]/10]));const n=CDNiveauCalcule.niveauJoueur({...C.vu(p),attributesV2:a}).niveau;return C.indice(n+C.erreur(S)*C.empreinte(C.graineClub(S.club)+'|'+p.id+'|n'),ref);});
        return {L,cap:CDCapsJoueurs.pourClub(S,true)[p.id]||null};})()`);
      lettres.push(w.L[w.L.length - 1]);
      const attendu = w.L.length >= 2 && w.L[0] !== w.L[w.L.length - 1];
      assert.equal(!!w.cap, attendu, `semaine ${k} : cap ⇔ la lettre a changé sur la fenêtre`);
      if (w.cap) { assert.equal(w.cap.sens, w.L[w.L.length - 1] > w.L[0] ? 1 : -1); annonces.add(w.cap.vers); }
      l = decaler(l, 1);
    }
    const franchies = new Set(lettres.slice(1).filter((x, i) => x !== lettres[i]).map(x => json(`CDCapsJoueurs.lettre(${x})`)));
    for (const x of franchies) assert.ok(annonces.has(x), 'cap ' + x + ' vu dans une fenêtre : aucun cap manqué');
  } finally {
    jeu.close?.();
  }
});
