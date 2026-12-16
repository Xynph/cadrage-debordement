'use strict';
// « C'est toujours le même courrier pour reposer un joueur », « Gabi a toujours le même avis » (retour d'un testeur,
// 16/12/2026). Carrière Monde : des titulaires restent fatigués pendant trois mois et la boîte reçoit les courriers
// de repos. Ils doivent changer d'auteur, de motif et de texte, ne pas viser le même joueur en boucle, porter un avis
// de Gabi qui dépend de la situation (parfois contraire), et rester ceux d'avant au rejeu d'un ancien journal.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');

const JOUR = 86400000;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * JOUR).toISOString().slice(0, 10);

// Reçoit le courrier tous les `pas` jours pendant `jours` jours, titulaires tenus fatigués ; rend les courriers d'un type.
function saison(jeu, jours = 98, type = 'surcharge', pas = 3, forme = (i, k) => 45 + (i * 3 + k) % 17, suspendu = 0) {
  const vm = code => jeu.bridge.vm.run(code);
  const depart = vm('CDWorldCareer.calendarToday(S)');
  const recus = new Map();
  for (let k = 1; k <= jours; k += pas) {
    vm(`(()=>{const c=S.clubs[S.club];S.lineup.slice(0,15).forEach((id,i)=>{const p=c.players.find(x=>x.id===id);if(!p)return;
      p.injury=0;p.suspension=${suspendu};p.condition=(${forme})(i,${k});p.physicalLoad={version:1,fatigue:30+(i*7+${k})%40,plan:'collective'};});
      nativeSystems.domain('clubMail').recevoir(S,'${plus(depart, k)}');})()`);
    const model = jeu.call('snapshot');
    for (const m of model.clubLife.clubMail.mails) if (m.type === type && !recus.has(m.id)) {
      const brut = JSON.parse(vm(`JSON.stringify(S.clubMail.mails.find(x=>x.id==='${m.id}'))`));
      recus.set(m.id, { ...m, f: brut.f, vars: brut.vars });
    }
  }
  return [...recus.values()].sort((a, b) => Number(a.id.slice(5)) - Number(b.id.slice(5)));
}

const partie = fn => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try { M.creer(jeu); return fn(jeu); } finally { jeu.fermer(); }
};

test('Courriers de repos : auteurs, textes et joueurs variés, jamais deux fois de suite', { timeout: 600000 }, () => partie(jeu => {
  const mails = saison(jeu);
  const textes = new Set(mails.map(m => m.sujet + '|' + m.corps));
  const auteurs = new Set(mails.map(m => m.expediteur));
  console.log(mails.length, 'courriers de repos ·', textes.size, 'textes ·', auteurs.size, 'auteurs ·', new Set(mails.map(m => m.f)).size, 'formulations');
  for (const m of mails) console.log(' ', m.date, '|', m.expediteur, '|', m.sujet);
  assert.ok(mails.length >= 6, 'assez de courriers pour juger : ' + mails.length);
  assert.ok(auteurs.size >= 4, 'au moins quatre auteurs : ' + [...auteurs].join(', '));
  assert.ok(new Set(mails.map(m => m.f)).size >= 6, 'au moins six formulations');
  for (let i = 1; i < mails.length; i++) {
    assert.notEqual(mails[i].f, mails[i - 1].f, 'même formulation deux fois de suite');
    assert.notEqual(mails[i].expediteur, mails[i - 1].expediteur, 'même auteur deux fois de suite le ' + mails[i].date);
    assert.notEqual(mails[i].joueur, mails[i - 1].joueur, 'même joueur deux fois de suite');
  }
  for (const m of mails) {
    const avant = mails.filter(x => x.joueur === m.joueur && x.date < m.date).at(-1);
    if (avant) assert.ok(Date.parse(m.date) - Date.parse(avant.date) >= 28 * JOUR, 'le même joueur revient trop tôt : ' + avant.date + ' puis ' + m.date);
    assert.doesNotMatch(m.sujet + m.corps + m.expediteur, /\{|\}|undefined|NaN/, m.sujet);
    assert.deepEqual(m.reponses.map(r => r.id), ['reposer', 'alleger', 'ignorer']);
  }
}));

test('Avis de Gabi sur un courrier de repos : suit la situation, parfois contraire, et il agit en conséquence', { timeout: 600000 }, () => partie(jeu => {
  const mails = saison(jeu);
  const avis = mails.map(m => m.vars.avis);
  assert.ok(avis.every(a => ['reposer', 'alleger', 'ignorer'].includes(a)), 'chaque courrier porte un avis : ' + avis);
  assert.ok(new Set(avis).size >= 2, 'l’avis change avec la situation : ' + avis);
  assert.ok(mails.every(m => m.corps.includes('Gabi')), 'l’avis de Gabi figure dans le courrier');
  assert.ok(new Set(mails.map(m => m.corps.split('\n\n').at(-1))).size >= 3, 'ses mots changent');
  for (const m of mails) assert.equal(m.adjoint, m.vars.avis, 'délégué, Gabi suit son avis (' + m.date + ')');
}));

test('« Veut jouer malgré une gêne » (veille de match) : plusieurs auteurs, pas les mêmes joueurs en boucle', { timeout: 600000 }, () => partie(jeu => {
  const mails = saison(jeu, 120, 'gene', 1);
  console.log(mails.length, 'courriers de gêne ·', new Set(mails.map(m => m.expediteur)).size, 'auteurs ·', new Set(mails.map(m => m.corps)).size, 'textes');
  assert.ok(mails.length >= 3 && mails.length <= 9, 'moins souvent qu’à chaque match : ' + mails.length);
  assert.ok(new Set(mails.map(m => m.expediteur)).size >= 3, 'plusieurs auteurs');
  for (const m of mails) {
    const avant = mails.filter(x => x.joueur === m.joueur && x.date < m.date).at(-1);
    if (avant) assert.ok(Date.parse(m.date) - Date.parse(avant.date) >= 28 * JOUR, 'le même joueur revient trop tôt');
    assert.doesNotMatch(m.sujet + m.corps + m.expediteur, /\{|\}|undefined|NaN/, m.sujet);
    // La veille du match : pas de « semaine légère » ; délégué, Gabi fait ce qu'il a dit (« au repos » compris).
    assert.doesNotMatch(String(m.motGabi), /semaine/i, 'gêne la veille : ' + m.motGabi);
    assert.ok(m.motGabi && m.corps.includes(m.motGabi), 'avis projeté à part pour la lettre');
    assert.equal(m.adjoint, m.vars.avis, 'délégué, Gabi suit son avis (' + m.date + ')');
  }
  assert.ok(mails.some(m => m.vars.avis === 'preserver'), 'au moins un « au repos » dans la saison');
  for (let i = 1; i < mails.length; i++) assert.notEqual(mails[i].expediteur, mails[i - 1].expediteur, 'même auteur deux fois de suite');
}));

test('Suspendu : ni courrier de repos ni courrier de gêne', { timeout: 600000 }, () => partie(jeu => {
  for (const type of ['surcharge', 'gene']) assert.equal(saison(jeu, 60, type, 1, undefined, 2).length, 0, type + ' pour un suspendu');
}));

test('Courriers de repos : les effets suivent les libellés, « contre » devant l’adversaire', () => {
  for (const f of DATA.types.surcharge.formulations.filter(f => f.motif === 'las' || f.motif === 'envie')) {
    const effet = id => (f.reponses?.[id]?.effets ?? DATA.types.surcharge.reponses.find(r => r.id === id).effets).satisfaction ?? 0;
    const signe = f.motif === 'las' ? 1 : -1;
    assert.ok(effet('reposer') * signe > 0, f.sujet + ' : reposer');
    assert.ok(effet('ignorer') * signe < 0, f.sujet + ' : le faire continuer');
  }
  for (const f of [...DATA.types.surcharge.formulations, ...DATA.types.gene.formulations].filter(x => x.motif))
    assert.doesNotMatch(f.sujet + ' ' + f.corps, /(veut( tout de même)?( affronter)?|veut|avant|Avant|comme|regarder) \{(adversaire|prochain)\}/, f.sujet);
});

test('Séance de la semaine : Gabi donne un avis qui suit la situation, et le suit s’il répond', { timeout: 600000 }, () => partie(jeu => {
  // Le groupe passe par des semaines lourdes, puis fraîches.
  const mails = saison(jeu, 98, 'seance_adjoint', 1, (i, k) => [55, 88, 97][Math.floor(k / 14) % 3]);
  const mots = mails.map(m => m.corps.split('\n\n').at(-1));
  console.log(mails.length, 'séances ·', new Set(mots).size, 'avis écrits ·', new Set(mails.map(m => m.vars.avis)).size, 'choix');
  assert.ok(mails.length >= 8 && mots.every(m => m.startsWith('Mon avis : «')), 'Gabi signe : un avis à la première personne');
  assert.ok(new Set(mots).size >= 3 && new Set(mails.map(m => m.vars.avis)).size >= 2, 'l’avis change avec la situation');
  for (let i = 1; i < mots.length; i++) assert.notEqual(mots[i], mots[i - 1], 'deux fois la même phrase');
  for (const m of mails) assert.equal(m.adjoint, m.vars.avis);
}));

test('Rejeu d’un ancien journal : les trois formulations d’avant, sans avis ; la marque entre dans le journal', { timeout: 600000 }, () => partie(jeu => {
  jeu.bridge.vm.run('globalThis.nativeAncienCourrierRepos=true');
  const mails = saison(jeu, 60);
  assert.ok(mails.length >= 2);
  for (const m of mails) {
    assert.ok(m.f < 3 && m.vars.avis === undefined, 'comme avant : ' + m.f);
    assert.equal(m.expediteur, DATA.types.surcharge.expediteur);
    assert.equal(m.corps.includes('Gabi'), false);
  }
  const worker = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/engine/worker.cjs'), 'utf8');
  assert.equal(worker.match(/courrierRepos:true/g)?.length, 2, 'marque écrite pour les commandes et pour les jours avancés');
  assert.match(worker, /nativeAncienCourrierRepos=replay\.courrierRepos!==true/);
}));
