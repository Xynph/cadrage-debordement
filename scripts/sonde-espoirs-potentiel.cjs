'use strict';
// Que deviennent les jeunes des centres ? Relevé de tous les joueurs de 27 ans et moins au début de chaque saison, sur plusieurs
// saisons (carrière à vrais choix) : âge, niveau, potentiel, club, valeur de transfert. Base du prix de fidélisation
// (choix-formation.json, `fideliser`). Lecture : scripts/bilan-espoirs-potentiel.cjs.
//   node --max-old-space-size=5500 scripts/sonde-espoirs-potentiel.cjs <graine> <sortie.json> [saisons=3] [club=29]
// Avant chaque saison, les jeunes du centre de 21 ans au potentiel de 72 et plus passent professionnels tant qu'il reste des
// places (sinon ils quittent le club : 21 ans est le dernier âge du centre). SONDE_MINUTES : pas de nouvelle saison au-delà.
// SONDE_FIDELISER=1 : en semaine 28, le manager fidélise tous les convoités que le courrier annoncerait (quatre au plus).
// Points de reprise : tests/helpers/carriere-reprise.cjs (une saison déjà jouée est relue du relevé précédent).
const fs = require('node:fs');
const { ouvrirSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const COURRIER = require('../native/engine/club-mail.json').types?.jeune_convoite?.seuils || { semaine: 28, marge: 10, candidats: 4 };
const [g, sortie, n = '3', c = '29'] = process.argv.slice(2);
if (!g || !sortie) throw Error('usage : <graine> <sortie.json> [saisons] [club]');
const graine = Number(g), saisons = Number(n), club = Number(c);
const RELEVE = `(()=>{const l=[],mets=(p,c,k)=>{if(p.age<=27&&p.dev)l.push([p.id,p.age,p.rating,Math.round((p.dev.xp||0)*100)/100,Math.round(p.dev.potential*10)/10,c,k,transferValue(p)]);};
 for(const c of S.clubs)for(const p of c.players)mets(p,c.id,'pro');
 for(const a of S.aiRoster?.academies||[])for(const p of a.players)mets(p,a.clubId,'centre');
 for(const p of S.development.academy)mets(p,S.club,'centre');
 for(const p of S.economy?.freeAgents||[])mets(p,null,'libre');
 return JSON.stringify({saison:S.season,club:S.club,joueurs:l,
  clubs:S.clubs.map(c=>[c.id,c.cash,CDNativeAcademy.scale(S,c.id),Math.round(c.base||0)]),
  suivis:CDEspoirsDynamicsV90V94.offers(S).map(x=>{const p=S.development.academy.find(q=>q.id===x.id);return {id:x.id,age:p.age,niveau:p.rating,potentiel:p.dev.potential,valeur:transferValue(p),fideliser:CDEspoirsDynamicsV90V94.retainFee(S,p),indemnite:CDEspoirsScoutingV76.price(S,{id:'club:'+S.club},p).minimum};}),
  menaces:CDNativeAcademy.convoites(S).map(x=>({id:x.p.id,tir:x.tir,chance:x.chance}))});})()`;
const t0 = Date.now(), out = fs.existsSync(sortie) ? JSON.parse(fs.readFileSync(sortie, 'utf8')) : { graine, club, debuts: {}, fins: {} };
// Reprise : première saison dont le relevé manque.
let depuis = 1; while (depuis <= saisons && out.debuts[depuis + 1]) depuis++;
if (depuis <= saisons) {
  let { jeu, model, repriseDe, garder } = ouvrirSaison({ graine, saison: depuis, carriere: { club }, options: { choixFormation: true } });
  if (depuis > 1 && repriseDe !== depuis) throw Error('point de reprise de la saison ' + depuis + ' absent (moteur changé ?) : effacer ' + sortie + ' et recommencer');
  // Centre de formation ouvert par le manager, comme dans une vraie partie.
  if (depuis === 1) model = jeu.regler(jeu.call('academy_activate', { ...JSON.parse(jeu.bridge.vm.run('JSON.stringify({season:S.season,week:S.franceMode?.week??S.round,club:S.club})')), confirmed: true }));
  const promouvoir = () => {
    for (const id of JSON.parse(jeu.bridge.vm.run("JSON.stringify(S.development.academy.filter(p=>p.age>=21&&p.dev.potential>=72&&!p.injury).sort((a,b)=>b.dev.potential-a.dev.potential||(a.id<b.id?-1:1)).slice(0,professionalPlaces()).map(p=>p.id))")))
      model = jeu.regler(jeu.call('promote_academy', { playerId: id, confirmed: true }));
  };
  const limite = Number(process.env.SONDE_MINUTES || 0) * 60000; let duree = 0;
  // Lettres du printemps : prix demandé, prix d'avant, caisse du moment ; payé si SONDE_FIDELISER.
  const lettres = () => JSON.parse(jeu.bridge.vm.run(`(()=>{const l=CDNativeAcademy.convoites(S).filter(x=>x.tir<x.chance+${COURRIER.marge}).slice(0,${COURRIER.candidats}).map(x=>{
    const f=CDNativeAcademy.fidelisation(S,x.p.id),r=CDChoixFormation.REGLES.fideliser,caisse=S.clubs[S.club].cash,pot=x.p.dev.potential;
    const o={id:x.p.id,age:x.p.age,niveau:x.p.rating,potentiel:pot,valeur:transferValue(x.p),part:x.tir<x.chance,caisse,prix:f.prix,avant:CDNativeAcademy.fee(S,Math.round(r.base+Math.max(0,pot-r.seuil)*r.parPoint)),contrats:[1,2,3].map(y=>CDEspoirsPathwaysV78V81.stipend(S,x.p,y)*10),refus:f.refus};
    if(${process.env.SONDE_FIDELISER === '1'}&&!f.refus)o.paye=f.agir()===true;return o;});return JSON.stringify(l);})()`));
  // Comme jouerSaison (carriere-reprise.cjs), avec l'arrêt du printemps.
  const jouer = s => {
    let vues = false;
    for (let g = 0; g < 200 && jeu.bridge.vm.run('S.phase') !== 'ended'; g++) {
      model = jeu.regler(model);
      if (jeu.bridge.vm.run('S.phase') === 'ended') break;
      if (!vues && jeu.bridge.vm.run(`!S.live&&(S.worldMode?.week??0)>=${COURRIER.semaine}`)) { vues = true; (out.lettres ??= {})[s] = lettres(); }
      model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
    }
  };
  const relever = () => JSON.parse(jeu.bridge.vm.run(RELEVE)), ecrire = () => fs.writeFileSync(sortie, JSON.stringify(out));
  out.debuts[depuis] ??= relever(); ecrire();
  for (let s = depuis; s <= saisons; s++) {
    const debut = Date.now();
    if (limite && debut - t0 + duree > limite) { console.log('arrêt avant la saison', s); break; }
    promouvoir(); jouer(s);
    if (jeu.bridge.vm.run('S.phase') !== 'ended') throw Error('saison ' + s + ' non terminée');
    out.fins[s] = relever();
    model = saisonSuivante(jeu);
    garder(s + 1); out.debuts[s + 1] = relever(); ecrire();
    duree = Date.now() - debut;
    const etat = jeu.bridge.vm.run("JSON.stringify([S.season,S.clubs[S.club].cash,S.development.academy.length])");
    console.log('saison', s, etat, Math.round((Date.now() - t0) / 1000) + ' s');
  }
  jeu.fermer();
}
