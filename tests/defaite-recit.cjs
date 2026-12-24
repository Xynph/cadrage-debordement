'use strict';
// Une défaite laisse une histoire (19/12/2026) : après une défaite marquante (derby, au bout du suspense, lourde, joueur
// blessé dans le match, 2e de suite), UN mot du vestiaire ou du staff tiré des faits du match et un souvenir dans la mémoire
// du club ; une seule fois par défaite, jamais sur une victoire ni sur un petit revers. Carrière Monde ; le match est posé
// dans S.history et les fiches de match (comme point-de-crise.cjs), puis le courrier du lendemain est reçu comme en jeu.
// Sans le marqueur `defaiteRecit` (ancien journal) : rien n'est écrit, le rejeu d'une ancienne carrière reste identique.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');

const JOUR = 86400000;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * JOUR).toISOString().slice(0, 10);
const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const GENRES = ['rival', 'suspense', 'lourde', 'blessure', 'serie'];

const partie = fn => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    jeu.brut('set_delegation', { key: 'feuille', mode: 'manuel' });
    const c = json(jeu, `(()=>{const lid=CDWorldCareer.leagueId(S);const adv=(S.worldMode.leagues[lid].members||[]).map(Number).filter(x=>x!==S.club);
      if(!S.lineup.slice(0,15).every(Boolean))autoLineup();return {aujourdhui:CDWorldCareer.calendarToday(S),adv,xv:S.lineup.slice(0,15)};})()`);
    vm(jeu, 'S.clubs[S.club].players.forEach(p=>{p.condition=95;});S.morale=75');
    vm(jeu, `nativeSystems.domain('clubMail').recevoir(S,'${plus(c.aujourdhui, -40)}')`);
    return fn(jeu, c);
  } finally { jeu.fermer(); }
};

let numero = 0;
function jouer(jeu, c, { date, adv, us, them }) {
  const id = 'recit-' + (++numero), semaine = numero;
  const st = { possession: 50, territory: 50, scrums: 8, scrumsWon: 6, lineouts: 10, lineoutsWon: 8, lineoutThrows: 10, penalties: 8, yellows: 0, conversions: 0, conversionAttempts: 0, goals: 0, goalAttempts: 0 };
  vm(jeu, `(()=>{const xv=${JSON.stringify(c.xv)},adv=${adv};
    S.history.push({pair:[S.club,adv],score:[${us},${them}],tries:[0,0],stats:[${JSON.stringify(st)},${JSON.stringify(st)}],fixtureId:'${id}',competitionId:'elite',leagueId:'elite',season:S.season,round:${semaine},week:${semaine},date:'${date}',phase:'league'});
    S.matchNotes=S.matchNotes||{version:2,saison:S.season,joueurs:{},detail:{},passees:{},confiance:{},semaine:null,recompenses:[],dernier:null,reg:{},regJ:{},equipes:{},saisons:[]};const d=S.matchNotes.detail;
    xv.forEach((pid,i)=>{(d[pid]=d[pid]||[]).push([${semaine},adv,'elite',80,60,0,8,20,0,5,5,0,1,0,0,0,0,0,0,${us},${them}]);});})()`);
  return id;
}
const recevoir = (jeu, d) => vm(jeu, `nativeSystems.domain('clubMail').recevoir(S,'${d}')`);
const snap = jeu => jeu.call('snapshot').clubLife;
const recits = jeu => snap(jeu).clubMail.mails.filter(m => m.type === 'defaite_recit');
const souvenirs = jeu => snap(jeu).memoireClub?.souvenirs || [];

test('Données : plusieurs textes par fil, expéditeur nommé, aucune réponse, aucun chiffre caché', () => {
  const t = DATA.types.defaite_recit;
  assert.equal(t.nature, 'info');
  assert.deepEqual(t.reponses, []);
  for (const g of GENRES) {
    const l = t.formulations.filter(x => x.genre === g);
    assert.ok(l.length >= 3, g + ' : au moins trois textes');
    for (const x of l) {
      assert.ok(x.expediteur && x.sujet && x.corps);
      assert.doesNotMatch(x.corps + x.sujet, /fictif|test|\/100|\d{2,} ?%/i, 'ni mot hors jeu ni chiffre caché');
    }
  }
  const toutes = t.formulations.map(x => x.sujet);
  assert.equal(new Set(toutes).size, toutes.length, 'sujets tous différents');
});

test('Défaite lourde : un mot du capitaine et un souvenir, une seule fois, rien sur une victoire', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  // Victoire et nul : rien.
  jouer(jeu, c, { date: plus(j0, -30), adv: c.adv[0], us: 40, them: 10 });
  jouer(jeu, c, { date: plus(j0, -25), adv: c.adv[1], us: 20, them: 20 });
  recevoir(jeu, plus(j0, -24));
  assert.equal(recits(jeu).length, 0, 'victoire ou nul : aucun récit');
  assert.equal(souvenirs(jeu).length, 0);
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[2], us: 6, them: 41 });
  recevoir(jeu, j0);
  const l = recits(jeu);
  assert.equal(l.length, 1);
  assert.equal(l[0].recit.genre, 'lourde');
  assert.equal(l[0].recit.role, 'capitaine');
  assert.equal(l[0].status, 'info');
  assert.deepEqual(l[0].reponses, []);
  assert.match(l[0].corps, /6-41/);
  assert.ok(l[0].expediteur.endsWith('capitaine'));
  assert.doesNotMatch(l[0].sujet + l[0].corps, /\{|undefined/);
  const sv = souvenirs(jeu);
  assert.equal(sv.length, 1);
  assert.equal(sv[0].genre, 'lourde');
  assert.equal(sv[0].libelle, 'Une soirée à oublier');
  assert.equal(sv[0].pour, 6);
  assert.equal(sv[0].contre, 41);
  assert.equal(sv[0].adversaire.id, c.adv[2]);
  assert.ok(sv[0].adversaire.nom);
  // Une seule fois par défaite : rejouer la réception et les jours suivants n'ajoute rien.
  recevoir(jeu, j0); recevoir(jeu, plus(j0, 1)); recevoir(jeu, plus(j0, 2));
  assert.equal(recits(jeu).length, 1);
  assert.equal(souvenirs(jeu).length, 1);
}));

test('Le soir même du match : le récit arrive tout de suite (observe), une seule fois, sans doublon le lendemain', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  vm(jeu, 'delete S.preseason');
  vm(jeu, `nativeSystems.domain('clubMail').recevoir(S,'${j0}')`);
  jouer(jeu, c, { date: j0, adv: c.adv[0], us: 6, them: 41 });
  vm(jeu, "nativeSystems.domain('clubMail').observe('advance_day')");
  const l = recits(jeu);
  assert.equal(l.length, 1);
  assert.equal(l[0].date, j0);
  assert.equal(souvenirs(jeu).length, 1);
  vm(jeu, "nativeSystems.domain('clubMail').observe('advance_day')");
  recevoir(jeu, plus(j0, 1));
  assert.equal(recits(jeu).length, 1);
  assert.equal(souvenirs(jeu).length, 1);
}));

test('Au bout du suspense : le jeune resté en jeu écrit ; sans jeune, le capitaine', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  vm(jeu, `S.clubs[S.club].players.forEach(p=>{p.age=28;});S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[10])}).age=20`);
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[0], us: 23, them: 25 });
  recevoir(jeu, j0);
  const [m] = recits(jeu);
  assert.equal(m.recit.genre, 'suspense');
  assert.equal(m.recit.role, 'jeune');
  assert.equal(m.joueur, c.xv[10]);
  assert.equal(m.ecran, 'parcours', 'lien vers la fiche du jeune');
  const nom = vm(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[10])}).name`);
  assert.equal(m.expediteur, nom);
  assert.equal(souvenirs(jeu)[0].joueur.id, c.xv[10]);
}));

test('Défaite ordinaire (écart moyen, personne de blessé, pas de série) : aucun récit', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[0], us: 12, them: 22 });
  recevoir(jeu, j0);
  assert.equal(recits(jeu).length, 0);
  assert.equal(souvenirs(jeu).length, 0);
}));

test('Joueur blessé dans le match : le service médical écrit, lien vers sa fiche', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[0], us: 12, them: 22 });
  vm(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[3])}).injury=3`);
  recevoir(jeu, j0);
  const [m] = recits(jeu);
  assert.equal(m.recit.genre, 'blessure');
  assert.equal(m.expediteur, 'Le service médical');
  assert.equal(m.joueur, c.xv[3]);
  assert.equal(m.ecran, 'parcours');
  assert.match(m.corps, new RegExp(m.recit.joueur.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
}));

test('Derby perdu : fil « rival », souvenir à rendre', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  vm(jeu, 'globalThis.isDerby=()=>true');
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[0], us: 12, them: 22 });
  recevoir(jeu, j0);
  const [m] = recits(jeu);
  assert.equal(m.recit.genre, 'rival');
  assert.equal(m.ecran, 'histoire', 'lien vers l’Histoire du club');
  assert.equal(souvenirs(jeu)[0].genre, 'rival');
}));

test('Deuxième défaite de suite : fil « série » ; au plus un récit tous les six jours', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  jouer(jeu, c, { date: plus(j0, -9), adv: c.adv[0], us: 12, them: 22 });
  jouer(jeu, c, { date: plus(j0, -2), adv: c.adv[1], us: 10, them: 20 });
  recevoir(jeu, plus(j0, -1));
  const [m] = recits(jeu);
  assert.equal(m.recit.genre, 'serie');
  // Une lourde défaite quatre jours plus tard : trop tôt, elle n'écrit pas.
  vm(jeu, `S.history.push({...S.history[S.history.length-1],fixtureId:'recit-x',date:'${plus(j0, 2)}',score:[S.history[S.history.length-1].score[0]-9,S.history[S.history.length-1].score[1]+30]});`);
  recevoir(jeu, plus(j0, 3));
  assert.equal(recits(jeu).length, 1, 'intervalle respecté');
}));

test('3e défaite de suite : le point de crise garde la main, le souvenir seul est écrit', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui;
  jouer(jeu, c, { date: plus(j0, -22), adv: c.adv[0], us: 10, them: 20 });
  jouer(jeu, c, { date: plus(j0, -15), adv: c.adv[1], us: 13, them: 25 });
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[2], us: 6, them: 41 });
  recevoir(jeu, j0);
  assert.equal(snap(jeu).clubMail.mails.filter(m => m.type === 'point_crise').length, 1);
  assert.equal(recits(jeu).length, 0, 'pas de second courrier le même jour');
  assert.equal(souvenirs(jeu).length, 1);
}));

// Plafond du jour (marque plafondRecit, 21/12/2026) et décision de Léo du 22/12/2026 (« on peut retirer la limite ») : la
// réception est rejouée sur des copies de la carrière, avec et sans le marqueur S.courrierSansLimite des carrières nouvelles.
test('Boîte du jour déjà pleine : le récit attend le lendemain ; carrière sans limite de courriers, il arrive le jour même', { timeout: 600000 }, () => partie((jeu, c) => {
  const j0 = c.aujourdhui, demain = plus(j0, 1);
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[2], us: 6, them: 41 });
  vm(jeu, `(()=>{const st=S.clubMail;for(let n=st.mails.filter(m=>m.date==='${j0}').length;n<${DATA.cadence.maxParJour};n++)
    st.mails.push({id:'mail-'+(++st.seq),type:'meteo',date:'${j0}',f:0,vars:{},player:null,status:'info',choice:null});})()`);
  const essai = (marque, jours) => json(jeu, `(()=>{const x=JSON.parse(JSON.stringify(S));${marque ? 'x.courrierSansLimite={version:1};' : ''}
    for(const d of ${JSON.stringify(jours)})nativeSystems.domain('clubMail').recevoir(x,d);
    return x.clubMail.mails.filter(m=>m.type==='defaite_recit').map(m=>m.date);})()`);
  assert.deepEqual(essai(false, [j0]), [], 'boîte pleine : pas de récit ce jour-là');
  assert.deepEqual(essai(false, [j0, demain]), [demain], 'il arrive le lendemain');
  assert.deepEqual(essai(true, [j0]), [j0], 'carrière sans limite : le jour même');
  assert.deepEqual(essai(true, [j0, demain]), [j0], 'une seule fois');
}));

test('Sans le marqueur defaiteRecit (ancien journal) : rien d’écrit ; la marque entre dans le journal', { timeout: 600000 }, () => partie((jeu, c) => {
  vm(jeu, 'globalThis.nativeAncienDefaiteRecit=true');
  const j0 = c.aujourdhui;
  jouer(jeu, c, { date: plus(j0, -1), adv: c.adv[0], us: 6, them: 41 });
  recevoir(jeu, j0);
  assert.equal(recits(jeu).length, 0);
  assert.equal(json(jeu, 'S.memoireClub===undefined'), true, 'aucune mémoire écrite');
  assert.doesNotMatch(vm(jeu, 'JSON.stringify(S.clubMail)'), /defaite_recit/);
  const worker = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/engine/worker.cjs'), 'utf8');
  assert.equal(worker.match(/defaiteRecit:true/g)?.length, 2, 'marque écrite pour les commandes et pour les jours avancés');
  assert.ok(require('../native/engine/journal-marques.cjs').MARQUES.some(m => m.ancien === 'nativeAncienDefaiteRecit' && m.marque === 'defaiteRecit'), 'marque au registre du rejeu');
  assert.match(worker, /journalMarques\.remettre\(ctx\)/);
}));
