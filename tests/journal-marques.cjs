'use strict';
// Registre des marques de rejeu (journal-marques.cjs, étape 1 du découpage du moteur) : le rejeu doit poser EXACTEMENT
// les mêmes drapeaux « nativeAncien… » que l'ancien bloc écrit à la main dans worker.cjs (expressions figées ci-dessous,
// copiées de main au 20/12/2026), pour toute ligne de journal, et les retirer tous ensuite.
const assert = require('node:assert');
const { MARQUES, decoder, remettre } = require('../native/engine/journal-marques.cjs');

const ANCIEN = [
  ["nativeAnciennePaieStaffMonde", "replay.paieStaffMonde!==true"],
  ["nativeAncienForfaitStaff", "replay.staffForfait!==true"],
  ["nativeAncienRecuStaff", "replay.staffRecu!==true"],
  ["nativeAncienEffetsSimules", "replay.effetsSimules!==true"],
  ["nativeAncienBlessuresLongues", "replay.blessuresLongues!==true"],
  ["nativeAncienEffetsSelections", "replay.effetsSelections!==true"],
  ["nativeAncienOffresSelections", "replay.offresSelections!==true"],
  ["nativeAncienAmicaux", "replay.amicauxJouables!==true"],
  ["nativeAncienRepriseOuvre", "replay.repriseOuvre!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienAmicalDirect", "replay.amicalDirect!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienEquilibre", "replay.equilibreTactique!==true"],
  ["nativeAncienQualites", "replay.qualitesJoueurs!==true"],
  ["nativeAncienMemoireClub", "replay.memoireClub!==true"],
  ["nativeAncienProdiges", "replay.prodigesSansContrat!==true"],
  ["nativeAncienFeuilleAmicale", "replay.feuilleAmicale!==true"],
  ["nativeAncienVeilleDerby", "replay.veilleDerby!==true"],
  ["nativeAncienPresseRoles", "replay.c==='press_conference'&&replay.presseRoles!==true"],
  ["nativeAncienSeanceEte", "replay.c==='train'&&replay.seanceEte!==true"],
  ["nativeAncienRiviere", "replay.riviereCentre!==true"],
  ["nativeAncienResteNote", "replay.resteNote!==true"],
  ["nativeAncienArchives", "replay.archivesDetaillees!==true"],
  ["nativeAncienCourrierMutation", "replay.courrierMutation!==true"],
  ["nativeAncienVedettes", "replay.vedettes!==true"],
  ["nativeAncienEcartVedettes", "replay.vedettesEcart!==true"],
  ["nativeAncienMemoireJoueurs", "replay.memoireJoueurs!==true"],
  ["nativeAncienMentoratSuivi", "replay.mentoratSuivi!==true"],
  ["nativeAncienDispoHebdo", "replay.dispoHebdo!==true"],
  ["nativeAncienneReprise", "replay.repriseConseillee!==true"],
  ["nativeAncienBilanCourrier", "replay.bilanCourrier!==true"],
  ["nativeAncienAdieux", "replay.adieuxCourrier!==true"],
  ["nativeAncienDepartSuivi", "replay.departSuivi!==true"],
  ["nativeAncienCourrierRepos", "replay.courrierRepos!==true"],
  ["nativeAncienPointCrise", "replay.pointCrise!==true"],
  ["nativeAncienEnveloppe", "replay.enveloppeBudget!==true"],
  ["nativeAncienRapportsAvantSaison", "replay.rapportsAvantSaison!==true"],
  ["nativeAncienneRechercheFM", "replay.rechercheFM!==true"],
  ["nativeAncienDebuts", "replay.debutsJeune!==true"],
  ["nativeAncienCaps", "replay.capsJoueur!==true"],
  ["nativeAncienSouvenir", "replay.souvenirAnnee!==true"],
  ["nativeAncienJuillet", "replay.juillet!==true"],
  ["nativeAncienFinsJuillet", "replay.finsJuillet!==true"],
  ["nativeAncienneDotationJuillet", "replay.dotationCloture!==true"],
  ["nativeAncienSansRecuStaff", "replay.staffSansRecu!==true"],
  ["nativeAncienPrevisionSemaineOuverte", "replay.previsionSemaineOuverte!==true"],
  ["nativeAncienDefaiteRecit", "replay.defaiteRecit!==true"],
  ["nativeAncienPlafondRecit", "replay.plafondRecit!==true"],
  ["nativeAncienClubsGeresLibres", "replay.clubsGeresLibres!==true"],
  ["nativeAncienLibresDeValeur", "replay.libresDeValeur!==true"],
  ["nativeAncienPyramideStable", "replay.pyramideStable!==true"],
  ["nativeAncienPertinenceCourrier", "replay.pertinenceCourrier!==true"],
  ["nativeAncienVarieteRoutine", "replay.varieteRoutine!==true"],
  ["nativeAncienVarieteCourrier", "replay.varieteCourrier!==true"],
  ["nativeAncienDivisionChangee", "replay.divisionChangee!==true"],
  ["nativeAncienConqueteObtenue", "replay.conqueteObtenue!==true"],
  ["nativeAncienObjectifEffectif", "replay.objectifEffectif!==true"],
  ["nativeAncienLettreFinSaison", "replay.lettreFinSaison!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienJugementSaison", "replay.jugementSaison!==true&&replay.c==='new_career'"],
  ["nativeAncienReputationParcours", "replay.reputationParcours!==true&&replay.c==='new_career'"],
  ["nativeAncienAttributsStaff", "replay.attributsStaff!==true&&replay.c==='new_career'"],
  ["nativeAncienAttributsManager", "replay.attributsManager!==true&&replay.c==='new_career'"],
  ["nativeAncienDiplomesManager", "replay.diplomesManager!==true&&replay.c==='new_career'"],
  ["nativeAncienPasseManager", "replay.passeManager!==true&&replay.c==='new_career'"],
  ["nativeAncienMutationsPromus", "replay.mutationsPromus!==true&&replay.c==='new_career'"],
  ["nativeAncienAchatsPromu", "replay.achatsPromu!==true&&replay.c==='new_career'"],
  ["nativeAncienDettesEquilibre", "replay.dettesEquilibre!==true&&replay.c==='new_career'"],
  ["nativeAncienMargeSalaires", "replay.margeSalaires!==true&&replay.c==='new_career'"],
  ["nativeAncienBudgetSalaires", "replay.budgetSalaires!==true&&replay.c==='new_career'"],
  ["nativeAncienEclosions", "replay.eclosionsJeunes!==true&&replay.c==='new_career'"],
  ["nativeAncienPoidsLeviers", "replay.poidsLeviers!==true&&replay.c==='new_career'"],
  ["nativeAncienLibresCredibles", "replay.libresCredibles!==true"],
  ["nativeAncienCourbeAge", "replay.courbeAge!==true"],
  ["nativeAncienFormulationDepots", "replay.formulationDepots!==true"],
  ["nativeAncienJaugeConseil", "replay.jaugeConseil!==true"],
  ["nativeAncienSurcoutTitulaire", "replay.surcoutTitulaire!==true"],
  ["nativeAncienPrimeLibreValeur", "replay.primeLibreValeur!==true"],
  ["nativeAncienProlongeTitulaires", "replay.prolongeTitulaires!==true"],
  ["nativeAncienBlessuresReelles", "replay.blessuresReelles!==true"],
  ["nativeAncienPlaintesSuivantes", "replay.plaintesSuivantes!==true"],
  ["nativeAncienRenvoi", "replay.renvoiManager!==true"],
  ["nativeAncienAvisMiSaison", "replay.avisMiSaison!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienSeuilUltimatum", "replay.seuilUltimatum!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienAvisZoneRelegation", "replay.avisZoneRelegation!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienSursisRemontee", "replay.sursisRemontee!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienArchivesRivalites", "replay.archivesRivalites!==true"],
  ["nativeAncienPreContratQuitte", "replay.preContratQuitte!==true"],
  ["nativeAncienRealisme", "replay.realismeMatchs!==true"],
  ["nativeAncienneAvance", "replay.gestionAvance!==true"],
  ["nativeAnciennesGenes", "replay.genesSaison!==true"],
  ["nativeAncienMoralResultats", "replay.moralResultats!==true"],
  ["nativeAncienSerieDefaites", "replay.serieDefaites!==true"],
  ["nativeAnciennesDecisions", "replay.vraiesDecisions!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienneRepriseArrivee", "replay.repriseArrivee!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienRecupSemaine", "replay.recupSemaine!==true"],
  ["nativeAncienSeanceAvantMatch", "replay.seanceAvantMatch!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienVenteImposee", "replay.venteImposeePlafond!==true"],
  ["nativeAncienArgentVrai", "replay.argentVrai!==true"],
  ["nativeAncienGroupeComplet", "replay.groupeComplet!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienPreContratHerite", "replay.preContratHerite!==true"],
  ["nativeAncienNomsBlessures", "replay.nomsBlessures!==true"],
  ["nativeAncienEnfantsPays", "replay.enfantsPays!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienRelaisSuspendu", "replay.relaisSuspendu!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienDoublonPostes", "replay.doublonPostes!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienDilemmeSalaires", "replay.dilemmeSalaires!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienDemiEnveloppe", "replay.demiEnveloppe!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienGroupeSelection", "replay.c==='national_set_groupe'&&replay.groupeSelection!==true"],
  ["nativeAncienBerceaux", "replay.berceaux!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienConsignesCapitaine", "replay.c==='new_career'&&replay.consignesCapitaine!==true"],
  ["nativeAncienParcours", "replay.parcoursJoueur!==true"],
  ["nativeAncienAttribution", "replay.attributionMatch!==true"],
  ["nativeAncienPerteNommee", "replay.perteNommee!==true"],
  ["nativeAncienNiveauClassique", "replay.niveauClassique!==true"],
  ["nativeAncienPlafondMoral", "replay.plafondMoral!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienQuotaStaff", "replay.quotaStaff!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienMoralPreparation", "replay.moralPreparation!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienEliteStable", "replay.eliteStable!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienMemoireLongue", "replay.memoireLongue!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienArriveeClub", "replay.arriveeClub!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienVoixCourrier", "replay.voixCourrier!==true"],
  ["nativeAncienVoixPredecesseur", "replay.voixPredecesseur!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienMasseTenue", "replay.masseTenue!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienSalairesSaison", "replay.salairesSaison!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienRecit", "replay.recitMatchs!==true"],
  ["nativeAncienQuotaFeuille", "replay.quotaFeuille!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienPetitesGenes", "replay.petitesGenes!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienTroisCracks", "replay.troisCracks!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienDilemmeVeille", "replay.c==='new_career'&&replay.dilemmeApresMatch!==true"],
  ["nativeAncienPrimePesee", "replay.primePesee!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienAlertePostes", "replay.alertePostes!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienContrepartieSalaire", "replay.contrepartieSalaire!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienJokerQualifie", "replay.c==='promote_cover'&&replay.jokerQualifie!==true"],
  ["nativeAncienArriveeSansDepart", "replay.arriveeSansDepart!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienJeunesDabord", "replay.jeunesDabord!==true&&replay.c!=='set_tactics'"],
  ["nativeAncienVisagesJeunes", "replay.c==='new_career'&&replay.visagesJeunes!==true"],
  ["nativeAncienDebutCoherent", "replay.debutCoherent!==true&&replay.c!=='set_tactics'"]
];
assert.strictEqual(MARQUES.length, ANCIEN.length, 'autant de marques que dans le bloc d origine');
assert.strictEqual(new Set(MARQUES.map(m => m.ancien)).size, MARQUES.length, 'drapeau en double');
assert.strictEqual(new Set(MARQUES.map(m => m.marque + '/' + (m.sauf || m.seulement || ''))).size, MARQUES.length, 'marque en double');
for (const m of MARQUES) assert.strictEqual(typeof m.doc, 'string', 'marque sans explication : ' + m.marque);

const marques = [...new Set(MARQUES.map(m => m.marque))];
const refs = ANCIEN.map(([nom, expr]) => [nom, new Function('replay', 'return ' + expr)]);
const commandes = ['national_set_groupe', 'set_tactics', 'press_conference', 'train', 'advance_day', 'next_season', 'new_career'];
let lignes = 0;
for (const c of commandes) {
  // Ligne sans aucune marque, avec toutes, et avec chaque marque seule ou retirée seule.
  const cas = [{}, Object.fromEntries(marques.map(k => [k, true]))];
  for (const k of marques) { cas.push({ [k]: true }); const t = Object.fromEntries(marques.map(x => [x, true])); delete t[k]; cas.push(t); cas.push({ [k]: false }); }
  for (const marquesLigne of cas) {
    const replay = { c, ...marquesLigne };
    const ctx = { autre: 1 };
    decoder(ctx, replay);
    for (const [nom, f] of refs) assert.strictEqual(ctx[nom], f(replay), nom + ' / ' + c + ' / ' + JSON.stringify(marquesLigne));
    assert.strictEqual(Object.keys(ctx).length, ANCIEN.length + 1, 'seulement les drapeaux du registre');
    remettre(ctx);
    assert.deepStrictEqual(ctx, { autre: 1 }, 'remise à zéro complète');
    lignes++;
  }
}
// Étape 3 du découpage : la doc du format (commentaire d'en-tête d'action-journal.cjs) suit la table. Chaque marque y a sa
// phrase « "marque":true : … » et une explication non vide dans la table ; une marque documentée sans ligne de table n'est
// permise que pour les marques écrites à part (conditionnelles, sans drapeau « ancien » décodé par la table).
{
  const doc = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/engine/action-journal.cjs'), 'utf8');
  const documentees = new Set([...doc.matchAll(/^\/\/ ["`]([A-Za-z]+)["`]:true\b/gm)].map(x => x[1]));
  const sansDoc = MARQUES.filter(m => !documentees.has(m.marque)).map(m => m.marque);
  assert.deepStrictEqual(sansDoc, [], 'marques sans phrase « "marque":true : … » dans action-journal.cjs');
  const docVide = MARQUES.filter(m => !m.doc.trim()).map(m => m.marque);
  assert.deepStrictEqual(docVide, [], 'marques sans explication dans journal-marques.cjs');
  // annonceListe et directSelectionSeul : marques de création, écrites sur la seule ligne new_career et lues une fois (worker.cjs → initialize) pour poser
  // `S.national.annonce` et `S.national.directSeul` ; ensuite c'est la carrière qui porte la règle, aucun drapeau « ancien » par ligne à décoder.
  // centreActif : lue une seule fois à la création ou à l'import (worker.cjs) pour activer le centre de la carrière.
  const HORS_TABLE = ['semaineDoublon', 'defisConseil', 'courrierSansLimite', 'courrierSansPlafond', 'annonceListe', 'directSelectionSeul', 'choixFormation', 'salairesCredibles', 'prixFidelisation', 'preSaison', 'presseArrivee', 'prepaDepart', 'centreActif'];
  const orphelines = [...documentees].filter(d => !MARQUES.some(m => m.marque === d) && !HORS_TABLE.includes(d));
  assert.deepStrictEqual(orphelines, [], 'marques documentées absentes de la table');
}
// Une marque lue au rejeu doit aussi être écrite : sinon la partie jouée avec la nouvelle règle est reprise avec l'ancienne, et la
// suite du journal est perdue (arriveeSansDepart et jokerQualifie, #2194, réparées le 01/01/2027).
{
  const moteur = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/engine/worker.cjs'), 'utf8').replace(/^\s*\/\/.*$/gm, '');
  const jamaisEcrites = marques.filter(m => !new RegExp('[{,]\\s*' + m + ':|\\.' + m + '=(?!=)').test(moteur));
  assert.deepStrictEqual(jamaisEcrites, [], 'marques lues au rejeu mais jamais écrites par worker.cjs');
}
// Rejeux de juillet (bases figées du 16/12/2026) : chaque marque est d'avant la base (liste figée ci-dessous, relevée dans
// l'historique de worker.cjs) ou déclarée après elle, avec sa date, dans tests/helpers/mouvements-juillet.cjs (MARQUES_APRES_BASE) ;
// jamais les deux. Une marque nouvelle oubliée, ou une ancienne règle coupée par erreur à la bascule de ces rejeux, échoue ici.
{
  const AVANT_BASE = ['paieStaffMonde', 'staffForfait', 'staffRecu', 'effetsSimules', 'effetsSelections', 'offresSelections', 'amicauxJouables',
    'repriseOuvre', 'amicalDirect', 'equilibreTactique', 'qualitesJoueurs', 'memoireClub', 'prodigesSansContrat', 'feuilleAmicale', 'riviereCentre',
    'archivesDetaillees', 'courrierMutation', 'vedettes', 'memoireJoueurs', 'mentoratSuivi', 'dispoHebdo', 'repriseConseillee', 'bilanCourrier',
    'adieuxCourrier', 'departSuivi', 'debutsJeune', 'juillet', 'staffSansRecu', 'previsionSemaineOuverte'];
  const { MARQUES_APRES_BASE } = require('./helpers/mouvements-juillet.cjs');
  const apres = MARQUES_APRES_BASE.map(m => m.marque);
  for (const m of MARQUES_APRES_BASE) {
    assert.ok(!AVANT_BASE.includes(m.marque), 'marque d’avant la base du 16/12 déclarée après elle (règle coupée à tort) : ' + m.marque);
    assert.match(m.date, /^\d{4}-\d{2}-\d{2}$/, 'date de marque : ' + m.marque);
    assert.ok(m.date >= '2026-12-16', 'marque datée avant la base du 16/12 : ' + m.marque + ' ' + m.date);
  }
  assert.equal(new Set(apres).size, apres.length, 'marque déclarée deux fois après la base');
  for (const m of marques) assert.ok(AVANT_BASE.includes(m) !== apres.includes(m),
    'marque ' + m + ' : à déclarer dans MARQUES_APRES_BASE (tests/helpers/mouvements-juillet.cjs), « coupee: true » si elle change la bascule');
  for (const m of [...AVANT_BASE, ...apres]) assert.ok(marques.includes(m), 'marque inconnue du registre : ' + m);
}
console.log('ok journal-marques : ' + ANCIEN.length + ' marques, ' + lignes + ' lignes comparées');
