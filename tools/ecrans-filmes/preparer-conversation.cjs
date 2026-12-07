'use strict';
// Écran de conversation (lot 2) : prépare une carrière Monde où un joueur a demandé à voir le manager (sujet « temps de jeu » :
// 11 minutes de moyenne sur 10 matchs alors que son rôle en exige 20), arrêtée le jour d'un match. Export identique à
// « Exporter la carrière » ; aucune vraie carrière lue ni écrite.
// Lot 5 (--courrier temps_jeu|cadre) : un courrier de la Réception où il demande à te voir (temps_de_jeu pour ce joueur, ou
// cadre_rdv d'un cadre après une série de défaites) est déposé dans la boîte, comme le moteur l'aurait reçu.
//   node tools/ecrans-filmes/preparer-conversation.cjs <export.json> [--club <n>] [--graine <n>] [--courrier temps_jeu|cadre]
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer, jouer, jusquAuMatch } = require('../../tests/helpers/carriere-monde.cjs');

function lireOptions(argv) {
  const options = { sortie: '', club: 102, graine: 4242, courrier: '' };
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--club' || argv[i] === '--graine') options[argv[i].slice(2)] = Number(argv[++i]);
    else if (argv[i] === '--courrier') { options.courrier = String(argv[++i]); if (!['temps_jeu', 'cadre'].includes(options.courrier)) throw new Error('--courrier temps_jeu|cadre attendu.'); }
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
    let courrier = '';
    if (options.courrier) {
      courrier = vm.run(`(()=>{if(!S.clubMail)nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));
        const st=S.clubMail,l=S.clubs[S.club].players,cadre=${JSON.stringify(options.courrier === 'cadre')};
        const p=cadre?l.filter(x=>!(x.injury>0)&&(x.age||0)>=28&&x.satisfaction&&x.id!==${JSON.stringify(id)}).sort((a,b)=>(b.attributesV2?.leadership??0)-(a.attributesV2?.leadership??0)||String(a.id).localeCompare(String(b.id)))[0]:l.find(x=>x.id===${JSON.stringify(id)});
        if(!p)return '';const mid='mail-'+(++st.seq);
        st.mails.push({id:mid,type:cadre?'cadre_rdv':'temps_de_jeu',date:st.last||CDWorldCareer.calendarToday(S),f:cadre?1:0,
          vars:{joueur:p.name,poste:p.pos,age:p.age||0,note:p.rating||0,minutes:(p.tempsJeu?.m||[]).reduce((n,x)=>n+(Number(x[3])||0),0)||Number(p.dev?.minutes)||0,minutes_s:'s',defaites:3,classement:'en milieu de tableau'},player:p.id,status:'nouveau',choice:null});
        return mid;})()`);
      if (!courrier) throw new Error('Aucun courrier déposé.');
    }
    vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');
    model = jeu.call('snapshot');
    const sujets = model.clubLife?.conversations?.sujets || [], courriers = model.clubLife?.conversations?.courriers || [];
    if (courrier && !courriers.some(c => c.mailId === courrier)) throw new Error('Courrier déposé mais pas proposé : ' + JSON.stringify(courriers));
    fs.mkdirSync(path.dirname(options.sortie), { recursive: true });
    fs.writeFileSync(options.sortie, jeu.call('export').meta.exportText);
    return { joueur: id, sujets: sujets.length, sujet: sujets.find(s => s.playerId === id)?.sujet || '', ...(courrier ? { courrier } : {}) };
  } finally {
    jeu.fermer();
  }
}

if (require.main === module) {
  const options = lireOptions(process.argv.slice(2));
  console.log('CONVERSATION_CARRIERE ' + JSON.stringify({ ...preparer(options), export: options.sortie }));
}
module.exports = { lireOptions, preparer };
