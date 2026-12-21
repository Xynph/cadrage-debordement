'use strict';
// Source unique des noms de jobs du workflow « Tests JavaScript » (.github/workflows/tests.yml).
// Les outils de livraison (gates, diagnostics, métriques) importent ces constantes au lieu
// de recopier la liste : changer le nombre de shards ne demande qu'une modification ici et
// dans la matrice du workflow (tests/ci-report.cjs vérifie que les deux concordent).
// Sept runners × trois suites au plus (ci/run-shard-suites.sh, budget mémoire
// ci/suite-weights.json « memory ») : même couverture qu'avec dix runners × deux suites,
// sept places au lieu de dix sur les 20 jobs simultanés du dépôt public.
// Les 4 vCPU d'un runner GitHub sont 2 cœurs physiques (SMT) : mesuré sur le run
// 43326802384, quatre suites à la fois doublent la durée murale (médiane × 2,07) et font
// expirer les délais vm internes (finish_round 15 s). Les suites « exclusives »
// (ci/shard-tests.cjs isExclusive : ≥ EXCLUSIVE_WEIGHT s ou machine virtuelle node:vm)
// gardent donc un cœur physique : tant qu'une d'elles tourne, au plus EXCLUSIVE_CAP
// suites au total. La troisième place ne sert qu'aux suites légères.
// 19/11/2026 : dix runners (poids recalculés sur 8 runs verts du jour) ; pic simulé ~17 min contre ~24 à sept.
// 03/12/2026 : treize lots (787 min de suites mesurées, soit 39 min par lot à dix) ; dix jobs Godot (273 min, 39 min par job à sept).
// 05/12/2026 : quinze lots (accord du directeur) : pire lot simulé 39,9 min à treize, 35,1 min à quinze (43,9 min sur un runner 25 % plus lent).
// 06/12/2026 : dix-sept lots (accord du directeur) : le run de main 47694710293 a duré 49 min au pire lot à quinze (coupure à 50 min) ; poids relevés, pire lot simulé 38 min à quinze, 34 min à dix-sept (45 min à 1,3 fois plus lent).
// 07/12/2026 : limite du job « Suites i/17 » relevée de 50 à 90 min (tests.yml) : le lot 4 du run de main 47707165061 (simulé 38,8 min) a été coupé à 50 min sur un runner ~1,3 fois plus lent que les poids ; poids de planification de six suites grossies relevés (ci/suite-weights-planification.json), nombre de lots inchangé.
// 13/12/2026 : dix-neuf lots (accord de Léo, 13/12) : après la nuit du 11 au 12 (suites ajoutées) le pic rejoué dépassait 45 min (2723 s) ; 27 suites lourdes sans poids (dont responsabilites ≈ 870 s) sont maintenant pesées sur les mesures des runs de main des 12 et 13/12 : pic rejoué 2531 s à dix-neuf (2821 s à dix-sept). Le contrôle obligatoire est « Validation CI » : aucun nom de lot n'est exigé par la protection de main.
// 21/12/2026 : vingt-trois lots (décision de Léo du 21/12 : toutes les suites pesées ; direction : capacité ajoutée plutôt
// que plafond relevé). 811 suites comptaient 1 s faute de poids (136 min de travail réel, dont 29 suites de plus de 60 s) :
// pesées (ci/suite-weights-planification.json, ci/poids-planification.cjs), le pic rejoué de tests/ci-shard-replay.cjs
// passait de 2685 à 2906 s à dix-neuf lots (2719 à 21, 2620 à 22) ; 2497 s à vingt-trois (limite 2700, inchangée). 23 lots JS + 10 Godot = 33 jobs.
const SHARD_COUNT = 23;
// Sauvegarde de fin de saison (étape hors suites, dans le dernier lot) : médiane de 18 mesures 863 s, +15 %.
const MOBILITE_PREPARATION_S = 992;
const SHARD_PARALLEL = 3;
const PHYSICAL_CORES = 2;
const EXCLUSIVE_CAP = PHYSICAL_CORES;
const EXCLUSIVE_WEIGHT = 30;
// Suites qui occupent à elles seules les deux cœurs physiques pendant 35 à 75 min : chaque rechargement du budget joue deux
// carrières en processus séparés (cpu_pct 187 à 204 %). Une voisine de lot tourne alors à trois processus sur deux cœurs,
// environ une fois et demie plus lentement : recherche-ciblee 253 à 326 s au lieu de 152 s, puis coupée à 426 s sur un
// runner lent (main 2c490ece1 et 06af1fe14, lot 4). La répartition (ci/shard-tests.cjs) les compte pour deux suites.
const SUITES_DOUBLES = Object.freeze(['tests/budget-rechargement-2026.cjs', 'tests/budget-rechargement-7.cjs']);
// Jobs Godot : SDK 4.7.2 installé en CI, suites natives sous xvfb. Bloquants (14/11) : « Validation CI »
// en dépend dans le workflow ; sautés (donc sans effet) quand aucun fichier Godot ne change.
// 19/11/2026 : cinq jobs Godot. 26/11/2026 : six (les suites durent 218 min au total, 44 min par job à cinq, au bord du délai de 45 min ; 36 min à six).
// 28/11/2026 : sept (poids remesurés sur les batteries du 27-28/11 : 267 min au total, 44 min par job à six, au bord de la
// coupure de 45 min, des jobs coupés ce jour-là ; 38 min à sept). 10 lots JS + 7 Godot + classification = 18 jobs sur 20.
// 03/12/2026 : dix (accord de Léo via le directeur). 13 lots JS + 10 Godot = 23 jobs par batterie complète.
// 09/12/2026 : étape Godot à 75 min (job 85) au lieu de 45 : sur le run de main 48158495018, sept jobs sur dix ont été
// coupés à 45 min (≈ 510 min de suites pour 10 × 45). Nombre de jobs inchangé.
// 09/12/2026 (soir) : étape à 90 min, job à 100 : sur le run 48343165638 quatre jobs sur dix durent 71 à 76 min (poids inégaux) et deux
// ont été coupés à 75 min. Filet de sécurité seulement : les budgets par suite (ci/run-godot-suites.sh) restent la vraie protection.
const GODOT_SHARD_COUNT = 10;
// 21/12/2026 (décision de Léo) : deux suites Godot à la fois dans chaque job « Godot i/10 » (ci/run-godot-suites.sh, variable
// CD_GODOT_PARALLEL posée par tests.yml ; 1 = la série d'avant, exactement). Une suite Godot utilise ~112 % de CPU (médiane) et
// 2 à 3,3 Go au pire : deux tiennent sur les 2 cœurs physiques et 16 Go d'un runner. Pire lot simulé 69 -> 39 min
// (tests/ci-godot-parallele.cjs). Aucune limite relevée : délais par suite, de l'étape et du job inchangés. La garde
// (godot-garde.yml) reste en série.
const GODOT_PARALLEL = 2;
// Réservation mémoire d'une suite Godot sans mesure (Mo) : pic de 2 à 3,3 Go relevé sur les runners, arrondi au-dessus.
const GODOT_MEMORY_DEFAULT_MB = 3500;
// Suites Godot qui tournent SEULES même à deux places (jamais à côté d'une autre suite) :
//  - godot-engine : deux workers jumeaux et des exports de ~20 Mo, pic mémoire mesuré 6,6 Go (ci/suite-weights.json),
//    limite à 1,7 fois son poids seulement ;
//  - mesure-vitesse-jeu : mesure de la vitesse de la machine (coûts de référence de la jauge) ; une voisine fausserait la mesure.
// Ressources partagées entre deux suites (relevé du 21/12/2026) : TMPDIR propre à chaque suite (déjà) ; dossier user:// de Godot
// (profil par défaut quand CD_GODOT_DATA_DIR est absent, préférences, journaux) rendu propre à chaque suite par XDG_DATA_HOME
// dès deux places ; aucun port réseau ouvert par les suites ; aucune autre écriture repérée dans native/godot (les deux suites qui réimportent via des liens y sont exclusives ; les
// imports se font sur des copies) ; un seul serveur X (xvfb-run -a) partagé, sans capture d'écran de la racine (rendus lus dans
// le viewport) ; HOME et XDG_CACHE_HOME (archive Godot, cache Mesa) inchangés.
//  - godot-immersive-reception et godot-ligne-retour-decision : relancent un import Godot dans une copie du projet dont les
//    dossiers d'images sont des liens vers native/godot : l'import réécrit des fichiers .import partagés (relecture du
//    21/12/2026) ; à côté d'une autre suite, rouge intermittent possible.
//  - godot-portraits-prechauffage : chrono en millisecondes (1re Composition sous 250 ms) ; à côté d'une voisine, 258 ms au
//    meilleur de 3 (batterie à deux places du 21/12/2026, run 50828455977, lot 4) : seule, seuil inchangé.
const GODOT_EXCLUSIVES = Object.freeze(['tests/godot-engine.cjs', 'tests/mesure-vitesse-jeu.cjs',
  'tests/godot-immersive-reception.cjs', 'tests/godot-ligne-retour-decision.cjs', 'tests/godot-portraits-prechauffage.cjs']);
// Garde Godot sur les pushes de main (accord de Léo via le directeur, 01/12/2026 ; renverse « jamais à chaque fusion ») :
// 18 suites (ci/godot-garde.txt, ≈ 30 min de runner par run, mesuré le 02/12) sur trois jobs « Godot i/3 » du workflow à part
// « Garde Godot » (godot-garde.yml, accord de Léo via le directeur, 02/12/2026 : ne pas attendre derrière le JS). Les push de
// « Tests JavaScript » sautent le job godot ; schedule, workflow_dispatch et PR gardent ses dix jobs. Essai de deux semaines.
const GODOT_GARDE_COUNT = 3;
// Mode rapide (PR prête sans étiquette `batterie-complete`, 19/11/2026) : suites dont le poids ne dépasse pas
// RAPIDE_MAX_S, plus les suites modifiées par la PR quel que soit leur poids. La batterie complète tourne
// chaque nuit sur main (schedule ; chaque heure jusqu'au 21/12/2026, décision de Léo).
const RAPIDE_MAX_S = 60;
// Côté Godot (suites en série, démarrage du moteur compris) : 20 s ; une suite Godot sans mesure (30 s par défaut) en est exclue.
const RAPIDE_GODOT_MAX_S = 20;

const shardJob = (shard, count = SHARD_COUNT) => 'Suites ' + shard + '/' + count;
const SHARD_JOBS = Object.freeze(Array.from({ length: SHARD_COUNT }, (_, i) => shardJob(i + 1)));
// Nom affiché par GitHub quand la matrice entière est sautée (PR purement documentaire).
const SHARD_JOB_SKIPPED = 'Suites ${{ matrix.shard }}/' + SHARD_COUNT;
const OFFICIAL_JOBS = Object.freeze(['classification', ...SHARD_JOBS, 'Validation CI']);
const GODOT_JOBS = Object.freeze(Array.from({ length: GODOT_SHARD_COUNT },
  (_, i) => 'Godot ' + (i + 1) + '/' + GODOT_SHARD_COUNT));
// Nom brut d'un job « godot » sauté de tests.yml.
const GODOT_JOB_SKIPPED = 'Godot ${{ matrix.shard }}/' + GODOT_SHARD_COUNT;
// Jobs hors des listes exactes des gates : leur verdict est déjà porté par « Validation CI » (qui dépend d'eux),
// et ils sont sautés sur une PR sans fichier Godot, donc absents de la liste officielle.
// La seconde forme brute (total selon l'événement) reste reconnue : des PR ouvertes ont des runs joués avec le
// tests.yml de #1451, que les outils de livraison relisent encore.
const INFORMATIVE_JOB = /^Godot (?:[1-9][0-9]*|\$\{\{ matrix\.shard \}\})\/(?:[1-9][0-9]*|\$\{\{ github\.event_name == 'push' && [1-9][0-9]* \|\| [1-9][0-9]* \}\})$/;

// « Contrôle du run push » (#1938, créneau de nuit) : sauté dans les runs de PR, de push, de workflow_dispatch et dans
// les créneaux qui refont la batterie, mais listé quand même par GitHub ; « Validation CI » dépend de lui et porte son
// verdict. Sans cette exception, aucun run ne passait plus la liste exacte des gates (constaté le 20/12/2026).
const CONTROLE_PUSH_JOB = 'Contrôle du run push';

function isInformativeJob(job) {
  return typeof job?.name === 'string' && (INFORMATIVE_JOB.test(job.name) || job.name === CONTROLE_PUSH_JOB);
}
// Jobs du verdict officiel : tout sauf les jobs informatifs (un job inconnu reste compté,
// donc refusé par les contrôles de liste exacte).
function officialJobs(jobs) {
  return Array.isArray(jobs) ? jobs.filter(job => !isInformativeJob(job)) : jobs;
}
// Shards « Suites i/N » d'un run, quel que soit N (comparaisons avant/après un changement
// du nombre de shards). Renvoie null si la série est incomplète ou incohérente.
function shardSeries(jobs) {
  const shards = (jobs || []).filter(j => /^Suites [1-9][0-9]*\/[1-9][0-9]*$/.test(j?.name));
  if (!shards.length) return null;
  const count = Number(shards[0].name.split('/')[1]);
  const names = shards.map(j => j.name).sort();
  const expected = Array.from({ length: count }, (_, i) => shardJob(i + 1, count)).sort();
  if (names.length !== count || names.some((n, i) => n !== expected[i])) return null;
  return { count, jobs: shards };
}

module.exports = {
  SUITES_DOUBLES, MOBILITE_PREPARATION_S, SHARD_COUNT, SHARD_PARALLEL, PHYSICAL_CORES, RAPIDE_MAX_S, RAPIDE_GODOT_MAX_S, EXCLUSIVE_CAP, EXCLUSIVE_WEIGHT, GODOT_SHARD_COUNT, GODOT_PARALLEL, GODOT_MEMORY_DEFAULT_MB, GODOT_EXCLUSIVES, GODOT_GARDE_COUNT, SHARD_JOBS, SHARD_JOB_SKIPPED, OFFICIAL_JOBS,
  GODOT_JOBS, GODOT_JOB_SKIPPED, isInformativeJob, officialJobs, shardSeries, shardJob
};
