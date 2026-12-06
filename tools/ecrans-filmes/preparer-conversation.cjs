'use strict';
// Écran de conversation (lot 2) : prépare une carrière Monde où un joueur a demandé à voir le manager (sujet « temps de jeu » :
// 11 minutes de moyenne sur 10 matchs alors que son rôle en exige 20), arrêtée le jour d'un match. Export identique à
// « Exporter la carrière » ; aucune vraie carrière lue ni écrite.
//   node tools/ecrans-filmes/preparer-conversation.cjs <export.json> [--club <n>] [--graine <n>]
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer, jouer, jusquAuMatch } = require('../../tests/helpers/carriere-monde.cjs');

function lireOptions(argv) {
  const options = { sortie: '', club: 102, graine: 4242 };
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--club' || argv[i] === '--graine') options[argv[i].slice(2)] = Number(argv[++i]);
    else if (!options.sortie) options.sortie = argv[i];
    else throw new Error('Argument inconnu : ' + argv[i]);
  }
  if (!options.sortie || !path.isAbsolute(options.sortie)) throw new Error('Chemin absolu de l’export attendu.');
  return options;
}

function preparer(options) {
  const jeu = ouvrir({ seed: options.graine, testVm: true });
  try {
    let model = creer(jeu, options.club);
    model = jouer(jeu, model, 1);
    model = jusquAuMatch(jeu, model);
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    // Un joueur non titulaire, en bonne santé, qui a un joueur plus fort au poste : 11 minutes de moyenne sur ses 10 derniers matchs.
    const vm = jeu.bridge.vm;
    const id = vm.run(`(()=>{const l=S.clubs[S.club].players,xi=new Set(S.lineup.filter(Boolean));
      const ok=p=>!(p.injury>0)&&!xi.has(p.id)&&p.satisfaction&&l.some(q=>q.pos===p.pos&&q.rating>p.rating&&!(q.injury>0));
      const p=l.filter(ok).sort((a,b)=>b.rating-a.rating)[0];if(!p)return '';
      p.tempsJeu={club:S.club,m:Array.from({length:10},(_,i)=>[S.season,Math.max(0,S.round-10+i),0,11,0])};
      p.satisfaction.score=Math.min(p.satisfaction.score,50);
      if(typeof roleContratPoser==='function')roleContratPoser(p,'rotation',false);
      return p.id;})()`);
    if (!id) throw new Error('Aucun joueur candidat.');
    vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');
    model = jeu.call('snapshot');
    const sujets = model.clubLife?.conversations?.sujets || [];
    fs.mkdirSync(path.dirname(options.sortie), { recursive: true });
    fs.writeFileSync(options.sortie, jeu.call('export').meta.exportText);
    return { joueur: id, sujets: sujets.length, sujet: sujets.find(s => s.playerId === id)?.sujet || '' };
  } finally {
    jeu.fermer();
  }
}

if (require.main === module) {
  const options = lireOptions(process.argv.slice(2));
  console.log('CONVERSATION_CARRIERE ' + JSON.stringify({ ...preparer(options), export: options.sortie }));
}
module.exports = { lireOptions, preparer };
