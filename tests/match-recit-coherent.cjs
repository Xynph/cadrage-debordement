'use strict';
// Récit du match cohérent (audit du journal sur 150 matchs, 25/11/2026) : ce que le joueur lit doit suivre ce qui se passe.
//  1. un « avantage sur en-avant » suit toujours un en-avant raconté, commis par l'autre équipe ;
//  2. une faute commise pendant l'avantage de l'adversaire n'est plus annoncée comme une pénalité : on revient à la
//     première faute, et le bénéficiaire annoncé est celui qui tape ;
//  3. le buteur est un joueur d'arrière (jamais un pilier ni un talonneur ; le demi de mêlée seulement à défaut) ;
//  4. une course arrêtée qui rend le ballon raconte qui est arrêté ;
//  5. un renvoi repris par l'équipe qui l'a botté est dit « renvoi court », pas une réception ordinaire.
//  6. les mètres d’une course sont ceux du terrain, racontés comme une séquence au-delà d’un contact, avec variété.
// Les matchs sont joués par le vrai moteur (carrière Monde, comme scripts/stats-match-validation.cjs).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { worldYouth } = require('./helpers/youth-world-harness.cjs');

const NOMBRE = Number(process.env.CD_RECIT_MATCHS) || 36;

function simuler(nombre) {
  const matchs = [];
  for (let monde = 0; matchs.length < nombre; monde++) {
    const t = worldYouth({ seed: 827381 + monde * 101, club: monde * 7 });
    const total = Number(t.run('CDWorldCareer.fixtures(S).length'));
    for (let i = 0; i < 42 && matchs.length < nombre; i++) {
      const k = matchs.length;
      matchs.push(JSON.parse(t.run(`(()=>{const f=CDWorldCareer.fixtures(S)[${i % total}];const pair=[f.homeId,f.awayId];for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
      S.club=pair[0];const l=createRugbyMatch(pair,null,false);for(let n=0;!l.finished;n++){if(n>4000)throw Error('boucle');l.paused=false;advanceRugby(l)}
      const joueurs={};for(const ci of pair)for(const p of S.clubs[ci].players)joueurs[p.id]={name:p.name,fam:p.fam,pos:p.pos};
      return JSON.stringify({k:${k},events:l.events,score:l.score,stats:l.stats,joueurs,abbr:pair.map(ci=>S.clubs[ci].abbr)});})()`)));
    }
  }
  return matchs;
}

const BRUIT = new Set(['card', 'sub', 'tactic', 'message']);
const avant = (ev, j, ok) => { for (let p = j - 1; p >= 0; p--) if (!BRUIT.has(ev[p].type) && ok(ev[p], p)) return ev[p]; else if (!BRUIT.has(ev[p].type)) return null; return null; };

let matchs = null;
const jouer = () => matchs || (matchs = simuler(NOMBRE));

test('« Avantage sur en-avant » : l’en-avant est raconté juste avant, par l’autre équipe', { timeout: 1800000 }, () => {
  let avantages = 0; const fautes = [];
  for (const m of jouer()) m.events.forEach((e, j) => {
    const a = /^Avantage sur en-avant pour (\S+)\./.exec(e.text);
    if (!a) return;
    avantages++;
    const prec = avant(m.events, j, () => true);
    const ok = prec && prec.scene && prec.scene.kind === 'hand-fault' && /en-avant/.test(prec.text) && !prec.text.startsWith(a[1] + ' ');
    if (!ok) fautes.push(`match ${m.k} [${j}] ${e.text} <- ${prec ? prec.text : 'rien'}`);
  });
  // Le récit suit ce qui arrive : la faute dit seulement la faute, puis vient l’avantage, le retour à la mêlée ou la mêlée.
  const incoherents = []; let racontes = 0;
  for (const m of jouer()) m.events.forEach((e, j) => {
    if (!(e.type === 'play' && e.scene.kind === 'hand-fault')) return;
    racontes++;
    let q = j + 1; while (q < m.events.length && BRUIT.has(m.events[q].type)) q++;
    const suite = m.events[q]; if (!suite) return;
    const promet = /laisse jouer/.test(e.text) && !/^Avantage sur (en-avant|passe en avant)/.test(suite.text); // promettre un avantage que la ligne suivante annule
    const ok = !promet && (/ : introduction adverse.$/.test(e.text) ? /prépare la mêlée|^Mi-temps|^Coup de sifflet final/.test(suite.text) : /^(Avantage sur (en-avant|passe en avant)|Aucun avantage obtenu : retour à la mêlée)/.test(suite.text) || suite.text === `Aucun avantage obtenu : retour à la pénalité pour ${m.abbr[e.scene.team]}.`);
    if (!ok) incoherents.push(`match ${m.k} [${j}] ${e.text} -> ${suite.text}`);
  });
  assert.ok(racontes >= 100, `assez d’en-avants racontés (${racontes})`);
  assert.deepEqual(incoherents.slice(0, 5), [], `${incoherents.length}/${racontes} en-avants suivis d’une ligne incohérente`);
  assert.ok(avantages >= 20, `assez d’avantages observés (${avantages})`);
  assert.deepEqual(fautes.slice(0, 5), [], `${fautes.length}/${avantages} avantages sur en-avant sans en-avant raconté`);
});

test('Faute pendant l’avantage : retour à la première faute, jamais de pénalité annoncée au mauvais camp', { timeout: 1800000 }, () => {
  let retours = 0; const fautes = [];
  for (const m of jouer()) {
    m.events.forEach((e, j) => {
      const r = /^Aucun avantage obtenu : retour à la pénalité pour (\S+)\./.exec(e.text);
      if (!r) return;
      retours++;
      // La dernière pénalité annoncée avant ce retour doit être celle de l’équipe qui reprend l’avantage.
      let p = j - 1; while (p >= 0 && !(m.events[p].type === 'penalty' && !/pendant son avantage/.test(m.events[p].text))) p--;
      const ann = p >= 0 ? /Pénalité pour (\S+?)[ .]/.exec(m.events[p].text + ' ') : null;
      const benef = p >= 0 ? m.abbr[m.events[p].scene.team] : null;
      if (p < 0 || benef !== r[1] || (ann && ann[1] !== r[1])) fautes.push(`match ${m.k} [${p}-${j}] ${p >= 0 ? m.events[p].text : '?'} / ${e.text}`);
    });
    // Les fautes de la feuille sont toujours celles du journal.
    for (const side of [0, 1]) {
      const journal = m.events.filter(e => e.type === 'penalty' && e.scene.team === 1 - side).length;
      assert.equal(m.stats[side].penalties, journal, `match ${m.k} équipe ${side} : pénalités de la feuille et du journal`);
    }
  }
  // Loi 7 : faute ordinaire de l’équipe qui a l’avantage = retour à la faute initiale, pénalité pour elle, sans carton ;
  // jeu déloyal sanctionné (carton) = pénalité maintenue contre elle, jamais de retour à la pénalité pour l’équipe carton.
  let sousAvantage = 0, cartons = 0; const loi = [];
  for (const m of jouer()) m.events.forEach((e, j) => {
    if (e.type === 'penalty' && / pendant son avantage : retour à la faute initiale de /.test(e.text)) {
      sousAvantage++;
      const club = m.abbr[1 - e.scene.team];
      const dit = /, (mêlée|pénalité) pour (\S+)\.$/.exec(e.text);
      let q = j + 1; while (q < m.events.length && BRUIT.has(m.events[q].type)) q++;
      const suite = (m.events[q] || {}).text || '';
      // La sanction annoncée est celle de la faute initiale, la phase jouée est la même, sans seconde phrase d’avantage.
      const ok = dit && dit[2] === club && !/^Aucun avantage obtenu/.test(suite) && (dit[1] === 'mêlée' ? suite.startsWith(`${club} prépare la mêlée`) : !/prépare la mêlée/.test(suite));
      if (!ok) loi.push(`match ${m.k} [${j}] ${e.text} -> ${suite}`);
      if (m.events[j + 1] && m.events[j + 1].type === 'card') loi.push(`match ${m.k} [${j}] carton sur une faute racontée sans sanction`);
    } else if (e.type === 'penalty' && m.events[j + 1] && m.events[j + 1].type === 'card') {
      cartons++;
      const fautif = m.abbr[1 - e.scene.team], apres = m.events[j + 2];
      if (apres && apres.text === `Aucun avantage obtenu : retour à la pénalité pour ${fautif}.`) loi.push(`match ${m.k} [${j}] carton puis pénalité rendue à l’équipe sanctionnée : ${e.text}`);
    }
  });
  assert.ok(sousAvantage >= 20 && cartons >= 20, `assez de cas observés (${sousAvantage} sous avantage, ${cartons} cartons)`);
  assert.deepEqual(loi.slice(0, 5), [], `${loi.length} cas contraires à la loi de l’avantage`);
  assert.ok(retours >= 20, `assez de retours d’avantage observés (${retours})`);
  assert.deepEqual(fautes.slice(0, 5), [], `${fautes.length}/${retours} retours à la pénalité contredits par la pénalité annoncée juste avant`);
});

test('Buteur : jamais un avant, le demi de mêlée seulement à défaut', { timeout: 1800000 }, () => {
  // Cas construit : un pilier très fort au pied, un demi de mêlée meilleur que l’ouvreur, un ouvreur moyen.
  const t = worldYouth({ seed: 827381, club: 0 });
  const r = JSON.parse(t.run(`(()=>{
    const c=S.clubs[S.club],on=[0,4,5,6].map(fam=>c.players.find(p=>p.fam===fam));
    const pick=fam=>on.find(p=>p.fam===fam);
    const pilier=pick(0),demi=pick(4),ouvreur=pick(5),ailier=pick(6);
    for(const p of on)p.skills.goal=30;
    pilier.skills.goal=99;demi.skills.goal=90;ouvreur.skills.goal=55;ailier.skills.goal=40;
    const choisi=chooseScorer(c,on.map(p=>p.id));
    const sans=on.filter(p=>p.fam<=4);const aDefaut=chooseScorer(c,sans.map(p=>p.id));
    return JSON.stringify({choisi:choisi.id,ouvreur:ouvreur.id,pilier:pilier.id,demi:demi.id,aDefaut:aDefaut.id,demiFam:demi.fam});})()`));
  assert.equal(r.choisi, r.ouvreur, 'avec des arrières sur le terrain, le buteur est un arrière (pas le pilier, pas le demi de mêlée)');
  assert.equal(r.aDefaut, r.demi, 'sans arrière, le demi de mêlée passe avant les avants');
  // Sur les matchs joués : aucun pilier ou talonneur, et peu de demis de mêlée, parmi les tireurs au but.
  let tirs = 0, avants = 0; const exemples = [];
  for (const m of jouer()) for (const e of m.events) {
    if (e.type !== 'goal' && e.type !== 'miss') continue;
    tirs++;
    const p = m.joueurs[e.scene.actor];
    if (p && p.fam <= 3) { avants++; exemples.push(`match ${m.k} ${e.text}`); }
  }
  assert.ok(tirs >= 40, `assez de tirs au but observés (${tirs})`);
  assert.deepEqual(exemples.slice(0, 5), [], `${avants}/${tirs} tirs au but par un avant`);
});

test('Course arrêtée qui rend le ballon : on lit qui est arrêté', { timeout: 1800000 }, () => {
  let pertes = 0; const fautes = [];
  for (const m of jouer()) m.events.forEach((e, j) => {
    if (e.type !== 'turnover' || !/ après le plaquage pour /.test(e.text)) return;
    pertes++;
    if (!/ est arrêté /.test(e.text)) fautes.push(`match ${m.k} [${j}] ${e.text}`);
  });
  assert.ok(pertes >= 20, `assez de ballons rendus observés (${pertes})`);
  assert.deepEqual(fautes.slice(0, 5), [], `${fautes.length}/${pertes} récupérations sans la course racontée`);
});

test('Renvoi repris par l’équipe qui l’a botté : « renvoi court », pas une réception ordinaire', { timeout: 1800000 }, () => {
  let repris = 0, normaux = 0; const fautes = [];
  for (const m of jouer()) m.events.forEach((e, j) => {
    if (e.type !== 'play' || e.scene.kind !== 'reception') return;
    const p = avant(m.events, j, x => ['kickoff', 'drop22', 'goalLine'].includes(x.scene.kind));
    if (!p) return;
    if (p.scene.team === e.scene.team) { repris++; if (!/^Renvoi court/.test(e.text)) fautes.push(`match ${m.k} [${j}] ${e.text}`); }
    else { normaux++; if (/^Renvoi court/.test(e.text)) fautes.push(`match ${m.k} [${j}] réception adverse dite « renvoi court » : ${e.text}`); }
  });
  assert.ok(repris >= 5 && normaux >= 50, `assez de renvois observés (${repris} repris, ${normaux} normaux)`);
  assert.deepEqual(fautes.slice(0, 5), [], `${fautes.length} renvois mal racontés`);
});

// Une action du moteur dure une quarantaine de secondes : au-delà d'un contact, les mètres racontés sont ceux d'une
// séquence (temps de jeu, rucks, percée), jamais la course d'un seul joueur ; la distance dite est celle du terrain.
test('Courses : distance du terrain, séquence au-delà d’un contact, phrases variées', { timeout: 1800000 }, () => {
  let courtes = 0, longues = 0; const fautes = [], formes = new Set();
  for (const m of jouer()) m.events.forEach((e, j) => {
    if (e.type !== 'play' || e.scene.kind !== 'carry' || / relance et remonte | prend la défense de vitesse /.test(e.text)) return;
    const dite = /(\d+) mètres?/.exec(e.text), jouee = Math.round(Math.abs(e.scene.to.x - e.scene.from.x));
    if (!dite || Math.abs(Number(dite[1]) - jouee) > 1) fautes.push(`match ${m.k} [${j}] ${jouee} m joués : ${e.text}`);
    else if (Number(dite[1]) <= 7) courtes++;
    else {
      longues++;
      if (!/temps de jeu|rucks?\b|relaient|rebondit|insiste|[Rr]ucks?\b|[Pp]ercée|premier rideau|plaquage|Brèche/.test(e.text)) fautes.push(`match ${m.k} [${j}] course seule : ${e.text}`);
    }
    let forme = e.text.replace(/\d+/g, '#');
    for (const p of Object.values(m.joueurs)) forme = forme.split(p.name).join('@');
    for (const a of m.abbr) forme = forme.split(a).join('§');
    formes.add(forme.replace(/ (au près|au large|dans les 22 adverses)/g, '').replace(/(, la ligne est tout près|, la défense recule| ; l’essai se rapproche|, à portée de la ligne)/g, ''));
  });
  assert.ok(courtes >= 100 && longues >= 100, `assez de courses observées (${courtes} courtes, ${longues} longues)`);
  assert.deepEqual(fautes.slice(0, 5), [], `${fautes.length} courses mal racontées`);
  assert.ok(formes.size >= 18, `au moins 18 tournures de course (${formes.size})`);
});
