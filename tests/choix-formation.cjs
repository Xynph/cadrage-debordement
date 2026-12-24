'use strict';
// Entraînement et centre de formation à vrais choix (audit du 22/12/2026, points 6 et 8 ; native/engine/choix-formation.cjs).
// Chaque effet est comparé à la même situation sans la règle : le test échoue si la règle est retirée.
//  1. semaine d'entraînement : fraîcheur et progression ne se cumulent plus ; semaine type du staff inchangée ;
//  2. carrière ancienne (sans S.choixFormation) : mêmes règles qu'avant ;
//  3. accompagnement et spécialisation : même quantité, qualités différentes, aucun point offert ;
//  4. stage U20 : plus de points offerts, il coûte de la fraîcheur ;
//  5. jeune convoité : il peut partir, sauf fidélisé ou sous contrat Espoir ;
//  6. la marque suit la carrière dans le journal.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const planning = require('../native/engine/calendar-planning.cjs');
const { REGLES } = require('../native/engine/choix-formation.cjs');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

// 1. Calcul pur.
const jours = ['2026-09-21', '2026-09-22', '2026-09-23', '2026-09-24', '2026-09-25', '2026-09-27'];
const semaine = c => Object.entries(c).flatMap(([kind, n]) => Array.from({ length: n }, (_, i) => ({ date: jours[i % 6], kind, label: kind })));
const effets = (c, regle) => planning.weekEffects(semaine(c), '2026-09-23', false, regle ? planning.REPETITION : null).effects;
const STANDARD = { strength: 1, team: 1, video: 1, kicking: 1, skills: 1, tactics: 1, speed: 1, recovery: 1 };
assert.deepEqual(effets(STANDARD, true), effets(STANDARD, false), 'semaine type du staff : inchangée');
const alternee = { team: 6, speed: 1, recovery: 6 };
assert.ok(effets(alternee, false).fatigue <= -8 && effets(alternee, false).avants >= 12, 'sans la règle : fraîcheur et progression au plafond ensemble');
assert.ok(effets(alternee, true).fatigue > 0 && effets(alternee, true).avants < 12, 'avec la règle : jamais les deux');
const FAMILLES = ['strength', 'team', 'skills', 'kicking', 'tactics', 'video'];
let fraiche = -99, max = -99;
(function aller(i, reste, c) {
  if (i === FAMILLES.length) { const e = effets({ ...c, speed: 1, recovery: reste }, true); if (e.fatigue <= -6) fraiche = Math.max(fraiche, e.avants, e.arrieres); max = Math.max(max, e.avants, e.arrieres); return; }
  for (let k = 0; k <= Math.min(3, reste); k++) aller(i + 1, reste - k, { ...c, [FAMILLES[i]]: k });
})(0, 12, {});
assert.ok(fraiche <= 0 && max >= 6, 'semaine très fraîche : pas de surcroît de progression (' + fraiche + ' contre ' + max + ')');

// Ce que l'écran montre avant le choix : la part gardée par chaque séance suit le calcul des effets (rang par famille dans
// la semaine, camp par camp dans une semaine posée) ; Force et Puissance sont la même famille, Force et Vitesse non.
{
  const s = (id, date, kind, label, camp) => ({ id, date, kind, label, ...(camp ? { camp } : {}) });
  const libre = [s('a', '2026-09-21', 'strength', 'Force'), s('b', '2026-09-22', 'strength', 'Puissance'), s('c', '2026-09-23', 'strength', 'Force'), s('d', '2026-09-24', 'speed', 'Vitesse'), s('e', '2026-09-28', 'strength', 'Force')];
  assert.deepEqual(planning.partsSeances(libre, [], planning.REPETITION), { b: { avants: 0.5, arrieres: 0.5 }, c: { avants: 0, arrieres: 0 } }, '2e à moitié, 3e éteinte, autre famille et autre semaine entières');
  const posee = [s('a', '2026-09-21', 'team', 'Mêlée', 'avants'), s('b', '2026-09-22', 'team', 'Plaquage', 'collectif'), s('c', '2026-09-23', 'team', 'Conquête', 'avants')];
  assert.deepEqual(planning.partsSeances(posee, ['2026-09-21'], planning.REPETITION), { b: { avants: 0.5, arrieres: 1 }, c: { avants: 0 } }, 'semaine posée : rang compté camp par camp');
  assert.deepEqual(planning.comptesSeances(posee), { '2026-09-21': { avants: { team: 3 }, arrieres: { team: 1 } } });
  // Même décompte que les effets : la somme des parts d'une famille est celle que weekEffects applique.
  const parts = planning.partsSeances(libre.slice(0, 3), [], planning.REPETITION), somme = ['a', 'b', 'c'].reduce((n, id) => n + (parts[id]?.avants ?? 1), 0);
  const brut = c => planning.weekEffects(libre.slice(0, c), '2026-09-23', false, planning.REPETITION).effects.avants;
  assert.equal(brut(3) - brut(1), (somme - 1) * planning.EFFETS.strength.avants, 'parts montrées = parts appliquées');
}

const lancer = regle => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, choixFormation: regle });
  creer(jeu);
  const run = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
  const ctx = () => lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})');
  jeu.call('academy_activate', { ...ctx(), confirmed: true });
  return { jeu, run, lire, ctx, etat: run('JSON.stringify(S)') };
};
const mesures = regle => {
  const t = lancer(regle), { jeu, run, lire, ctx, etat } = t, out = {};
  const neuf = () => { run('S=JSON.parse(' + JSON.stringify(etat) + ')'); jeu.bridge.vm.setSeed(7); };
  try {
    assert.equal(lire('S.choixFormation??null'), regle ? 1 : null);
    // La même semaine posée, projetée par le jeu.
    const m = jeu.brut('snapshot').model;
    out.type = m.calendarPlanning.templates.map(x => x.effects);
    out.vraisChoix = m.calendarPlanning.vraisChoix ?? null;
    // Centre : ce que la fenêtre d'un jeune montre avant le choix (jeunes prometteurs, donc suivis par d'autres clubs).
    neuf(); run('for(const p of S.development.academy)p.dev.potential=Math.max(p.dev.potential,76);');
    const parcours = () => jeu.brut('snapshot').model.clubLife.academyPathways;
    const centre = () => parcours().vraisChoix ?? null;
    out.centre = centre();
    // Prix du contrat Espoir avant et après la fidélisation d'un jeune suivi (16 à 20 ans), prix de la fidélisation.
    {
      const vue = parcours(), o = vue.offers.find(x => { const p = vue.players.find(q => q.id === x.id); return p && p.age >= 16 && p.age <= 20 && !x.retained; });
      const prix = () => parcours().players.find(q => q.id === o.id).contractFees;
      const avantFidelite = prix();
      run(`CDEspoirsDynamicsV90V94.retain(S,${JSON.stringify(o.id)},${o.clubs[0].clubId},()=>true);`);
      out.prix = { fidelite: o.fee, avant: avantFidelite, apres: prix() };
      // Moyens du club changés ensuite : le prix affiché d'un jeune fidélisé reste celui qui a été payé.
      run('S.clubs[S.club].cash=8e6;{const b=S.clubBudget?.clubs?.[S.club];if(b)b.depart=8e6;}');
      out.prix.paye = lire(`S.v90to94.offers.find(x=>x.id===${JSON.stringify(o.id)}).fee`);
      out.prix.affiche = parcours().offers.find(x => x.id === o.id).fee;
      out.prix.recalcule = lire(`CDEspoirsDynamicsV90V94.retainFee(S,S.development.academy.find(p=>p.id===${JSON.stringify(o.id)}))`);
      neuf(); run('for(const p of S.development.academy)p.dev.potential=Math.max(p.dev.potential,76);');
    }
    out.tarifs = null;
    if (out.centre) {
      out.tarifs = lire(`(()=>{const R=CDChoixFormation.REGLES.fideliser,D=CDEspoirsDynamicsV90V94,K=nativeKnowledge,moyens=Math.min(8e6,Math.max(4e5,CDNativeAcademy.scale(S)*4e6));
        const vraie=K.fourchetteClub,jeunes=CDNativeAcademy.convoites(S).slice(0,4).map(({p})=>{const avant=JSON.stringify(p),prix=D.retainFee(S,p),vue=vraie(S,p.id,K.potentiel(p)),q=(d,s=S)=>D.retainFee(s,{...p,dev:{...p.dev,potential:d}});
          const o={id:p.id,prix,moindre:q(72),meilleur:q(84),petit:q(72,{...S,clubBudget:{...S.clubBudget,clubs:{...S.clubBudget?.clubs,[S.club]:{...S.clubBudget?.clubs?.[S.club],depart:400000}}}}),ancien:D.retainFee({...S,prixFidelisation:undefined},p),attenduAncien:CDNativeAcademy.fee(S,Math.round(R.base+Math.max(0,p.dev.potential-R.seuil)*R.parPoint))};
          const voisin=[-3,-2,-1,1,2,3].map(d=>p.dev.potential+d).find(d=>{const v=vraie(S,p.id,d);return v.min===vue.min&&v.max===vue.max;});
          o.cache=voisin===undefined?prix:q(voisin);o.intact=JSON.stringify(p)===avant;return o;});return {moyens,jeunes};})()`);
      const [a, b] = out.centre.convoites.map(x => x.id);
      run(`CDEspoirsDynamicsV90V94.retain(S,${JSON.stringify(a)},CDEspoirsDynamicsV90V94.offers(S).find(x=>x.id===${JSON.stringify(a)}).clubs[0].club,()=>true);CDEspoirsPathwaysV78V81.contract(S,${JSON.stringify(b)},1,()=>true);`);
      const un = centre();
      run(`CDEspoirsPathwaysV78V81.contract(S,${JSON.stringify(b)},2,()=>true);`);
      out.gardes = { a, b, un, deux: centre(), peuvent: lire('CDNativeAcademy.convoites(S).map(x=>x.p.id)') };
    }
    // Progression de la semaine : groupe entraîné une fois, mêmes joueurs, mêmes tirages.
    const gagne = (e, seances) => { neuf(); return lire(`(()=>{const L=S.clubs[S.club].players,T=()=>L.reduce((n,p)=>n+p.rating+(p.dev?.xp||0)+(p.dev?.specialization?.xp||0),0);for(const p of L){p.injury=0;ensurePhysicalLoad(p).fatigue=0;p.condition=90;}S.trained=false;S.training='normal';const a=T();
      nativeProgrammeDesactive=false;nativeProgrammeEffets={season:S.season,round:S.round,effects:${JSON.stringify({ fatigue: 0, condition: 0, cohesion: 0, blessure: 0, moral: 0, ...e })},seances:${JSON.stringify(seances)}};trainWeek();return T()-a;})()`); };
    const une = [{ kind: 'team', label: 'Mêlée' }];
    out.semaine = { vide: gagne({ avants: 0, arrieres: 0 }, []), staff: gagne({ avants: -2, arrieres: -2 }, une), legere: gagne({ avants: -8, arrieres: -8 }, une), travail: gagne({ avants: 8, arrieres: 8 }, une) };
    // 3. Points gagnés par famille, même jeune, mêmes quatre niveaux.
    const essai = (focus, programme) => { neuf(); return lire(`(()=>{const p=S.development.academy.filter(p=>!p.injury&&p.age<=18&&p.dev.potential-p.rating>=12).sort((a,b)=>a.id<b.id?-1:1)[0];
      nativeAttributeStore.complete(S);const q=()=>nativeAttributeStore.project(p).attributesV2,a={...q()},n=p.rating;
      ${programme ? `CDEspoirsDynamicsV90V94.specialize(S,p.id,'${programme}',()=>true);` : `S.v72Youth.mentors.unshift({id:p.id,focus:'${focus}',season:S.season,week:S.round,done:false});const x=p.dev.xp;CDYouthV72.training({...S,trained:true},growPlayer,()=>true);`}
      for(let k=0;k<4;k++)growPlayer(p,1,false);const niveau=p.rating-n;nativeInSeasonDevelopment.liberer(p);const b=q(),d={};let total=0;for(const k in b){d[k]=b[k]-a[k];total+=d[k];}
      S.phase='ended';const r=p.rating;CDEspoirsDynamicsV90V94.seasonEnd(S);return {d,total,niveau,offert:p.rating-r};})()`); };
    out.mentor = Object.fromEntries(['technique', 'mental', 'physique'].map(f => [f, essai(f)]));
    out.programme = Object.fromEntries(['puissance', 'vitesse', 'endurance', 'technique'].map(f => [f, essai(null, f)]));
    // 4. Stage.
    neuf();
    const id = lire('S.development.academy.filter(p=>p.age<=20&&!p.injury&&p.dev.potential-p.rating>=4).map(p=>p.id)')[0], fiche = () => lire(`(p=>({n:p.rating,xp:p.dev.xp,c:p.condition,f:p.youthLoad?.[4]??0}))(S.development.academy.find(p=>p.id===${JSON.stringify(id)}))`);
    const a = fiche(); jeu.call('academy_u20', { ...ctx(), playerId: id }); const b = fiche();
    out.stage = { niveau: b.n - a.n, condition: b.c - a.c, fatigue: b.f - a.f, progres: b.n + b.xp - a.n - a.xp };
    run('validateCareer(S)');
    // 5. Départs à la clôture.
    const cloture = garde => { neuf(); return lire(`(()=>{const D=CDEspoirsDynamicsV90V94;S.clubs[S.club].cash=1e8;S.development.academy.forEach((p,i)=>{p.dev.potential=i<11?Math.max(p.dev.potential,76):Math.max(p.rating,Math.min(p.dev.potential,71));});
      for(const x of D.offers(S)){if('${garde}'==='fideliser'&&!D.retain(S,x.id,x.clubs[0].club,()=>true))throw Error('fidéliser');if('${garde}'==='contrat')CDEspoirsPathwaysV78V81.contract(S,x.id,3,()=>true);}
      const avant=S.development.academy.map(p=>p.id),cash=S.clubs[S.club].cash;S.phase='ended';CDNativeAcademy.cloreSaison(S);const ici=new Set(S.development.academy.map(p=>p.id)),partis=avant.filter(id=>!ici.has(id));
      return {partis:partis.length,ailleurs:partis.filter(id=>S.aiRoster.academies.filter(a=>a.players.some(p=>p.id===id)).length===1).length,recu:S.clubs[S.club].cash-cash};})()`); };
    out.departs = { rien: cloture('rien'), fideliser: cloture('fideliser'), contrat: cloture('contrat') };
    // Éducateurs : premier niveau.
    neuf();
    out.educateur = lire(`(()=>{const T=()=>S.development.academy.reduce((n,p)=>n+p.rating+(p.dev.xp||0),0),a=T();S.v78to81.coaches=1;CDEspoirsPathwaysV78V81.year(S,S.season-1);return T()-a;})()`);
  } finally { jeu.fermer(); }
  return out;
};
const avant = mesures(false), apres = mesures(true);

// 2. Carrière sans la marque : règles d'avant.
assert.equal(avant.stage.niveau, 2, 'ancienne carrière : stage à deux points');
assert.equal(avant.stage.condition, 0);
assert.deepEqual(avant.departs.rien, { partis: 0, ailleurs: 0, recu: 0 });
assert.equal(avant.educateur, 0);
assert.ok(Object.values(avant.programme).every(x => x.offert === 1));
assert.deepEqual(avant.mentor.technique.d, avant.mentor.physique.d, 'ancienne carrière : le choix ne change pas les qualités');
assert.equal(avant.vraisChoix, null, 'ancienne carrière : le modèle n’annonce ni « ½ » ni séance éteinte');
assert.deepEqual(apres.vraisChoix.parts, REGLES.entrainement.repetition);
assert.equal(apres.vraisChoix.moyenneStaff, REGLES.entrainement.progression.moyenneStaff);
assert.ok(apres.vraisChoix.seances && apres.vraisChoix.comptes, 'carrière à vrais choix : parts des séances dans le modèle');
// Prix de l'engagement Espoir : avec la marque, deux ans pour un jeune convoité sans protection = prix historique + sa
// fidélisation (au pas de 10 € de la grille, sous le plafond) ; un an inchangé ; une fois fidélisé, retour au prix historique.
assert.deepEqual(avant.prix.avant, avant.prix.apres, 'ancienne carrière : prix du contrat Espoir inchangés par la fidélisation');
assert.equal(apres.prix.affiche, apres.prix.paye, 'jeune fidélisé : prix payé affiché');
assert.notEqual(apres.prix.recalcule, apres.prix.paye, 'le contrôle du prix payé voit bien un changement de moyens');
assert.deepEqual(apres.prix.apres, avant.prix.apres, 'jeune fidélisé : contrat Espoir au prix historique');
assert.equal(apres.prix.avant[0], apres.prix.apres[0], 'contrat d’un an : prix inchangé');
for (const an of [1, 2]) {
  const attendu = Math.min(100000, apres.prix.apres[an] + Math.round(apres.prix.fidelite * REGLES.fideliser.valeur.contrat[an + 1] / 10) * 10);
  assert.equal(apres.prix.avant[an], attendu, `contrat de ${an + 1} ans d’un convoité sans protection : prix historique + fidélisation`);
}
// Prix de fidélisation (24/12/2026) : il suit la valeur future du jeune, d'après la seule fourchette de potentiel affichée, à la portée du club.
{
  const { tarifs: t } = apres, R = REGLES.fideliser.valeur;
  assert.equal(avant.tarifs, null);
  assert.ok(t.jeunes.length >= 2);
  for (const j of t.jeunes) {
    assert.ok(j.prix > 0 && j.prix <= Math.min(R.max, t.moyens * R.partMoyens) + 500, 'prix payable : ' + JSON.stringify(j));
    assert.ok(j.meilleur > j.moindre, 'plus de potentiel estimé, plus cher : ' + JSON.stringify(j));
    assert.ok(j.petit < j.moindre && j.petit <= 32000, 'club de 400 000 € : prix réduit : ' + JSON.stringify(j));
    assert.equal(j.cache, j.prix, 'le prix ne dépend que de la fourchette affichée, pas du vrai potentiel');
    assert.equal(j.ancien, j.attenduAncien, 'carrière d’avant le 24/12/2026 : prix d’avant');
    assert.equal(j.intact, true, 'demander le prix ne change pas le joueur');
  }
}
assert.equal(avant.centre, null, 'ancienne carrière : le centre n’annonce ni coût de stage, ni qualités visées, ni convoité');
assert.deepEqual(apres.centre.stage, REGLES.stage, 'coût et gain du stage tels que le moteur les applique');
assert.deepEqual(apres.centre.accompagnement, REGLES.accompagnement.familles);
assert.deepEqual(apres.centre.specialisation, REGLES.specialisation.familles);
assert.ok(apres.centre.convoites.length >= 2 && apres.centre.proteges.length === 0, 'jeunes convoités annoncés');
assert.ok(apres.centre.convoites.every(x => x.clubId === undefined), 'club intéressé tu tant que le courrier ne l’a pas annoncé');
{
  const { a, b, un, deux, peuvent } = apres.gardes, ids = v => v.convoites.map(x => x.id);
  assert.ok(un.proteges.includes(a) && !ids(un).includes(a), 'fidélisé : protégé');
  assert.ok(ids(un).includes(b) && !un.proteges.includes(b), 'contrat Espoir d’un an : il finit avec la saison, pas de protection');
  assert.ok(deux.proteges.includes(b) && !ids(deux).includes(b), 'contrat Espoir de deux ans : protégé');
  assert.deepEqual(ids(deux).sort(), [...peuvent].sort(), 'convoités affichés = ceux que la bascule peut faire partir');
}
assert.deepEqual(apres.type.slice(0, 3), avant.type.slice(0, 3), 'standard, déplacement, matchs rapprochés : inchangées');
assert.ok(apres.type[3].avants <= avant.type[3].avants, 'reprise (deux récupérations, deux vitesses) : les doublons rapportent moins');

const proche = (a, b, marge) => assert.ok(Math.abs(a / b - 1) < marge, a + ' / ' + b);
proche(apres.semaine.vide, avant.semaine.vide, 0.001);
proche(apres.semaine.staff, avant.semaine.staff, 0.001);
assert.ok(apres.semaine.legere < .75 * apres.semaine.staff && avant.semaine.legere > .9 * avant.semaine.staff, 'semaine légère : nettement moins de progression');
assert.ok(apres.semaine.travail > 1.3 * apres.semaine.staff && avant.semaine.travail < 1.2 * avant.semaine.staff, 'semaine de travail : nettement plus');

// 3.
const somme = (d, liste) => liste.reduce((n, k) => n + d[k], 0);
for (const [cle, familles] of [['mentor', REGLES.accompagnement.familles], ['programme', REGLES.specialisation.familles]]) {
  const choix = Object.keys(familles);
  assert.equal(new Set(choix.map(c => apres[cle][c].total)).size, 1, cle + ' : même quantité de progression pour chaque choix');
  for (const c of choix) {
    const autres = choix.filter(x => x !== c).map(x => somme(apres[cle][x].d, familles[c]));
    assert.ok(somme(apres[cle][c].d, familles[c]) > Math.max(...autres), `${cle} ${c} : ses qualités montent plus que sous les autres choix`);
    assert.equal(apres[cle][c].niveau, apres[cle][choix[0]].niveau);
  }
}
assert.ok(Object.values(apres.programme).every(x => x.offert === 0), 'spécialisation : aucun point offert');
// 4.
assert.equal(REGLES.stage.xp < 1, true);
assert.ok(apres.stage.niveau <= 1 && apres.stage.progres > 0 && apres.stage.progres < 1, 'stage : de l’expérience, pas deux points');
assert.ok(apres.stage.condition <= -20 && apres.stage.fatigue > 50, 'stage : fraîcheur payée');
// 5.
assert.ok(apres.departs.rien.partis >= 1 && apres.departs.rien.partis <= REGLES.depart.parSaison, 'convoité laissé : départ');
assert.equal(apres.departs.rien.ailleurs, apres.departs.rien.partis, 'il est dans un seul autre centre');
assert.ok(apres.departs.rien.recu > 0, 'indemnité');
assert.equal(apres.departs.fideliser.partis, 0, 'fidélisé : il reste');
assert.equal(apres.departs.contrat.partis, 0, 'contrat Espoir : il reste');
assert.ok(apres.educateur > 0, 'premier niveau d’éducateurs utile');
// Courrier (carrière journalière) : le convoité est annoncé à temps, la réponse le fidélise, et seul un jeune annoncé part.
for (const regle of [true, false]) {
  const jeu = ouvrir({ testVm: true, rapide: true, choixFormation: regle });
  try {
    creer(jeu);
    const run = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
    jeu.call('academy_activate', { ...lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})'), confirmed: true });
    run("globalThis.CM=nativeSystems.domain('clubMail');for(const p of S.development.academy)p.dev.potential=Math.max(p.dev.potential,76);S.clubs[S.club].cash=1e7;");
    const recevoir = (semaine, jour) => run(`(()=>{const w=S.worldMode.week;S.worldMode.week=${semaine};try{CM.recevoir(S,'${jour}');}finally{S.worldMode.week=w;}})()`);
    const lettres = () => lire("(S.clubMail?.mails||[]).filter(m=>m.type==='jeune_convoite')");
    recevoir(10, '2027-03-01'); recevoir(10, '2027-03-02');
    assert.equal(lettres().length, 0, 'pas avant le printemps');
    recevoir(29, '2027-03-09'); recevoir(29, '2027-03-10');
    if (!regle) { assert.equal(lettres().length, 0, 'ancienne carrière : aucune lettre'); assert.deepEqual(lire('CDNativeAcademy.convoites(S)'), []); continue; }
    assert.equal(lettres().length, 1, 'une lettre à la fois');
    const [a] = lettres();
    const nomme = jeu.brut('snapshot').model.clubLife.academyPathways.vraisChoix.convoites.find(x => x.id === a.player);
    assert.ok(Number.isInteger(nomme?.clubId), 'après la lettre : le club intéressé est nommé à l’écran');
    assert.ok(jeu.brut('snapshot').model.clubLife.academyPathways.vraisChoix.convoites.filter(x => x.clubId !== undefined).length === 1, 'les autres convoités restent sans nom de club');
    const vue = lire(`CM.project().mails.find(m=>m.id==='${a.id}')`), prix = lire(`CDNativeAcademy.fidelisation(S,'${a.player}').prix`), caisse = lire('S.clubs[S.club].cash');
    assert.ok(!/[{}]|undefined/.test(vue.sujet + vue.corps), vue.corps);
    assert.ok(vue.reponses[0].disponible && /Coût/.test(vue.reponses[0].effets), 'le prix est affiché');
    run(`CM.execute('club_mail_reply',{id:'${a.id}',choice:'fideliser'})`);
    assert.equal(lire('S.clubs[S.club].cash'), caisse - prix, 'prix payé');
    assert.ok(!lire('CDNativeAcademy.convoites(S).map(x=>x.p.id)').includes(a.player), 'il ne peut plus partir');
    recevoir(30, '2027-03-17');
    const b = lettres()[1];
    assert.ok(b && a.player !== b.player, 'un autre jeune, une semaine plus tard');
    run(`CM.execute('club_mail_reply',{id:'${b.id}',choice:'laisser'})`);
    // Tous décidés à partir : seul l'annoncé non fidélisé s'en va.
    run("for(const q of S.v90to94.profiles)q.morale=0;S.phase='ended';");
    const avant = lire('S.development.academy.map(p=>p.id)');
    run('CDNativeAcademy.cloreSaison(S)');
    const reste = new Set(lire('S.development.academy.map(p=>p.id)')), partis = avant.filter(id => !reste.has(id));
    assert.ok(partis.every(id => id === b.player), 'aucun départ sans lettre : ' + partis);
    assert.ok(reste.has(a.player));
    assert.equal(run("CM.deposerJeuneParti(S,'x:1',{joueur:'Test',poste:'Pilier',age:18,rival:'Club',indemnite:'2 900'},3)"), true);
    assert.match(lire("CM.project().mails.find(m=>m.type==='jeune_parti')").corps, /2 900 €/);
    run('CM.validate(S)');
  } finally { jeu.fermer(); }
}

// Lettre d'un jeune convoité reçue à la date du jour (elle n'arrive d'ordinaire qu'au printemps).
function annoncerConvoite(run, jour) {
  const plus = n => new Date(Date.parse(jour) + n * 864e5).toISOString().slice(0, 10);
  run("globalThis.CM=nativeSystems.domain('clubMail');for(const p of S.development.academy)p.dev.potential=Math.max(p.dev.potential,76);S.clubs[S.club].cash=1e7;");
  run(`(()=>{const w=S.worldMode.week;S.worldMode.week=29;try{CM.recevoir(S,'${plus(1)}');CM.recevoir(S,'${plus(2)}');}finally{S.worldMode.week=w;}S.clubMail.last='${jour}';for(const m of S.clubMail.mails)if(m.date>'${jour}')m.date='${jour}';})()`);
}

// Match confirmé, journée pas encore close : la lettre du convoité attend une réponse ce jour-là, « Le fidéliser » est donc
// possible tout de suite et « Continuer » passe ensuite au lendemain. Pendant le match, elle reste fermée.
{
  const jeu = ouvrir({ testVm: true, choixFormation: true });
  try {
    let model = creer(jeu);
    const run = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
    jeu.call('academy_activate', { ...lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})'), confirmed: true });
    model = jouerLeMatch(jeu, jusquAuMatch(jeu, model));
    assert.equal(run('!!S.live&&S.worldMode.resultConfirmed===true'), true, 'match confirmé, journée ouverte');
    annoncerConvoite(run, model.meta.calendarToday);
    const lettre = () => lire("CM.project().mails.find(m=>m.type==='jeune_convoite')"), a = lettre();
    assert.equal(a.reponses[0].disponible, true, 'résultat confirmé : la réponse est ouverte');
    assert.match(a.reponses[0].effets, /Coût/, 'le prix est affiché');
    run('delete S.worldMode.resultConfirmed;');
    assert.equal(lettre().reponses[0].disponible, false, 'résultat pas encore confirmé : réponse fermée');
    assert.equal(lire(`CDEspoirsDynamicsV90V94.retain(S,'${a.joueur}',CDEspoirsDynamicsV90V94.offers(S).find(x=>x.id==='${a.joueur}').clubs[0].club,()=>true)`), false);
    run('S.worldMode.resultConfirmed=true;');
    const caisse = lire('S.clubs[S.club].cash'), prix = lire(`CDNativeAcademy.fidelisation(S,'${a.joueur}').prix`);
    model = jeu.call('club_mail_reply', { id: a.id, choice: 'fideliser' });
    assert.equal(lire('S.clubs[S.club].cash'), caisse - prix, 'prix payé une fois');
    assert.ok(!lire('CDNativeAcademy.convoites(S).map(x=>x.p.id)').includes(a.joueur), 'il ne peut plus partir');
    const jour = model.meta.calendarToday;
    model = jeu.call('advance_day', { fromDate: jour });
    assert.ok(model.meta.calendarToday > jour, '« Continuer » passe au lendemain');
    run('validateCareer(S)');
  } finally { jeu.fermer(); }
}

// Vraie bascule de saison : la lettre du départ porte le jour où la nouvelle saison s'ouvre, jamais une date en avance.
{
  const jeu = ouvrir({ testVm: true, choixFormation: true, mandatoryPress: false, internationalCareer: false });
  try {
    let model = creer(jeu);
    const run = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
    jeu.call('academy_activate', { ...lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})'), confirmed: true });
    annoncerConvoite(run, model.meta.calendarToday);
    const id = lire("S.clubMail.mails.find(m=>m.type==='jeune_convoite').player");
    run("if(!S.reprise){CDPreseason.open(S);CDReprise.create(S,'club');}for(const q of S.v90to94.profiles)q.morale=0;");
    terminerCalendrier(jeu.bridge.vm);
    model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.meta.canAdvanceSeason, true, 'saison terminée');
    model = jeu.call('next_season', { confirmed: true });
    const partis = lire("S.clubMail.mails.filter(m=>m.type==='jeune_parti').map(m=>m.date)");
    assert.equal(partis.length, 1, 'une lettre pour le jeune annoncé');
    assert.ok(!lire('S.development.academy.map(p=>p.id)').includes(id));
    assert.equal(partis[0], model.meta.calendarToday, 'lettre datée du jour affiché');
    run('validateCareer(S)');
  } finally { jeu.fermer(); }
}

// 6. Coupure juste après la création : la partie rouverte garde ses règles, sans l'option ; l'ancienne reste ancienne.
for (const [regle, prix] of [[true, true], [true, false], [false, false]]) {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-choix-')), origine = path.join(base, 'a'), copie = path.join(base, 'b');
  fs.mkdirSync(origine);
  const options = { testVm: true, journal: true, deferredCommits: true, savePolicy: 'mois' };
  const jeu = ouvrir({ ...options, dataDir: origine, choixFormation: regle, prixFidelisation: prix });
  try {
    creer(jeu);
    fs.cpSync(origine, copie, { recursive: true });
    fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    const repris = ouvrir({ ...options, dataDir: copie, choixFormation: !regle, prixFidelisation: !prix });
    try { assert.equal(repris.bridge.vm.run('S.prixFidelisation??null'), prix ? 1 : null, 'prix de fidélisation gardé à la reprise'); assert.equal(repris.bridge.vm.run('S.choixFormation??null'), regle ? 1 : null, 'règles gardées à la reprise'); } finally { repris.fermer(); }
  } finally { jeu.fermer(); fs.rmSync(base, { recursive: true, force: true }); }
}
console.log('Vrais choix : semaine, accompagnement, spécialisation, stage, convoités, éducateurs ; anciennes carrières inchangées.');
