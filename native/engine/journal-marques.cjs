'use strict';
// Registre des marques de rejeu du journal d'actions (action-journal.cjs), étape 1 du découpage du moteur
// (captures/decoupage-moteur/PLAN.md). Chaque ligne : une marque « X:true » écrite sur les actions neuves, et le drapeau
// `nativeAncienY` que le rejeu d'une ligne SANS cette marque pose dans la VM pour garder l'ancien comportement.
// Ajouter une nouveauté = une ligne ici (plus de bloc à tenir à jour dans worker.cjs), plus sa phrase « "X":true : … »
// dans l'en-tête d'action-journal.cjs : tests/journal-marques.cjs refuse une marque sans phrase ou sans explication.
//   ancien    : nom du drapeau posé sur le contexte (lu par les modules : globalThis.<ancien>)
//   marque    : clé de la ligne de journal ; drapeau = (marque absente ou différente de true)
//   sauf      : commande dont la ligne ne porte jamais la marque (drapeau faux pour elle)
//   seulement : drapeau vrai seulement pour cette commande
//   doc       : pourquoi (ce que faisait le moteur avant la marque)
const MARQUES = Object.freeze([
  {ancien:"nativeAnciennePaieStaffMonde",marque:"paieStaffMonde",doc:"Avant paieStaffMonde : en carrière Monde, la paie des contrats du staff n'entrait pas au budget et aucun forfait n'était couvert par une séance (club-budget.cjs, staff-employment.cjs, #1519, 04/12/2026)."},
  {ancien:"nativeAncienForfaitStaff",marque:"staffForfait",doc:"Un journal v2 a pu confirmer un renfort au barème nominatif de l’époque."},
  {ancien:"nativeAncienRecuStaff",marque:"staffRecu",doc:"Avant staffRecu : la clôture retirait de la paie ordinaire les renforts du moment, et un club retrouvé sans cible ne soignait pas avec ses renforts au forfait."},
  {ancien:"nativeAncienEffetsSimules",marque:"effetsSimules",doc:"Avant effetsSimules : matchs suivis de loin avec l'ancien calcul d'usure et de blessure (league-detail.cjs)."},
  {ancien:"nativeAncienBlessuresLongues",marque:"blessuresLongues",doc:"Avant blessuresLongues : aucune blessure de match au-delà de 4 semaines (fragilite.cjs, effets-simules.cjs, blessures-match.json, 20/12/2026)."},
  {ancien:"nativeAncienEffetsSelections",marque:"effetsSelections",doc:"Avant effetsSelections : matchs de sélection sans fatigue ni blessure (international-native.cjs, lot F2)."},
  {ancien:"nativeAncienOffresSelections",marque:"offresSelections",doc:"Avant offresSelections : postes de sélectionneur d'avant le 07/12/2026 (offres d'office, prise de poste libre directe)."},
  {ancien:"nativeAncienAmicaux",marque:"amicauxJouables",doc:"Avant amicauxJouables : amicaux au courrier seulement, sans match, fatigue, blessure ni récupération (reprise.cjs)."},
  {ancien:"nativeAncienRepriseOuvre",marque:"repriseOuvre",sauf:"set_tactics",doc:"Avant repriseOuvre : « Nouvelle saison » s'ouvre à l'ouverture du calendrier (16 août) ; l'été du club repart de la reprise, sélections datées de l'ouverture (reprise.cjs, jourOuverture et ete ; international-native.cjs, ouvertureSaison)."},
  {ancien:"nativeAncienAmicalDirect",marque:"amicalDirect",sauf:"set_tactics",doc:"Avant amicalDirect : l'amical se dispute dès son jour, sans direct, et l'été des saisons suivantes est sauté. Une consigne tactique ne la porte pas (ligne courte) : elle ne fait avancer aucun jour."},
  {ancien:"nativeAncienEquilibre",marque:"equilibreTactique",doc:"Avant equilibreTactique : match du manager sans équilibre des consignes (EQUILIBRE, dist/match-pilotage.js)."},
  {ancien:"nativeAncienQualites",marque:"qualitesJoueurs",doc:"Ligne sans qualitesJoueurs (d'avant, ou portant seulement equilibreTactique) : match du manager créé en la rejouant sans l'effet des qualités des joueurs (QUALITES, dist/match-pilotage.js), comme à l'origine."},
  {ancien:"nativeAncienMemoireClub",marque:"memoireClub",doc:"Avant memoireClub : aucune ligne de mémoire du club écrite au passage de saison (memoire-club.cjs, 07/12/2026)."},
  {ancien:"nativeAncienProdiges",marque:"prodigesSansContrat",doc:"Avant prodigesSansContrat : un jeune de 15 ans pouvait être promu ou signer un contrat Espoir (academy-groups.cjs)."},
  {ancien:"nativeAncienFeuilleAmicale",marque:"feuilleAmicale",doc:"Avant feuilleAmicale : le jour d'un amical, les internationaux en tournée restaient sur la feuille jusqu'au coup d'envoi (avant-saison.cjs)."},
  {ancien:"nativeAncienVeilleDerby",marque:"veilleDerby",doc:"Avant veilleDerby : aucun courrier de la veille d'un derby (club-mail.cjs, 19/12/2026)."},
  {ancien:"nativeAncienPresseRoles",marque:"presseRoles",seulement:"press_conference",doc:"Avant presseRoles : le joueur affiché sous une question de conférence ne tenait pas forcément son rôle (press.cjs)."},
  {ancien:"nativeAncienSeanceEte",marque:"seanceEte",seulement:"train",doc:"Avant seanceEte : pendant l'été vécu jour après jour, « Effectuer la séance » ouvrait le calendrier au 17 août et l'été entier disparaissait (avant-saison.cjs seancesSuspendues, worker.cjs, 22/12/2026)."},
  {ancien:"nativeAncienRiviere",marque:"riviereCentre",doc:"Avant riviereCentre : ni total du centre ni départs notés pour la rivière des générations (academy.cjs)."},
  {ancien:"nativeAncienResteNote",marque:"resteNote",doc:"Avant resteNote : la transition annuelle arrondissait la note chaque saison et un déclin de moins d'un demi-point par an s'effaçait (in-season-development.cjs, 20/12/2026)."},
  {ancien:"nativeAncienArchives",marque:"archivesDetaillees",doc:"Avant archivesDetaillees : saison close archivée sans lignes finales ni phases finales (world-career.cjs, archiveDetail)."},
  {ancien:"nativeAncienCourrierMutation",marque:"courrierMutation",doc:"Avant courrierMutation : à la prise de poste, le courrier « à répondre » de l'ancien club restait ouvert (club-mail.cjs)."},
  {ancien:"nativeAncienVedettes",marque:"vedettes",doc:"Avant vedettes : aucun joueur ne refuse de venir pour la taille du club (club-budget.cjs, vedetteRefus)."},
  {ancien:"nativeAncienEcartVedettes",marque:"vedettesEcart",doc:"Avant vedettesEcart : un joueur refusait seulement au-delà de 10 points au-dessus de nos 15 meilleurs (club-budget.cjs, VEDETTE_ECART ; 5 depuis le 20/12/2026, affaires-transferts.json)."},
  {ancien:"nativeAncienMemoireJoueurs",marque:"memoireJoueurs",doc:"Avant memoireJoueurs : ni identité, ni mouvement, ni effectif de saison des joueurs du club (memoire-joueurs.cjs, 07/12/2026)."},
  {ancien:"nativeAncienMentoratSuivi",marque:"mentoratSuivi",doc:"Avant mentoratSuivi : aucun relevé de duo ni duo terminé écrit (staff-mentoring.cjs, 08/12/2026)."},
  {ancien:"nativeAncienDispoHebdo",marque:"dispoHebdo",doc:"Avant dispoHebdo : le relevé hebdomadaire du groupe ne comptait pas les joueurs disponibles (club-budget.cjs)."},
  {ancien:"nativeAncienneReprise",marque:"repriseConseillee",doc:"Avant repriseConseillee : un joueur resté en reprise sans décision du manager y restait (club-support.cjs)."},
  {ancien:"nativeAncienBilanCourrier",marque:"bilanCourrier",doc:"Avant bilanCourrier : pas de courrier récapitulatif à la fin du championnat (club-mail.cjs)."},
  {ancien:"nativeAncienAdieux",marque:"adieuxCourrier",doc:"Avant adieuxCourrier : pas de courrier « Les adieux de … » après le dernier match à domicile (club-mail.cjs)."},
  {ancien:"nativeAncienDepartSuivi",marque:"departSuivi",doc:"Avant departSuivi : un joueur suivi qui quitte le circuit restait en ligne « Retraité », sans lettre (liste-suivi.cjs, 14/12/2026)."},
  {ancien:"nativeAncienCourrierRepos",marque:"courrierRepos",doc:"Avant courrierRepos : courriers de repos d'un seul auteur et aucun avis écrit de Gabi (club-mail.cjs, 16/12/2026)."},
  {ancien:"nativeAncienPointCrise",marque:"pointCrise",doc:"Avant pointCrise : ni point de crise de Gabi après trois défaites, ni débrief remplacé (club-mail.cjs, 16/12/2026)."},
  {ancien:"nativeAncienEnveloppe",marque:"enveloppeBudget",doc:"Avant enveloppeBudget : enveloppe de transferts à 1,5 % des recettes, facteur confiance de 0,75 à 1,25 (budget-transferts.json, « ancien » ; 20/12/2026)."},
  {ancien:"nativeAncienRapportsAvantSaison",marque:"rapportsAvantSaison",doc:"Avant rapportsAvantSaison : missions et observations du recrutement n'avançaient pas avant la saison (avant-saison.cjs)."},
  {ancien:"nativeAncienneRechercheFM",marque:"rechercheFM",doc:"Avant rechercheFM : l'ancienne recherche ciblée (une à la fois, joueurs trouvés observés ; recherche-ciblee.cjs)."},
  {ancien:"nativeAncienDebuts",marque:"debutsJeune",doc:"Avant debutsJeune : aucun premier moment d'un jeune écrit ni courrier « Les débuts d'un jeune » (memoire-joueurs.cjs, club-mail.cjs)."},
  {ancien:"nativeAncienCaps",marque:"capsJoueur",doc:"Avant capsJoueur : aucun courrier « à savoir » pour un cap de lettre franchi par un joueur du club (club-mail.cjs, caps-joueurs.cjs, 19/12/2026)."},
  {ancien:"nativeAncienSouvenir",marque:"souvenirAnnee",doc:"Avant souvenirAnnee : aucun courrier « Il y a un an » (club-mail.cjs, 19/12/2026)."},
  {ancien:"nativeAncienJuillet",marque:"juillet",doc:"Avant `juillet` : les mouvements annoncés « le 1er juillet » n'avaient lieu qu'à la bascule de saison (calendrier-mutations.cjs, 15/12/2026)."},
  {ancien:"nativeAncienFinsJuillet",marque:"finsJuillet",doc:"Avant `finsJuillet` : fins de contrat et prêts du centre ou des clubs gérés attendaient la bascule (calendrier-mutations.cjs, 16/12/2026)."},
  {ancien:"nativeAncienneDotationJuillet",marque:"dotationCloture",doc:"Avant `dotationCloture` : les prolongations du 1er juillet comptaient 2,5 M€ par club géré, pas ce que la clôture verse."},
  {ancien:"nativeAncienSansRecuStaff",marque:"staffSansRecu",doc:"Avant staffSansRecu : une séance jouée sans reçu laissait la clôture retirer de la paie ordinaire les renforts réglés après elle, et la prévision comptait leur forfait de la semaine."},
  {ancien:"nativeAncienPrevisionSemaineOuverte",marque:"previsionSemaineOuverte",doc:"Avant previsionSemaineOuverte : la prévision de la semaine ouverte comptait la paie ordinaire du moment, pas celle de la séance."},
  {ancien:"nativeAncienParcours",marque:"parcoursJoueur",doc:"Avant parcoursJoueur : aucun fait de parcours (blessure, retour, prolongation, prêt) écrit dans la mémoire des joueurs (memoire-joueurs.cjs, 19/12/2026)."},
  {ancien:"nativeAncienDefaiteRecit",marque:"defaiteRecit",doc:"Avant defaiteRecit : une défaite marquante ne laisse ni mot du vestiaire ni souvenir dans la mémoire du club (club-mail.cjs, 19/12/2026)."},
  {ancien:"nativeAncienPlafondRecit",marque:"plafondRecit",doc:"Avant plafondRecit : le récit de défaite ne comptait pas dans le plafond de mails du jour (jusqu'à 4 le même jour) (club-mail.cjs, 21/12/2026)."},
  {ancien:"nativeAncienClubsGeresLibres",marque:"clubsGeresLibres",doc:"pendant une fenêtre de recrutement, un club géré estimait la note d'un libre par son seul salaire (recruitmentEvidence sans rapport) et signait sous sa limite de salaire seule (dist/ai-roster-cycle.js, affaires-transferts.json libre.clubsGeres, 21/12/2026)."},
  {ancien:"nativeAncienCourbeAge",marque:"courbeAge",doc:"Avant courbeAge : progression d'avant par âge (22 ans 1,4 ; 26 ans 1 ; 29 ans 0,5 ; 31 ans 0,15) et déclin de l'âge des courbes non multiplié (progression-age.json, development.js, lnr-v11-aging.js)."},
  {ancien:"nativeAncienFormulationDepots",marque:"formulationDepots",doc:"Avant formulationDepots : deux courriers d'adieux, de débuts d'un jeune ou de cap à la suite pouvaient porter la même formulation (club-mail.cjs)."},
  {ancien:"nativeAncienJaugeConseil",marque:"jaugeConseil",doc:"Avant jaugeConseil : la confiance affichée suivait le seul taux de victoires, et l'objectif du président comme les défis du conseil bougeaient une autre confiance que rien ne lisait (jauge-conseil.cjs, career-integration.js, 22/12/2026)."},
  {ancien:"nativeAncienSurcoutTitulaire",marque:"surcoutTitulaire",doc:"le salaire demandé par un joueur libre ou en fin de contrat valait son salaire de marché, même s'il serait titulaire chez nous (dist/economy.js salaryDemandBreakdown, club-budget.cjs surcoutTitulaire, affaires-transferts.json libre.surcoutTitulaire, 21/12/2026)."},
  {ancien:"nativeAncienPrimeLibreValeur",marque:"primeLibreValeur",doc:"Avant primeLibreValeur : la prime de signature d'un joueur libre ou d'un pré-contrat valait deux semaines de salaire, quelle que soit sa valeur (club-budget.cjs, calendrier-mutations.cjs, affaires-transferts.json libre, 21/12/2026)."},
  {ancien:"nativeAncienProlongeTitulaires",marque:"prolongeTitulaires",doc:"Avant prolongeTitulaires : un club géré laissait partir ses titulaires en fin de contrat faute de place sous sa limite de salaires ou au mérite (ai-roster-cycle.js, 21/12/2026)."},
  {ancien:"nativeAncienBlessuresReelles",marque:"blessuresReelles",doc:"Avant blessuresReelles : durée d’une blessure de match de 1 à 4 semaines, une sur huit de 5 à 16 (blessuresLongues), incidents de 1 à 8 semaines ; 1,45 blessé à la fois par club (fragilite.cjs, effets-simules.cjs, incidents-match.cjs, dist/rugby.js, blessures-match.json reelles, 22/12/2026)."},
  {ancien:"nativeAncienNomsBlessures",marque:"nomsBlessures",doc:"Avant nomsBlessures : dix types de blessure, un seul nom au-delà de 6 semaines (« Blessure à l’épaule » de 7 à 15 semaines, « Rupture des ligaments croisés » de 16 à 40 ; club-mail.cjs injuryKind, club-mail.json blessures.types, 22/12/2026)."},
  {ancien:"nativeAncienPlaintesSuivantes",marque:"plaintesSuivantes",doc:"Avant plaintesSuivantes : un joueur ayant déjà écrit sur son temps de jeu dans la fenêtre de 30 jours bloquait la plainte des autres (club-mail.cjs, 21/12/2026)."},
  {ancien:"nativeAncienRenvoi",marque:"renvoiManager",doc:"Avant renvoiManager : le conseil ne renvoyait jamais le manager, quelle que soit sa confiance (renvoi-manager.cjs, 22/12/2026)."},
  {ancien:"nativeAncienAvisMiSaison",marque:"avisMiSaison",sauf:"set_tactics",doc:"Avant avisMiSaison : le conseil n'écrivait que si la confiance baissait, même très loin de l'objectif à la mi-saison (renvoi-manager.cjs, 25/12/2026)."},
  {ancien:"nativeAncienAvisZoneRelegation",marque:"avisZoneRelegation",sauf:"set_tactics",doc:"Avant avisZoneRelegation : dans la zone de relégation, à moins de trois places de l'objectif à la mi-saison, le conseil n'écrivait rien (renvoi-manager.cjs, 27/12/2026)."},
  {ancien:"nativeAncienPreContratQuitte",marque:"preContratQuitte",doc:"Avant preContratQuitte : un pré-contrat signé par un club que le manager a quitté en cours de saison tombait au 1er juillet, prime perdue (calendrier-mutations.cjs, 24/12/2026)."},
  {ancien:"nativeAncienRealisme",marque:"realismeMatchs",doc:"Avant realismeMatchs : matchs avec moins de renvois aux 22 m et sur la ligne d'essai et moins de cartons jaunes (dist/rugby.js realismeRules, 25/12/2026)."},
  {ancien:"nativeAncienneAvance",marque:"gestionAvance",doc:"Avant gestionAvance : en fin de match, l'équipe qui mène de deux scores défendait toujours regroupée, quelle que soit sa consigne (dist/tactical-plans.js gestionAvance, 25/12/2026)."},
  {ancien:"nativeAnciennesGenes",marque:"genesSaison",doc:"Avant genesSaison : un international se plaignait de son temps de jeu sans compter ses matchs manqués en sélection (club-mail.cjs, scene-invitations.cjs), le courrier du week-end lisait le classement d'avant la journée et un match confié au staff ne disait rien des autres rencontres avant le lundi (match-multiplex.cjs completer), un retour de tournée était annoncé par deux courriers le même jour (international-native.cjs, reprise.cjs), le courrier du staff recruté ne nommait personne (staff-renouvellement.cjs, 25/12/2026)."},
  {ancien:"nativeAncienMoralResultats",marque:"moralResultats",doc:"Avant moralResultats : le moral du club ne revenait jamais vers ses résultats (+6 / −5 / +1 par match), et celui des clubs gérés revenait vers 75 (moral-vestiaire.cjs, dist/opposition.js MORAL_IA_MONDE, 26/12/2026)."},
  {ancien:"nativeAncienVenteImposee",marque:"venteImposeePlafond",doc:"Avant venteImposeePlafond : la vente imposée par le président (club joué et clubs gérés) se faisait à 80 % de la valeur, même au-dessus du plafond de l'indemnité (president-reprise.cjs, 27/12/2026)."},
  {ancien:"nativeAncienArgentVrai",marque:"argentVrai",doc:"Avant argentVrai : la vente proposée par le président pour rembourser le prêt de l'actionnaire dépassait le plafond de l'indemnité et pouvait viser un joueur en fin de contrat (club-owner.cjs) ; la fin de saison prévue comptait deux fois la réception de la semaine close et ne suivait pas une dépense de la semaine (club-budget.cjs), et la direction s'alarmait d'une autre prévision que celle des Finances (club-meetings.cjs, 27/12/2026)."},
  {ancien:"nativeAncienGroupeComplet",marque:"groupeComplet",sauf:"set_tactics",doc:"Avant groupeComplet : le directeur sportif prolongeait les mieux notés jusqu'au bout du budget, sans garder de quoi payer un groupe complet ; un gros club tombait à 30 joueurs en deux ans (prolongations-staff.cjs, 27/12/2026)."},
  {ancien:"nativeAncienSerieDefaites",marque:"serieDefaites",doc:"Avant serieDefaites : pendant une série de défaites, le capitaine gardait le mot du seul moral et Gabi conseillait encore gâteau et sortie (club-mail.cjs, 27/12/2026)."},
  {ancien:"nativeAnciennesDecisions",marque:"vraiesDecisions",sauf:"set_tactics",doc:"Avant vraiesDecisions : un joueur libre signé en juillet était annoncé le 17 août comme une arrivée du jour, l'avis de Gabi contredisait la vidéo de l'analyste (club-mail.cjs) et un entretien très réussi finissait sur « des choses me restent en travers » (conversations.cjs, 27/12/2026)."},
  {ancien:"nativeAncienneRepriseArrivee",marque:"repriseArrivee",sauf:"set_tactics",doc:"Avant repriseArrivee : dans un club déjà au travail avant l'arrivée du manager, Gabi avait arrêté le programme des amicaux dès la création (reprise.cjs dueDays, 27/12/2026)."},
  {ancien:"nativeAncienRecupSemaine",marque:"recupSemaine",doc:"Avant recupSemaine : la condition montrée restait celle du dernier match jusqu'à la séance de la semaine (recuperation-semaine.cjs, 27/12/2026)."},
  {ancien:"nativeAncienSeanceAvantMatch",marque:"seanceAvantMatch",sauf:"set_tactics",doc:"Avant seanceAvantMatch : la séance de la semaine tombait au coup d'envoi ; la condition affichée le jour du match était celle du lendemain du match précédent (world-career.cjs seanceDuMatin, 27/12/2026)."},
  {ancien:"nativeAncienPreContratHerite",marque:"preContratHerite",doc:"Avant preContratHerite : un pré-contrat signé par le nouveau club du manager avant son arrivée tombait au 1er juillet, et son joueur engagé ailleurs pouvait encore être prolongé ou approché (calendrier-mutations.cjs, 25/12/2026)."},
  {ancien:"nativeAncienGroupeSelection",marque:"groupeSelection",seulement:"national_set_groupe",doc:"Avant groupeSelection : le sélectionneur ne retouchait pas son groupe, commande refusée (international-native.cjs, 22/12/2026)."},
  {ancien:"nativeAncienBerceaux",marque:"berceaux",sauf:"set_tactics",doc:"Avant berceaux : aucun berceau ni premier club amateur tiré pour les jeunes nés dans la carrière (berceaux.cjs, 22/12/2026)."},
  {ancien:"nativeAncienConsignesCapitaine",marque:"consignesCapitaine",seulement:"new_career",doc:"Avant consignesCapitaine : carrière créée sans mémoire des consignes de match ni brassard (S.consignesCapitaine absent ; consignes-capitaine.cjs, 22/12/2026)."},
  {ancien:"nativeAncienEnfantsPays",marque:"enfantsPays",sauf:"set_tactics",doc:"Avant enfantsPays : ni nom de territoire pour un jeune d'outre-mer ou du Pacifique, ni moral des enfants du pays au derby, ni bassin visé par les recruteurs (enfants-pays.cjs, 22/12/2026)."},
  {ancien:"nativeAncienRelaisSuspendu",marque:"relaisSuspendu",sauf:"set_tactics",doc:"Avant relaisSuspendu : la feuille du staff pouvait remplacer un international au repos par un joueur suspendu (doublons.cjs comply, 25/12/2026)."},
  {ancien:"nativeAncienDoublonPostes",marque:"doublonPostes",sauf:"set_tactics",doc:"Avant doublonPostes : le XV type de la semaine de doublon prenait les mieux notés sans regarder leur poste (semaine-doublon.cjs xvType, 25/12/2026)."},
  {ancien:"nativeAncienDilemmeSalaires",marque:"dilemmeSalaires",sauf:"set_tactics",doc:"Avant dilemmeSalaires : l'argent d'un dilemme de gestion lisait le salaire hebdomadaire en milliers d'euros par an, montants 19 fois trop forts (dilemmes.cjs, 25/12/2026)."},
  {ancien:"nativeAncienDemiEnveloppe",marque:"demiEnveloppe",sauf:"set_tactics",doc:"Avant demiEnveloppe : « Couper en deux » (dilemme « Formation ou équipe première ») coûtait autant que les deux autres choix (dilemmes.cjs, dilemmes.json `avant`, 25/12/2026)."},
  {ancien:"nativeAncienAttribution",marque:"attributionMatch",doc:"Avant attributionMatch : le fait du journal ne nommait ni le tireur de la transformation ni le fautif (en-avant, pénalité, ballon perdu) ; récit, feuille et note les déduisaient chacun de leur côté (dist/rugby.js attributionRules, 22/12/2026)."},
  {ancien:"nativeAncienPerteNommee",marque:"perteNommee",doc:"Avant perteNommee : ballon perdu sur une pénalité jouée vite ou un ballon injouable sans nom dans le journal ; la feuille le donnait au dernier porteur connu (dist/rugby.js perteRules, 24/12/2026)."},
  {ancien:"nativeAncienNiveauClassique",marque:"niveauClassique",doc:"Avant niveauClassique : un niveau adverse Découverte ou Expert choisi par le manager restait en vigueur (worker.cjs ; choix retiré du jeu, 23/12/2026)."},
  {ancien:"nativeAncienSeuilUltimatum",marque:"seuilUltimatum",sauf:"set_tactics",doc:"Avant seuilUltimatum : le conseil ne posait son ultimatum que sous 30 de confiance, pas sous 35 (renvoi-manager.cjs, 27/12/2026)."},
  {ancien:"nativeAncienLibresDeValeur",marque:"libresDeValeur",doc:"Avant libresDeValeur : un club géré à 40 joueurs ou plus ne signait aucun libre, même bien meilleur que ses titulaires ; les meilleurs restaient sans club puis quittaient le jeu (dist/ai-roster-cycle.js, affaires-transferts.json libre.deValeur, 28/12/2026)."},
  {ancien:"nativeAncienPertinenceCourrier",marque:"pertinenceCourrier",doc:"Avant pertinenceCourrier : tout joueur au niveau de l'effectif réclamait du temps de jeu dès la 3e journée, un agent proposait aussi des joueurs impayables au salaire actuel, et le défi de classement du conseil ignorait l'objectif de saison (club-mail.cjs, defis-conseil.cjs, 28/12/2026)."},
  {ancien:"nativeAncienDivisionChangee",marque:"divisionChangee",doc:"Avant divisionChangee : après une montée ou une descente, les effectifs gérés ne bougeaient pas et l'objectif suivait la réputation."},
  {ancien:"nativeAncienQuotaStaff",marque:"quotaStaff",sauf:"set_tactics",doc:"Avant quotaStaff : aucune lettre ne prévenait avant un retrait de points pour le quota de formation, le conseil jugeait les victoires sans le retrait, et le directeur sportif pouvait laisser un poste à un seul joueur (club-mail.cjs, jauge-conseil.cjs, prolongations-staff.cjs, 28/12/2026)."},
  {ancien:"nativeAncienBudgetSalaires",marque:"budgetSalaires",seulement:"new_career",doc:"Avant budgetSalaires : carrière créée sans budget des salaires du conseil (S.budgetSalaires absent ; budget-salaires.cjs, 28/12/2026)."},
  {ancien:"nativeAncienLibresCredibles",marque:"libresCredibles",doc:"Avant libresCredibles : un joueur sans club demandait le salaire juste sans borne ni baisse avec le temps, gardait en salaire celui de son ancien contrat, et le marché libre montait jusqu'à un millier de noms (club-budget.cjs, dist/ai-roster-cycle.js, affaires-transferts.json libre.credible, 28/12/2026)."},
  {ancien:"nativeAncienSursisRemontee",marque:"sursisRemontee",sauf:"set_tactics",doc:"Avant sursisRemontee : un ultimatum manqué menait au renvoi à l’échéance, même avec confiance et classement en nette hausse (renvoi-manager.cjs, 28/12/2026)."},
].map(Object.freeze));

// Au rejeu d'une ligne : pose chaque drapeau « ancien » selon les marques de la ligne.
function decoder(ctx, replay) {
  for (const m of MARQUES) {
    if (m.seulement) ctx[m.ancien] = replay.c === m.seulement && replay[m.marque] !== true;
    else if (m.sauf) ctx[m.ancien] = replay[m.marque] !== true && replay.c !== m.sauf;
    else ctx[m.ancien] = replay[m.marque] !== true;
  }
}

// Après la commande rejouée : retire les drapeaux (le contexte repart propre).
function remettre(ctx) {
  for (const m of MARQUES) delete ctx[m.ancien];
}

module.exports = { MARQUES, decoder, remettre };
