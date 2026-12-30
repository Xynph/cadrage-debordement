'use strict';
// Bilan d'équilibre d'une carrière Monde sur plusieurs saisons, avec les règles de la vraie partie (`partieJoueur` : renvoi du
// manager, règlement officiel, suspensions, joker médical…), jour par jour, sélections comprises. Le manager délègue tout :
// feuille composée par le staff, prolongations confiées au staff, aucun achat, aucune promotion. Lecture seule : aucun tirage ajouté.
// Relevés : blessés et durées, notes par maillot, progression par âge, confiance du conseil, finances, plafonds, mouvements, libres.
// Usage : node --max-old-space-size=3000 scripts/mesure-equilibre-saisons.cjs --graine 7 [--club 29] [--saisons 2] [--sortie m.json]
// Plusieurs saisons d'affilée (27/12/2026, docs/bilan-trois-saisons-20261227.md) :
//   --recrute : le manager de test garde un effectif jouable (un joueur au plus par semaine, à son prix, dans son budget) ;
//   --etats <dossier> : état de la carrière au début de chaque saison et juste avant « Nouvelle saison » (-avant.br) ; --depuis <état.br> : reprend de là (même graine, même club).
//   --controle : chaque jour, le contrôle de la sauvegarde (validateCareer, coupé par le mode rapide) est rejoué et tout refus noté
//     (`refusSauvegarde`) ; chaque semaine, mémoire (node --expose-gc) et point de reprise tournant dans --etats (`-recent.gz`).
// Relevés ajoutés : matchs et force des deux clubs, moral, demandes de départ, condition à la 1re journée, palmarès, jeunes arrivés, temps et poids.
// Tableaux de plusieurs carrières : node scripts/tableau-equilibre.cjs m1.json m2.json …
// Mode d'emploi et premiers chiffres : docs/bilan-equilibre-20261224.md. Environ 1,5 Go : une carrière à la fois sur 8 Go.
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const fs = require('node:fs'), path = require('node:path'), zlib = require('node:zlib');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), CLUB = Number(opt('--club', 29)), SAISONS = Number(opt('--saisons', 2)), SORTIE = opt('--sortie', null);
const T0 = Date.now(), MINUTES = Number(opt('--minutes', Infinity)); // arrêt propre au-delà : les relevés faits sont gardés
const SEMAINES = Number(opt('--semaines', Infinity)); // essai court
// Championnats suivis en détail : ceux que le jeu propose pour un club français (world-model.cjs, defaultDetailedLeagues).
const LIGUES = opt('--ligues', 'elite,accession,nationale').split(',');
const ouvrirJeu = () => ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: GRAINE });
let jeu = ouvrirJeu();
const run = src => jeu.bridge.vm.run(src), lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
const RECRUTE = args.includes('--recrute'), ETATS = opt('--etats', null), DEPUIS = opt('--depuis', null);
const CONTROLE = args.includes('--controle');
const mo = n => Math.round(n / 1048576);
// Contrôle du jour : même fonction que la vraie sauvegarde ; un refus est noté avec sa date, une fois par message.
function controler() {
  const refus = run("(()=>{try{validateCareer(S);return null;}catch(e){return String(e&&e.message);}})()");
  if (refus === null) return;
  const L = saison.refusSauvegarde ||= [], vu = L.find(x => x.message === refus);
  if (vu) { vu.jours++; return; }
  L.push({ date: run('CDWorldCareer.calendarToday(S)'), jours: 1, message: refus });
  process.stderr.write('REFUS DE SAUVEGARDE ' + JSON.stringify(L.at(-1)) + '\n'); garderEtat('refus-' + L.length); ecrire();
}
const garderEtat = nom => { if (ETATS) { fs.mkdirSync(ETATS, { recursive: true }); fs.writeFileSync(path.join(ETATS, `g${GRAINE}-c${CLUB}-${nom}.gz`), zlib.gzipSync(JSON.stringify({ ...jeu.bridge.vm.etat(), postesDepart, dernierAchat }), { level: 1 })); } };
function releverMemoire(w) { global.gc?.(); const m = process.memoryUsage(); (saison.memoire ||= []).push([w, mo(m.heapUsed), mo(m.rss)]); }
const creer = () => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: LIGUES }));
let model = creer();
const ESSAI = opt('--essai', null), poserEssai = () => { if (ESSAI) run(fs.readFileSync(path.join(__dirname, 'essais-dettes', ESSAI + '.js'), 'utf8')); };
// --ancien nativeAncienX : rejoue avec une ancienne règle (comparaison avant / après sur le même code).
if (opt('--ancien', null)) run('globalThis.' + opt('--ancien') + '=true;0');

let clubSuivi = CLUB, postesDepart = null, dernierAchat = -9; // mémoire du manager de test, gardée avec l'état
if (DEPUIS) { const e = JSON.parse((DEPUIS.endsWith('.gz') ? zlib.gunzipSync : zlib.brotliDecompressSync)(fs.readFileSync(DEPUIS))); jeu.bridge.vm.reprendre(e); postesDepart = e.postesDepart ?? null; dernierAchat = e.dernierAchat ?? -9; model = jeu.regler(jeu.call('snapshot')); }
const N1 = run('S.season'), CIBLE = Number(opt('--cible', 0));

// Notes de match : lues au moment où le moteur les pose (même crochet que tests/homme-du-match-postes.cjs).
const crochets = () => run(`globalThis.__notes=Array.from({length:15},()=>[0,0,0,0]);globalThis.__hdm=new Array(15).fill(0);(()=>{const o=CDMatchNotesMoteur.noter;CDMatchNotesMoteur.noter=function(j,c){const r=o.apply(this,arguments);
 if(c&&c.fini&&!c.journalReduit&&c.postes)for(const [id,n] of Object.entries(r.joueurs)){const k=c.postes[id]??-1;if(k<0||k>14)continue;if(r.hommeDuMatch===id)__hdm[k]++;if(n.minutes>=40){const t=__notes[k];t[0]++;t[1]+=n.note;t[2]+=n.note*n.note;if(n.note<5.5)t[3]++;}}
 return r;};})();0`);
poserEssai(); crochets();
const SONDE = require('./sonde-dettes.cjs'), sonder = () => run(SONDE.INST);
run(SONDE.POSE); sonder();

const JOUEURS = `(()=>{const o={};for(const c of S.clubs)for(const p of c.players)o[p.id]=[c.id,Math.round(roleNote(p)*100)/100,p.rating,p.age,Math.max(0,Math.ceil(p.injury||0)),p.dev?.potential??null];for(const p of S.economy.freeAgents)o[p.id]=[-1,Math.round(roleNote(p)*100)/100,p.rating,p.age,Math.max(0,Math.ceil(p.injury||0)),p.dev?.potential??null];return o;})()`;
const SEMAINE = `(()=>{const f=[];for(const c of S.clubs)if(c.cash<0||c.id===S.club)f.push([c.id,Math.round(c.cash)]);const l=CDWorldCareer.leagueId(S,S.club),t=l==='guest'?[]:CDWorldCareer.rows(S,l);
 return {semaine:S.worldMode.week,date:CDWorldCareer.calendarToday(S),trust:S.trust,etape:S.national?.role?.club===false?'sans_club':S.renvoi?.etape??null,club:S.club,rang:t.findIndex(r=>r.clubId===S.club)+1,joues:t.find(r=>r.clubId===S.club)?.played??0,caisse:f};})()`;
const CONSEIL = `(()=>{const w=S.worldMode.week,l=CDWorldCareer.leagueId(S,S.club),t=l==='guest'?[]:CDWorldCareer.rows(S,l),i=t.findIndex(r=>r.clubId===S.club),
 o=(S.nativeBoardCalendar?.season===S.season?S.nativeBoardCalendar.objectives:[]).find(x=>x.type==='rank'&&/^(pres|defi):/.test(String(x.id??'')));
 return {w,club:S.club,phase:S.phase,trust:S.trust,rang:i+1,sur:t.length,joues:i<0?0:t[i].played,cible:o?.target??null,
  bilans:(S.careerManagement?.boardHistory||[]).filter(b=>b.season===S.season).map(b=>[b.round,b.after,b.results,b.finances,b.youth,b.supporters??null,b.jeu??null,b.acquis??0]),
  matchs:(S.worldMode.fixtures||[]).filter(f=>f.phase==='league'&&(f.homeId===S.club||f.awayId===S.club)).map(f=>f.week),
  max:CDWorldCareer.sizing(S).maxRound,etape:S.national?.role?.club===false?'sans_club':S.renvoi?.etape??null,renvois:S.renvoi?.renvois.length??0};})()`;
const CLUBS = `(()=>{const F=budgetForces(),R=nativeClubBudget.recettes(F),L=budgetLimites(false),out=[];for(const c of S.clubs){const d=budgetLigue(c.id),lid=CDWorldCareer.leagueId(S,c.id);if(!nativeClubBudget.DIVISIONS[d])continue;
 const t=lid==='guest'?[]:CDWorldCareer.rows(S,lid),n=c.players.map(p=>roleNote(p)).sort((a,b)=>b-a),pl=budgetPlafondLigue(d),cr=nativeClubBudget.creditAcademie(d,c.players,c.id);
 out.push({id:c.id,nom:c.name,ligue:lid,cash:Math.round(c.cash),dette:Math.round(worldClub(c.id).debt||0),recettes:Math.round(R.get(c.id)||0),masse:Math.round(budgetMasse(c)*52),limite:L.get(c.id)?.limite??null,plafond:pl===null?null:pl+(cr||0),effectif:c.players.length,
  niveau:Math.round(n.reduce((a,b)=>a+b,0)/n.length*100)/100,niveau23:Math.round(n.slice(0,23).reduce((a,b)=>a+b,0)/Math.min(23,n.length)*100)/100,rang:t.findIndex(r=>r.clubId===c.id)+1,sur:t.length,points:t.find(r=>r.clubId===c.id)?.points??t.find(r=>r.clubId===c.id)?.pts??null,joues:t.find(r=>r.clubId===c.id)?.played??null,objectif:S.clubDirections?.clubs?.[c.id]?.objective??null});}return out;})()`;
const LIBRES = `(()=>{const L=S.economy.freeAgents.map(p=>[Math.round(roleNote(p)*10)/10,p.age]);return {date:CDWorldCareer.calendarToday(S),n:L.length,n70:L.filter(x=>x[0]>=70).length,n75:L.filter(x=>x[0]>=75).length,n75jeunes:L.filter(x=>x[0]>=75&&x[1]<30).length};})()`;

// Matchs officiels, avec la force des deux clubs relevée au lundi d'avant (vingt meilleurs joueurs valides, comme moral-vestiaire).
const NIVEAUX = `Object.fromEntries(S.clubs.map(c=>{const n=c.players.map(p=>roleNote(p)*(p.injury>0?0:1)).sort((a,b)=>b-a).slice(0,20);return [c.id,Math.round(n.reduce((a,b)=>a+b,0)/Math.max(1,n.length)*100)/100];}))`;
const VIE = `(()=>{const l=CDWorldCareer.leagueId(S,S.club),c=S.clubs[S.club],a=S.clubs.filter(x=>x.id!==S.club&&CDWorldCareer.leagueId(S,x.id)===l).map(x=>x.morale??75),m=S.history.filter(h=>h.pair.includes(S.club));
 const q=typeof CDJiff!=='undefined'?CDJiff.qualifierFor(S,S.club):null,f=new Set([...S.lineup,...S.reserves]),J=c?.players||[];
 return {quota:q?{cible:q.target,effectif:J.filter(q.yes).length,aptes:J.filter(p=>q.yes(p)&&!p.injury&&!(p.suspension>0)).length,feuille:J.filter(p=>f.has(p.id)&&q.yes(p)).length,compte:S.jiff.counts[S.club]??[0,0]}:null,postes:J.reduce((n,p)=>(n[p.fam]++,n),Array(9).fill(0)),moral:S.morale,moralAutres:a.length?Math.round(a.reduce((x,y)=>x+y,0)/a.length*10)/10:null,effectif:c?.players.length??0,veulentPartir:(c?.players||[]).filter(p=>p.rolePromis?.depart).length,mecontents:(c?.players||[]).filter(p=>(p.satisfaction?.score??100)<40).length,joues:m.length};})()`;
const CONDITION = `(()=>{const l=CDWorldCareer.leagueId(S,S.club),b=L=>{const t=L.flatMap(c=>c.players.filter(p=>!(p.injury>0)).sort((x,y)=>y.rating-x.rating).slice(0,23)),q=f=>t.length?Math.round(t.reduce((n,p)=>n+f(p),0)/t.length*10)/10:null;
 return {condition:q(p=>p.condition),charge:q(p=>p.physicalLoad?.fatigue||0),blesses:Math.round(L.reduce((n,c)=>n+c.players.filter(p=>p.injury>0).length,0)/Math.max(1,L.length)*10)/10};};
 return {date:CDWorldCareer.calendarToday(S),moi:b([S.clubs[S.club]].filter(Boolean)),ligue:b(S.clubs.filter(c=>c.id!==S.club&&CDWorldCareer.leagueId(S,c.id)===l))};})()`;
const poids = () => { const t = run('JSON.stringify(S)'); return { etat: Buffer.byteLength(t), compresse: zlib.gzipSync(t).length, courriers: run('(S.clubMail?.mails||[]).length'), libres: run('S.economy.freeAgents.length') }; };
const POSTES = `(()=>{const n=Array(9).fill(0);for(const p of S.clubs[S.club]?.players||[])n[p.fam]++;return n;})()`;
// Une signature refusée après avoir modifié la carrière arrête le mode rapide : partie rouverte à l'état d'avant l'essai.
function rouvrir(etatAvant) {
  const notes = [run('JSON.stringify(__notes)'), run('JSON.stringify(__hdm)')];
  jeu.fermer(); jeu = ouvrirJeu(); creer(); jeu.bridge.vm.reprendre(etatAvant); poserEssai(); crochets(); run(SONDE.POSE); sonder(); run(`__notes=${notes[0]};__hdm=${notes[1]};0`);
  model = jeu.regler(jeu.call('snapshot')); rapport.reouvertures = (rapport.reouvertures || 0) + 1;
}
// Une recrue au plus par semaine : poste le plus dégarni ; toutes les quatre semaines un joueur sous contrat (indemnité ≤ 40 % du budget), sinon un libre.
function recruter(semaine) {
  if (clubSuivi !== run('S.club')) { clubSuivi = run('S.club'); postesDepart = null; }
  postesDepart ||= lire(POSTES);
  const n = lire(POSTES), total = n.reduce((a, b) => a + b, 0), depart = postesDepart.reduce((a, b) => a + b, 0), cible = CIBLE || Math.min(40, depart);
  if (total >= cible || run('S.phase') === 'ended' || run('!!S.live') || run("S.national?.role?.club===false")) return;
  const fam = n.map((x, i) => [i, postesDepart[i] * cible / depart - x]).sort((a, b) => b[1] - a[1])[0][0], essais = [];
  const moyen = run(`(()=>{const v=S.clubs[S.club].players.filter(p=>p.fam===${fam}).map(p=>roleNote(p)).sort((a,b)=>b-a);return v.length?v[v.length>>1]:0;})()`);
  if (semaine - dernierAchat >= 4 || semaine < dernierAchat) {
    dernierAchat = semaine;
    let L = []; try { L = lire(`(()=>{const v=budgetTransfertsVue(),ids=new Map(S.clubs.flatMap(c=>c.players.map(p=>[p.id,p])));return nativeSystems.domain('interclubMarket').project().candidates.filter(c=>!c.releaseReason&&!c.reason&&!c.clause&&ids.get(c.id)?.fam===${fam}&&!roleContratRefus(ids.get(c.id),'appoint')&&c.fee*1.3<=v.disponible*.4).map(c=>[c.id,c.clubId,c.fee,roleNote(ids.get(c.id))]).filter(x=>x[3]>=${moyen}).sort((a,b)=>b[3]-a[3]).slice(0,3);})()`); } catch (e) { rapport.recrutementErreur ||= String(e.message).slice(0, 200); }
    for (const [id, vendeur, fee, note] of L) essais.push({ id, vendeur, fee, note });
  }
  for (const [id, note] of lire(`managerPool().filter(p=>p.fam===${fam}&&!vedetteRefus(p)&&!roleContratRefus(p,'appoint')&&!calendrierRefusRecrue()&&professionalPlaces()>0&&S.clubs[S.club].cash>contractFee(p,'recruit')*1.5&&!salaireMaxRefus(p,'recruit',negoDemandeLibre(p)||1000)&&!a2rRefusRecrue(negoDemandeLibre(p)||1000)).map(p=>[p.id,roleNote(p)]).sort((a,b)=>b[1]-a[1]).slice(0,4)`)) essais.push({ id, note });
  const etatAvant = essais.length ? jeu.bridge.vm.etat() : null;
  for (const x of essais) {
    let aff = null;
    if (x.vendeur !== undefined) {
      let r = jeu.brut('affaire_offre', { playerId: x.id, sellerId: x.vendeur, fee: Math.ceil(x.fee * 1.3 / 10000) * 10000 });
      aff = r.ok ? r.model.meta.affaire : null;
      if (aff?.etape === 2) { r = jeu.brut('affaire_accepter_demande', { id: aff.id }); aff = r.ok ? r.model.meta.affaire : null; }
      if (/Simulation rapide arrêtée/u.test(String(r.error))) { saison.refus['réouverture'] = (saison.refus['réouverture'] || 0) + 1; return rouvrir(etatAvant); }
      if (aff?.etape !== 3) { (saison.refus[String(r.error || 'club vendeur').slice(0, 70)] ??= 0, saison.refus[String(r.error || 'club vendeur').slice(0, 70)]++); continue; }
    }
    const r = jeu.brut('nego_ouvrir', { playerId: x.id, kind: 'recruit', ...(aff ? { id: aff.id } : {}) }), s = r.ok ? jeu.brut('nego_signer', { cle: 'recruit:' + x.id }) : r;
    if (s.ok) { saison.recrues.push([semaine, fam, Math.round(x.note * 10) / 10, aff ? x.fee : 0]); model = jeu.regler(s.model); return; }
    const k = String(s.error).replace(/^.*erreur d’origine : /u, "").slice(0, 90); saison.refus[k] = (saison.refus[k] || 0) + 1;
    if (/Simulation rapide arrêtée/u.test(String(s.error))) return rouvrir(etatAvant);
    if (r.ok) jeu.brut('nego_rompre', { cle: 'recruit:' + x.id });
  }
}

// Répétition des textes (30/12/2026) : lettres telles que le jeu les affiche, noms et chiffres neutralisés ; fil d'actualité
// (vingt dernières lignes gardées par le jeu : échantillon hebdomadaire) ; questions de conférence archivées.
const CLUBS_NOMS = lire('S.clubs.map(c=>c.name)').sort((a, b) => b.length - a.length);
const neutre = t => { let x = String(t || ''); for (const n of CLUBS_NOMS) if (x.includes(n)) x = x.split(n).join('[club]');
  return x.replace(/(?:\p{Lu}[\p{Ll}’'-]+ )+(?:(?:de|du|le|la|van|der) )?[\p{Lu}’'-]{2,}(?![\p{Ll}])/gu, '[nom]').replace(/(?<![\p{L}])(?!XV\b)[\p{Lu}’'-]{3,}(?![\p{L}])/gu, '[nom]').replace(/\d+(?:[.,   ]\d+)*/g, 'N').replace(/\s+/g, ' ').trim(); };
const LETTRES = `nativeSystems.domain('clubMail').project().mails.map(m=>[m.id+'|'+m.date,m.type,m.sujet,m.corps,m.expediteur])`;
const QUESTIONS = `(S.pressConference?.history||[]).map(h=>[h.season+'|'+h.week+'|'+h.id,h.id,h.questionText])`;
const textesVus = new Set();
function releverTextes(compter = true) {
  const T = saison && (saison.textes ||= { lettres: 0, types: {}, corps: {}, sujets: {}, phrases: {}, questions: {}, fil: {}, erreur: null });
  const plus = (o, k) => { if (k) o[k] = (o[k] || 0) + 1; };
  const neuf = k => { if (textesVus.has(k)) return false; textesVus.add(k); return compter; };
  try {
    for (const [k, type, sujet, corps] of lire(LETTRES)) if (neuf('m' + k)) { T.lettres++; plus(T.types, type); plus(T.sujets, type + ' · ' + neutre(sujet)); plus(T.corps, type + ' · ' + neutre(corps));
      for (const ph of String(corps).split(/\n+|(?<=[.!?»])\s+(?=[\p{Lu}«])/u)) { const n = neutre(ph); if (n.split(' ').length >= 4) plus(T.phrases, n); } }
    for (const [k, id, texte] of lire(QUESTIONS)) if (neuf('q' + k)) plus(T.questions, neutre(texte || id));
    for (const l of lire('(S.news||[]).map(String)')) if (neuf('n' + l)) plus(T.fil, neutre(l).slice(0, 220));
  } catch (e) { if (T) T.erreur ||= String(e.message).slice(0, 300); }
}

const rapport = { graine: GRAINE, club: CLUB, regles: lire('{renvoi:!!S.renvoi,officielles:!!S.reglesOfficielles,joker:!!S.jokerMedical,feuille:S.manager.delegation.feuille,contrats:S.manager.delegation.contracts??null,difficulte:S.difficulty}'), saisons: [] };
const t0 = Date.now();
let avant = lire(JOUEURS), saison, niveaux, matchsLus = 0, tSemaine = Date.now();
const etat = () => {
  const j = lire(JOUEURS), s = lire(SEMAINE), blesses = {}, effectif = {};
  for (const [id, x] of Object.entries(j)) {
    const a = avant[id];
    if (x[0] >= 0) { effectif[x[0]] = (effectif[x[0]] || 0) + 1; if (x[4] > 0) blesses[x[0]] = (blesses[x[0]] || 0) + 1; }
    // Nouvelle blessure : valide au relevé précédent, blessé maintenant ; ou blessé et reparti pour nettement plus long.
    if (x[4] > 0 && x[0] >= 0 && a && a[4] === 0) (saison.blessures[x[0]] ||= []).push(x[4]);
    if (a && a[0] !== x[0]) saison.mouvements[a[0] < 0 ? 'libreVersClub' : x[0] < 0 ? 'clubVersLibre' : 'clubVersClub']++;
  }
  avant = j;
  releverTextes();
  s.blesses = blesses; Object.assign(s, lire(VIE)); s.ms = Date.now() - tSemaine; tSemaine = Date.now();
  for (const h of lire(`S.history.slice(${matchsLus}).map(h=>[h.competitionId??null,h.phase??null,h.pair,h.score,h.neutral?1:0,h.winner??null])`)) { matchsLus++; saison.matchs.push([...h, niveaux[h[2][0]], niveaux[h[2][1]]]); }
  niveaux = lire(NIVEAUX);
  for (const m of lire('(S.clubMail?.mails||[]).map(m=>[m.id,m.type])')) if (!courriersVus.has(m[0])) { courriersVus.add(m[0]); saison.courriers[m[1]] = (saison.courriers[m[1]] || 0) + 1; }
  // Ce que le conseil voit à l'ouverture de la semaine (premier relevé seulement), pour scripts/rejeu-renvois.cjs.
  if (saison.semaines.at(-1)?.semaine !== s.semaine) (saison.lundis ||= []).push(lire(CONSEIL));
  if (saison.semaines.at(-1)?.semaine !== s.semaine) saison.semaines.push(s); else saison.semaines[saison.semaines.length - 1] = s;
  if (!saison.libres.some(l => l.date.slice(0, 7) === s.date.slice(0, 7))) saison.libres.push(lire(LIBRES)); // une fois par mois
};
const ecrire = () => { if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport)); };
const courriersVus = new Set();
releverTextes(false); // reprise : ce qui est déjà là a été compté
process.on('uncaughtException', e => { rapport.erreur = { saison: saison?.saison, semaine: run('S.worldMode.week'), date: run('CDWorldCareer.calendarToday(S)'), message: String(e.stack || e).slice(0, 1500) }; ecrire(); console.error(e); process.exit(1); });
for (let n = N1; n < N1 + SAISONS; n++) {
  saison = { saison: n, blessures: {}, matchs: [], courriers: {}, recrues: [], refus: {}, poidsDebut: poids(), mouvements: { libreVersClub: 0, clubVersLibre: 0, clubVersClub: 0 }, semaines: [], libres: [lire(LIBRES)], debut: lire(CLUBS), objectifs: lire('S.nativeBoardCalendar?.objectives??[]') };
  rapport.saisons.push(saison);
  const joueursDebut = lire(JOUEURS); avant = joueursDebut; niveaux = lire(NIVEAUX); matchsLus = 0; tSemaine = Date.now();
  let semaine = run('S.worldMode.week');
  for (let garde = 0; garde < 500 && run('S.phase') !== 'ended' && semaine < SEMAINES && Date.now() - T0 < MINUTES * 60000; garde++) {
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') break;
    // Renvoyé : le manager de test prend le premier poste proposé.
    const poste = run("S.national?.role?.club===false") ? run("(S.clubMail?.mails||[]).find(m=>m.type==='renvoi_poste'&&m.status==='nouveau')?.id??null") : null;
    if (poste) { const q = jeu.brut('club_mail_reply', { id: poste, choice: 'prendre_poste' }); (saison.postes ||= []).push([semaine, q.ok ? 'pris' : String(q.error).slice(0, 120)]); if (q.ok) model = jeu.regler(q.model); }
    if (!saison.matchs.some(m => m[1] === 'league' && m[2].includes(run('S.club'))) && model.meta.calendarCadence?.matchReady && model.next) saison.condition = lire(CONDITION); // la dernière relevée est celle de la 1re journée
    if (model.meta.calendarCadence?.matchReady && model.next) model = jouerLeMatch(jeu, model);
    else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    sonder(); if (CONTROLE) controler();
    const w = run('S.worldMode.week');
    if (w !== semaine) { semaine = w; etat(); if (CONTROLE) { releverMemoire(w); garderEtat('recent'); } if (RECRUTE) { model = jeu.regler(model); recruter(w); } if (w % 5 === 0) process.stderr.write(`g${GRAINE} c${CLUB} s${n} sem. ${w}, ${Math.round((Date.now() - t0) / 1000)} s\n`); }
  }
  etat();
  saison.fin = lire(CLUBS); saison.poidsFin = poids(); saison.renvoi = lire('S.renvoi??null'); saison.bilans = lire('(S.careerManagement?.boardHistory||[]).map(b=>[b.season,b.round,b.before??null,b.after??null])');
  saison.directions = lire('S.clubDirections?.tally??null'); saison.blessuresClubJoue = lire('S.blessuresSaison??null');
  saison.notes = lire('__notes'); saison.hdm = lire('__hdm'); run('__notes.forEach(t=>t.fill(0));__hdm.fill(0);0');
  const joueursFin = lire(JOUEURS); saison.sonde1 = lire(SONDE.LIRE); ecrire();
  if (run('S.phase') !== 'ended') { saison.incomplete = true; ecrire(); break; }
  model = jeu.regler(jeu.call('snapshot')); // conférence ou rendez-vous né avec la fin de saison
  // Intersaison jour par jour, jusqu'au jour où « Nouvelle saison » s'ouvre (le modèle réduit ne porte pas ce bouton).
  for (let j = 0; j < 120 && run('S.national.career.date<(CDReprise.jourOuverture(S)??CDWorldCareer.nextOpening(S))'); j++) { model = jeu.regler(jeu.call('advance_day', { fromDate: run('S.national.career.date') })); if (CONTROLE) controler(); if (j % 7 === 6) releverTextes(); }
  releverTextes();
  // État juste avant « Nouvelle saison » : --depuis le reprend pour rejouer la même bascule avec d'autres règles.
  if (ETATS) { fs.mkdirSync(ETATS, { recursive: true }); fs.writeFileSync(path.join(ETATS, `g${GRAINE}-c${CLUB}-s${n}-avant.br`), zlib.brotliCompressSync(JSON.stringify({ ...jeu.bridge.vm.etat(), postesDepart, dernierAchat }), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5, [zlib.constants.BROTLI_PARAM_LGWIN]: 24 } })); }
  saison.sonde2 = lire(SONDE.LIRE); saison.avantBascule = lire(CLUBS); sonder();
  model = jeu.regler(jeu.call('next_season', { confirmed: true })); saison.sonde3 = lire(SONDE.LIRE); sonder();
  saison.apresBascule = lire(CLUBS); saison.libres.push(lire(LIBRES));
  const apres = lire(JOUEURS); saison.joueurs = [joueursDebut, joueursFin, apres].map(o => Object.entries(o).map(([id, x]) => [id, x[0], x[1], x[2], x[3], x[5]]));
  saison.bascule = { libreVersClub: 0, clubVersLibre: 0, clubVersClub: 0, partis: 0, nouveaux: 0 };
  for (const [id, a] of Object.entries(joueursFin)) { const x = apres[id]; if (!x) saison.bascule.partis++; else if (a[0] !== x[0]) saison.bascule[a[0] < 0 ? 'libreVersClub' : x[0] < 0 ? 'clubVersLibre' : 'clubVersClub']++; }
  saison.bascule.nouveaux = Object.keys(apres).filter(id => !joueursFin[id]).length;
  // Progression : joueurs présents au début de la saison et après la bascule ; âge au début de la saison.
  saison.ages = {}; // âge → [joueurs, note avant, note en fin de saison, note après la bascule] (sommes)
  for (const [id, x] of Object.entries(joueursDebut)) if (apres[id] && joueursFin[id] && x[0] >= 0) { const a = saison.ages[x[3]] ||= [0, 0, 0, 0]; a[0]++; a[1] += x[1]; a[2] += joueursFin[id][1]; a[3] += apres[id][1]; }
  // Répartition des notes au poste, joueurs en club : [90 et plus, 85-89, 80-84, 75-79].
  const bandes = v => [[90, 999], [85, 90], [80, 85], [75, 80]].map(([a, b]) => v.filter(x => x[1] >= a && x[1] < b).length);
  saison.repartition = { avant: bandes(Object.values(joueursDebut).filter(x => x[0] >= 0)), apres: bandes(Object.values(apres).filter(x => x[0] >= 0)) };
  const debut = Object.values(joueursDebut).filter(x => x[0] >= 0), fin = Object.values(apres).filter(x => x[0] >= 0), moyenne = v => v.reduce((a, b) => a + b, 0) / v.length;
  saison.monde = { avant: { n: debut.length, note: moyenne(debut.map(x => x[1])), age: moyenne(debut.map(x => x[3])), n80: debut.filter(x => x[1] >= 80).length, n85: debut.filter(x => x[1] >= 85).length }, apres: { n: fin.length, note: moyenne(fin.map(x => x[1])), age: moyenne(fin.map(x => x[3])), n80: fin.filter(x => x[1] >= 80).length, n85: fin.filter(x => x[1] >= 85).length } };
  saison.palmares = lire('(y=>({champions:y.champions,standings:y.standings,movement:y.movement,nationale:y.nationale?.movement??null,japan:y.japan?.movement??null}))(S.worldMode.yearbook.at(-1))');
  // Joueurs apparus depuis le début de la saison : [club, note, âge, potentiel].
  saison.arrives = Object.entries(apres).filter(([id, x]) => !joueursDebut[id] && x[0] >= 0).map(([, x]) => [x[0], x[1], x[3], x[5]]);
  saison.retires = Object.entries(joueursDebut).filter(([id, x]) => !apres[id] && x[0] >= 0).map(([, x]) => [x[0], x[1], x[3]]);
  if (ETATS) { fs.mkdirSync(ETATS, { recursive: true }); fs.writeFileSync(path.join(ETATS, `g${GRAINE}-c${CLUB}-s${n + 1}.br`), zlib.brotliCompressSync(JSON.stringify({ ...jeu.bridge.vm.etat(), postesDepart, dernierAchat }), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9, [zlib.constants.BROTLI_PARAM_LGWIN]: 24 } })); }
  saison.minutes = Math.round((Date.now() - t0) / 60000); ecrire();
  console.log(`graine ${GRAINE} club ${CLUB} saison ${n} : ${saison.minutes} min, confiance ${saison.semaines.at(-1).trust}, renvois ${saison.renvoi?.renvois?.length ?? '-'}`);
}
ecrire();
jeu.fermer();
