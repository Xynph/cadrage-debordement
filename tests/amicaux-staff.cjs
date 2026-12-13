'use strict';
// Amicaux du club confiés au staff (lot 1 « jouer les amicaux », 07/12/2026), carrière Monde world-champ, club 9, départ
// « Reprise des premiers clubs » (amicaux les 01/08, 15/08 et 29/08, ouverture du calendrier le 17/08) :
// adversaire et date figés, vrai résultat, fatigue, blessures et commotion, récupération avant l'ouverture, courrier avec
// les blessés, rien au classement ni aux statistiques officielles, journal repris à l'identique.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');

let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const effectif = jeu => A.lire(jeu, 'Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,{nom:p.name,condition:p.condition,blessure:p.injury||0,charge:p.physicalLoad?.fatigue??0,minutes:p.dev?.minutes??0,matchs:p.dev?.appearances??0,commotion:p.commotion?.protocole??null,origine:p.injuryOrigin??null}]))');
const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux??null');
const officiel = jeu => A.lire(jeu, '[S.history.length,S.clubs[S.club].points,S.clubs[S.club].played,S.lineup,S.bench]');

test('Amicaux confiés au staff : figés, disputés, fatigue et blessures, été soigné, journal repris', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-staff-'));
  const partie = path.join(racine, 'partie');
  const jeu = A.ouvrir(partie);
  let coupure;
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [] });
    assert.equal(amicaux(jeu), null, 'programme pas encore arrêté : rien de figé');
    model = settleClubMeetings(model, jeu.call);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'rodage' }));
    assert.equal(amicaux(jeu).programme, 'rodage');
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const fige = amicaux(jeu);
    assert.deepEqual(fige.matchs.map(m => [m.date, m.dom, m.r]), [['2026-08-01', true, null], ['2026-08-15', false, null], ['2026-08-29', true, null]]);
    // Adversaire figé : un effectif qui change d'ici là ne le change pas.
    jeu.bridge.vm.run(`(()=>{const c=S.clubs[${fige.matchs[0].adv}],avant=c.players.map(p=>p.rating);for(const p of c.players)p.rating=Math.min(99,p.rating+20);CDReprise.sync(S);c.players.forEach((p,i)=>p.rating=avant[i]);})()`);
    assert.deepEqual(amicaux(jeu).matchs.map(m => m.adv), fige.matchs.map(m => m.adv), 'adversaire figé');
    // Un blessé d'avant l'amical, qui ne le joue pas : son délai ne bouge pas avant l'ouverture, comme avant ce lot.
    const [temoin] = A.lire(jeu, '[S.clubs[S.club].players[0].id]');
    jeu.bridge.vm.run(`player(${JSON.stringify(temoin)}).injury=9`);
    jeu.bridge.vm.run('save()');
    model = A.jusqua(jeu, model, '2026-07-31');
    const avant = effectif(jeu), officielAvant = officiel(jeu);
    assert.deepEqual(amicaux(jeu).matchs.map(m => m.adv), fige.matchs.map(m => m.adv), 'adversaires inchangés');

    // Le jour même, l'amical attend le manager ; « Jour suivant » le laisse au staff.
    model = A.jusqua(jeu, model, '2026-08-02');
    const b = amicaux(jeu), r = b.matchs[0].r;
    assert.ok(r && r.nous > 0 && r.eux > 0, 'résultat enregistré');
    const apres = effectif(jeu);
    const joues = Object.keys(apres).filter(id => b.joueurs.includes(id));
    assert.ok(joues.length >= 15 && !joues.includes(temoin), 'une feuille a joué, le blessé non');
    assert.ok(joues.every(id => apres[id].condition < avant[id].condition && apres[id].charge > avant[id].charge && apres[id].minutes > avant[id].minutes), 'fatigue et minutes des joueurs alignés');
    assert.ok(joues.every(id => apres[id].matchs === avant[id].matchs), 'aucun match officiel compté');
    assert.deepEqual(officiel(jeu), officielAvant, 'ni résultat officiel, ni classement, ni feuille du manager');
    assert.deepEqual(A.lire(jeu, '(l=>[l.bilan,l.pour,l.contre,l.largeVictoire,l.affluence,l.joueurs])(nativeSystems.domain("memoireClub").releve(S))'), [[0, 0, 0], 0, 0, null, null, []], 'mémoire du club : l’amical n’y compte pas');
    assert.ok(Object.keys(r.jeunes).length > 0 && Object.values(r.jeunes).every(m => m >= 10 && m <= 80), 'jeunes en jeu');
    const [nom, adversaire] = A.lire(jeu, `[S.clubs[S.club].name,S.clubs[${b.matchs[0].adv}].name]`);
    const courrier = A.lire(jeu, 'S.news').find(x => x.startsWith('Match amical 1/3 : '));
    assert.ok(courrier.startsWith(`Match amical 1/3 : ${nom} ${r.nous}-${r.eux} ${adversaire} (à domicile). `), courrier);

    // Récupération avant l'ouverture : un joueur de l'amical blessé ce jour-là retrouve une semaine le 8 août.
    const touche = joues.find(id => apres[id].blessure === 0);
    jeu.bridge.vm.run(`player(${JSON.stringify(touche)}).injury=3;save()`);
    model = A.jusqua(jeu, model, '2026-08-08');
    const semaine = effectif(jeu);
    assert.equal(semaine[touche].blessure, 2, 'blessure décomptée en été');
    for (const x of r.blesses.filter(x => semaine[x.id] && !x.commotion)) assert.equal(semaine[x.id].blessure, x.semaines - 1, 'blessé du match : une semaine de moins');
    assert.ok(joues.filter(id => semaine[id].blessure === 0).every(id => semaine[id].condition > apres[id].condition), 'condition retrouvée');
    assert.equal(semaine[temoin].blessure, 9, 'blessure d’avant les amicaux : inchangée');

    // Commotion en préparation : le protocole tient, il n'est pas clos par la date d'ouverture du calendrier.
    const [sain] = A.lire(jeu, `[S.clubs[S.club].players.find(p=>!p.injury&&!p.commotion).id]`);
    jeu.bridge.vm.run(`nativeSystems.domain('clubSupport').commotion.diagnose(S,S.club,player(${JSON.stringify(sain)}),'2026-08-08',1,'essai')`);
    const commotionne = effectif(jeu)[sain];
    assert.ok(commotionne.commotion && commotionne.blessure === 2, 'protocole commotion en cours');
    jeu.bridge.vm.run(`(p=>{p.commotion=undefined;delete p.commotion;p.injury=0;})(player(${JSON.stringify(sain)}));save()`);

    // Sauvegarde : l'état figé repasse la validation stricte.
    model = jeu.regler(jeu.call('import', { text: jeu.call('export').meta.exportText }));
    assert.equal(amicaux(jeu).matchs.filter(x => x.r).length, 1);
    // « Continuer » jusqu'à fin août : jours différés, deux amicaux et l'ouverture du calendrier dans le journal.
    model = A.jour(jeu, model, true);
    for (let i = 0; i < 40 && model.meta.calendarToday < '2026-08-31'; i++) model = A.jour(jeu, model);
    const fin = amicaux(jeu);
    assert.ok(fin.matchs.every(x => x.r), 'les trois amicaux disputés');
    const courriers = A.lire(jeu, 'S.news').filter(x => /^Match amical \d\/3 : /.test(x));
    assert.equal(courriers.length, 3, 'trois courriers');
    // Vrais blessés : chaque courrier nomme ceux de son match, et eux seuls.
    const noms = A.lire(jeu, 'Object.fromEntries([...S.clubs[S.club].players,...S.development.academy].map(p=>[p.id,p.name]))');
    assert.ok(fin.matchs.some(x => x.r.blesses.length), 'au moins un blessé sur les trois amicaux');
    fin.matchs.forEach((x, i) => {
      const texte = courriers.find(c => c.startsWith(`Match amical ${i + 1}/3 : `));
      const attendu = x.r.blesses.map(h => `${noms[h.id]} (${h.commotion ? 'commotion' : h.semaines + ' semaine' + (h.semaines > 1 ? 's' : '')})`).join(', ');
      assert.ok(texte.endsWith(attendu ? `Blessé${x.r.blesses.length > 1 ? 's' : ''} : ${attendu}.` : 'Aucun blessé.'), texte);
    });
    // Blessure née d'un amical : son origine est la rencontre (adversaire, score), lue par le bulletin médical.
    const joueurs = effectif(jeu);
    for (const x of fin.matchs) for (const h of x.r.blesses) {
      const o = joueurs[h.id]?.origine;
      if (o && o.date === x.date) assert.deepEqual([o.type, o.opp, o.us, o.them], ['match', x.adv, x.r.nous, x.r.eux]);
    }
    coupure = { dir: path.join(racine, 'coupure'), empreinte: A.empreinte(jeu), lignes: A.lignes(partie).slice(1) };
    A.couper(partie, coupure.dir);

    // Minutes des jeunes du bilan de préparation : celles réellement jouées, pas en plus des estimées.
    for (let i = 0; i < 20 && !A.lire(jeu, 'S.reprise.report'); i++) model = A.jour(jeu, model);
    const bilan = A.lire(jeu, 'S.reprise.report');
    assert.ok(bilan?.youth.length, 'bilan de préparation');
    for (const y of bilan.youth) assert.equal(y.minutes, fin.matchs.reduce((n, x) => n + (x.r.jeunes[y.id] || 0), 0), 'minutes réelles du jeune ' + y.id);
  } finally { jeu.bridge.close(); }

  // Reprise du journal coupé : lignes marquées, carrière identique à la partie continue.
  assert.ok(coupure.lignes.length > 5 && coupure.lignes.every(l => l.amicauxJouables === true), 'lignes marquées amicauxJouables');
  const reprise = A.ouvrir(coupure.dir);
  try {
    const notice = reprise.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [coupure.lignes.length, coupure.lignes.length, false], notice.text);
    assert.deepEqual(A.empreinte(reprise), coupure.empreinte, 'carrière reprise identique');
  } finally { reprise.bridge.close(); }
});
