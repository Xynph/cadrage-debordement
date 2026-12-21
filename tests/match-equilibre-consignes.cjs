'use strict';
// Équilibre des consignes du manager (EQUILIBRE, dist/match-pilotage.js, 07/12/2026) : rendement décroissant du cumul
// d'atouts, contre du banc adverse selon la compétence de son staff, coût du jeu risqué, ballon vraiment gardé.
// Règles déterministes vérifiées directement, puis un petit échantillon de matchs (mêmes graines, règles d'avant
// contre règles du 07/12) : identité au bit près sans consigne, effets dans le bon sens avec. Mesure complète (banc
// miroir, ≥ 1 000 matchs par cas) : temp/rl27-equilibre (hors dépôt), chiffres dans la description de la PR.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

// 200 matchs (≈ 2 min) : à 48, l'écart « six atouts » contre « neutre » (+4 points en moyenne sur 400 matchs) restait
// à la merci du tirage (+6,0 puis -0,1 après les blessures longues, #1949, qui décalent le tirage du match).
const N = Number(process.env.CD_EQUILIBRE_MATCHS) || 200;
const jeu = ouvrir({ hebdomadaire: true, testVm: true });
try {
  let m = jusquAuMatch(jeu, creer(jeu));
  if (m.selection?.errors?.length) m = jeu.call('auto_lineup');
  m = jeu.call('begin_match');
  const vm = jeu.bridge.vm;
  const lire = src => JSON.parse(vm.run(`JSON.stringify((()=>{${src}})())`));

  // 1. Marque posée sur le match neuf du manager ; rejeu d'une ligne de journal d'avant : aucune marque.
  const marque = lire(`const l=S.live;const copie=JSON.parse(JSON.stringify(l));delete copie.pilotage;delete copie.equilibreVersion;
    globalThis.nativeAncienEquilibre=true;try{initPilotage(copie)}finally{delete globalThis.nativeAncienEquilibre}
    const neuve=JSON.parse(JSON.stringify(l));delete neuve.pilotage;delete neuve.equilibreVersion;initPilotage(neuve);
    return {v:l.equilibreVersion,etat:l.pilotage.equilibre,ancien:[copie.equilibreVersion??null,copie.pilotage.equilibre??null],neuf:neuve.equilibreVersion}`);
  assert.equal(marque.v, 1, 'match du manager marqué');
  assert.deepEqual(marque.etat, { usage: {}, contres: {} });
  assert.deepEqual(marque.ancien, [null, null], 'ligne de journal sans equilibreTactique : règles d’avant, aucun champ ajouté');
  assert.equal(marque.neuf, 1);
  vm.run('globalThis.__base=JSON.stringify(S.live);');

  // 2. Rendement décroissant : le premier atout plein, les suivants réduits ; rien sans consigne ni pour l'ordinateur.
  const C1 = "l.pilotage.consignes.cible='aile';l.pilotage.consignes.coupsEnvoi='longs';l.defences[l.userSide]='prudente';l.penaltyPolicies=l.penaltyPolicies||['auto','auto'];l.penaltyPolicies[l.userSide]='touch';l.pilotage.consignes.rucks='agressive';l.pilotage.consignes.maul='souvent';";
  const AXES = ['coupsEnvoi', 'systemeDefense', 'cible', 'penalites', 'rucks', 'maul'];
  const rangs = lire(`const l=JSON.parse(__base),u=l.userSide,ax=${JSON.stringify(AXES)};S.live=l;
    const neutre=ax.map(a=>equilibreFacteur(l,u,a));${C1}
    const r={neutre,actifs:equilibreActifs(l),c1:ax.map(a=>equilibreFacteur(l,u,a)),ordi:ax.map(a=>equilibreFacteur(l,1-u,a))};
    l.pilotage.consignes.coupsEnvoi='normaux';r.sansEnvoi=ax.map(a=>equilibreFacteur(l,u,a));
    delete l.equilibreVersion;r.ancien=ax.map(a=>equilibreFacteur(l,u,a));return r`);
  assert.deepEqual(rangs.neutre, [1, 1, 1, 1, 1, 1], 'aucun atout actif : effets entiers');
  assert.deepEqual(rangs.actifs, AXES);
  assert.deepEqual(rangs.c1, [1, .8, .7, .6, .5, .45], 'six atouts : rendement décroissant dans l’ordre de force');
  assert.deepEqual(rangs.ordi, [1, 1, 1, 1, 1, 1], 'banc de l’ordinateur : règles d’avant');
  assert.deepEqual(rangs.sansEnvoi, [1, 1, .8, .7, .6, .5], 'un atout retiré : les autres remontent d’un rang');
  assert.deepEqual(rangs.ancien, [1, 1, 1, 1, 1, 1], 'match non marqué : règles d’avant');

  // 3. Contre du banc adverse : repérage après un délai, plus tôt et plus complet avec un bon staff, sans retour.
  // `vaEtVient` : la consigne retirée une minute avant chaque revue (minute 4 de chaque tranche de 5) puis reprise.
  const contre = (niveau, vaEtVient = false) => lire(`const l=JSON.parse(__base),u=l.userSide,c=l.pilotage.consignes;S.live=l;l.pilotage.adversaire.niveau=${niveau};
    c.coupsEnvoi='longs';c.cible='aile';const suivi=[],aile=[];
    for(let m=0;m<=80;m++){l.minute=m;
      if(${vaEtVient}){const on=m%5!==4;c.coupsEnvoi=on?'longs':'normaux';c.cible=on?'aile':'centre'}
      equilibreMinute(l);if(m%5===0){equilibreRevue(l);suivi.push(Math.round(equilibreFacteur(l,u,'coupsEnvoi')*1000)/1000);c.cible='aile';aile.push(Math.round(aileForce(l,u)*1000)/1000)}}
    return {suivi,aile,contre:l.pilotage.equilibre.contres['coupsEnvoi=longs']||null}`);
  const fort = contre(80), faible = contre(50), fortVa = contre(80, true), faibleVa = contre(50, true);
  console.log('va-et-vient avant chaque revue : staff fort', fortVa.suivi.join(' '), '· staff faible', faibleVa.suivi.join(' '), '· aile faible', fortVa.aile.join(' '));
  for (const [v, n] of [[fortVa, fort], [faibleVa, faible]]) {
    assert.ok(v.contre, 'va-et-vient : l’atout est quand même repéré');
    // Repérage au hasard du hachage à chaque revue (staff faible : 4 chances sur 10) : seul le staff fort est borné.
    if (v === fortVa) assert.ok(v.contre.minute <= n.contre.minute + 10, 'va-et-vient : repéré à peine plus tard (' + v.contre.minute + ' contre ' + n.contre.minute + ')');
    assert.ok(v.aile.at(-1) === n.aile.at(-1) && v.aile[8] < .5, 'va-et-vient : l’adaptation à l’aile faible n’est pas remise à zéro');
  }
  // Fin de match « Jouer la montre » choisie tôt : rien de vu avant qu'elle agisse.
  const montre = lire(`const l=JSON.parse(__base),u=l.userSide;S.live=l;l.pilotage.consignes.finDeMatch='montre';const debut=poidsFin(l,u).debut;
    for(let m=0;m<debut;m++){l.minute=m;equilibreMinute(l)}const avant=l.pilotage.equilibre.usage.finDeMatch||0;
    for(let m=debut;m<debut+5;m++){l.minute=m;equilibreMinute(l)}return [avant,l.pilotage.equilibre.usage.finDeMatch]`);
  assert.deepEqual(montre, [0, 5], 'Jouer la montre : le banc ne la voit qu’une fois active');
  console.log('contre, facteur des coups d’envoi longs toutes les 5 min : staff fort', fort.suivi.join(' '), '· staff faible', faible.suivi.join(' '));
  for (const c of [fort, faible]) {
    assert.ok(c.contre, 'atout repéré dans le match');
    assert.ok(c.suivi.slice(0, 2).every(x => x === 1), 'rien de repéré dans les cinq premières minutes');
    assert.ok(c.suivi.every((x, i) => i === 0 || x <= c.suivi[i - 1]), 'l’effet ne revient pas une fois repéré');
    assert.equal(c.suivi.at(-1), c.contre.residuel, 'effet résiduel une fois l’adversaire adapté');
  }
  assert.ok(fort.contre.minute >= 10 && faible.contre.minute >= 24, 'délai de lecture : ' + fort.contre.minute + ' / ' + faible.contre.minute);
  assert.ok(fort.contre.minute < faible.contre.minute, 'bon staff : repère plus tôt');
  assert.ok(fort.contre.residuel < faible.contre.residuel, 'bon staff : neutralise davantage');
  assert.ok(faible.contre.residuel > 0, 'un réglage bien choisi garde une part de son effet');

  // 4. Jeu risqué et ballon gardé.
  const regles = lire(`const l=JSON.parse(__base),u=l.userSide,c=l.pilotage.consignes;S.live=l;l.minute=30;const r={};
    r.neutre=[equilibreEnAvant(l,u),equilibreEdge(l,u),equilibreContre(l,u)];
    c.rythme='rapide';r.un=[equilibreEnAvant(l,u),equilibreContre(l,u)];
    c.relance='relancer';l.contre={side:1-u,minute:l.minute-1};l.possession=1-u;r.deux=[equilibreEnAvant(l,u),equilibreContre(l,u),equilibreContre(l,1-u),equilibreEdge(l,1-u),equilibreEdge(l,u)];delete l.contre;
    l.minute=72;c.finDeMatch='tout';r.trois=[Math.round(equilibreEnAvant(l,u)*1000)/1000,equilibreContre(l,u)];
    c.rythme='lent';c.relance='selon';c.finDeMatch='normal';c.piedJeu='moins';r.garder=[equilibreEnAvant(l,u),equilibreEdge(l,u),equilibreEdge(l,1-u),equilibreFinition(l,u),equilibreMetres(l,u),equilibreContact(l,u),equilibreContact(l,1-u)];
    ${C1}r.garderSix=[equilibreEnAvant(l,u),equilibreEdge(l,u),equilibreContact(l,u),equilibreFinition(l,u)].map(x=>Math.round(x*1e4)/1e4);
    const s=JSON.parse(__base);S.live=s;s.minute=30;setConsigne(s,'rythme','rapide','staff');setConsigne(s,'relance','relancer','staff');setConsigne(s,'coupsEnvoi','longs','staff');
    r.staff=[equilibreEnAvant(s,u),equilibreContre(s,u),equilibreActifs(s).length];setConsigne(s,'rythme','rapide','manager');setConsigne(s,'relance','selon','manager');setConsigne(s,'relance','relancer','manager');r.repris=equilibreContre(s,u);S.live=l;
    delete l.equilibreVersion;r.ancien=[equilibreEnAvant(l,u),equilibreEdge(l,u)];return r`);
  assert.deepEqual(regles.neutre, [0, 0, false]);
  assert.deepEqual(regles.un, [0, false], 'une seule consigne risquée : pas de surcoût');
  assert.deepEqual(regles.deux, [.02, true, false, .05, 0], 'Accélérer + Relancer : ballons perdus et contre-attaques');
  assert.deepEqual(regles.trois, [.04, true], 'avec Tout tenter en fin de match : plus encore');
  assert.deepEqual(regles.garder, [-.04, .11, 0, -.28, -4, .6, 1], 'Garder + Ralentir : moins de pertes, temps de jeu plus sûrs mais moins tranchants');
  assert.deepEqual(regles.garderSix, [-.018, .0495, .82, -.126], 'Garder + Ralentir après six atouts : au dernier rang, effets et coûts');
  assert.deepEqual(regles.ancien, [0, 0],'match non marqué : règles d’avant');
  assert.deepEqual(regles.staff, [0, false, 0], 'consignes posées par le staff (match confié) : règles d’avant');
  assert.equal(regles.repris, true, 'consigne reprise en main par le manager : règles du 07/12');

  // 5. Échantillon de matchs, mêmes graines : règles d'avant (EQUILIBRE_RULES=0) contre règles du 07/12. Joueurs des deux
  // clubs (forme, blessures) et confiance remis à l'identique avant chaque match.
  const serie = (reglage, ancien) => lire(`const acc={ecart:0,essais:0,encaisses:0,poss:0,pertes:0,points:0,trace:[]},alea=Math.random,regle=EQUILIBRE_RULES;
    const paire=JSON.parse(__base).pair,ps=paire.flatMap(id=>S.clubs[id].players),avant=JSON.stringify([ps,S.pilotage??null]);
    try{for(let i=0;i<${N};i++){const r0=JSON.parse(avant);ps.forEach((p,j)=>{for(const k of Object.keys(p))if(!(k in r0[0][j]))delete p[k];Object.assign(p,r0[0][j])});S.pilotage=r0[1];
      const l=JSON.parse(__base);S.live=l;EQUILIBRE_RULES=${ancien ? 0 : 1};
      let x=(i*7919+17)>>>0;Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296};
      ${reglage}let k=0;while(!l.finished&&k++<400){l.paused=false;advanceRugby(l)}
      const u=l.userSide,o=1-u;acc.ecart+=l.score[u]-l.score[o];acc.essais+=l.tries[u];acc.encaisses+=l.tries[o];acc.points+=l.score[u]+l.score[o];
      acc.poss+=l.stats[u].possession/Math.max(1,l.stats[u].possession+l.stats[o].possession);acc.pertes+=l.tacticalStats[u].handErrors||0;acc.trace.push(l.score.join('-')+'/'+l.events.length)}}
    finally{Math.random=alea;EQUILIBRE_RULES=regle;S.live=null;const r0=JSON.parse(avant);ps.forEach((p,j)=>{for(const k of Object.keys(p))if(!(k in r0[0][j]))delete p[k];Object.assign(p,r0[0][j])});S.pilotage=r0[1]}
    for(const k of ['ecart','essais','encaisses','poss','pertes','points'])acc[k]=Math.round(acc[k]/${N}*1000)/1000;return acc`);
  const neutreAvant = serie('', true), neutre = serie('', false);
  assert.deepEqual(neutre, neutreAvant, 'sans consigne : matchs identiques au bit près');
  const c1Avant = serie(C1, true), c1 = serie(C1, false);
  const BONUS = "Object.assign(l.pilotage.consignes,{finDeMatch:'tout',rythme:'rapide',relance:'relancer',piedJeu:'moins',maul:'souvent'});l.penaltyPolicies=l.penaltyPolicies||['auto','auto'];l.penaltyPolicies[l.userSide]='touch';";
  const GARDER = "Object.assign(l.pilotage.consignes,{piedJeu:'moins',rythme:'lent',rucks:'prudente',touche:'sure',melee:'vite'});";
  const bonusAvant = serie(BONUS, true), bonus = serie(BONUS, false), garderAvant = serie(GARDER, true), garder = serie(GARDER, false);
  const r = x => JSON.stringify({ ecart: x.ecart, essais: x.essais, encaisses: x.encaisses, poss: x.poss, pertes: x.pertes, points: x.points });
  console.log(N + ' matchs\n neutre', r(neutre), '\n six atouts avant', r(c1Avant), '\n six atouts', r(c1),
    '\n bonus avant', r(bonusAvant), '\n bonus', r(bonus), '\n garder avant', r(garderAvant), '\n garder', r(garder));
  assert.ok(c1.ecart < c1Avant.ecart - 2, 'six atouts cumulés : avantage nettement réduit');
  assert.ok(c1.ecart > neutre.ecart, 'six atouts : toujours utiles');
  assert.ok(bonus.essais > neutre.essais, 'chercher le bonus : plus d’essais');
  assert.ok(bonus.pertes > bonusAvant.pertes && bonus.encaisses > bonusAvant.encaisses, 'chercher le bonus : plus de ballons perdus et d’essais encaissés');
  assert.ok(garder.poss > garderAvant.poss + .03, 'garder le ballon : possession nettement plus haute');
  assert.ok(garder.points < garderAvant.points, 'garder le ballon : moins de points dans le match');
  console.log('Équilibre des consignes : rendement décroissant, contre du banc adverse, jeu risqué et ballon gardé vérifiés.');
} finally {
  jeu.fermer?.();
}
