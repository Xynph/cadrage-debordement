'use strict';
// Scénario commun des suites tests/discipline-amende-due*.cjs : amendes dues, appels jugés à J+4, courriers conservés.
// Les 7 points de contrôle (save → reload, export → import dans un profil neuf) sont répartis entre trois fichiers
// pour tenir la limite CI de 180 s par suite : chaque suite rejoue toutes les étapes et leurs assertions jusqu'à son
// dernier point, mais ne fait les allers-retours sauvegarde / import que pour ses points (du … au).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./carriere-monde.cjs');

const DAY = 86400000;
const shift = (date, days) => new Date(Date.parse(date) + days * DAY).toISOString().slice(0, 10);
const frais = 'Commission de discipline · frais d’appel';
const amende = 'Commission de discipline · amende';
const rejet = 'Appel rejeté : l’amende est portée à 7 500 €.';
const gain = 'Appel gagné : l’amende est annulée.';
const depot = 'Appel déposé : le verdict tombera dans quelques jours.';
const POINTS = 7;

function jouer({ du, au }) {
  assert.ok(Number.isInteger(du) && Number.isInteger(au) && du >= 1 && du <= au && au <= POINTS, 'points de contrôle');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-discipline-'));
  let profil = fs.mkdtempSync(path.join(dir, 'profil-'));
  const ouvrir = () => M.ouvrir({ dataDir: profil, testVm: true, mandatoryPress: false, internationalCareer: false });
  let jeu = ouvrir();
  const run = script => jeu.bridge.vm.run(script);
  const lire = expr => JSON.parse(run('JSON.stringify(' + expr + ')'));
  const caisse = () => run('S.clubs[S.club].cash');
  const mail = id => lire(`S.clubMail.mails.find(m => m.id === '${id}') ?? null`);
  const suites = id => lire(`S.clubMail.suites.filter(su => su.type === 'verdict_appel' && su.key === '${id}')`);
  const recus = () => lire("S.clubMail.mails.filter(m => m.type === 'verdict_appel')");
  const debits = () => lire(`S.ledger.filter(l => [${JSON.stringify(frais)}, ${JSON.stringify(amende)}].includes(l.title)).map(l => l.amount)`);
  const etat = () => lire('({boite: S.clubMail, caisse: S.clubs[S.club].cash, ledger: S.ledger, date: CDWorldCareer.calendarToday(S)})');

  let point = 0;
  // Renvoie true quand la suite a fait son dernier point : le scénario s'arrête là.
  function checkpoint(label) {
    point++;
    if (point < du) return false;
    const avant = etat();
    jeu.call('save');
    jeu.bridge.close();
    jeu = ouvrir();
    jeu.call('snapshot');
    assert.deepEqual(etat(), avant, label + ' / save → reload');
    const { exportText } = jeu.call('export').meta;
    jeu.bridge.close();
    profil = fs.mkdtempSync(path.join(dir, 'profil-'));
    jeu = ouvrir();
    jeu.call('import', { text: exportText });
    assert.deepEqual(etat(), avant, label + ' / export → import');
    console.log(label + ' / save → reload, export → import');
    return point >= au;
  }

  const erreurs = [];
  function verifier(label, controle) {
    try { controle(); }
    catch (error) {
      if (!(error instanceof assert.AssertionError)) throw error;
      erreurs.push(label + ' : ' + error.message);
    }
  }

  function etapes() {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
    m = jeu.regler(jeu.call('preseason_advance', { fromDate: m.meta.calendarToday, until: 'saison' }));
    assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const j0 = m.meta.calendarToday;
    assert.equal(run('S.worldMode.day'), 0);
    const avancer = n => {
      m = jeu.regler(jeu.call('snapshot'));
      m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
      assert.equal(m.meta.calendarToday, shift(j0, n));
    };

    // Été sans rencontre du club. Les âges des courriers permettent de tester les échéances en cinq jours.
    // Forme du dossier classé et de l’appel déjà jugé prélevée sur le moteur antérieur (repro-discipline.cjs).
    const vars = { cartons: 6, amende: '5 000', frais: '1 500' };
    const dossier = (id, age) => ({ id: 'mail-' + id, type: 'discipline', date: shift(j0, -age), f: 1, vars, player: null, status: 'nouveau', choice: null });
    const historique = { ...dossier(5, 1), status: 'repondu', choice: 'appel', verdict: rejet };
    run(`(() => {
      S.clubMail.mails = ${JSON.stringify([
        { ...dossier(2, 8), status: 'classe' },
        dossier(3, 7), dossier(4, 6), historique, dossier(6, 0), dossier(7, 0),
      ])};
      S.clubMail.seq = 7;
      S.clubMail.suites = ${JSON.stringify([{ type: 'verdict_appel', key: historique.id, date: shift(j0, 3), player: null, vars: { ...vars, verdict: rejet } }])};
      S.ledger.unshift({ title: ${JSON.stringify(amende)}, amount: -7500 }, { title: ${JSON.stringify(frais)}, amount: -1500 });
      S.clubs[S.club].cash = 20000;
    })()`);
    if (checkpoint('Courriers ouverts et dossier ancien')) return;

    for (const id of ['mail-6', 'mail-7']) {
      const { meta, clubLife } = jeu.call('club_mail_reply', { id, choice: 'appel' });
      verifier(id + ' / dépôt sans verdict', () => {
        assert.equal(meta.clubMailReply.resultat, depot);
        assert.equal(clubLife.clubMail.mails.find(x => x.id === id).resultat, depot);
        assert.equal(mail(id).verdict, undefined);
      });
      assert.equal(suites(id)[0].date, shift(j0, 4));
    }
    verifier('Dépôt / deux frais seuls', () => assert.equal(caisse(), 17000));
    assert.match(jeu.brut('club_mail_reply', { id: 'mail-7', choice: 'appel' }).error, /déjà répondu/);
    if (checkpoint('Dépôt des deux appels')) return;

    avancer(1);
    assert.equal(mail('mail-3').status, 'classe');
    assert.equal(mail('mail-4').status, 'nouveau');
    verifier('Échéance / un seul débit de 5 000 €', () => assert.deepEqual(debits(), [-5000, -1500, -1500, -7500, -1500]));
    assert.equal(mail('mail-2').status, 'classe');
    if (checkpoint('Échéance en caisse positive')) return;

    // La paie et les amendes obligatoires utilisent le journal qui autorise la caisse négative.
    run('S.clubs[S.club].cash = 1000');
    avancer(2);
    assert.equal(mail('mail-4').status, 'classe');
    verifier('Échéance / caisse 1 000 € puis −4 000 €', () => assert.equal(caisse(), -4000));
    if (checkpoint('Échéance en caisse insuffisante')) return;

    const avant = caisse();
    avancer(3);
    assert.equal(caisse(), avant, 'ancien appel déjà jugé : pas de deuxième débit');
    assert.equal(mail('mail-5').verdict, rejet);
    assert.equal(recus().length, 1, 'remise du verdict historique');
    verifier('J+3 / verdicts des nouveaux appels encore absents', () => {
      assert.equal(mail('mail-6').verdict, undefined);
      assert.equal(mail('mail-7').verdict, undefined);
    });
    if (checkpoint('J+3 et verdict historique remis')) return;

    // Les trois courriers réutilisent un type de priorité supérieure au verdict d’appel.
    run(`for (let i = 0; i < 3; i++) S.clubMail.suites.push({
      type: 'affaire_signature', key: 'quota-' + i, date: '${shift(j0, 4)}', player: null, vars: {}
    })`);
    avancer(4);
    assert.equal(lire(`S.clubMail.mails.filter(m => m.date === '${shift(j0, 4)}').map(m => m.type)`).join(','), 'affaire_signature,affaire_signature,affaire_signature');
    verifier('J+4 / victoire et rejet, seul le rejet débité', () => {
      assert.equal(caisse(), avant - 7500);
      assert.equal(mail('mail-6').verdict, gain);
      assert.equal(mail('mail-7').verdict, rejet);
    });
    assert.equal(recus().length, 1, 'quota du jour respecté');
    verifier('J+4 / deux verdicts attendent en file', () => {
      assert.equal(suites('mail-6')[0]?.vars.verdict, gain);
      assert.equal(suites('mail-7')[0]?.vars.verdict, rejet);
    });
    if (checkpoint('J+4 avec Réception pleine')) return;

    const apres = caisse();
    avancer(5);
    assert.equal(caisse(), apres, 'le paiement ne bouge plus le jour de remise');
    verifier('J+5 / deux verdicts remis une seule fois', () => {
      assert.deepEqual(recus().filter(x => x.date === shift(j0, 5)).map(x => x.vars.verdict).sort(), [gain, rejet].sort());
      assert.equal(suites('mail-6').length + suites('mail-7').length, 0);
      assert.deepEqual(debits(), [-7500, -5000, -5000, -1500, -1500, -7500, -1500]);
    });
    if (!checkpoint('J+5 après remise')) throw Error('point de contrôle final non atteint');

    // Étape ciblée après la prise de poste. La mobilité archive le journal du club quitté.
    const changement = lire(`(() => {
      const ancien = S.club;
      const avant = S.clubs[ancien].cash;
      S.club = 103;
      const nouvelleCaisse = S.clubs[S.club].cash;
      const archive = { clubId: ancien, ledger: [] };
      S.managerMobility = { archives: [archive], history: [{fromClub: ancien, departureSeason: S.season, arrivalSeason: S.season + 1}] };
      S.season++;
      S.clubMail.mails = ${JSON.stringify([dossier(3, 0), { ...dossier(7, 0), status: 'repondu', choice: 'appel' }])};
      S.clubMail.suites = [{type: 'verdict_appel', key: 'mail-7', date: '${shift(j0, 4)}', player: null, vars: {}}];
      nativeSystems.domain('clubMail').observe();
      return { ancien: S.clubs[ancien].cash - avant, nouveau: S.clubs[S.club].cash - nouvelleCaisse, ledger: archive.ledger.map(l => l.amount), verdict: S.clubMail.mails.find(m => m.id === 'mail-7').verdict };
    })()`);
    verifier('changement de club / décision et amendes du club quitté', () => {
      assert.deepEqual(changement, { ancien: -12500, nouveau: 0, ledger: [-7500, -5000], verdict: rejet });
    });
  }

  try {
    etapes();
    assert.equal(point, au, 'dernier point de contrôle de la suite');
    assert.deepEqual(erreurs, []);
  } finally {
    jeu.bridge.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

module.exports = { jouer, POINTS };
