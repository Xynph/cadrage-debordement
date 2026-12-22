'use strict';
// Rôle promis au contrat sanctionné (native/engine/role-contrat.cjs, 22/12/2026) : carrières marquées S.rolesPromis seulement.
// 1. Règle pure : satisfaction, deux avertissements, demande de départ, retrait, réponses.
// 2. Carrière Monde : courriers reçus, réponses, prolongation refusée, sauvegarde ; sans la marque, rien ne change.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { factory } = require('../native/engine/role-contrat.cjs');
const M = require('./helpers/carriere-monde.cjs');
const R = factory();

const etat = (marque = true) => ({ season: 1, club: 0, round: 0, clubMail: { sent: {} }, economy: { listings: {} }, ...(marque ? { rolesPromis: { version: 1 } } : {}),
  clubs: [{ id: 0, name: 'Nous', players: [{ id: 'x', fam: 7, rating: 60, age: 27, contractEnd: 3, satisfaction: { score: 65, promise: null, history: [] }, roleContrat: { role: 'titulaire', saison: 1, fin: 3, club: 0 } }] }, { id: 1, name: 'Eux', players: [] }] });
function banc(marque) {
  const s = etat(marque), p = s.clubs[0].players[0];
  // Un match, puis le courrier du lendemain (comme la réception du club).
  const match = (minutes, courrier = true) => {
    s.round++; R.apresMatch({ pair: [0, 1], sheets: [{ minutes: { x: minutes } }, {}] }, s);
    if (courrier) for (const [i, type] of [[1, 'role_avertissement'], [2, 'role_ultimatum'], [3, 'role_depart']]) for (const c of R.courriersPromesse(i, s)) s.clubMail.sent[type + ':' + c.key] = '2026-09-01';
  };
  return { s, p, match, fois: (n, m) => { for (let i = 0; i < n; i++) match(m); } };
}

test('Deux avertissements puis la demande de départ', () => {
  const { s, p, match, fois } = banc();
  fois(2, 0);
  assert.equal(p.rolePromis, undefined, 'jugé dès trois matchs');
  assert.equal(p.satisfaction.score, 65);
  match(0); assert.equal(p.rolePromis.palier, 0); assert.equal(p.satisfaction.score, 63);
  match(0); assert.equal(p.rolePromis.palier, 1); assert.equal(R.courriersPromesse(1, s).length, 1);
  fois(3, 0); assert.equal(p.rolePromis.palier, 2);
  fois(2, 0); assert.equal(p.rolePromis.palier, 2); assert.equal(R.refusDepart('x'), '');
  match(0); assert.equal(p.rolePromis.palier, 3); assert.equal(p.rolePromis.depart, 'demande'); assert.equal(p.satisfaction.score, 49);
  assert.equal(R.tempsJeu(p, s).depart, 'demande');
  assert.equal(R.validate(s), true);
  // Il rejoue : la moyenne remonte, deux matchs « content » de suite et il retire sa demande.
  for (let i = 0; i < 12 && p.rolePromis?.depart; i++) match(80);
  assert.equal(p.rolePromis.depart, undefined);
  assert.equal(R.courriersPromesse('retire', s).length, 1);
  assert.equal(R.validate(s), true);
});

test('Six joueurs négligés ensemble : six demandes de départ, un courrier par joueur', () => {
  const s = etat(), modele = s.clubs[0].players[0];
  s.clubs[0].players = ['a', 'b', 'c', 'd', 'e', 'f'].map(id => ({ ...structuredClone(modele), id }));
  const minutes = Object.fromEntries(s.clubs[0].players.map(p => [p.id, 0]));
  for (let n = 0; n < 11; n++) {
    s.round++; R.apresMatch({ pair: [0, 1], sheets: [{ minutes }, {}] }, s);
    for (const [i, type] of [[1, 'role_avertissement'], [2, 'role_ultimatum']]) for (const c of R.courriersPromesse(i, s)) s.clubMail.sent[type + ':' + c.key] = '2026-09-01';
  }
  assert.deepEqual(s.clubs[0].players.map(p => p.rolePromis?.depart), Array(6).fill('demande'));
  const courriers = R.courriersPromesse(3, s);
  assert.equal(courriers.length, 6);
  assert.equal(new Set(courriers.map(c => c.key)).size, 6, 'une clé par courrier');
  assert.deepEqual(courriers.map(c => c.p.id).sort(), ['a', 'b', 'c', 'd', 'e', 'f']);
});
test('Aucune étape sans que le courrier précédent soit arrivé ; un joueur heureux ne part pas', () => {
  const a = banc();
  for (let i = 0; i < 14; i++) a.match(0, false);
  assert.equal(a.p.rolePromis.palier, 1);
  const b = banc(); b.p.satisfaction.score = 95;
  b.fois(12, 0);
  assert.equal(b.p.rolePromis.palier, 2);
});

test('Courrier arrivé noté dans le suivi : la mémoire des envois s’efface (150 jours), rien ne se réécrit', () => {
  const { s, p, match, fois } = banc();
  fois(4, 0); match(0);
  assert.equal(p.rolePromis.palier, 1); assert.equal(p.rolePromis.ecrit, 1);
  s.clubMail.sent = {};
  assert.equal(R.courriersPromesse(1, s).length, 0, 'pas de second premier courrier');
  fois(2, 0); assert.equal(p.rolePromis.palier, 2, 'l’étape suivante n’attend pas un courrier déjà arrivé');
  fois(4, 0); assert.equal(p.rolePromis.depart, 'demande');
  match(0); s.clubMail.sent = {};
  assert.equal(R.courriersPromesse(3, s).length, 0, 'pas de seconde demande de départ');
  assert.equal(R.validate(s), true);
  // Demande retirée : le mot « Je reste » une seule fois.
  for (let i = 0; i < 12 && p.rolePromis?.depart; i++) match(80);
  assert.equal(R.courriersPromesse('retire', s).length, 1);
  s.clubMail.sent['role_retire:x:' + p.rolePromis.retire] = '2027-03-01'; p.tempsJeu.m.splice(-6); match(30);
  assert.equal(p.rolePromis === undefined || p.rolePromis.retire === undefined, true);
});

test('Absent, rôle déduit, ancienne carrière : aucune sanction', () => {
  const blesse = banc(); blesse.fois(3, 0); blesse.p.injury = 4; blesse.fois(8, 0);
  assert.equal(blesse.p.rolePromis.n, 1);
  const deduit = banc(); deduit.p.roleContrat.deduit = true; deduit.fois(12, 0);
  assert.equal(deduit.p.rolePromis, undefined); assert.equal(deduit.p.satisfaction.score, 65);
  const ancienne = banc(false); ancienne.fois(12, 0);
  assert.equal(ancienne.p.rolePromis, undefined); assert.equal(ancienne.p.satisfaction.score, 65);
});

test('Promesse d’entretien : gèle le compte, l’efface tenue, le relance rompue', () => {
  for (const [issue, attendu] of [['kept', 0], ['broken', 5]]) {
    const { p, s, match, fois } = banc();
    fois(6, 0); assert.equal(p.rolePromis.n, 4);
    p.satisfaction.promise = { target: 'regulier' }; fois(2, 0);
    assert.equal(p.rolePromis.n, 4); assert.equal(R.courriersPromesse(1, s).length, 0);
    p.satisfaction.promise = null; p.satisfaction.history.push({ season: 1, status: issue }); match(0);
    assert.equal(p.rolePromis.n, attendu, issue);
  }
});

test('Réponses : revoir le rôle, patienter, laisser partir, refuser', () => {
  const avant = globalThis.S;
  try {
    const { s, p, fois } = banc(); globalThis.S = s;
    fois(7, 0); assert.equal(p.rolePromis.n, 5);
    R.repondre(p, 'patienter', s); assert.equal(p.rolePromis.n, 3);
    assert.match(R.refusReponse(p, 'laisser', s), /ne demande plus/);
    fois(5, 0); assert.equal(p.rolePromis.depart, 'demande');
    assert.match(R.refusDepart('x'), /veut partir/);
    R.repondre(p, 'refuser', s); assert.equal(p.rolePromis.depart, 'refuse');
    const b = banc(); b.fois(5, 0);
    R.repondre(b.p, 'revoir', b.s);
    assert.equal(b.p.roleContrat.role, 'rotation'); assert.equal(b.p.roleContrat.deduit, undefined); assert.equal(b.p.rolePromis, undefined);
  } finally { if (avant === undefined) delete globalThis.S; else globalThis.S = avant; }
});

const jour = (jeu, m) => { m = jeu.regler(m); return m.meta.calendarCadence?.matchReady && m.next ? jeu.regler(M.jouerLeMatch(jeu, m)) : jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })); };
function carriere(options) {
  const jeu = M.ouvrir({ testVm: true, simulation: true, mandatoryPress: false, ...options });
  const lire = x => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + x + ')'));
  // Veille de la première journée : les semaines de préparation ne servent à rien ici.
  const m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  // Le moins bien noté hors des 23, à qui une place de titulaire est promise ; il n'a pas joué les trois derniers matchs.
  const id = lire("(()=>{const h=new Set([...S.lineup,...S.reserves]),p=S.clubs[S.club].players.filter(p=>!h.has(p.id)&&!p.injury&&p.contractEnd>S.season&&!p.espoirLoan).sort((a,b)=>a.rating-b.rating)[0];roleContratPoser(p,'titulaire',false);p.tempsJeu={club:S.club,m:[1,2,3].map(w=>[S.season,w,(S.club+1)%S.clubs.length,0,0])};return p.id;})()");
  const P = `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)})`;
  // Matchs sans lui, tels que le moteur les note après chaque rencontre du club.
  const sansLui = n => jeu.bridge.vm.run(`(()=>{const D=nativeSystems.domain('roleContrat'),autres=S.clubs[S.club].players.filter(p=>p.id!==${JSON.stringify(id)}),t=autres.map(p=>[p,p.tempsJeu]);for(let i=0;i<${n};i++)D.apresMatch({pair:[S.club,(S.club+1)%S.clubs.length],sheets:[{minutes:{}},{}]},S);for(const [p,x] of t){if(x===undefined)delete p.tempsJeu;else p.tempsJeu=x;}return 1;})()`);
  return { jeu, lire, P, id, sansLui, m };
}

test('Carrière marquée : un vrai match compte, trois courriers, prolongation fermée, liste des transferts, sauvegarde', { timeout: 1800000 }, () => {
  let { jeu, lire, P, id, sansLui, m } = carriere({ rolesPromis: true });
  try {
    const score = lire(`${P}.satisfaction?.score??65`);
    for (let n = 0; n < 30 && !lire(`${P}.rolePromis!==undefined`); n++) m = jour(jeu, m);
    assert.equal(lire(`${P}.rolePromis.n`), 1, 'le match joué sans lui est compté');
    assert.ok(lire(`${P}.satisfaction.score`) <= score, 'il est moins content');
    const types = ['role_avertissement', 'role_ultimatum', 'role_depart'];
    const recu = type => lire(`S.clubMail.mails.find(m=>m.type==='${type}')||null`);
    for (const [i, n] of [[0, 1], [1, 3], [2, 3]]) {
      sansLui(n);
      assert.equal(lire(`${P}.rolePromis.palier`), i + 1);
      for (let k = 0; k < 4 && !recu(types[i]); k++) m = jour(jeu, m);
      assert.equal(recu(types[i])?.player, id, types[i]);
    }
    m = jeu.regler(jeu.call('snapshot'));
    // « Discuter » : trois tours, aucun point de satisfaction regagné par des mots.
    const avantMots = lire(`${P}.satisfaction.score`);
    let tours = 0;
    for (; tours < 3; tours++) {
      const rel = m.clubLife.relationships, ph = rel.players.find(x => x.id === id)?.discussion?.phrases?.[0];
      if (!ph) break;
      m = jeu.regler(jeu.call('relationship_conversation', { context: rel.context, playerId: id, choice: ph.choice, phrase: ph.id }));
    }
    assert.ok(tours > 0, 'une discussion tenue');
    assert.ok(lire(`${P}.satisfaction.score`) <= avantMots, 'les mots ne remontent pas un joueur qui a écrit');
    const joueur = m.squad.find(p => p.id === id), mail = m.clubLife.clubMail.mails.find(x => x.type === 'role_depart');
    assert.equal(joueur.tempsJeu.depart, 'demande');
    assert.equal(joueur.renewal.available, false); assert.match(joueur.renewal.reason, /veut partir/);
    assert.deepEqual(mail.reponses.map(r => r.id), ['laisser', 'refuser', 'promettre']);
    assert.equal(mail.corps.includes('{'), false);
    assert.equal(jeu.brut('nego_ouvrir', { playerId: id, kind: 'renew' }).ok, false);
    const laisser = mail.reponses.find(r => r.id === 'laisser');
    assert.equal(laisser.disponible, true, laisser.raison);
    const apres = jeu.call('club_mail_reply', { id: mail.id, choice: 'laisser' });
    assert.equal(apres.squad.find(p => p.id === id).sale.listed, true);
    assert.equal(lire(`${P}.rolePromis.depart`), 'accepte');
    jeu.call('save');
  } finally { jeu.fermer(); }
});

test('Carrière sans la marque : aucun suivi, aucun courrier', { timeout: 1800000 }, () => {
  let { jeu, lire, sansLui, m } = carriere({});
  try {
    sansLui(12);
    for (let n = 0; n < 8; n++) m = jour(jeu, m);
    assert.equal(lire('S.rolesPromis===undefined'), true);
    assert.equal(lire('S.clubs[S.club].players.some(p=>p.rolePromis!==undefined)'), false);
    assert.equal(lire("(S.clubMail?.mails||[]).some(m=>m.type.startsWith('role_'))"), false);
  } finally { jeu.fermer(); }
});
