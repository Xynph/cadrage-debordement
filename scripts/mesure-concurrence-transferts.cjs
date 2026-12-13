'use strict';
// Mesure d'équilibre de la concurrence dans l'affaire de transfert (affaires-transferts.cjs, bloc `concurrence` du JSON) :
// carrière Monde (club 102), cadence hebdomadaire, graine fixe. Pendant la période des mutations (les clubs gérés n'enchérissent
// qu'alors), un manager lance chaque semaine jusqu'à --par-semaine affaires d'achat réalistes : postes où son effectif durable
// est le plus mince, offre au palier « équitable », demande du club acceptée, contrat au salaire et à la durée demandés par
// l'agent (contre-demande acceptée), surenchère « léger » une fois face à un rival, signature (sinon il se retire).
// Cible (directeur, 30/11/2026) : une affaire sur 6 à 8 disputée (au moins une surprise).
// Club à l'aise (enveloppe et caisse relevées chaque semaine de période) : on mesure la concurrence, pas le budget.
// Usage : node scripts/mesure-concurrence-transferts.cjs [--saisons 2] [--graine 4242] [--par-semaine 3] [--sortie f.json]
// Plusieurs graines : node scripts/carriere-graines.cjs --graines 4242,7,99 -- scripts/mesure-concurrence-transferts.cjs --graine {graine} --sortie c-{graine}.json
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const fs = require('node:fs'), path = require('node:path');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');

const args = process.argv.slice(2);
const opt = (nom, defaut) => { const i = args.indexOf(nom); return i >= 0 && args[i + 1] !== undefined ? args[i + 1] : defaut; };
const SAISONS = Number(opt('--saisons', 2)), GRAINE = Number(opt('--graine', 4242)), PAR_SEMAINE = Number(opt('--par-semaine', 3)), SORTIE = opt('--sortie', null);
const CLUB = 102, t0 = Date.now();
const log = (...x) => process.stderr.write(x.join(' ') + '\n');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, simulation: true, seed: GRAINE });
const run = src => jeu.bridge.vm.run(src);
const lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, start: 'premiers-clubs', varyCurrent: true }));
const essai = (commande, payload) => { const r = jeu.brut(commande, payload); return r.ok ? r.model.meta : { erreur: String(r.error) }; };

// Cibles de besoin : postes où l'effectif durable du club est le plus mince, puis meilleure note ; achetables (ni clause,
// ni raison de refus), indemnité raisonnable, aucune affaire déjà ouverte ou close pour ce joueur.
const CIBLES = n => `(()=>{const m=nativeSystems.domain('interclubMarket'),own=S.clubs[S.club],deja=new Set(Object.values(S.affairesTransferts?.affaires||{}).map(a=>a.playerId));
 const durable=pos=>own.players.filter(q=>q.pos===pos&&q.contractEnd>S.season&&!q.injury).length;
 return m.project().candidates.filter(c=>c.available&&!c.releaseReason&&!c.clause&&!deja.has(c.id)&&c.fee>=100000&&c.fee<=3e6)
  .map(c=>({id:c.id,sellerId:c.clubId,besoin:durable(c.pos),note:Math.round(Number(S.clubs[c.clubId].players.find(p=>p.id===c.id)?.rating)||0)}))
  .sort((a,b)=>a.besoin-b.besoin||b.note-a.note||(a.id<b.id?-1:1)).slice(0,${n});})()`;

const stats = { lancees: 0, disputees: 0, surprises: { club: 0, contrat: 0 }, perduesRival: 0, gagneesSurenchere: 0, conclues: 0, refusees: 0, retirees: 0, erreurs: {}, parSaison: {} };
const compter = (k, saison) => { stats[k]++; const p = stats.parSaison[saison] ??= { lancees: 0, disputees: 0, perduesRival: 0, conclues: 0 }; if (k in p) p[k]++; };
const erreur = e => { const k = String(e).slice(0, 80); stats.erreurs[k] = (stats.erreurs[k] || 0) + 1; };

// Une affaire jouée jusqu'au bout dans la semaine.
function affaire(c, saison) {
 const devis = essai('affaire_devis', { playerId: c.id, sellerId: c.sellerId });
 if (devis.erreur) return erreur(devis.erreur);
 const paliers = devis.devis.paliers, palier = paliers.find(p => p.indemnite === 'equitable' && !p.horsBudget) || paliers.find(p => !p.horsBudget);
 if (!palier) return erreur('hors budget');
 let m = essai('affaire_offre', { playerId: c.id, sellerId: c.sellerId, fee: palier.fee });
 if (m.erreur) return erreur(m.erreur);
 compter('lancees', saison);
 let a = m.affaire;
 const rival = () => {
  if (a.rival?.statut !== 'en_lice') return true;
  const r = essai('affaire_surencherir', { id: a.id, palier: 'leger' });
  if (r.erreur) { erreur(r.erreur); a = essai('affaire_abandonner', { id: a.id }).affaire || a; return false; }
  a = r.affaire;
  if (a.statut === 'perdu') return false;
  stats.gagneesSurenchere++; return true;
 };
 if (!rival()) return fin(a, saison);
 if (a.statut === 'a_traiter' && a.etape === 2 && a.club.demandeMin !== null) {
  m = essai('affaire_accepter_demande', { id: a.id });
  if (m.erreur) { erreur(m.erreur); a = essai('affaire_abandonner', { id: a.id }).affaire || a; return fin(a, saison); }
  a = m.affaire;
  if (!rival()) return fin(a, saison);
 }
 if (a.statut !== 'a_traiter' || a.etape !== 3) return fin(a, saison);
 const dc = essai('affaire_devis_contrat', { id: a.id });
 if (dc.erreur) { erreur(dc.erreur); a = essai('affaire_abandonner', { id: a.id }).affaire || a; return fin(a, saison); }
 let demande = dc.devis.agent.demande;
 for (let k = 0; k < 3 && a.statut === 'a_traiter' && a.etape === 3 && a.rival?.statut !== 'en_lice'; k++) {
  m = essai('affaire_contrat', { id: a.id, salaire: Math.max(1000, Math.min(100000, demande.salaire)), saisons: demande.saisons });
  if (m.erreur) { erreur(m.erreur); break; }
  a = m.affaire; if (a.agent.demande) demande = a.agent.demande;
 }
 if (!rival()) return fin(a, saison);
 if (a.statut === 'a_traiter' && a.etape === 4) {
  m = essai('affaire_signer', { id: a.id });
  if (m.erreur) erreur(m.erreur); else a = m.affaire;
 }
 if (a.statut === 'a_traiter') a = essai('affaire_abandonner', { id: a.id }).affaire || a;
 return fin(a, saison);
}
function fin(a, saison) {
 const brut = lire(`S.affairesTransferts.affaires[${JSON.stringify(a.id)}]`) || {};
 if ((brut.surprises || 0) > 0) { compter('disputees', saison); for (const e of brut.echanges.filter(x => x.kind === 'rival' && x.de !== 'nous')) stats.surprises[e.de === 'club' ? 'club' : 'contrat']++; }
 if (a.statut === 'perdu') compter('perduesRival', saison);
 else if (a.statut === 'conclu') compter('conclues', saison);
 else if (a.statut === 'refuse') stats.refusees++;
 else stats.retirees++;
}

for (let saison = 1; saison <= SAISONS; saison++) {
 const debut = Date.now();
 let semaine = -1;
 for (let garde = 0; garde < 120; garde++) {
  model = jeu.regler(model);
  const phase = run('S.phase');
  if (phase === 'ended') break;
  const w = Number(run('S.worldMode.week'));
  if (w !== semaine && phase === 'league' && !run('!!(S.live&&!S.live.finished)')) {
   semaine = w;
   const per = lire("nativeSystems.domain('interclubMarket').periode()");
   if (per.ouverte) {
    run('if(S.budgetTransferts)S.budgetTransferts.enveloppe=Math.max(S.budgetTransferts.enveloppe||0,(S.budgetTransferts.depense||0)+8e6);club().cash=Math.max(club().cash,3e7)');
    for (const c of lire(CIBLES(PAR_SEMAINE))) affaire(c, saison);
   }
  }
  if (model.next) model = jouerLeMatch(jeu, model); else model = jeu.regler(jeu.call('finish_round'));
 }
 log('Saison ' + saison + ' en ' + Math.round((Date.now() - debut) / 1000) + ' s : ' + JSON.stringify(stats.parSaison[saison] || {}));
 if (saison < SAISONS) model = jeu.regler(jeu.call('next_season', { confirmed: true }));
}
jeu.fermer();
const part = stats.lancees ? stats.disputees / stats.lancees : 0;
const rapport = { graine: GRAINE, club: CLUB, saisons: SAISONS, parSemaine: PAR_SEMAINE, dureeSecondes: Math.round((Date.now() - t0) / 1000),
 reglages: require('../native/engine/affaires-transferts.json').concurrence, ...stats, partDisputee: Math.round(part * 1000) / 1000, uneSur: part ? Math.round(10 / part) / 10 : null };
const json = JSON.stringify(rapport, null, 1);
if (SORTIE) { fs.mkdirSync(path.dirname(path.resolve(SORTIE)), { recursive: true }); fs.writeFileSync(SORTIE, json); } else process.stdout.write(json + '\n');
log('Affaires lancées ' + stats.lancees + ', disputées ' + stats.disputees + ' (une sur ' + rapport.uneSur + '), perdues au profit d’un rival ' + stats.perduesRival + ', surenchères gagnées ' + stats.gagneesSurenchere + ', conclues ' + stats.conclues);
