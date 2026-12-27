'use strict';
// Suites Godot qui ont besoin d'un arrêt-décision à un moment précis : un carton jaune est posé dans le match du manager, à la
// minute dite, pour l'un des trois de devant (choix de première ligne), par la fonction du moteur. Aucune graine à chercher, et le
// match garde les réglages d'aujourd'hui. À la 40e, la période se joue ensuite jusqu'à son arrêt dans la même minute, comme quand la
// sirène a retenti : le choix tombe au tick de la mi-temps, avec des faits encore à jouer après lui.
//   Object.assign(env, require('./helpers/carton-pose.cjs').environnement(process.env, 40))
const vm = require('node:vm');

const poser = minute => `{const minute=chronoMinute;chronoMinute=function(l){
  const pose=typeof S!=='undefined'&&S&&l===S.live&&l.userSide>=0&&l.flow.period===1&&l.minute===${minute};
  if(pose)[0,2,1].some(i=>{const id=l.sheets[l.userSide].on[i];return id&&giveMatchCard(l,l.userSide,id,'yellow')});
  minute.apply(this,arguments);
  for(let n=0;pose&&l.minute>=40&&n<80&&!l.flow.atBreak&&!l.finished;n++)advanceFlowPlay(l);
}}0`;
module.exports = {
  poser,
  environnement: (env, minute) => ({ CD_CARTON_POSE: String(minute), NODE_OPTIONS: ((env.NODE_OPTIONS || '') + ' --require=' + JSON.stringify(__filename.replaceAll('\\', '/'))).trim() }),
};

// Préchargé dans le seul processus du moteur (native/engine/worker.cjs), dès que les règles du match y sont chargées.
if (/[\\/]worker\.cjs$/.test(process.argv[1] || '') && process.env.CD_CARTON_POSE) {
  const run = vm.runInContext, faits = new WeakSet();
  vm.runInContext = (source, ctx, options) => {
    const r = run(source, ctx, options);
    if (ctx.CDNativeHeadless === true && !faits.has(ctx) && run("typeof chronoMinute==='function'&&typeof giveMatchCard==='function'&&typeof advanceFlowPlay==='function'", ctx)) {
      faits.add(ctx); run(poser(Number(process.env.CD_CARTON_POSE)), ctx);
    }
    return r;
  };
}
