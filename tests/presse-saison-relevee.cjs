const R=__dirname+'/helpers/',Z=require('zlib'),P=require('path'),SO=P.join(process.env.RUNNER_TEMP||'/tmp','resultats');
if(!process.argv[2]){const {spawn}=require('child_process');let reste=3,ko=0;for(const [c,p]of [['5','b'],['102','a'],['1','c']]){spawn(process.execPath,[__filename,c,p],{stdio:'inherit'}).on('exit',k=>{ko|=k;if(!--reste)process.exit(ko)})}return}
const fs=require('fs');const {ouvrir,creer,jouerLeMatch}=require(R+'carriere-monde.cjs');
const [,,club,pref]=process.argv;
const jeu=ouvrir({hebdomadaire:true,testVm:true,rapide:true,seed:Number(process.env.G||4242)});
const t0=Date.now();let m=creer(jeu,Number(club));let i=0;
const garder=(nom)=>{const o={};for(const k of ['club','calendar','leagues','history','squad','clubNext','monde','catalogue','next'])o[k]=m[k];
 o.squad=m.squad.map(p=>({id:p.id,name:p.name,pos:p.pos,age:p.age,injuryDate:p.injuryDate}));
 o.meta={leagueId:m.meta.leagueId,calendarToday:m.meta.calendarToday,season:m.meta.season,week:m.meta.week,phase:m.meta.phase};
 o.decisions={report:m.decisions?.report};const L=m.clubLife,cc=L.consignesCapitaine;
 o.clubLife={press:L.press,matchNotes:L.matchNotes&&{joueurs:L.matchNotes.joueurs},memoireJoueurs:L.memoireJoueurs,memoireClub:L.memoireClub,consignesCapitaine:cc&&{capitaine:cc.capitaine},clubMail:{mails:(L.clubMail?.mails||[]).filter(x=>x.type==='adieux'||x.type==='debut_jeune')}};
 // vérité indépendante : état interne du moteur
 fs.writeFileSync(P.join(SO,'presse-'+pref+nom+'.br'),Z.brotliCompressSync(JSON.stringify(o),{params:{[Z.constants.BROTLI_PARAM_QUALITY]:7}}));
 fs.writeFileSync(P.join(SO,'presse-'+pref+'-verite.br'),Z.brotliCompressSync(jeu.bridge.vm.run('JSON.stringify({h:S.history.filter(r=>r.pair.includes(S.club)),notes:S.matchNotes.detail,rec:S.matchNotes.recompenses,noms:Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,p.name]))),clubs:S.clubs.map(c=>c.name),club:S.club})')));};
for(let g=0;g<90&&m.meta.phase!=='ended'&&Date.now()-t0<780000;g++){
  m=jeu.regler(m);if(m.meta.phase==='ended')break;
  if(m.next){m=jouerLeMatch(jeu,m);if([3,8,12,17,22].includes(i))garder('-'+i);console.log(pref,i++,m.meta.week,((Date.now()-t0)/1000)|0,'s')}else m=jeu.regler(jeu.call('finish_round'));
}
garder('-fin');console.log(pref,'fin',m.meta.phase,i);process.exit(0);
