'use strict';
// Équilibre du passé du manager (native/engine/passe-manager.cjs) : la même carrière Monde (graine, club) jouée avec chaque passé,
// et une fois sans la règle. Une ligne JSON par saison : rang, points, confiance du conseil, supporters, moral, caisse.
// Usage : node scripts/mesure-passe-manager.cjs --graine 7 --passe pro|…|sans [--saisons 1] [--club 29] [--rugby large] [--caractere franc] [--diplome elite --diplomes 1 : diplôme compté, diplomes-manager.cjs]
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const { jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const opt = (n, d) => { const i = process.argv.indexOf('--' + n); return i >= 0 ? process.argv[i + 1] : d; };
const graine = Number(opt('graine', 7)), passe = opt('passe', 'pro'), saisons = Number(opt('saisons', 1)), club = Number(opt('club', 29));
const regle = passe !== 'sans', p = regle ? passe : 'pro', joueur = ['international', 'pro', 'amateur'].includes(p);
const manager = { genre: 'h', prenom: 'Bastien', nom: 'Orvalle', naissance: '1981-03-14', nation: 'FRA', visage: { type: 'banque', id: 'manager-h15' },
  passe: p, poste: joueur ? 5 : null, diplome: opt('diplome', 'confirme'), rugby: opt('rugby', 'equilibre'), caractere: opt('caractere', 'calme'), clubCoeur: null };
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine, passeManager: regle, diplomesManager: opt('diplomes', '') === '1' });
try {
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, manager }));
  for (let n = 1; n <= saisons; n++) {
    if (n > 1) model = saisonSuivante(jeu);
    const depart = JSON.parse(jeu.bridge.vm.run("JSON.stringify([S.trust,S.pressRelations?.fanTrust??50])"));
    model = jouerSaison(jeu, model);
    console.log('PASSE ' + jeu.bridge.vm.run(`JSON.stringify((()=>{const lid=CDWorldCareer.leagueId(S),t=CDWorldCareer.rows(S,lid),i=t.findIndex(r=>r.clubId===S.club);
      return {graine:${graine},passe:'${passe}',caractere:'${manager.caractere}',diplome:'${manager.diplome}',diplomes:!!S.diplomesManager,rugby:'${manager.rugby}',saison:S.season,rang:i+1,sur:t.length,points:t[i]?.points??null,confiance:Math.round(S.trust),depart:${depart[0]},supporters:Math.round(S.pressRelations?.fanTrust??50),moral:Math.round(S.morale),caisse:Math.round(S.clubs[S.club].cash??S.cash??0),conferences:(S.pressInvitations?.entries||[]).filter(e=>e.context.season===S.season).length,tons:Object.values(S.pilotage?.confiance||{}).length?Math.round(Object.values(S.pilotage.confiance).reduce((a,b)=>a+b,0)/Object.values(S.pilotage.confiance).length):null,regle:!!S.passeManager,contact:S.passeManager?.contact?.sorte??null}})())`));
  }
} finally { jeu.fermer(); }
