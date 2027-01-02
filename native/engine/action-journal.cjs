'use strict';
// Journal d'actions de la carrière (docs/sauvegarde-journal-20261116.md).
//
// Le profil complet (`donnees.json`, ~23 Mo) n'est plus réécrit à chaque décision : chaque commande qui modifie la
// carrière ajoute une ligne de quelques centaines d'octets à `journal-actions.jsonl`, synchronisée sur disque avant
// la réponse. La sauvegarde complète suit la fréquence choisie dans les Réglages (jour, semaine, mois), la fermeture
// et « Sauvegarder ». Au chargement, les lignes postérieures à la dernière sauvegarde complète sont rejouées : le
// moteur est déterministe (graine, horloge et paramètres enregistrés par ligne).
//
// Format (une valeur JSON par ligne, terminée par « \n ») :
//   {"journal":1,"base":"<sha256 du donnees.json auquel le journal s'applique>"}          en-tête
//   {"c":"set_tactics","p":{…},"k":<horloge>,"s":<graine avant>,"e":<graine après>}       action
//   renvoiScoreVersion sur une action : version du renvoi des rencontres mises au calendrier et des matchs créés pendant
//   celle-ci (absent avant le lot : ancien renvoi, même pour une rencontre marquée).
//   {"publication":"<sha256>"}                                                            sauvegarde complète en cours
// Chaque action porte "contrats" : la version des règles de contrat du moteur qui l'a écrite (economy.js,
// CONTRACT_RULES_VERSION). 3 : règles de main et salaires (prix accepté, calcul de juillet du directeur sportif) ;
// 2 : règles de main seules (#1497). Sans ce champ (-3 au rejeu), calcul du jeu de base. La valeur explicite -4
// garde les primes intermédiaires sur 52 semaines et le calcul de base du directeur sportif.
// "effetsSimules":true : matchs suivis de loin avec le mécanisme commun d'effets (effets-simules.cjs) ; sans ce champ,
// ancien calcul de league-detail.cjs, quelle que soit la version de la sauvegarde complète.
// "effetsSelections":true : matchs de sélection (simulés) avec fatigue et blessures des joueurs de club (lot F2,
// international-native.cjs) ; sans ce champ, aucun effet de sélection, comme avant ce lot.
// "offresSelections":true : postes de sélectionneur du 07/12/2026 (candidatures et réponses, rares offres spontanées, aucune
// offre d'office, réputation gardée en quittant son club) ; sans ce champ, règles d'avant (international-native.cjs).
// "memoireClub":true : au passage de saison, ligne de la mémoire du club (S.memoireClub : bilan, capitaine, joueurs,
// affluence ; memoire-club.cjs, 07/12/2026) ; sans ce champ, rien n'est écrit, comme avant. Écrit sur la seule ligne
// next_season (seule commande qui passe la saison) : le journal reste léger.
// "memoireJoueurs":true : joueurs passés au club (S.memoireJoueurs : identité, arrivées et départs avec montant du grand
// livre, effectif et minutes de chaque saison ; memoire-joueurs.cjs, 07/12/2026) ; sans ce champ, rien n'est écrit, comme avant.
// Écrit sur les seules lignes de commandes qui peuvent toucher les clubs (même condition que le relevé, worker.cjs).
// "mentoratSuivi":true : suivi des duos de mentorat (S.mentoratSuivi : relevés de la qualité travaillée et duos terminés ;
// staff-mentoring.cjs, 08/12/2026) ; sans ce champ, rien n'est écrit, comme avant.
// "finisseurs":1 : les rencontres du club joué créées par la ligne reçoivent le banc de finisseurs (finisseurs.cjs :
//   plan par vagues, appliqué seul en direct) ; absent : aucun plan, comme avant. Pas écrit sur set_tactics (ne crée aucune rencontre : journal léger).
// "amicauxJouables":true : amicaux du club disputés par le staff (score, fatigue, blessures, commotion, récupération d’été,
// reprise.cjs) ; sans ce champ, l’amical reste un score au courrier, comme avant ce lot. La même marque type « commotion » la
// blessure d’un joueur en protocole, tous matchs (club-mail.cjs) ; sans elle, type tiré comme avant.
// "prodigesSansContrat":true : à 15 ans, un jeune du centre est sans contrat, promotion et contrat Espoir refusés jusqu'à
// ses 16 ans (academy-groups.cjs, 08/12/2026) ; sans ce champ, il peut signer comme avant.
// "feuilleAmicale":true : le jour d'un amical, les internationaux encore en tournée quittent la feuille du manager dès le
// passage du jour (avant-saison.cjs, 12/12/2026) ; sans ce champ, ils restent jusqu'au coup d'envoi, comme avant.
// "veilleDerby":true : la veille d'un match contre un rival désigné (derby), un courrier de Gabi, des supporters et du dernier
// duel (club-mail.cjs, 19/12/2026) ; sans ce champ, aucun courrier de ce type, comme avant.
// "semaineDoublon":true : règles de la semaine de doublon (semaine-doublon.cjs : relais, arrêt, bilan de retour, blessure en
// sélection, crédit JIFF des 33). Écrite quand le moteur est ouvert avec l'option `semaineDoublon` (le jeu, depuis son écran du
// 08/12/2026, et les tests qui la demandent) ; sans elle, rien de ce lot.
// "riviereCentre":true : total du centre à la clôture et départs des jeunes notés pour la rivière des générations
// (academy.cjs) ; sans ce champ, rien n'est noté et la saison s'affiche inconnue.
// "archivesDetaillees":true : la saison close garde aussi ses lignes finales et ses phases finales (`detail` de l'archive,
// world-career.cjs, 08/12/2026) ; sans ce champ, archive d'avant (rangs, champion, finaliste). Écrit sur la seule ligne next_season.
// "juillet":true : les mouvements annoncés « le 1er juillet » (pré-contrats, achats et ventes du club joué, accords des clubs gérés,
// retour des prêtés, nouveau salaire des prolongations du directeur sportif) s'exécutent ce jour-là (calendrier-mutations.cjs,
// calJuilletObserver, 15/12/2026) ; sans ce champ (ligne d'avant), ils attendent la bascule de saison, comme avant. Écrit sur toutes
// les lignes, sauf une consigne tactique.
// "finsJuillet":true : au 1er juillet, les joueurs en fin de contrat non prolongés deviennent libres (club du manager et clubs
// gérés) et les prêts du centre et des clubs gérés rentrent aussi (calendrier-mutations.cjs, 16/12/2026) ; sans ce champ (ligne
// d'avant, même marquée `juillet`), tout cela attend la bascule de saison. Écrit sur les mêmes lignes que `juillet`.
// "repriseOuvre":true : à l'intersaison, « Nouvelle saison » s'ouvre au jour de la reprise du club et les sélections vivent leur
// été en parallèle, au même jour (reprise.cjs, jourOuverture et ete ; avant-saison.cjs, summer) ; sans ce champ, il s'ouvre à
// l'ouverture du calendrier (16 août) et l'été du club repart de la reprise. Écrit sur toutes les lignes, sauf une consigne tactique
// (ligne courte : elle ne fait avancer aucun jour).
// "listeEurope":1 : sur la seule commande epcr_validate, version des règles de la liste européenne (liste-europe.cjs) ;
// les journaux d'avant n'ont ni cette commande ni cette marque et se rejouent sans rien écrire de plus.
// "equilibreTactique":true : seulement sur la ligne qui a créé le match du manager, avec l'équilibre des consignes du
// 07/12/2026 (rendement décroissant, contre du banc adverse, jeu risqué, ballon gardé : EQUILIBRE, dist/match-pilotage.js) ;
// sans ce champ, le match créé au rejeu garde les règles d'avant.
// "qualitesJoueurs":true : seulement sur la ligne qui a créé le match du manager avec l'effet des qualités des joueurs
// du 08/12/2026 (vitesse des ailiers, jeu au pied, endurance, jeu aérien, ballon porté, déblayage, touche des 3es
// lignes : QUALITES, dist/match-pilotage.js), marque distincte d'equilibreTactique ; sans ce champ (ligne d'avant, ou
// ligne portant seulement equilibreTactique), le match créé au rejeu garde les règles d'avant. Seules les rencontres
// mises au calendrier depuis le renvoi du 05/12/2026 (renvoiScoreVersion) y ont droit.
// "courrierMutation":true (next_season) : à la prise de poste dans un autre club, le courrier « à répondre » de l'ancien
// club est classé sans réponse (club-mail.cjs, quitterClub) ; sans ce champ, la boîte passe telle quelle, comme avant.
// "dispoHebdo":true : relevé hebdomadaire du groupe avec le nombre de joueurs disponibles (club-budget.cjs, récap de
// saison) ; sans ce champ, le relevé reste celui d'avant.
// "repriseConseillee":true : médical non confié, un joueur resté « en reprise » sans décision du manager reçoit à la
// séance suivante la reprise progressive conseillée (club-support.cjs) ; sans ce champ, il reste en reprise, comme avant.
// "presseRoles":true (press_conference) : le joueur affiché sous une question a le rôle dont elle parle et, après le
// match, l'a joué (press.cjs) ; sans ce champ, l'ancien choix, donc les mêmes morals au rejeu.
// "seanceEte":true (train) : pendant l'été vécu jour après jour (S.reprise, avant-saison.cjs seancesSuspendues), la séance est
// refusée jusqu'à l'ouverture du calendrier (22/12/2026) ; sans ce champ, elle ouvre le calendrier au 17 août, comme avant.
// "bilanCourrier":true : courrier récapitulatif à la fin de notre championnat (club-mail.cjs) ; sans ce champ, aucun
// courrier et aucune mémoire écrite.
// "adieuxCourrier":true : courrier « Les adieux de … » après le dernier match à domicile (club-mail.cjs) ; sans ce champ,
// aucun courrier.
// "departSuivi":true : un joueur suivi qui quitte le circuit sort de la liste de suivi avec une lettre du responsable du
// recrutement (liste-suivi.cjs, club-mail.cjs) ; sans ce champ, il reste en ligne « Retraité » et rien n'est écrit.
// "courrierRepos":true : courriers de repos (auteur et motif selon la situation, pas le même joueur en boucle) et avis
// écrit de Gabi, aussi sur la séance de la semaine (club-mail.cjs) ; sans ce champ, les textes et le rythme d'avant.
// "defisConseil":true (seulement sur la ligne new_career) : la carrière reçoit les défis de période du conseil (S.defisConseil,
// defis-conseil.cjs, 19/12/2026 : défi de 4 à 6 semaines coché seul, courrier du président, ±2 de confiance du conseil) ;
// sans ce champ, rien n'est écrit, comme avant (même règle que "visagesClub").
// "centreActif":true (lignes new_career et import) : le centre de formation est activé d'office (30/12/2026) ; sans ce champ, à la
// demande comme avant.
// "visagesJeunes":true (seulement sur la ligne new_career) : les moins de 20 ans reçoivent un portrait jeune (S.visagesJeunes,
// visages-jeunes.cjs, 02/01/2027) ; sans ce champ, portraits tirés sans regarder l’âge, comme avant.
// "choixFormation":true (seulement sur la ligne new_career) : entraînement et centre de formation à vrais choix (S.choixFormation,
// choix-formation.cjs, 22/12/2026) ; sans ce champ, règles d'avant.
// "preSaison":true (seulement sur les lignes new_career et next_season) : programme de pré-saison dès la reprise du club, pour tous
// les clubs (S.preSaison, programme-presaison.cjs, 25/12/2026) ; sans ce champ, aucune séance avant l'ouverture du calendrier.
// "salairesCredibles":true (seulement sur la ligne new_career) : salaires de départ resserrés avec un plancher par championnat,
// contrat espoir pour un jeune promu et jeunes du centre nettement sous les pros (S.salairesCredibles, starting-salaries.cjs,
// 28/12/2026) ; sans ce champ, règles d'avant.
// "prixFidelisation":true (seulement sur la ligne new_career) : fidéliser un jeune convoité coûte selon ce qu'il pourra valoir
// (S.prixFidelisation, choix-formation.json `fideliser.valeur`, 24/12/2026) ; sans ce champ, prix d'avant.
// "troisCracks":true : la nouvelle des cracks du centre n’annonce que les trois meilleurs (academy-follow-up.cjs, 31/12/2026) ; sans ce champ,
// quatre noms et « et N autre(s) », comme avant.
// "dilemmeApresMatch":true (seulement sur la ligne new_career) : carrière commencée la veille, le premier dilemme attend le premier match
// (S.dilemmesApresMatch, dilemmes-carriere.cjs, 31/12/2026) ; sans ce champ, il peut s’ouvrir dès le premier jour, comme avant.
// "consignesCapitaine":true (seulement sur la ligne new_career) : la carrière garde les consignes de match d'une rencontre à l'autre et
// connaît un capitaine et un vice (S.consignesCapitaine, consignes-capitaine.cjs, 22/12/2026) ; sans ce champ, rien, comme avant.
// "courrierSansLimite":true (seulement sur la ligne new_career) : la carrière porte S.courrierSansLimite, plus aucun plafond de
// mails par jour (club-mail.cjs plafondJour, defis-conseil.cjs ; décision de Léo du 22/12/2026) ; sans ce champ, la carrière
// rejouée garde cadence.maxParJour (3), comme avant.
// "courrierSansPlafond":true (seulement sur la ligne new_career, avec la précédente) : S.courrierSansLimite en version 2, ni
// plafond de mails par semaine et par catégorie, ni « un joueur n'écrit qu'une fois par jour » (club-mail.cjs receive, 23/12/2026) ;
// sans ce champ, version 1 : les deux règles restent (le plafond, pour les seuls courriers sans décision).
// "pointCrise":true : après la 3e défaite officielle de suite, une fois par série, Gabi écrit le point de crise (chiffres
// de la série, leviers) à la place du débrief du match (club-mail.cjs) ; sans ce champ, rien d'écrit, débrief d'avant.
// "defaiteRecit":true : après une défaite marquante (derby, au bout du suspense, lourde, blessure en match, 2e de suite), un mot
// du vestiaire ou du staff et un souvenir dans la mémoire du club, une fois par défaite (club-mail.cjs) ; sans ce champ, rien.
// "rapportsAvantSaison":true : avant la saison, chaque lundi franchi compte pour une semaine de travail du recruteur
// (avant-saison.cjs : missions et observations payées aboutissent, délai annoncé avec la file) ; sans ce champ, rien n'avance.
// "parcoursJoueur":true : faits du parcours d'un joueur (blessure, retour, prolongation, prêt : `faits` de S.memoireJoueurs,
// memoire-joueurs.cjs) ; sans ce champ, rien d'écrit (rejeu identique).
// "debutsJeune":true : premiers moments d'un jeune formé au club (première convocation, titularisation, essai : journal
// `debuts` de S.memoireJoueurs) et courrier « Les débuts d'un jeune » (club-mail.cjs) ; sans ce champ, rien d'écrit.
// "capsJoueur":true : courrier « à savoir » quand un joueur de notre club franchit un cap de lettre (club-mail.cjs, caps-joueurs.cjs,
// 19/12/2026) ; sans ce champ, rien d'écrit.
// "souvenirAnnee":true : courrier « Il y a un an » (un fait réel de la mémoire du club, daté de la saison précédente, une fois par mois
// au plus, jamais deux fois le même ; club-mail.cjs) ; sans ce champ, aucun souvenir n'est écrit.
// Marques suivantes : la phrase « sans ce champ » reprend l'explication de leur ligne de journal-marques.cjs.
// "paieStaffMonde":true : en carrière Monde, la paie des contrats du staff entre au budget (staff-employment.cjs, #1519,
// 04/12/2026) ; sans ce champ, ni paie du staff au budget Monde ni forfait couvert par une séance.
// "staffForfait":true : renforts du staff réglés au forfait ; sans ce champ, un journal v2 a pu confirmer un renfort au
// barème nominatif de l'époque.
// "staffRecu":true : reçu de séance du staff ; sans ce champ, la clôture retirait de la paie ordinaire les renforts du
// moment, et un club retrouvé sans cible ne soignait pas avec ses renforts au forfait.
// "amicalDirect":true (jamais sur set_tactics) : amical joué en direct à son jour ; sans ce champ, l'amical se dispute dès
// son jour, sans direct, et l'été des saisons suivantes est sauté.
// "vedettes":true : un joueur peut refuser de venir pour la taille du club (club-budget.cjs, vedetteRefus) ; sans ce
// champ, aucun refus.
// "rechercheFM":true : recherche ciblée « comme FM » (recherche-ciblee.cjs) ; sans ce champ, l'ancienne recherche
// ciblée (une à la fois, joueurs trouvés observés).
// "dotationCloture":true : les prolongations du 1er juillet comptent ce que la clôture verse (calendrier-mutations.cjs) ;
// sans ce champ, 2,5 M€ par club géré.
// "staffSansRecu":true : séance jouée sans reçu ; sans ce champ, la clôture retirait de la paie ordinaire les renforts
// réglés après elle, et la prévision comptait leur forfait de la semaine.
// "previsionSemaineOuverte":true : la prévision de la semaine ouverte compte la paie de la séance (club-budget.cjs) ;
// sans ce champ, elle comptait la paie ordinaire du moment.
// "vedettesEcart":true : une vedette refuse un club dont elle dépasse les 15 meilleurs de l'écart réglé dans
// affaires-transferts.json (vedette.ecart, 5 points depuis le 20/12/2026) ; sans ce champ, l'écart d'avant (10 points).
// "resteNote":true : la note de fin de saison garde le reste de son arrondi d'une saison à l'autre (p.dev.resteNote,
// in-season-development.cjs, 20/12/2026) ; sans ce champ, l'arrondi d'avant (un déclin de moins d'un demi-point s'efface).
// "blessuresLongues":true : une blessure de match sur huit environ dure de 5 à 16 semaines (blessures-match.json, fragilite.cjs,
// 20/12/2026) ; sans ce champ, de 1 à 4 semaines comme avant.
// "plafondRecit":true : le récit de défaite compte parmi les mails du jour (cadence.maxParJour, club-mail.cjs, 21/12/2026) ;
// sans ce champ, il passait en plus des autres (jusqu'à 4 mails le même jour).
// "plaintesSuivantes":true : le courrier « temps de jeu » va au plus lésé qui n'a pas déjà écrit dans la fenêtre de 30 jours
// (club-mail.cjs, 21/12/2026) ; sans ce champ, un joueur déjà servi bloquait la plainte des autres.
// "prolongeTitulaires":true : à la bascule, un club géré prolonge ses 15 meilleurs au poste comme des joueurs indispensables
// (limite de salaires frôlée, plafond de la ligue jamais franchi ; ai-roster-cycle.js, 21/12/2026) ; sans ce champ, règle d'avant.
// "primeLibreValeur":true : la prime de signature d'un joueur libre ou d'un pré-contrat vaut au moins une part de sa valeur
// (affaires-transferts.json libre, club-budget.cjs, calendrier-mutations.cjs, 21/12/2026) ; sans ce champ, deux semaines de salaire.
// "surcoutTitulaire":true : un joueur libre ou en fin de contrat qui serait titulaire chez nous demande +15 à +25 % de salaire
// (affaires-transferts.json libre.surcoutTitulaire, club-budget.cjs, 21/12/2026) ; sans ce champ, son salaire de marché.
// "clubsGeresLibres":true : pendant une fenêtre de recrutement, un club géré évalue la vraie note d'un libre à ±2 près et sa limite
// de salaire s'élargit de 3 % pour un libre (ai-roster-cycle.js, affaires-transferts.json libre.clubsGeres, 21/12/2026) ; sans ce champ, règle d'avant.
// "berceaux":true : tout jeune né dans la carrière, quelle que soit sa nationalité, reçoit un berceau (bassin de son pays) et un premier
// club amateur inventé, tirés par empreinte de son identifiant (berceaux.cjs, 22/12/2026) ; sans ce champ, aucun berceau.
// "enfantsPays":true : un jeune d'outre-mer ou du Pacifique porte un nom de son territoire, les enfants du pays alignés dans un
// derby relèvent un peu le moral et un club peut viser un bassin de son pays (enfants-pays.cjs, 22/12/2026) ; sans ce champ, rien.
// "blessuresReelles":true : la durée d’une blessure de match suit la loi réaliste des paliers (blessures-match.json reelles,
// fragilite.cjs dureeBlessureReelle, 22/12/2026 : environ 8 semaines en moyenne, une sur cinq de 13 à 30 semaines) ; sans ce champ,
// durée d’avant.
// "nomsBlessures":true : le type d’une blessure nouvelle est tiré dans la table élargie (club-mail.json blessures.types, types « noms »
// et réglages « nouveau », 22/12/2026 : au moins trois noms possibles pour chaque durée de 1 à 30 semaines) ; sans ce champ, table
// d’avant. Absent des lignes set_tactics : un type posé après un réglage de consignes vient toujours de la table d’avant (club-mail.cjs injuryKind).
// "enveloppeBudget":true : enveloppe de transferts à 3 % des recettes, facteur confiance de 0,5 à 1,25 (budget-transferts.json,
// 20/12/2026) ; sans ce champ, réglages d'avant (« ancien » du même fichier).
// "groupeSelection":true : le sélectionneur remplace un convoqué de son groupe (seules les lignes `national_set_groupe` portent
// ce champ ; international-native.cjs, 22/12/2026) ; sans lui, la commande est refusée.
// "annonceListe":true (seulement sur la ligne new_career) : le sélectionneur annonce sa liste dix jours avant le rassemblement
// (S.national.annonce, international-career.cjs, 22/12/2026) ; sans ce champ, la liste sort le premier jour, comme avant.
// Avec ce champ, un sélectionneur sans club ne reçoit plus ni dilemme ni imprévu du club de fond.
// "presseArrivee":true (seulement sur la ligne new_career) : la conférence de presse d'arrivée est convoquée le premier jour
// (press.cjs, 28/12/2026) ; sans ce champ, la semaine du premier match officiel, comme avant.
// "directSelectionSeul":true (seulement sur la ligne new_career) : le sélectionneur sans club dirige ses matchs en direct
// (S.national.directSeul, international-native.cjs, 22/12/2026) ; sans ce champ, ils sont simulés, comme avant.
// "courbeAge":true : progression par âge et déclin de l'âge réglés en données (progression-age.json, development.js ageGrowth,
// lnr-v11-aging.js, 22/12/2026) ; sans ce champ, courbe d'avant.
// "formulationDepots":true : deux courriers d’adieux, de débuts d’un jeune ou de cap à la suite n’ont jamais la même formulation
// (club-mail.cjs formulationSuivante, 22/12/2026) ; sans ce champ, formulation tirée sans regarder la précédente.
// "jaugeConseil":true : une seule confiance du conseil (jauge-conseil.json, jauge-conseil.cjs, 22/12/2026) : bilan jugé au regard de
// l'objectif du président, défis et objectif appliqués à S.trust et gardés d'un bilan à l'autre, champion = objectif tenu ; sans ce champ, règle d'avant.
// "mutationsPromus":true (seulement sur la ligne new_career) : un club géré qui monte achète aussi à d'autres clubs une fois la
// montée acquise (S.mutationsPromus, ai-roster-cycle.js, 29/12/2026) ; sans ce champ, il ne signe que des libres.
// "achatsPromu":true (seulement sur la ligne new_career) : l'été de sa montée, le club du manager achète à d'autres clubs pendant
// deux semaines, arrivée immédiate, et les autres promus passent tour par tour (S.achatsPromu, fenetre-promu.cjs, 30/12/2026).
// "dettesEquilibre":true (seulement sur la ligne new_career) : un club géré qui doit de l'argent vise l'équilibre, échéance comprise,
// jusqu'à avoir remboursé (S.dettesEquilibre, club-budget.cjs, 30/12/2026) ; sans ce champ, il vise la perte que son propriétaire comble.
// "margeSalaires":true (seulement sur la ligne new_career) : au départ, le club joué reste sous sa limite de salaires avec de
// la marge, et ses joueurs prolongent à l'échelle du club (S.margeSalaires, starting-salaries.cjs, 29/12/2026).
// "budgetSalaires":true (seulement sur la ligne new_career) : le conseil fixe un budget des salaires et refuse au-delà
// (S.budgetSalaires, budget-salaires.cjs, 28/12/2026) ; sans ce champ, aucune limite, comme avant.
// "eclosionsJeunes":true (seulement sur la ligne new_career) : chaque été, quelques joueurs de club de 20 à 24 ans éclosent dans les
// âges pauvres en potentiels de 80 et plus (S.eclosions, pyramide.json « eclosion », 30/12/2026) ; sans ce champ, aucun.
// "poidsLeviers":true (seulement sur la ligne new_career) : prix du billet, partenaire à la performance et projets pèsent
// jusqu'à 10 % des recettes chacun (S.poidsLeviers, poids-leviers.cjs, 29/12/2026) ; sans ce champ, comme avant.
// "renvoiManager":true : le conseil avertit, pose un ultimatum puis renvoie le manager (renvoi-manager.cjs, 22/12/2026) ; sur la ligne
// new_career, la carrière reçoit S.renvoi ; sans ce champ, rien n'est décidé, et une carrière créée sans lui n'est jamais renvoyée.
// Renvoyé, le manager reste sans club comme dans FM (23/12/2026) : le temps avance, candidatures ouvertes toute la saison, lettres des
// clubs, poste pris le lundi ; sans ce champ, candidatures à l'intersaison seulement (dist/manager-mobility.js).
// "jugementSaison":true (seulement sur la ligne new_career) : le conseil juge aussi la saison après la dernière journée et peut
// renvoyer le manager (S.renvoi.finSaison, renvoi-manager.cjs, 29/12/2026) ; sans ce champ, rien après la dernière journée, comme avant.
// "reputationParcours":true (seulement sur la ligne new_career) : titres, montées, maintiens, objectifs dépassés et renvois comptent
// dans la réputation du manager, et un club peut écrire l'été d'une belle saison (S.parcoursManager, reputation-manager.cjs,
// 30/12/2026) ; sans ce champ, réputation d'avant et aucune lettre.
// "passeManager":true (seulement sur la ligne new_career) : ce qui est choisi à la création du manager donne un appui et un poids,
// une première lettre et des retrouvailles (S.passeManager, passe-manager.cjs, 31/12/2026) ; sans ce champ, aucun effet, comme avant.
// "diplomesManager":true (seulement sur la ligne new_career) : le diplôme du manager a un effet et le suivant se passe en carrière
// (S.diplomesManager, diplomes-manager.cjs, 31/12/2026) ; sans ce champ, aucun effet, comme avant.
// "attributsStaff":true (seulement sur la ligne new_career) : chaque membre du staff a 19 attributs qui pèsent sur son travail
// (S.attributsStaff, attributs-staff.cjs, 31/12/2026) ; sans ce champ, seul son niveau compte, comme avant.
// "attributsManager":true (seulement sur la ligne new_career) : dix-sept attributs du manager, chacun avec un petit effet, qui montent
// par ses actes et ses diplômes (S.attributsManager, attributs-manager.cjs, 31/12/2026) ; sans ce champ, tout se passe comme avant.
// "avisMiSaison":true : le conseil écrit à la mi-saison quand le club a trois places de retard ou plus sur l'objectif
// (renvoi-manager.cjs, 25/12/2026) ; sans ce champ, aucune lettre tant que la confiance tient.
// "seuilUltimatum":true : le conseil pose son ultimatum sous 35 de confiance (renvoi-manager.cjs, 27/12/2026) ; sans ce champ, sous 30.
// "preContratQuitte":true : un pré-contrat signé par un club que le manager a quitté en cours de saison est honoré au 1er juillet
// (calendrier-mutations.cjs, 24/12/2026) ; sans ce champ, il tombe et la prime est perdue.
// "realismeMatchs":true : les matchs créés par la commande ont plus de renvois aux 22 m et sur la ligne d'essai et plus de cartons
// jaunes (dist/rugby.js, realismeRules, 25/12/2026) ; sans ce champ, réglages d'avant.
// "genesSaison":true : les absences en sélection comptent dans les demandes de temps de jeu, le week-end lit le classement du jour
// (autres rencontres jouées dès le résultat validé, même confié au staff), un retour de tournée n'est annoncé qu'une fois et le
// courrier du staff recruté nomme la personne (25/12/2026) ; sans cette marque, une ligne se rejoue comme avant.
// "moralResultats":true : chaque lundi, le moral de tous les clubs revient d'un quart vers leurs cinq derniers matchs
// (moral-vestiaire.cjs, 26/12/2026) ; sans cette marque, une ligne se rejoue avec l'ancien calcul.
// "plafondMoral":true : au-delà de 80, un gain de moral compte d'autant moins que le moral est haut ; les baisses restent entières
// (moral-vestiaire.cjs, freiner, 28/12/2026) ; sans cette marque, tout gain compte en entier.
// "moralPreparation":true : à la clôture de la préparation, le manager garde la moitié du moral gagné ou perdu (reprise.cjs
// moralGarde, 29/12/2026) ; sans cette marque, le moral repart du seul niveau de reprise.
// "eliteStable":true : le gain de niveau qu'une qualité au plafond ne peut plus recevoir va aux autres qualités, et la note au
// poste monte autant que le niveau (in-season-development.cjs gainSousPlafond), les derniers points (88 et plus) sont plus longs
// et une génération pauvre en grands potentiels est complétée à l'intersaison (pyramide.json, 29/12/2026) ; sur la ligne de création, les 17-19 ans du monde de départ ont
// de plus grands potentiels (releveDepart, 30/12/2026) ; sans cette marque, comme avant.
// "venteImposeePlafond":true : la vente que le président impose, au club joué comme aux clubs gérés, respecte le plafond de
// l'indemnité (president-reprise.cjs, 27/12/2026) ; sans cette marque, 80 % de la valeur sans plafond.
// "avisZoneRelegation":true : le conseil écrit aussi à la mi-saison quand le club est dans la zone de relégation, à une ou
// deux places de son objectif (renvoi-manager.cjs, 27/12/2026) ; sans ce champ, aucune lettre sous trois places de retard.
// "sursisRemontee":true : à l’échéance d’un ultimatum, confiance et classement nettement remontés valent un court sursis
// (renvoi-manager.cjs, 28/12/2026) ; sans ce champ, renvoi à l’échéance.
// "lettreFinSaison":true : cinq journées avant la fin, le président écrit quand le jugement de fin de saison menace le manager
// (renvoi-manager.cjs, 30/12/2026) ; sans ce champ, aucune lettre.
// "argentVrai":true : la vente proposée par le président pour rembourser le prêt de l'actionnaire respecte le plafond de
// l'indemnité et ne vise plus un joueur en fin de contrat (club-owner.cjs) ; la fin de saison prévue ne compte plus deux fois la réception de
// la semaine close et suit les dépenses de la semaine (club-budget.cjs), et la direction s'alarme sur ce même montant
// (club-meetings.cjs, 27/12/2026) ; sans cette marque, calculs d'avant.
// "groupeComplet":true : quand les prolongations sont confiées au staff, le directeur sportif garde de quoi payer un groupe complet
// avant de servir les plus chers (prolongations-staff.cjs, 27/12/2026) ; sans cette marque, les mieux notés d'abord.
// "serieDefaites":true : dès deux défaites de suite, le capitaine écrit sur un ton grave ; dès trois, Gabi ne conseille plus ni
// gâteau ni sortie (club-mail.cjs, 27/12/2026) ; sans cette marque, comme avant.
// "vraiesDecisions":true : signature d'un joueur libre annoncée dans la semaine ou pas du tout, avis de Gabi accordé à la vidéo de l'analyste,
// fin d'entretien accordée à un bilan très bon (club-mail.cjs, conversations.cjs, 27/12/2026) ; sans cette marque, comme avant.
// "repriseArrivee":true : la première saison, le programme des amicaux et le stage se décident au plus tôt le jour de l'arrivée du
// manager (reprise.cjs, 27/12/2026) ; sans cette marque, un club déjà au travail les voyait arrêtés à la création.
// "recupSemaine":true : la condition des joueurs du manager remonte un peu chaque jour jusqu'à la séance de la semaine, même valeur le jour du
// match (recuperation-semaine.cjs, 27/12/2026) ; sans cette marque, elle attend la séance.
// "seanceAvantMatch":true : la séance de la semaine est faite le matin du match du club, avant la feuille : condition et retours de
// blessure affichés sont ceux du coup d'envoi (world-career.cjs, 27/12/2026) ; sans cette marque, elle tombe au coup d'envoi.
// "gestionAvance":true : dans les matchs créés par la commande, l'équipe qui mène de deux scores en fin de match gère et défend plus
// bas, selon son avance et sa consigne « Fin de match » (dist/tactical-plans.js, 25/12/2026) ; sans ce champ, défense d'avant.
// "libresDeValeur":true : pendant une fenêtre de recrutement, un club géré signe un libre nettement meilleur que son titulaire, même à
// 40 joueurs ou plus, dans son budget (ai-roster-cycle.js, affaires-transferts.json libre.deValeur, 28/12/2026) ; sans ce champ, non.
// "pertinenceCourrier":true : plaintes de temps de jeu réservées aux titulaires et à la rotation après un vrai manque, agents avec
// des joueurs payables au prix de leur fiche, défi de classement borné par l'objectif (club-mail.cjs, defis-conseil.cjs, 28/12/2026) ; sans ce champ, règles d'avant.
// "varieteRoutine":true : lettres de routine (météo, pelouse, affluence, rivaux, échos du mercato) écrites avec la tournure la moins récemment
// servie (club-mail.cjs tournureRoutine, 30/12/2026) ; sans ce champ, les deux ou trois tournures d'avant.
// "varieteCourrier":true : même tirage pour les lettres qui reviennent le plus (blessure, kiné, séance, vidéo, arbitre, article, anniversaire, tour
// des championnats…, club-mail-routine.json `courrier` et `mots`, 30/12/2026) ; sans ce champ, les formulations de club-mail.json.
// "libresCredibles":true : un joueur sans club ne demande pas plus que ses pairs sous contrat et baisse ses exigences avec le temps ; le
// marché libre est borné par club (club-budget.cjs, ai-roster-cycle.js, affaires-transferts.json libre.credible, 28/12/2026) ; sans ce champ, non.
// "conqueteObtenue":true : un match créé compte « gagnée » la mêlée ou la touche finie par une pénalité ou un coup franc pour l'équipe qui introduit
// ou lance (dist/tactical-plans.js compterConqueteObtenue, 28/12/2026) ; sans ce champ, elle compte comme perdue.
// Ligne new_career seulement, `occasionsMarche` : certaines saisons, à une date tirée de la carrière, un bon joueur se retrouve libre
// et nous écoute quelques semaines (affaires-transferts.json libre.occasions, 28/12/2026) ; sans ce champ, jamais.
// Ligne new_career seulement, `libresDebut` : première saison, les clubs gérés signent les libres de valeur dès la création puis au fil des
// premiers jours (ai-roster-cycle.js, affaires-transferts.json libre.deValeur.debut, 28/12/2026) ; sans ce champ, rien avant la semaine 13.
// "preContratHerite":true : un pré-contrat signé par un club avant que le manager le rejoigne est honoré au 1er juillet, et son joueur
// engagé ailleurs n'est plus prolongé ni approché (calendrier-mutations.cjs, 25/12/2026) ; sans ce champ, il tombe.
// "quotaStaff":true : une lettre prévient quand la moyenne du quota de formation passe sous l'exigé, le conseil juge un club
// sanctionné sur son classement réel, et le directeur sportif garde de quoi tenir chaque poste et le quota (club-mail.cjs,
// jauge-conseil.cjs, prolongations-staff.cjs, 28/12/2026) ; sans ce champ, comme avant.
// "quotaFeuille":true : le staff compose selon la moyenne de formés de la saison (retard rattrapé, avance utilisable, XV jamais
// nettement affaibli) et Gabi prévient la veille quand l'effectif ne suffit pas (jiff.cjs, 29/12/2026) ; sans cette marque,
// l'exigé à chaque match, sans lettre.
// "relaisSuspendu":true : la feuille du staff ne remplace plus un international au repos par un joueur suspendu
// (doublons.cjs, 25/12/2026) ; sans ce champ, le suspendu peut y entrer comme avant.
// "doublonPostes":true : le XV type de la semaine de doublon met chacun à son poste (semaine-doublon.cjs, 25/12/2026) ; sans ce
// champ, les mieux notés du club occupent les premières places libres, relais compris.
// "dilemmeSalaires":true : l'argent d'un dilemme de gestion compte en vraies semaines de salaires du club (dilemmes.cjs,
// 25/12/2026) ; sans ce champ, montants d'avant, 19 fois trop forts.
// "demiEnveloppe":true : « Couper en deux » (dilemme « Formation ou équipe première ») coûte moitié moins que les deux autres choix
// (dilemmes.json, 25/12/2026) ; sans ce champ, même prix qu'eux.
// "attributionMatch":true : un match créé nomme dans son journal le tireur de la transformation et le fautif (en-avant,
// pénalité, ballon perdu), lus par le récit, la feuille et la note (dist/rugby.js, 22/12/2026) ; sans ce champ, attribution d'avant.
// "perteNommee":true : seulement sur la ligne qui a créé le match du manager : ballon perdu sur une pénalité jouée vite ou un
// ballon injouable nommé lui aussi (dist/rugby.js, perteRules, 24/12/2026) ; sans ce champ, journal du match d'avant.
// Ligne new_career seulement, `rolesPromis` : le rôle promis au contrat est sanctionné (role-contrat.cjs, S.rolesPromis, 22/12/2026) ;
// sans ce champ, la carrière se rejoue sans avertissement ni demande de départ.
// "prepaDepart":true : ligne new_career seulement : la carrière neuve part avec la préparation collective « défense » au lieu
// d'aucune (worker.cjs, 28/12/2026) ; sans ce champ, la carrière se rejoue sans préparation choisie.
// Ligne new_career seulement, `departSerein` : la confiance du conseil part à « Solide » (72, favori 78) au lieu de 60
// (jauge-conseil.cjs, 28/12/2026), et un poste pris ensuite aussi ; un club dont la saison prévue finirait sous son matelas reçoit la trésorerie qui l'en sort ; sans ce champ, 60 comme avant.
// "niveauClassique":true : la commande joue au niveau Classique, quel que soit le niveau enregistré (choix de difficulté
// retiré du jeu, 23/12/2026, worker.cjs) ; sans ce champ, le niveau choisi alors reste en vigueur.
// "pyramideStable":true : les jeunes des centres arrivent moins forts sous les grands championnats, les potentiels de 90 et plus sont
// plus rares et le bilan de saison borne la hausse d'un joueur créé par le jeu ;
// un joueur déjà au-dessus de sa petite division apprend moins vite et un renfort créé par le jeu est noté à son niveau (pyramide.json, 28/12/2026) ; sans ce champ, règles d'avant.
// "divisionChangee":true : à l'intersaison, un club géré relégué vend ses joueurs trop forts, un promu recrute des libres avec ses
// moyens, et leur objectif suit la force de l'effectif (affaires-transferts.json divisionChangee, 28/12/2026) ; sans ce champ, non.
// "objectifEffectif":true : à partir de la deuxième saison, l'objectif d'un club resté dans sa division mêle sa réputation et la
// force de son effectif (affaires-transferts.json objectifEffectif, 28/12/2026) ; sans ce champ, la réputation seule.
// "archivesRivalites":true : en carrière Monde, la saison finie est archivée dans les rivalités et la pression des bancs retombe
// (club-world.cjs, 29/12/2026) ; sans ce champ, non.
// "arriveeClub":true : à l'arrivée dans un club, treize lettres présentent la maison et une promesse est demandée, jugée à trente jours
// (courrier-arrivee.cjs, S.arriveeClub, 02/01/2027) ; sans ce champ, rien : ni lettre ni promesse.
// "voixCourrier":true : lettres du président, des agents, du directeur sportif… tirées de club-mail-voix.json et lettres d'arrivée aux
// nouvelles tournures, celles du président selon son tempérament (02/01/2027) ; sans ce champ, les textes d'avant, au mot près.
// "voixPredecesseur":true : la lettre du prédécesseur est écrite d'une seule voix parmi six, par carrière et par club, et signée
// (courrier-arrivee.cjs, 02/01/2027) ; sans ce champ, les textes d'avant.
// "debutCoherent":true : les lettres d'arrivée disent l'objectif comme les écrans (« top 12 », « le titre ») et la promesse ne
// nomme aucun joueur parti en tournée ou en sélection (courrier-arrivee.cjs, 02/01/2027) ; sans ce champ, les lettres d'avant.
// "memoireLongue":true : beaux moments gardés dans la mémoire du club et lettres souvenir à 1, 2, 3 et 5 ans, quatre par saison au
// plus (courrier-souvenirs.cjs, 30/12/2026) ; sans ce champ, la lettre « Il y a un an » d'avant et aucun moment gardé.
// "masseTenue":true : un club géré reste sous sa limite de salaires (prolongations rabotées, départs des moins utiles, recrue
// contre un remplaçant ; dist/ai-roster-cycle.js, 29/12/2026) ; sans ce champ, il peut la dépasser.
// "petitesGenes":true : saison finie, plus de courrier de temps de jeu ni de proposition de joker (30/12/2026) ; sans ce
// champ, les courriers d'avant.
// "primePesee":true : une prime de match échangée contre du salaire est pesée selon les matchs attendus, l'âge, la santé et
// l'agent, et ses répliques tournent (nego-donnant.cjs, 30/12/2026) ; sans ce champ, échange presque toujours accepté.
// "alertePostes":true : les postes sans personne sont retenus chaque matin, pour n'avertir que quand leur liste change puis la
// veille du match (alerte-postes.cjs, 30/12/2026) ; sans ce champ, rien n'est retenu.
// "contrepartieSalaire":true : une négociation ouverte par cette ligne ne baisse presque plus le salaire sans contrepartie, et
// l'agent dit ce qui le ferait bouger (nego-donnant.cjs, 30/12/2026) ; sans ce champ, il rendait sa marge à qui insistait.
// "jokerQualifie":true : un renfort signé peut être aligné (ni suspendu ni en sélection) et, quand le staff tient la feuille,
// il y prend sa place (club-budget.cjs, gestion.cjs, 31/12/2026) ; sans ce champ, l'ancien choix et l'ancienne feuille.
// "arriveeSansDepart":true : à la conférence d'arrivée, la question de carrière porte sur la méthode, pas sur un départ
// (press.cjs, 31/12/2026) ; sans ce champ, les questions d'avant.
// "jeunesDabord":true : un jeune du centre monté pour un match ne pèse pas sur la paie, et les renforts signés en second choix
// ne prennent que les places où ils sont nettement meilleurs que lui (club-budget.cjs, gestion.cjs, 31/12/2026) ; sans ce
// champ, il est payé cette semaine-là et le champ `complement` d'un renfort est ignoré.
// "salairesSaison":true : un achat ou pré-contrat qui prend effet au 1er juillet est jugé sur la masse salariale prévue de la
// saison suivante, et une prolongation sur ce qui y reste (budget-salaires.cjs, 30/12/2026) ; sans ce champ, sur les salaires du moment.
// "recitMatchs":true : un match créé raconte ses courses comme des séquences de temps de jeu (dist/restarts.js recitSequence,
// 29/12/2026, texte seul) ; sans ce champ, les phrases d'avant.
// Journal léger : `vRegion`, `niveauClassique`, `attributionMatch`, `vedettes`, `berceaux`, `enfantsPays`, `relaisSuspendu`, `doublonPostes`, `dilemmeSalaires`, `demiEnveloppe`, `vedettesEcart`, `resteNote`, `blessuresLongues`, `blessuresReelles`, `nomsBlessures`, `enveloppeBudget`, `plafondRecit`, `plaintesSuivantes`, `prolongeTitulaires`, `primeLibreValeur`, `surcoutTitulaire`, `clubsGeresLibres`, `libresDeValeur`, `libresCredibles`, `divisionChangee`, `objectifEffectif`, `pyramideStable`, `conqueteObtenue`, `jaugeConseil`, `renvoiManager`, `avisMiSaison`, `seuilUltimatum`, `courbeAge`, `formulationDepots`, `riviereCentre`, `prodigesSansContrat` et `semaineDoublon` sont absents des lignes set_tactics (aucun effet sur elles).
// La marque « publication » est écrite avant le renommage du nouveau profil : si l'application s'arrête entre ce
// renommage et la remise à zéro du journal, les actions qui précèdent la marque sont déjà dans le profil publié.
// Une dernière ligne incomplète (coupure pendant l'ajout) n'a jamais été confirmée au joueur : elle est ignorée.
const fs = require('node:fs');
const path = require('node:path');
const { createHash, randomUUID } = require('node:crypto');

const FILE = 'journal-actions.jsonl';
// Absence de version : offre et relance du règlement antérieur au plafond d'indemnité.
const TRANSFERTS = 2;
const POLICIES = Object.freeze(['jour', 'semaine', 'mois']);
// « Chaque semaine » par défaut : la semaine est l'unité du rugby (un match, une clôture) ; le journal protège déjà
// chaque décision, la fréquence ne borne que le temps de reprise au chargement (au plus une semaine à rejouer).
const DEFAULT_POLICY = 'semaine';
const PREFERENCES_FILE = 'interface.json';
const PREFERENCES_MAX_BYTES = 16 * 1024;

const sha256 = data => createHash('sha256').update(data).digest('hex');

function fsyncFile(target) {
  const fd = fs.openSync(target, 'r+');
  try { fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
}

// Fréquence de la sauvegarde complète : option du moteur (tests, CD_SAUVEGARDE_AUTO), sinon préférence « autosave »
// du fichier d'interface que Godot tient dans le même dossier de profil. Fichier absent ou valeur inconnue : défaut
// (Godot signale lui-même une préférence illisible).
function readPolicy(dataDir, override) {
  if (POLICIES.includes(override)) return override;
  try {
    const file = path.join(dataDir, PREFERENCES_FILE);
    if (fs.statSync(file).size > PREFERENCES_MAX_BYTES) return DEFAULT_POLICY;
    const value = JSON.parse(fs.readFileSync(file, 'utf8'))?.autosave;
    return POLICIES.includes(value) ? value : DEFAULT_POLICY;
  } catch { return DEFAULT_POLICY; }
}

// Lundi de la semaine d'une date ISO (AAAA-MM-JJ), en UTC.
function monday(iso) {
  const t = Date.parse(iso + 'T00:00:00Z');
  if (!Number.isFinite(t)) return iso;
  const day = (new Date(t).getUTCDay() + 6) % 7;
  return new Date(t - day * 86400000).toISOString().slice(0, 10);
}

// Une sauvegarde complète est-elle due ? `last` et `now` : {date: 'AAAA-MM-JJ'|null, season, round}.
function due(policy, last, now) {
  if (!last || !now) return false;
  if (last.date && now.date) {
    if (policy === 'jour') return now.date !== last.date;
    if (policy === 'mois') return now.date.slice(0, 7) !== last.date.slice(0, 7);
    return monday(now.date) !== monday(last.date);
  }
  // Cadence hebdomadaire sans date de calendrier : la journée de championnat sert de semaine.
  if (now.season !== last.season) return true;
  if (policy === 'mois') return Math.floor((now.round ?? 0) / 4) !== Math.floor((last.round ?? 0) / 4);
  return now.round !== last.round;
}

function createJournal(dataDir) {
  const file = path.join(dataDir, FILE);
  let entries = 0;
  // Position à laquelle le fichier doit être ramené (lignes annulées ou écrites à moitié, fichier verrouillé) avant tout ajout.
  let aRetirer = null;
  const exists = () => fs.existsSync(file);
  const size = () => { try { return fs.statSync(file).size; } catch { return 0; } };
  function ecrireTemp(lines) {
    const temp = path.join(dataDir, 'journal-actions.tmp-' + randomUUID());
    const fd = fs.openSync(temp, 'wx');
    try { fs.writeFileSync(fd, lines.map(line => JSON.stringify(line) + '\n').join('')); fs.fsyncSync(fd); }
    catch (error) { fs.closeSync(fd); try { fs.unlinkSync(temp); } catch {} throw error; }
    fs.closeSync(fd);
    return temp;
  }
  function writeWhole(lines) {
    const temp = ecrireTemp(lines);
    try { fs.renameSync(temp, file); } catch (error) { try { fs.unlinkSync(temp); } catch {} throw error; }
  }
  // Un ajout qui échoue ne laisse rien derrière lui : la décision est refusée, sa ligne (entière ou coupée) aussi.
  function appendLine(value) {
    if (aRetirer !== null) retirer();
    const fd = fs.openSync(file, 'a');
    let avant = null, erreur = null;
    try { avant = fs.fstatSync(fd).size; fs.writeFileSync(fd, JSON.stringify(value) + '\n'); fs.fsyncSync(fd); } catch (error) { erreur = error; }
    try { fs.closeSync(fd); } catch (error) { erreur ??= error; }
    if (!erreur) return;
    if (avant !== null) { aRetirer = avant; try { retirer(); } catch { /* refait avant le prochain ajout */ } }
    throw erreur;
  }
  // Nouveau journal vide, lié au profil publié `base` (remplacement atomique).
  function reset(base, kept = []) { writeWhole([{ journal: 1, base }, ...kept]); entries = kept.length; aRetirer = null; }
  function append(entry) {
    if (!exists()) throw Error('Journal d’actions introuvable : la dernière sauvegarde complète ne l’a pas créé.');
    appendLine(entry); entries++;
  }
  function markPublication(sha) { if (exists()) appendLine({ publication: sha }); }
  // Fin du journal (octets, actions), lignes à retirer non comprises : départ d'une annulation éventuelle.
  function position() { return { offset: aRetirer ?? (exists() ? fs.statSync(file).size : 0), count: entries }; }
  // Annule les lignes ajoutées depuis `offset` (avance refusée après coup : la carrière revient à son départ).
  function truncate(offset, count) {
    if (!exists()) return;
    aRetirer = Math.min(offset, aRetirer ?? offset); entries = count;
    retirer();
  }
  // Fichier verrouillé un instant (antivirus, copie en cours) : cinq essais en 0,15 s. Ensuite le retrait reste dû : il est
  // refait avant tout ajout, refusé tant qu'il échoue. Une ligne annulée n'est donc jamais suivie d'une action valide, et rien
  // n'est écrit pour l'annuler : si le jeu s'arrête avant, le chargement la relit en dernier et la contrôle.
  function retirer() {
    let erreur = null;
    for (const pause of [0, 10, 20, 40, 80]) {
      if (pause) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, pause);
      try {
        if (fs.statSync(file).size > aRetirer) fs.truncateSync(file, aRetirer);
        aRetirer = null;
        // Raccourci fait : une synchronisation refusée ne le défait pas (la suivante la refera).
        try { fsyncFile(file); } catch { /* facultatif */ }
        return;
      } catch (error) { erreur = error; }
    }
    throw erreur;
  }
  // Actions notées depuis `offset`, avec leur fin dans le fichier ; jamais une ligne à retirer.
  function depuis(offset) {
    const octets = fs.readFileSync(file), limite = Math.min(octets.length, aRetirer ?? octets.length), lignes = [];
    for (let i = offset; i < limite;) {
      const f = octets.indexOf(10, i);
      if (f < 0 || f >= limite) break;
      const a = JSON.parse(octets.toString('utf8', i, f));
      i = f + 1;
      if (typeof a?.c === 'string') lignes.push({ a, fin: i });
    }
    return lignes;
  }
  // Remplace le journal en gardant l'ancien sous un autre nom, sans jamais quitter sa place : le nouveau est écrit en entier,
  // l'ancien reçoit son second nom, puis le nouveau prend la place. Disque plein ou coupure : le journal d'origine est
  // toujours là, et le lancement suivant le reprend de même. Renvoie le nom donné à l'ancien.
  function remplacer(reason, base, kept = []) {
    const temp = ecrireTemp([{ journal: 1, base }, ...kept]);
    const target = path.join(dataDir, 'journal-' + reason + '-' + randomUUID() + '.jsonl');
    try {
      try { fs.linkSync(file, target); } catch { fs.copyFileSync(file, target, fs.constants.COPYFILE_EXCL); fsyncFile(target); }
      fs.renameSync(temp, file);
    } catch (error) { try { fs.unlinkSync(temp); } catch {} throw error; }
    entries = kept.length; aRetirer = null;
    return path.basename(target);
  }
  // Retour à la sauvegarde d'empreinte `current`, plus ancienne que la dernière publiée (profil-secours.cjs) : le journal est
  // coupé à la première publication qui la suit. Au-delà, un match a pu être enregistré sans être noté ici : ces lignes ne
  // se rejouent pas sans lui. Journal d'une autre sauvegarde, ou rien à couper : inchangé.
  function jusquaPublication(current) {
    if (!exists()) return null;
    let lignes;
    try { lignes = fs.readFileSync(file, 'utf8').split('\n').slice(0, -1).map(line => JSON.parse(line)); } catch (error) { if (error?.code) throw error; return null; }
    let start = -1;
    for (let i = lignes.length - 1; i > 0; i--) if (lignes[i]?.publication === current) { start = i; break; }
    if (start < 0) { if (lignes[0]?.base !== current) return null; start = 0; }
    const suite = lignes.slice(start + 1), fin = suite.findIndex(line => typeof line?.publication === 'string');
    return fin < 0 ? null : remplacer('avant-reprise', current, suite.slice(0, fin));
  }
  // Conserve le journal tel quel sous un autre nom (jamais supprimé) ; renvoie le nom donné.
  function preserve(reason) {
    if (!exists()) return null;
    const target = path.join(dataDir, 'journal-' + reason + '-' + randomUUID() + '.jsonl');
    fs.renameSync(file, target);
    entries = 0; aRetirer = null;
    return path.basename(target);
  }
  // Lecture au chargement : actions à rejouer sur le profil d'empreinte `current`.
  // Renvoie {status:'absent'|'vide'|'rejouer'|'etranger'|'illisible', actions, torn, published}.
  function read(current) {
    if (!exists()) return { status: 'absent', actions: [] };
    const text = fs.readFileSync(file, 'utf8');
    // Dernière ligne sans « \n » : coupée pendant l'ajout, jamais confirmée au joueur, ignorée.
    const raw = text.split('\n');
    const torn = raw.pop() !== '';
    const lines = [];
    for (let i = 0; i < raw.length; i++) {
      try { lines.push(JSON.parse(raw[i])); } catch { return { status: 'illisible', actions: [], line: i + 1 }; }
    }
    const header = lines[0];
    if (!header || header.journal !== 1 || typeof header.base !== 'string') return { status: 'illisible', actions: [], line: 1 };
    let start = -1, published = false;
    for (let i = lines.length - 1; i > 0; i--) if (lines[i]?.publication === current) { start = i; published = true; break; }
    if (start < 0) {
      if (header.base !== current) {
        const actions = lines.slice(1).filter(line => line && typeof line.c === 'string');
        return { status: actions.length ? 'etranger' : 'vide', actions: [] };
      }
      start = 0;
    }
    const actions = [];
    for (const line of lines.slice(start + 1)) {
      if (line && typeof line.publication === 'string') continue;
      if (!line || typeof line.c !== 'string' || !Number.isFinite(line.k) || !Number.isInteger(line.s) || !Number.isInteger(line.e)) return { status: 'illisible', actions: [], line: lines.indexOf(line) + 1 };
      if (line.transferts !== undefined && line.transferts !== TRANSFERTS) return { status: 'illisible', actions: [], line: lines.indexOf(line) + 1 };
      actions.push(line);
    }
    entries = actions.length;
    return { status: actions.length ? 'rejouer' : 'vide', actions, torn, published };
  }
  return { file, reset, append, markPublication, position, truncate, depuis, preserve, remplacer, jusquaPublication, read, size, exists, count: () => entries };
}

module.exports = { FILE, TRANSFERTS, POLICIES, DEFAULT_POLICY, createJournal, readPolicy, due, monday, sha256 };
