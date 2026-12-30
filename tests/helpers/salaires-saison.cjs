'use strict';
// Deux achats menés jusqu'à l'agent (commandes publiques) chez un club dont le budget des salaires de la saison en cours est
// plein : le premier tient dans la masse prévue de la saison suivante, le second non. tests/budget-salaires-saison.cjs et
// tests/godot-salaires-saison.cjs.
const assert = require('node:assert/strict');

function deuxAchats(jeu) {
  const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
  run('club().cash=Math.max(club().cash,30e6);(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,20e6);})()');
  // Large le temps de négocier avec les clubs ; le vrai budget est posé ensuite.
  run('budgetSalairesEtat(true).budget=1e6'); jeu.call('save');
  const cibles = lire("nativeSystems.domain('interclubMarket').project().candidates").filter(c => c.available && c.contractEnd > lire('S.season') && c.fee < 2e6).sort((a, b) => a.salary - b.salary || (a.id < b.id ? -1 : 1));
  const mener = liste => {
    for (const c of liste) {
      const r = jeu.brut('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: Math.ceil(c.fee * 1.2 / 10000) * 10000 }), a = r.ok && r.model.meta.affaire;
      if (!a || a.etape !== 3 || a.rival) continue;
      const n = jeu.brut('nego_ouvrir', { kind: 'recruit', playerId: c.id, id: a.id });
      if (n.ok) { const d = n.model.clubLife.negoDonnant.dossiers['recruit:' + c.id]; return { id: c.id, affaire: a.id, cle: d.cle, salaire: d.accord.salaire }; }
    }
    return null;
  };
  const premier = mener(cibles.slice(0, 40)), second = mener(cibles.slice(-60).reverse());
  assert.ok(premier && second && second.salaire > premier.salaire, 'deux accords à signer ' + JSON.stringify({ premier, second }));
  // Budget : la masse payée cette saison, et de quoi signer le premier la saison suivante, pas le second.
  const budget = Math.ceil(Math.max(lire('budgetMasse(club())'), lire('budgetSalairesProjetee()') + premier.salaire));
  const libre = budget - lire('budgetSalairesProjetee()');
  run(`budgetSalairesEtat(true).budget=${budget}`);
  // Trop de fins de contrat : le second passerait aussi. On en garde juste assez pour qu'il dépasse.
  if (libre >= second.salaire) run(`(()=>{let n=${libre - second.salaire + 1000};for(const p of club().players){if(n<=0)break;if(p.contractEnd!==S.season||p.espoirLoan||dsContratsAgeEntree(p)>=(p.dev?.retireAge??40)||${libre}-${premier.salaire}-(${libre - second.salaire + 1000}-n)<p.salary)continue;p.contractEnd=S.season+1;n-=p.salary;}})()`);
  jeu.call('save');
  return { premier, second };
}
module.exports = { deuxAchats };
