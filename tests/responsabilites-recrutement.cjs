'use strict';
// Recrutement confié au staff (native/engine/responsabilites.cjs) : rien au clic ; à la clôture de la semaine il refuse
// les offres trop basses, propose des joueurs en trop et prête des jeunes, sans jamais accepter une vente ni payer une
// indemnité ; « Moi » retire de la vente ceux qu'il avait proposés. Carrière Monde, vrai worker.
const assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('./helpers/carriere-monde.cjs');

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-resp-recrutement-'));
const jeu = ouvrir({ dataDir, testVm: true });
const lire = expression => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
const faire = code => jeu.bridge.vm.run(code);
const confier = (key, value = true) => jeu.call('responsabilite', { key, value });
const TACHES = ['offres', 'ventes', 'prets'];

try {
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  const r = m.clubLife.responsabilites;
  for (const key of TACHES) {
    assert.equal(r.valeurs[key], false, key + ' à la main au départ');
    assert.equal(r.disponibles[key], true, key + ' disponible');
    assert.ok(r.candidats[key].length >= 1, key + ' : un membre capable');
  }
  assert.equal(r.consigneOffres, 'valeur');
  for (const key of ['offres', 'ventes', 'prets', 'recrutementSemaine', 'ventesStaff', 'pretsStaff', 'offresConsigne'])
    assert.equal(lire('S.manager.delegation.' + key + '??null'), null, key + ' absente tant qu’on n’y touche pas');
  assert.equal(jeu.brut('responsabilite', { key: 'consigneOffres', value: 'brader' }).ok, false);

  // Rien au clic.
  const marche = () => lire('[S.economy.listings,S.economy.offers,S.clubs[S.club].players.map(p=>p.id),S.clubs[S.club].cash]');
  const avant = marche();
  for (const key of TACHES) confier(key);
  assert.deepEqual(marche(), avant, 'rien ne bouge au clic');

  // Une clôture simulée : offre bradée refusée, belle offre laissée, offre déjà discutée laissée ; aucun euro ne bouge.
  const clore = () => faire("delete S.manager.delegation.recrutementSemaine;nativeSystems.domain('responsabilites').recrutement();");
  const offrir = (id, rang, facteur, plus = '') => faire('S.economy.offers.push({id:"' + id + '",playerId:S.clubs[S.club].players[' + rang + '].id,buyer:S.clubs.find(c=>c.id!==S.club).id,fee:Math.round(transferValue(S.clubs[S.club].players[' + rang + '])*' + facteur + '),expires:S.economy.week+1' + plus + '})');
  const offres = () => lire('S.economy.offers.map(o=>o.id)').filter(id => id.startsWith('essai-'));
  // Un jeune vendu (départ différé) ou visé par une offre n’est jamais prêté.
  const pretables = () => lire("S.clubs[S.club].players.filter(p=>p.age<=23).map(p=>p.id)");
  const [vendu, ...vises] = pretables();
  faire('S.venteJoueurs??={version:1,accords:[],evenements:[],seq:0};S.venteJoueurs.accords.push({id:"accord-essai",clubId:S.club,playerId:' + JSON.stringify(vendu) + ',joueur:"Essai",buyer:S.clubs.find(c=>c.id!==S.club).id,acheteur:"Essai",fee:1,date:"2099-07-01",conclu:""})');
  for (const id of vises) faire('S.economy.offers.push({id:"essai-vise-' + id + '",playerId:' + JSON.stringify(id) + ',buyer:S.clubs.find(c=>c.id!==S.club).id,fee:1,countered:10,expires:S.economy.week+1})');
  const prets = () => lire("(S.pretsPros?.prets||[]).map(l=>l.joueur)"), deja = prets();
  clore();
  assert.deepEqual(prets(), deja, 'ni vendu ni visé par une offre');
  faire('S.venteJoueurs.accords=S.venteJoueurs.accords.filter(a=>a.id!=="accord-essai");S.economy.offers=S.economy.offers.filter(o=>!o.id.startsWith("essai-vise-"))');

  offrir('essai-basse', 0, .4);
  offrir('essai-haute', 1, 2);
  offrir('essai-discutee', 2, .4, ',countered:10');
  const caisse = lire('S.clubs[S.club].cash'), accords = lire('S.venteJoueurs?.accords?.length??0');
  clore();
  assert.deepEqual(offres(), ['essai-haute', 'essai-discutee']);
  assert.ok(lire('S.economy.transfers[0].text+S.economy.transfers.map(t=>t.text).join()').includes('Le staff a refusé'));
  assert.equal(lire('S.clubs[S.club].cash'), caisse, 'aucun argent dépensé ni encaissé');
  assert.equal(lire('S.venteJoueurs?.accords?.length??0'), accords, 'aucune vente conclue');
  // « Refuser les approches » : même la belle offre spontanée part.
  confier('consigneOffres', 'tout');
  faire('S.economy.offers.find(o=>o.id==="essai-haute").spontaneous=true');
  clore();
  assert.deepEqual(offres(), ['essai-discutee']);

  // Ventes : trois au plus, hors feuille, 24 ans au moins, jamais un des deux premiers choix du poste.
  const proposes = () => lire('(S.manager.delegation.ventesStaff||[]).filter(id=>S.economy.listings[id]).map(id=>{const e=S.clubs[S.club].players,p=e.find(x=>x.id===id);return {id,age:p.age,feuille:[...S.lineup,...S.reserves].includes(id),rang:e.filter(x=>x.pos===p.pos&&niveauMatch(x)>niveauMatch(p)).length}})');
  const liste = proposes();
  assert.ok(liste.length >= 1 && liste.length <= 3, 'joueurs proposés : ' + liste.length);
  for (const p of liste) assert.ok(p.age >= 24 && !p.feuille && p.rang >= 2, JSON.stringify(p));
  // Retiré par le manager : pas reproposé.
  jeu.call('sale_list', { playerId: liste[0].id, listed: false });
  clore();
  assert.ok(!proposes().some(p => p.id === liste[0].id));

  // Quelques vraies semaines : le marché vit sans casser la carrière.
  for (let i = 0; i < 4; i++) m = jusquALaSemaineSuivante(jeu, jouerLeMatch(jeu, jusquAuMatch(jeu, jeu.call('snapshot'))));
  const pretes = lire('(S.pretsPros?.prets||[]).filter(l=>(S.manager.delegation.pretsStaff||[]).includes(l.joueur))');
  assert.ok(pretes.length <= 3);
  // Le manager doit pouvoir rappeler ce que le staff a prêté (décision de Léo, 14/12/2026) : clause de rappel de division.
  for (const l of pretes) assert.equal(l.rappel, true, 'clause de rappel : ' + l.nom);
  for (const l of pretes) assert.deepEqual([l.temps, l.partPreteur], ['titulaire', 20], l.nom);
  assert.equal(lire('S.venteJoueurs?.accords?.length??0'), accords, 'toujours aucune vente conclue');

  // La carrière s'exporte et se recharge avec les réglages.
  jeu.call('import', { text: jeu.call('export').meta.exportText });
  assert.equal(lire('S.manager.delegation.offresConsigne'), 'tout');

  // « Moi » : ceux que le staff proposait sont retirés, sauf avec une offre à trancher (elle serait perdue).
  offrir('essai-attente', 0, 1);
  faire('S.economy.offers.at(-1).playerId=' + JSON.stringify(proposes()[0].id));
  const encore = proposes();
  confier('ventes', false);
  assert.equal(lire('S.manager.delegation.ventesStaff??null'), null);
  const offertes = lire('S.economy.offers.filter(o=>!o.spontaneous).map(o=>o.playerId)');
  assert.deepEqual(encore.filter(p => lire('!!S.economy.listings[' + JSON.stringify(p.id) + ']') !== offertes.includes(p.id)), []);
  assert.ok(offres().includes('essai-attente'), 'l’offre à trancher reste');
  // Plafond d'indemnité sous le seuil du staff : l'offre maximale reste au manager.
  confier('consigneOffres', 'valeur');
  faire('S.clubs[S.club].players[3].salary=100');
  const [max, valeur] = lire('(p=>[calIndemnite(p,1e9),transferValue(p)])(S.clubs[S.club].players[3])');
  assert.ok(max < valeur * .9, 'plafond sous la valeur : ' + max + ' / ' + valeur);
  offrir('essai-plafond', 3, 1);
  faire('S.economy.offers.at(-1).fee=' + max);
  clore();
  assert.ok(offres().includes('essai-plafond'), 'offre au maximum autorisé non refusée');

  // Nouvelle saison : les joueurs proposés l'an passé redeviennent proposables.
  confier('ventes');
  faire('S.manager.delegation.ventesStaff=[' + JSON.stringify(liste[0].id) + '];S.manager.delegation.ventesSaison=S.season-1');
  clore();
  assert.equal(lire('S.manager.delegation.ventesSaison'), lire('S.season'));

  console.log('Recrutement confié au staff : PASS (' + liste.length + ' proposés, ' + pretes.length + ' prêtés)');
} finally {
  jeu.bridge.close();
  fs.rmSync(dataDir, { recursive: true, force: true });
}
