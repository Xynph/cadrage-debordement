'use strict';

const { context } = require('../tests/monde-harness.cjs');

// Carrière Monde, affiches réelles du calendrier du jeu et moteur complet.
// node scripts/mesure-renvois.cjs [bonus en probabilité] [matchs par championnat et par graine]
const bonus = process.argv[2] === undefined ? null : Number(process.argv[2]);
const parGraine = Number(process.argv[3] ?? 200);
if ((bonus !== null && !Number.isFinite(bonus)) || !Number.isSafeInteger(parGraine) || parGraine < 1)
  throw Error('Indiquer un bonus numérique et un nombre entier positif de matchs par graine.');
const graines = [4242, 7, 2026];
const h = context(4242, { club: 102, console: false });

try {
  const lignes = JSON.parse(h.run(`JSON.stringify((()=>{
    const graines = ${JSON.stringify(graines)}, n = ${parGraine}, bonus = ${bonus};
    if(bonus !== null && typeof RENVOIS_SCORE !== 'undefined') RENVOIS_SCORE.reprise = bonus;
    else if(bonus !== null && bonus !== 0) throw Error('Réglage du renvoi indisponible');
    const calendriers = {};
    for (const f of S.worldMode.fixtures) {
      if (f.phase === 'league' && !f.neutral && f.homeId !== S.club && f.awayId !== S.club)
        (calendriers[f.competitionId] ??= []).push(f);
    }
    const somme = xs => xs.reduce((a,b) => a+b, 0);
    const jouerRenvoi = performKickRestart;
    let renvois;
    performKickRestart = function(l,kind,team,cause) {
      const cote = 1-team, net = l.score[cote]-l.score[team];
      const res = jouerRenvoi.apply(this, arguments);
      if (res && kind === 'kickoff' && cause === 'score') {
        renvois.push({ cote, net, fin:l.minute+10, repris:l.possession===team, court:Math.abs(l.territory-50)<10 });
      }
      return res;
    };
    const lignes = [];
    for (const [comp, fixtures] of Object.entries(calendriers)) {
      const bilan = { comp, matchs:0, points:0, essais:0, jaunes:0, exclusions:0, penalites:0,
        domicile:0, favoris:0, favori:0, serres:0, renvois:0, repris:0, moins10m:0, net:0 };
      for (const graine of graines) {
        let x = graine >>> 0;
        const alea = () => (x=(Math.imul(x,1664525)+1013904223)>>>0)/4294967296;
        for (let i=0;i<n;i++) {
          const f = fixtures[Math.floor(alea()*fixtures.length)], pair = [f.homeId,f.awayId];
          let y = Math.floor(alea()*4294967296);
          // Mulberry32 : les tirages d'un match ne sont pas un décalage du flux de tirage des affiches.
          Math.random = () => {
            y=(y+0x6D2B79F5)>>>0;
            let t=Math.imul(y^(y>>>15),y|1);
            t^=t+Math.imul(t^(t>>>7),t|61);
            return ((t^(t>>>14))>>>0)/4294967296;
          };
          S.round = f.week;
          for (const id of pair) {
            const c = S.clubs[id];
            for (const p of c.players) { p.condition=100; p.injury=0; p.suspension=0; }
            CDFranceCareer.ensureAISheet(c);
          }
          renvois = [];
          const l = createRugbyMatch(pair,null,true);
          initPilotageIA(l,f);
          const niveau = [0,1].map(s=>teamLevel(activePlayers(l,s)));
          const avance = niveau[0]-niveau[1], favori = avance>0 ? 0 : 1;
          for(let pas=0;!l.finished;pas++){
            if(pas>600) throw Error('Match non terminé : '+f.id);
            l.paused=false;
            advanceRugby(l);
            for (const r of renvois) if(r.valeur===undefined && (l.minute>=r.fin || l.finished))
              r.valeur=l.score[r.cote]-l.score[1-r.cote]-r.net;
          }
          const marge = l.score[0]-l.score[1];
          bilan.matchs++;
          bilan.points+=somme(l.score); bilan.essais+=somme(l.tries);
          bilan.jaunes+=somme(l.stats.map(s=>s.yellows));
          bilan.exclusions+=somme(l.sheets.map(s=>s.redCards?.length ?? 0));
          bilan.penalites+=somme(l.stats.map(s=>s.penalties));
          bilan.domicile+=Number(marge>0); bilan.serres+=Number(Math.abs(marge)<=7);
          if(Math.abs(avance)>=1){bilan.favoris++; bilan.favori+=Number(l.score[favori]>l.score[1-favori]);}
          bilan.renvois+=renvois.length;
          bilan.repris+=renvois.filter(r=>r.repris).length;
          bilan.moins10m+=renvois.filter(r=>r.court).length;
          bilan.net+=somme(renvois.map(r=>r.valeur));
        }
      }
      lignes.push(bilan);
    }
    return lignes;
  })())`, 3600000));
  const arr = x => Math.round(x * 100) / 100;
  const total = lignes.reduce((a, r) => {
    for (const [k,v] of Object.entries(r)) if (k !== 'comp') a[k] = (a[k] ?? 0) + v;
    return a;
  }, { comp: 'Total' });
  console.log(JSON.stringify({ bonus, graines, parGraine, regleFavori:'Écart de niveau du XV ≥ 1' }));
  for (const r of [...lignes, total]) {
    const p = r.repris/r.renvois;
    console.log(JSON.stringify({
      comp:r.comp, matchs:r.matchs, points:arr(r.points/r.matchs), essais:arr(r.essais/r.matchs),
      jaunes:arr(r.jaunes/r.matchs), exclusions:arr(r.exclusions/r.matchs), penalites:arr(r.penalites/r.matchs),
      domicile:arr(100*r.domicile/r.matchs), favori:arr(100*r.favori/r.favoris), favoris:r.favoris,
      serres:arr(100*r.serres/r.matchs), renvois:r.renvois, nombreRepris:r.repris, repris:arr(100*p),
      demiIC95:arr(196*Math.sqrt(p*(1-p)/r.renvois)), moins10m:r.moins10m, net10min:arr(r.net/r.renvois)
    }));
  }
} finally {
  h.close();
}
