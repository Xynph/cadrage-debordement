'use strict';
// Quota de joueurs formés et feuille du staff (d29-quota) : saisons de feuilles tirées au sort, sans jouer les matchs.
// Pour chaque journée de championnat du club : blessures et forme tirées (mêmes tirages avant et après), feuille du staff,
// formés comptés, niveau du XV et du banc (note au poste × condition). « avant » = ligne de journal sans quotaFeuille.
//   node scripts/mesure-quota-feuille.cjs [saisons=40] [formés=18,20,22,24,28] [graine=4242] [sans-repos]
// sans-repos : personne à faire souffler (sinon les internationaux à reposer sont les mêmes toute la saison : cas dur d'un grand club).
process.env.CD_HARNAIS_FEUILLE_HISTORIQUE ??= '1';
const { context } = require('../tests/monde-harness.cjs');
const saisons = Number(process.argv[2] ?? 40), formes = (process.argv[3] ?? '18,20,22,24,28').split(',').map(Number), graine = Number(process.argv[4] ?? 4242);
const h = context(graine, { console: false });
try {
  h.toMatch(); h.week(3);
  if (process.argv[5] === 'sans-repos') h.run('if(S.doublons)S.doublons.ids=[]');
  h.run(`globalThis.mesureQuota=(n,saisons)=>{
    const c=S.clubs[S.club],st0=CDJiff.standing(S,S.club),ligue=st0.league;
    const dates=S.worldMode.fixtures.filter(f=>f.phase==='league'&&f.competitionId===ligue&&(f.homeId===S.club||f.awayId===S.club)).sort((a,b)=>a.week-b.week);
    const empreinte=x=>{let t=7;for(const e of x)t=(Math.imul(t,31)+e.charCodeAt(0))>>>0;return t;};
    const joueurs=c.players.slice().sort((a,b)=>empreinte(a.id)-empreinte(b.id)||(a.id<b.id?-1:1));joueurs.forEach((p,i)=>CDJiff.setStatus(S,p.id,i<n?[1,0,5]:[0,0,0]));
    const garde=c.players.map(p=>[p,p.injury,p.condition,p.suspension]),semaine=S.worldMode.week,manche=S.round;
    const by=new Map(c.players.map(p=>[p.id,p])),note=(l,d)=>l.reduce((t,id,k)=>t+(by.has(id)?nativePositionAptitudes.rating(by.get(id),k+d)*(.5+by.get(id).condition*.005):0),0)/l.length;
    const bilan={avant:{points:0,rates:0,moy:0,xv:0,banc:0,min:99},apres:{points:0,rates:0,moy:0,xv:0,banc:0,min:99},libre:{xv:0,banc:0},alertes:0,effectif:c.players.length};
    for(let x=0;x<saisons;x++){
     let y=(${graine}+x*7919)>>>0;const alea=()=>{y=(y+0x6D2B79F5)>>>0;let t=Math.imul(y^(y>>>15),y|1);t^=t+Math.imul(t^(t>>>7),t|61);return((t^(t>>>14))>>>0)/4294967296;};
     const tot={avant:0,apres:0},absent=new Map();let prevenu=false;
     dates.forEach((f,j)=>{
      // Environ 9 % d'absents en permanence (relevé en carrière : 49 à 52 disponibles sur 55), une à huit semaines.
      for(const p of joueurs){let r=absent.get(p.id)||0;if(r)r--;else if(alea()<.03)r=1+Math.floor(alea()*alea()*8);absent.set(p.id,r);p.injury=r;p.suspension=0;p.condition=82+Math.floor(alea()*18);}
      S.worldMode.week=f.week;S.round=f.week;
      for(const cle of ['avant','apres']){
       globalThis.nativeAncienQuotaFeuille=cle==='avant';S.jiff.counts[S.club]=[j,tot[cle]];
       const s=buildSheet(c),ids=[...s.lineup,...s.bench];tot[cle]+=ids.filter(id=>by.has(id)&&CDJiff.isJiff(S,by.get(id))).length;
       bilan[cle].xv+=note(s.lineup,0);bilan[cle].banc+=note(s.bench,15);
       if(cle==='apres'){S.jiff.counts[S.club]=[j,tot.apres-ids.filter(id=>by.has(id)&&CDJiff.isJiff(S,by.get(id))).length];if(CDJiff.alerteStaff(S,s))prevenu=true;}
      }
      const v=S.jiff.version;S.jiff.version=0;const l=buildSheet(c);S.jiff.version=v;bilan.libre.xv+=note(l.lineup,0);bilan.libre.banc+=note(l.bench,15);
     });
     for(const cle of ['avant','apres']){const m=Math.round(tot[cle]/dates.length*100)/100,p=CDJiff.officialDeduction(m,st0.target);bilan[cle].moy+=m/saisons;bilan[cle].min=Math.min(bilan[cle].min,m);bilan[cle].points+=p/saisons;bilan[cle].rates+=p?1:0;if(cle==='apres'&&p&&prevenu)bilan.alertes++;}
    }
    delete globalThis.nativeAncienQuotaFeuille;
    for(const [p,i,k,s] of garde){p.injury=i;p.condition=k;p.suspension=s;}S.worldMode.week=semaine;S.round=manche;
    const d=n=>Math.round(n*100)/100,N=saisons*dates.length;
    for(const k of ['avant','apres','libre'])for(const m of ['xv','banc'])bilan[k][m]=d(bilan[k][m]/N);
    for(const k of ['avant','apres'])for(const m of ['points','moy'])bilan[k][m]=d(bilan[k][m]);
    return JSON.stringify({formes:n,journees:dates.length,exige:st0.target,saisons,...bilan});};`);
  for (const n of formes) console.log(h.run(`mesureQuota(${n},${saisons})`, 3600000));
} finally { h.close(); }
