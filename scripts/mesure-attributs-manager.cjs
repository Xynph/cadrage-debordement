'use strict';
// Poids des attributs du manager (native/engine/attributs-manager.cjs) : la même carrière Monde (graine, club) avec les dix-sept
// valeurs forcées et figées (faible 5, moyen 10, fort 16), et deux repères au manager moyen où seul l'effectif change
// (chaque joueur du club à −3 ou +3 au départ). Une ligne JSON par saison : rang, points, progression, masse salariale.
// Usage : node scripts/mesure-attributs-manager.cjs --graine 7 --profil sans|faible|moyen|fort|effectif-|effectif+ [--saisons 3] [--club 29]
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const { jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i >= 0 ? process.argv[i + 1] : d; };
const graine = Number(opt('graine', 7)), profil = opt('profil', 'moyen'), saisons = Number(opt('saisons', 3)), club = Number(opt('club', 29));
const NIVEAU = { faible: 5, moyen: 10, fort: 16 }, valeur = NIVEAU[profil] ?? 10, effectif = profil === 'effectif+' ? 3 : profil === 'effectif-' ? -3 : 0;
const manager = { genre: 'h', prenom: 'Bastien', nom: 'Orvalle', naissance: '1981-03-14', nation: 'FRA', visage: { type: 'banque', id: 'manager-h15' },
  passe: 'pro', poste: 5, diplome: 'confirme', rugby: 'equilibre', caractere: 'calme', clubCoeur: null };
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine, attributsManager: profil !== 'sans' });
const run = t => jeu.bridge.vm.run(t);
try {
  let model = jeu.call('new_career', { mode: 'world-champ', club, manager });
  // Valeurs figées : aucune hausse de carrière ne vient brouiller la comparaison.
  run(`if(S.attributsManager){const a=S.attributsManager;for(const k of Object.keys(a.valeurs))a.valeurs[k]=a.depart[k]=${valeur};nativeAttributsReglages.progression.saison=0;}`);
  if (effectif) run(`for(const p of S.clubs[S.club].players){const b=x=>Math.max(20,Math.min(97,x+(${effectif})));p.rating=b(p.rating);p.skillBase=b(p.skillBase);for(const o of [p.skills,p.attributesV2])if(o)for(const k of Object.keys(o))o[k]=b(o[k]);}`);
  model = jeu.regler(model);
  for (let n = 1; n <= saisons; n++) {
    if (n > 1) model = saisonSuivante(jeu);
    run('globalThis.mesureDepart=Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,p.rating]))');
    model = jouerSaison(jeu, model);
    console.log('ATTR ' + run(`JSON.stringify((()=>{const lid=CDWorldCareer.leagueId(S),t=CDWorldCareer.rows(S,lid),i=t.findIndex(r=>r.clubId===S.club),d=globalThis.mesureDepart,J=S.clubs[S.club].players,moy=l=>l.length?Math.round(l.reduce((a,b)=>a+b,0)/l.length*100)/100:null,k=J.filter(p=>d[p.id]!==undefined);
      return {graine:${graine},profil:'${profil}',saison:S.season,rang:i+1,sur:t.length,points:t[i]?.points??null,progression:moy(k.map(p=>p.rating-d[p.id])),jeunes:moy(k.filter(p=>p.age<=23).map(p=>p.rating-d[p.id])),note:moy(J.map(p=>p.rating)),masse:Math.round(J.reduce((a,p)=>a+(p.salary||0),0)),joueurs:J.length,moral:Math.round(S.morale),confiance:Math.round(S.trust),valeurs:S.attributsManager?[...new Set(Object.values(S.attributsManager.valeurs))]:null}})())`));
  }
} finally { jeu.fermer(); }
