'use strict';
// node --max-old-space-size=1500 scripts/mesure-plafond-transferts.cjs <racine-version> <graine>
const assert = require('node:assert/strict');
const path = require('node:path');

const racine = path.resolve(process.argv[2] || '.');
const graine = Number(process.argv[3]);
assert.ok(Number.isInteger(graine) && graine > 0 && graine <= 0xffffffff, 'graine entière positive requise');
const { context } = require(path.join(racine, 'tests/monde-harness.cjs'));
const club = 102;

const monde = context(graine, { club, console: false, now: 1794315600000, bridge: { leanModel: true }, career: { start: 'premiers-clubs', varyCurrent: true } });
try {
  const { run } = monde;
  assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
  const saison = run('S.season');
  // Même comportement de manager dans les deux versions : proposer trois joueurs aux contrats
  // les moins coûteux, demander +5 % si le bouton le permet puis accepter l'offre disponible.
  const proposes = JSON.parse(run(`JSON.stringify(club().players.filter(p => !venteRaisonListe(p) && !venteGarde(p))
    .sort((a, b) => a.salary * (a.contractEnd - S.season) - b.salary * (b.contractEnd - S.season) || a.id.localeCompare(b.id))
    .slice(0, 3).map(p => p.id))`));
  assert.equal(proposes.length, 3);
  for (const playerId of proposes) run(`venteListe(${JSON.stringify({ playerId, listed: true })})`);
  const ventes = new Map();
  const relever = () => {
    const accords = JSON.parse(run(`JSON.stringify([
      ...(S.calendrierMutations?.accordsIA || []).filter(a => a.saison === S.season && a.paye && a.montant > 0)
        .map(a => ['IA:' + a.id, a.vendeurId, a.montant]),
      ...(S.venteJoueurs?.accords || []).filter(a => a.paye && a.fee > 0)
        .map(a => ['club:' + a.id, a.sens === 'achat' ? a.seller : a.clubId, a.fee])
    ])`));
    for (const [id, vendeur, montant] of accords) ventes.set(id, { vendeur, montant });
  };
  let semaines = 0, ventesChoisies = 0;
  while (run("S.phase !== 'ended'")) {
    assert.ok(semaines < 80, 'saison Monde sans fin');
    monde.week(1, { validate: false });
    semaines++;
    relever();
    ventesChoisies += run(`(() => {
      let n = 0;
      for (const offre of venteVue().offers) {
        const autorise = offre.counter.availablePercents ?? offre.counter.percents;
        if (offre.accept.available && offre.counter.available && autorise.includes(5)) {
          venteRepondre({offerId:offre.id, action:'counter', percent:5});
        }
        const vue = venteVue().offers.find(o => o.id === offre.id);
        if (vue?.accept.available) {
          const resultat = venteRepondre({offerId:vue.id, action:'accept', confirmed:true});
          if (resultat.saleAnswer.deferred !== true) throw Error('Vente sans accord de fin de saison.');
          n++;
        }
      }
      return n;
    })()`);
    relever();
  }
  run('validateCareer(S)');
  const bilan = liste => {
    const total = liste.reduce((somme, v) => somme + v.montant, 0);
    return { ventes: liste.length, total, moyenne: liste.length ? Math.round(total / liste.length) : null };
  };
  const toutes = [...ventes.values()];
  const clubJoue = bilan(toutes.filter(v => v.vendeur === club));
  assert.ok(clubJoue.ventes >= ventesChoisies, 'toutes les ventes choisies sont comptées');
  console.log(JSON.stringify({ graine, club, saison, semaines, fin: run('CDWorldCareer.calendarToday(S)'),
    clubJoue, tous: bilan(toutes) }));
} finally {
  monde.close();
}
