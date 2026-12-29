'use strict';
// Parcours des clubs promus d'une carrière Monde : place les trois saisons qui suivent la montée, redescentes, et ce qu'ils ont
// en main (niveau des 23 et des 15 titulaires, masse, limite, caisse) face à leur nouvelle division. Lecture seule.
// Usage : node --max-old-space-size=2600 scripts/mesure-promus.cjs --graine 7 --saisons 6 --sortie p-7.json [--etats dossier]
//         [--mutations]   (carrière avec les mutations des promus, S.mutationsPromus) [--depuis etat.gz]   (reprend un état de fin de
//         saison gardé par --etats ; avec --saisons 0 : l'intersaison seule)
//         [--reglages '{"assez":1}']   (essai d'autres réglages divisionChangee.mutations, sans toucher au fichier)
//         node scripts/mesure-promus.cjs --tableau p-7.json p-99.json …
const fs = require('node:fs'), path = require('node:path'), zlib = require('node:zlib');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const moy = v => v.length ? v.reduce((a, b) => a + b, 0) / v.length : NaN;

if (args[0] === '--tableau') { tableau(args.slice(1)); return; }

const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 6)), CLUB = Number(opt('--club', 29)), SORTIE = opt('--sortie', null), ETATS = opt('--etats', null), DEPUIS = opt('--depuis', null);
// Règles de la vraie partie qui touchent les clubs gérés. Saisons jouées dans le moteur, sans les commandes du manager (ni
// rendez-vous, ni sélections) : son club joue comme les autres ; environ 4 minutes par saison au lieu de 14 sur la machine cloud.
const REGLES = { reglesOfficielles: true, salairesCredibles: true, dernierJourTransferts: true, jokerMedical: true, suspensionsCartons: true, departSerein: true, libresDebut: true };
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true, ...REGLES, seed: GRAINE });
jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB }));
const run = src => jeu.bridge.vm.run(src);
const CLUBS = `JSON.stringify((()=>{const out=[],m=v=>v.length?Math.round(v.reduce((a,b)=>a+b,0)/v.length*100)/100:null;
 for(const c of S.clubs){const l=CDWorldCareer.leagueId(S,c.id),t=CDWorldCareer.rows(S,l),n=c.players.map(p=>p.rating).sort((a,b)=>b-a),i=worldClub(c.id);
  out.push({id:c.id,nom:c.name,l,rang:t.findIndex(r=>r.clubId===c.id)+1,sur:t.length,n23:m(n.slice(0,23)),n15:m(aiRosterTitulaires(c).filter(Boolean).map(p=>p.rating)),eff:c.players.length,
   masse:Math.round(aiRosterPayroll(c)),limite:Math.round(aiRosterWageLimit(c)),cash:Math.round(c.cash),dette:i?.debt??0,rep:i?.reputation??null,strat:S.clubDirections?.clubs?.[c.id]?.strategy??null,obj:S.clubDirections?.clubs?.[c.id]?.objective??null,
   recrues:S.aiRoster?.reports?.find(x=>x.season===S.season&&x.clubId===c.id)?.recruited??0,mutations:(globalThis.__achats||[]).filter(x=>x[0]===S.season&&x[1]===c.id).length,places:professionalPlaces(c),oeil:S.clubDirections?.clubs?.[c.id]?.director?.traits?.evaluation??null});}
 return {saison:S.season,joue:S.club,clubs:out};})())`;
const saisons = [];
const relever = moment => { const r = JSON.parse(run(CLUBS)); saisons.push({ moment, ...r }); if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify({ graine: GRAINE, club: CLUB, saisons })); };
if (DEPUIS) jeu.bridge.vm.reprendre(JSON.parse(zlib.gunzipSync(fs.readFileSync(DEPUIS))));
run('validateCareer=s=>s');
run(args.includes('--mutations') ? 'S.mutationsPromus=1' : 'delete S.mutationsPromus');
if (opt('--reglages', null)) { run(`Object.assign(nativeAffairesReglages.divisionChangee.mutations,${JSON.stringify(JSON.parse(opt('--reglages')))})`); console.log('réglages', run('JSON.stringify(nativeAffairesReglages.divisionChangee.mutations)').slice(-260)); }
run(`globalThis.__achats=[];{const v1=aiRosterArrivee;aiRosterArrivee=function(c,p,fee,verbe){if(verbe.startsWith('achète'))__achats.push([S.season,c.id,Math.round(p.rating),p.age,p.salary,fee,p.formerClub]);return v1.apply(this,arguments);};}`);
if (DEPUIS) { relever('fin'); run('advanceSeason()'); if (!SAISONS) relever('debut'); if (args.includes('--achats')) console.log(run('__achats.map(x=>JSON.stringify(x)).join(String.fromCharCode(10))')); }
for (let n = 1; n <= SAISONS; n++) {
  relever('debut');
  const t = Date.now();
  for (let g = 0; g < 80 && run('S.phase') !== 'ended'; g++) run('trainWeek();finishRound()');
  if (run('S.phase') !== 'ended') throw Error('saison inachevée');
  relever('fin');
  console.log(`graine ${GRAINE} saison ${run('S.season')} jouée en ${Math.round((Date.now() - t) / 1000)} s`);
  if (ETATS) { fs.mkdirSync(ETATS, { recursive: true }); fs.writeFileSync(path.join(ETATS, `g${GRAINE}-s${run('S.season')}-fin.gz`), zlib.gzipSync(JSON.stringify(jeu.bridge.vm.etat()), { level: 1 })); }
  if (n < SAISONS) run('advanceSeason()');
}
jeu.fermer?.();

function tableau(fichiers) {
  const ORDRE = ['nationale', 'accession', 'elite'], NIV = { elite: 3, accession: 2, nationale: 1, prem: 2, champ: 1, jlo: 2, 'jlo-d1': 2, 'jlo-d2': 1 };
  const f = (x, n = 1) => Number.isFinite(x) ? x.toFixed(n).replace('.', ',') : '—', promus = [];
  for (const fichier of fichiers) {
    const { graine, saisons } = JSON.parse(fs.readFileSync(fichier, 'utf8')), de = (m, n) => saisons.find(s => s.moment === m && s.saison === n);
    for (const d of saisons.filter(s => s.moment === 'debut')) {
      const avant = de('fin', d.saison - 1); if (!avant) continue;
      for (const c of d.clubs) {
        const a = avant.clubs.find(x => x.id === c.id); if (a.l === c.l || !((NIV[c.l] ?? 0) > (NIV[a.l] ?? 0))) continue;
        const pairs = d.clubs.filter(x => x.l === c.l), rangs = [];
        for (let k = 0; k < 3; k++) { const e = de('fin', d.saison + k)?.clubs.find(x => x.id === c.id); if (!e) break; rangs.push(e.l === c.l ? e.rang + '/' + e.sur : 'redescendu'); if (e.l !== c.l) break; }
        const suite = de('debut', d.saison + 1)?.clubs.find(x => x.id === c.id);
        promus.push({ graine, saison: d.saison, joue: d.joue === c.id, c, a, rangs, reste: suite ? suite.l === c.l : null,
          force: 1 + pairs.filter(x => x.n23 > c.n23).length, ecart: c.n23 - moy(pairs.filter(x => x !== c).map(x => x.n23)), bas: c.n23 - moy(pairs.filter(x => x !== c).map(x => x.n23).sort((x, y) => x - y).slice(0, 4)),
          part: c.masse / c.limite, masse: c.masse / moy(pairs.filter(x => x !== c).map(x => x.masse)) });
      }
    }
  }
  console.log('| Graine | Saison | Club | Division | Places | Rang de force | Écart au niveau moyen (23) | Écart aux 4 plus faibles | Niveau avant → après l’été | Effectif | Masse / limite | Masse / moyenne | Caisse avant → après (M€) | Recrues (dont achats) | Places libres | Œil du directeur | Objectif |\n|' + ' --- |'.repeat(17));
  for (const p of promus) console.log(`| ${p.graine} | ${p.saison} | ${p.c.nom}${p.joue ? ' (joué)' : ''} | ${p.c.l} | ${p.rangs.join(', ')} | ${p.force}/${p.c.sur} | ${f(p.ecart)} | ${f(p.bas)} | ${f(p.a.n23)} → ${f(p.c.n23)} | ${p.a.eff} → ${p.c.eff} | ${f(p.part, 2)} | ${f(p.masse, 2)} | ${f(p.a.cash / 1e6)} → ${f(p.c.cash / 1e6)} | ${p.c.recrues} (${p.c.mutations}) | ${p.c.places} | ${p.c.oeil} | ${p.c.obj} |`);
  console.log('\n| Division | Promus | Redescendus aussitôt | Place moyenne 1re / 2e / 3e saison | Dernier la 1re saison | Première moitié (toutes saisons) | Écart au niveau moyen | Écart aux 4 plus faibles | Masse / limite |\n|' + ' --- |'.repeat(9));
  for (const l of [...new Set(promus.map(p => p.c.l))].sort((a, b) => ORDRE.indexOf(b) - ORDRE.indexOf(a))) {
    const P = promus.filter(p => p.c.l === l && !p.joue), jugés = P.filter(p => p.reste !== null), r = k => P.map(p => p.rangs[k]).filter(x => x && /\d/.test(x)).map(x => +x.split('/')[0]), sur = P[0]?.c.sur, tous = [0, 1, 2].flatMap(r);
    if (P.length) console.log(`| ${l} (${sur}) | ${P.length} | ${jugés.filter(p => !p.reste).length} / ${jugés.length} | ${[0, 1, 2].map(k => f(moy(r(k))) + ' (' + r(k).length + ')').join(' / ')} | ${r(0).filter(x => x === sur).length} / ${r(0).length} | ${tous.filter(x => x <= sur / 2).length} / ${tous.length} | ${f(moy(P.map(p => p.ecart)))} | ${f(moy(P.map(p => p.bas)))} | ${f(moy(P.map(p => p.part)), 2)} |`);
  }
  // Comptes de tous les clubs gérés (club du manager exclu) : limite de salaires dépassée, caisse sous zéro, dette, à la rentrée et en fin de saison.
  console.log('\n| Relevé | Clubs relevés | Au-dessus de leur limite | Caisse sous zéro | Endettés | Dette supérieure à la caisse |\n|' + ' --- |'.repeat(6));
  for (const moment of ['debut', 'fin']) {
    const C = fichiers.flatMap(x => JSON.parse(fs.readFileSync(x, 'utf8')).saisons.filter(s => s.moment === moment && s.saison > 1).flatMap(s => s.clubs.filter(c => c.id !== s.joue && c.limite > 0)));
    if (C.length) console.log(`| ${moment} | ${C.length} | ${C.filter(c => c.masse > c.limite).length} | ${C.filter(c => c.cash < 0).length} | ${C.filter(c => c.dette > 0).length} | ${C.filter(c => c.dette > Math.max(0, c.cash)).length} |`);
  }
}
