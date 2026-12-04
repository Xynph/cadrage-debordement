extends SceneTree
## Arrivée de « Continuer » : règles pures, puis rejeu de réponses dans la coque d'une carrière Monde.
##  - les arrêts obligatoires ne sont jamais détournés ;
##  - rien de neuf : on reste où l'on est ; jamais un écran sans nouveauté ;
##  - choix déterministe (même sauvegarde, même date, même mémoire : même écran), sur 3 sauvegardes ;
##  - mémoire : pas deux fois de suite au même endroit si un autre candidat existe ;
##  - le libellé du bouton ne dit jamais où il mène.
## Accord de Léo via le directeur, 30/11/2026.
## Accord du directeur, 03/12/2026 : la presse arrive dans Compétitions, onglet « Revue de presse ».

var failures := 0
const Arrivee = preload("res://ui/continuer_arrivee.gd")
const Progression = preload("res://ui/career_progression.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Revue = preload("res://ui/immersive08/revue_de_presse.gd")
const RevueDonnees = preload("res://ui/immersive08/revue_de_presse_donnees.gd")

func check(condition: bool, description: String) -> void:
	if condition: return
	failures += 1
	printerr(description)

## Modèle minimal : une sauvegarde (club, premier joueur), une date, un arrêt.
func modele(club: int, joueur: String, date: String, arret: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var meta := {"calendarToday": date, "calendarCadence": {"matchReady": false, "canAdvance": true}, "advanceUntilEvent": {"stop": arret}}
	var m := {"club": {"id": club}, "squad": [{"id": joueur, "injury": 0}], "meta": meta, "messages": ["a"], "calendarMail": [], "finance": {"ledger": []}, "history": [], "sales": {"offers": [], "window": {"open": false}}, "clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}}}
	m.merge(extra, true)
	return m

func _initialize() -> void: call_deferred("verifier")

func verifier() -> void:
	var progression = Progression
	var info := {"kind": "info", "type": "courrier", "ecran": "Réception", "mail": "mail-1"}
	var calme := {"kind": "message"}
	# 1. Arrêts obligatoires : jamais détournés, même quand tout est neuf.
	for genre: String in ["match", "rendez_vous", "decision", "conversation", "calendrier", "blocage", "limite", "arret"]:
		var avant := modele(1, "p1", "2026-09-01", {"kind": "message"})
		var apres := modele(1, "p1", "2026-09-02", {"kind": genre}, {"history": [1, 2], "messages": ["a", "b"]})
		check(Arrivee.choisir(avant, apres, "id", "").is_empty() and Arrivee.obligatoire(apres), "Arrêt obligatoire « %s » : jamais détourné" % genre)
	var base := modele(1, "p1", "2026-09-01", calme)
	var jour_match := modele(1, "p1", "2026-09-02", calme, {"history": [1]})
	jour_match.meta.calendarCadence = {"matchReady": true, "canAdvance": false}
	check(Arrivee.choisir(base, jour_match, "", "").is_empty(), "Jour de match : jamais détourné")
	var refus := modele(1, "p1", "2026-09-02", calme, {"history": [1]})
	refus.meta.calendarCadence = {"matchReady": false, "canAdvance": false}
	check(Arrivee.choisir(base, refus, "", "").is_empty(), "Avance refusée par le calendrier : jamais détournée")
	var decision := modele(1, "p1", "2026-09-02", calme, {"history": [1]})
	decision.meta.decisionsDue = ["amicaux"]
	check(Arrivee.choisir(base, decision, "", "").is_empty(), "Décision attendue : jamais détournée")
	var saison := modele(1, "p1", "2026-09-02", calme, {"history": [1]})
	saison.meta.canAdvanceSeason = true
	check(Arrivee.choisir(base, saison, "", "").is_empty(), "Fin de saison : jamais détournée")
	var direct := modele(1, "p1", "2026-09-02", calme, {"history": [1], "live": {"finished": false}})
	check(Arrivee.choisir(base, direct, "", "").is_empty(), "Match en cours ou à valider : jamais détourné")
	# 2. Rien de neuf : on reste (rend {}).
	for genre_sans_neuf: String in ["reprise", "inconnu", "ouverture"]:
		var sans_neuf: Dictionary = Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": genre_sans_neuf}, {}), "", "")
		check(sans_neuf.get("route", "") == "Bureau" and sans_neuf.get("candidats", ["x"]).is_empty(), "Rien de neuf (« %s ») : le Bureau, écran d'accueil" % genre_sans_neuf)
	check(Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": "limite"}), "", "").is_empty(), "Sans arrêt ordinaire : rien")
	# 3. Chaque détecteur n'envoie que là où il y a du neuf.
	var presse_neuve := {"clubLife": {"press": {"journal": {"divisions": [{"injuries": [{"clubId": 1, "playerId": "p1", "playerName": "Joueur Test", "weeks": 3}]}]}, "history": [], "lastOutcome": null}}}
	var choix_presse := Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": "ouverture"}, presse_neuve), "", "")
	check(not choix_presse.is_empty() and Array(choix_presse.get("candidats", [])).any(func(c: Dictionary): return c.cle == "presse" and c.route == "Classements" and c.onglet == "revue"), "Presse neuve : Compétitions › Revue de presse est candidate")
	check(choix_presse.get("route", "") == "Bureau" or (choix_presse.get("route", "") == "Classements" and choix_presse.get("onglet", "") == "revue"), "Seule la presse est neuve : arrivée au Bureau ou sur Revue de presse")
	var classement_ouvert := {"club": {"id": 1, "standingsOpen": true}, "league": [{"id": 1, "rank": 1, "points": 4, "played": 1}]}
	var cas := {
		"Réception": modele(1, "p1", "2026-09-02", {"kind": "message"}),
		"Effectif": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"squad": [{"id": "p1", "injury": 3}]}),
		"Recrutement": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"sales": {"offers": [{"id": "o1"}], "window": {"open": false}}}),
		"Finances": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"finance": {"ledger": [{"id": 1}]}}),
		"Classements": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, classement_ouvert),
		"Centre": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "youthMatches": {"results": {"a": 1}}}}),
		"Calendrier": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"next": {"id": "f2", "date": "2026-09-09"}}),
		"Club": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "clubSupport": {"medical": {"players": [{"id": "p1"}]}}}}),
	}
	var cas_monde := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"monde": {"transferts": [{"playerId": "t1", "acheteurId": 2, "vendeurId": 3, "nom": "Joueur Test"}]}})
	cas_monde.meta.leagueId = "ligue-test"
	check(Array(Arrivee.choisir(base, cas_monde, "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "monde" and c.route == "Classements" and c.onglet == "monde"), "Transfert entre clubs adverses : Compétitions › Dans le monde candidate")
	var deux_onglets := modele(1, "p1", "2026-09-02", {"kind": "ouverture"}, presse_neuve)
	deux_onglets.meta.leagueId = "ligue-test"
	deux_onglets.monde = cas_monde.monde
	for dernier: String in ["Presse", "Classements/revue"]:
		var apres_presse := Arrivee.choisir(base, deux_onglets, "", dernier, 2)
		check(Array(apres_presse.get("candidats", [])).size() == 2 and apres_presse.get("cle") == "monde" and apres_presse.get("onglet") == "monde", "Après %s : Dans le monde reste accessible quand les deux onglets ont du neuf" % dernier)
	var apres_monde := Arrivee.choisir(base, deux_onglets, "", "Classements/monde", 2)
	check(apres_monde.get("cle") == "presse" and apres_monde.get("onglet") == "revue", "Après Dans le monde : la revue reste accessible")
	var cas_courrier := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "clubMail": {"mails": [{"id": "mail-77", "status": "pending", "ecran": "Réception"}]}}})
	check(Array(Arrivee.choisir(base, cas_courrier, "", "").get("candidats", [])).any(func(c: Dictionary): return c.route == "Réception"), "Courrier du club neuf non lu : Réception candidate")
	for route: String in cas:
		var choix: Dictionary = Arrivee.choisir(base, cas[route], "", "")
		var routes: Array = Array(choix.get("candidats", [])).map(func(c: Dictionary): return c.route)
		check(not choix.is_empty() and route in routes, "Nouveauté « %s » : écran candidat (%s)" % [route, str(routes)])
		check(choix.get("route", "") in routes or choix.get("route", "") == "Bureau", "L'arrivée est le Bureau ou un écran qui montre du neuf (%s)" % str(choix.get("route", "")))
	var seul_classement := Arrivee.choisir(base, cas["Classements"], "", "", 2)
	var candidats_classement: Array = seul_classement.get("candidats", [])
	check(candidats_classement.size() == 1 and candidats_classement[0].route == "Classements" and candidats_classement[0].cle == "classements" and candidats_classement[0].onglet == "league", "Seul le classement change : seul l'onglet Classements est candidat")
	check(seul_classement.get("route") == "Classements" and seul_classement.get("cle") == "classements" and seul_classement.get("onglet") == "league", "Seul le classement change : le choix forcé vise l'onglet Classements")
	# Un seul neuf : l'écran n'est jamais un autre.
	var seul := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"finance": {"ledger": [{"id": 1}]}})
	var tour: Dictionary = Arrivee.choisir(base, seul, "", "")
	check(tour.get("route", "") in ["Finances", "Bureau"] and Array(tour.get("candidats", [])).size() == 1, "Seule nouveauté (finances) : Finances ou le Bureau, jamais un autre écran (" + str(tour.get("route", "")) + ")")
	# Un écran qui ne montre rien de neuf n'est jamais choisi : classement encore fermé (« Pas encore de classement »).
	var ferme := modele(1, "p1", "2026-09-02", {"kind": "info", "type": "lendemain"}, {"club": {"id": 1, "standingsOpen": false}, "league": [{"id": 1, "rank": 1, "points": 0, "played": 0}]})
	var tour_ferme: Dictionary = Arrivee.choisir(base, ferme, "", "")
	check(not Array(tour_ferme.get("candidats", [])).any(func(c: Dictionary): return c.route == "Classements"), "Classement fermé : jamais l'écran Classements (" + str(tour_ferme.get("route", "")) + ")")
	var inchange := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, classement_ouvert)
	check(Arrivee.choisir(inchange, inchange, "", "").get("route", "") == "Bureau", "Classement inchangé : rien de neuf, le Bureau")
	# Arrêts du moteur qui désignent un écran : imposés comme avant, jamais de tirage ni de mémoire.
	var designe := modele(1, "p1", "2026-09-02", {"kind": "info", "type": "veille", "ecran": "Composition"}, classement_ouvert)
	check(Arrivee.imposee(designe, "") and Arrivee.choisir(base, designe, "", "").is_empty(), "Veille de match : la Composition reste imposée par le moteur")
	# Courrier du club et « À noter » ORDINAIRES : candidats du tirage (Réception, poids le plus fort), soumis à la mémoire.
	var courrier := modele(1, "p1", "2026-09-02", {"kind": "info", "type": "courrier", "ecran": "Réception", "mail": "mail-1"})
	var tirage_courrier: Dictionary = Arrivee.choisir(base, courrier, "", "")
	check(not Arrivee.imposee(courrier, "") and Array(tirage_courrier.get("candidats", [])).any(func(c: Dictionary): return c.route == "Réception") and tirage_courrier.get("route", "") in ["Réception", "Bureau"], "Courrier ordinaire : Réception candidate occasionnelle, plus imposée (" + str(tirage_courrier.get("route", "")) + ")")
	var courrier_et_finances := modele(1, "p1", "2026-09-02", {"kind": "info", "type": "courrier", "ecran": "Réception", "mail": "mail-1"}, {"finance": {"ledger": [{"id": 1}]}})
	check(Arrivee.choisir(base, courrier_et_finances, "", "Réception").get("route", "") in ["Finances", "Bureau"], "Courrier ordinaire après un passage en Réception : la mémoire écarte la Réception")
	# Sujet du courrier : l'écran que le courrier concerne devient candidat (jamais un écran de décision ni une négociation).
	var avec_sujet := func(ecran: String, affaire: Variant) -> Dictionary:
		return modele(1, "p1", "2026-09-02", {"kind": "info", "type": "courrier", "ecran": "Réception", "mail": "mail-9"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "clubMail": {"mails": [{"id": "mail-9", "ecran": ecran, "affaireId": affaire, "joueur": null}]}}})
	var avec_blesse := func(ecran: String) -> Dictionary:
		var m: Dictionary = avec_sujet.call(ecran, null)
		m.squad = [{"id": "p1", "injury": 3}]
		return m
	var sujet_infirmerie: Dictionary = Arrivee.choisir(base, avec_blesse.call("infirmerie"), "", "")
	check(Array(sujet_infirmerie.get("candidats", [])).any(func(c: Dictionary): return c.cle == "sujet" and c.route == "Effectif"), "Courrier d'infirmerie avec un blessé : Effectif (infirmerie) candidate")
	check(not Array(Arrivee.choisir(base, avec_sujet.call("infirmerie", null), "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "sujet"), "Courrier d'infirmerie sans blessé : jamais candidat (infirmerie vide)")
	for general: String in ["Finances", "Presse", "Club", "Classements", "Calendrier", "Formation"]:
		check(not Array(Arrivee.choisir(base, avec_sujet.call(general, null), "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "sujet"), "Courrier sur un écran général (" + general + ") : jamais candidat, son contenu neuf n'est pas garanti")
	# Plafond de la Réception : au plus 40 % des arrivées occasionnelles de la session.
	var seule_reception := modele(1, "p1", "2026-09-02", {"kind": "message"})
	check(Arrivee.choisir(base, seule_reception, "", "", 0, 10, 4).get("route", "") == "Bureau", "Réception au plafond (5 sur 11) : le Bureau")
	var allait := false
	for jour in 20:
		var m := modele(1, "p1", "2026-09-%02d" % (jour + 1), {"kind": "message"})
		if Arrivee.choisir(base, m, "", "", 0, 10, 2).get("route", "") == "Réception": allait = true
	check(allait, "Réception sous le plafond (3 sur 11) : encore possible")
	# Série de Bureau : la règle « jamais trois Bureau d'affilée » passe avant le plafond de la Réception (candidat unique, plafond atteint).
	var casse_serie := true
	for jour in 20:
		var m2 := modele(1, "p1", "2026-09-%02d" % (jour + 1), {"kind": "message"})
		if Arrivee.choisir(base, m2, "", "Bureau", 2, 10, 5).get("route", "") != "Réception": casse_serie = false
	check(casse_serie, "Réception seule et au plafond, deux Bureau de suite : la Réception casse la série")
	# La Réception n'est jamais tirée quand un autre écran a du neuf.
	var jamais_reception := true
	for jour in 20:
		var m3 := modele(1, "p1", "2026-09-%02d" % (jour + 1), {"kind": "message"}, {"finance": {"ledger": [{"id": 1}]}})
		if Arrivee.choisir(base, m3, "", "", 0, 10, 0).get("route", "") == "Réception": jamais_reception = false
	check(jamais_reception, "Un autre écran a du neuf : la Réception n'est jamais tirée")
	for ecran_decision: String in ["Préparation", "Composition", "Vestiaire", "prolongation", "affaire", "tests"]:
		check(not Array(Arrivee.choisir(base, avec_sujet.call(ecran_decision, null), "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "sujet"), "Courrier sur un écran de décision (" + ecran_decision + ") : jamais candidat")
	check(not Array(Arrivee.choisir(base, avec_sujet.call("ventes", "affaire-1"), "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "sujet"), "Courrier portant une négociation : jamais candidat")
	var offre := modele(1, "p1", "2026-09-02", {"kind": "offre"}, {"finance": {"ledger": [{"id": 1}]}, "squad": [{"id": "p1", "injury": 3}]})
	check(Arrivee.choisir(base, offre, "", "Recrutement").get("route", "") == "Recrutement" and Arrivee.choisir(base, offre, "", "").get("candidats", []).size() == 1, "Offre reçue : toujours le Recrutement (la page des offres), jamais un autre écran")
	var a_noter := modele(1, "p1", "2026-09-02", {"kind": "a_noter"})
	check(not Arrivee.imposee(a_noter, "") and Array(Arrivee.choisir(base, a_noter, "", "").get("candidats", [])).any(func(c: Dictionary): return c.route == "Réception"), "« À noter » ordinaire : Réception candidate occasionnelle, plus imposée")
	var prioritaire := modele(1, "p1", "2026-09-02", {"kind": "international"}, classement_ouvert)
	check(Arrivee.imposee(prioritaire, "id-prioritaire") and Arrivee.choisir(base, prioritaire, "id-prioritaire", "Réception").is_empty(), "Courrier PRIORITAIRE neuf : Réception imposée, sans tirage ni mémoire")
	check(not Arrivee.imposee(modele(1, "p1", "2026-09-02", {"kind": "message"}), ""), "Un simple message laisse le tirage varié")
	# 4. Déterminisme sur 3 sauvegardes : même entrée, même sortie ; plusieurs destinations selon la date.
	var tout_neuf := {"finance": {"ledger": [1]}, "squad": [{"id": "p1", "injury": 2}], "sales": {"offers": [{"id": "o"}], "window": {"open": true}}, "messages": ["a", "n"], "club": {"id": 1, "standingsOpen": true}, "league": [{"id": 1, "rank": 1, "points": 4, "played": 1}], "clubLife": {"press": presse_neuve.clubLife.press, "youthMatches": {"results": {"a": 2}}, "clubSupport": {"medical": {"players": [1]}}}}
	var bureau_total := 0
	var occasionnels_vus := {}
	var essais := 0
	for sauvegarde: Array in [[11, "p-a"], [22, "p-b"], [33, "p-c"]]:
		var stable := true
		var dernier_occasionnel := ""
		for jour in 56:
			var date := "2026-10-%02d" % (jour % 28 + 1) if jour < 28 else "2026-11-%02d" % (jour % 28 + 1)
			var extra: Dictionary = tout_neuf.duplicate(true)
			extra.club = {"id": sauvegarde[0], "standingsOpen": true}
			extra.squad = [{"id": sauvegarde[1], "injury": 2}]
			extra.clubLife.press.journal.divisions[0].injuries[0].clubId = sauvegarde[0]
			var apres := modele(sauvegarde[0], sauvegarde[1], date, {"kind": "info", "type": "lendemain"}, extra)
			var a: Dictionary = Arrivee.choisir(base, apres, "", dernier_occasionnel)
			var b: Dictionary = Arrivee.choisir(base, apres, "", dernier_occasionnel)
			if a != b or a.is_empty(): stable = false
			essais += 1
			if a.get("route", "") == "Bureau": bureau_total += 1
			else:
				occasionnels_vus[str(a.get("route", ""))] = true
				var destination := Arrivee.destination(str(a.get("route", "")), str(a.get("onglet", "")))
				check(destination != dernier_occasionnel, "Mémoire : jamais deux fois de suite la même destination occasionnelle (%s, %s)" % [date, destination])
				dernier_occasionnel = destination
		check(stable, "Sauvegarde %s : même jour, même mémoire, même destination" % str(sauvegarde[0]))
	var part_bureau := float(bureau_total) / float(essais)
	check(part_bureau >= 0.3 and part_bureau <= 0.65, "Avec du neuf partout, le Bureau reçoit environ la moitié des arrivées (%.0f %% sur %d essais ; `P_OCCASIONNEL` = 0,5)" % [part_bureau * 100.0, essais])
	# Jamais trois Bureau d'affilée : après deux arrivées de suite au Bureau, un écran occasionnel (s'il y en a un).
	var jamais_trois := true
	for jour in 28:
		var apres_serie := modele(11, "p-a", "2026-10-%02d" % (jour + 1), {"kind": "info", "type": "lendemain"}, tout_neuf)
		if Arrivee.choisir(base, apres_serie, "", "Bureau", 2).get("route", "Bureau") == "Bureau": jamais_trois = false
	check(jamais_trois, "Deux arrivées de suite au Bureau : la troisième est un écran occasionnel")
	check(occasionnels_vus.size() >= 5, "Les écrans occasionnels restent variés (%d : %s)" % [occasionnels_vus.size(), str(occasionnels_vus.keys())])
	# 5. Le libellé : « CONTINUER » seul pour une avance ordinaire ; le nom de l'écran obligatoire et la flèche sinon.
	var etats: Array[Dictionary] = []
	var fixture := {"date": "2026-09-05"}
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": true}}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": true, "canAdvance": false}}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": true, "canAdvance": false}}, fixture, "Préparation"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": true}, "decisionsDue": ["amicaux"]}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": false, "reason": "x"}}, null, "Bureau"))
	var attendus: Array[String] = ["CONTINUER", "PRÉPARATION  →", "AVANT-MATCH  →", "LA REPRISE  →", "CALENDRIER  →"]
	for index in etats.size():
		var etat: Dictionary = etats[index]
		check(etat.get("label") == attendus[index] and not str(etat.get("tooltip", "")).contains("Prochain arrêt"), "Libellé « %s » attendu : %s" % [attendus[index], str(etat)])
		check((index == 0) == str(etat.get("nom", "")).is_empty(), "Seul un arrêt obligatoire nomme son écran : " + str(etat))
	check(not etats[0].has("nom") and not etats[0].get("label", "").contains("→"), "Avance ordinaire : « CONTINUER » seul, sans flèche ni destination")
	check(progression.tooltip_for("AVANT-MATCH") == "Avant-match" and progression.tooltip_for("") == "", "Info-bulle : le nom de l'écran obligatoire, rien pour l'avance ordinaire")
	check(progression.label_for("") == "CONTINUER" and progression.label_for("APRÈS-MATCH") == "APRÈS-MATCH  →", "Libellés : « CONTINUER », « APRÈS-MATCH → »")
	# Courriers obligatoires (ui/action_obligatoire.gd) : bouton rouge, jamais détournés ; la conférence se branche en une ligne.
	var Action = load("res://ui/action_obligatoire.gd")
	check(Action.en_attente({}).is_empty() and Action.en_attente(modele(1, "p1", "2026-09-02", {"kind": "message"})).is_empty(), "Aucun courrier obligatoire : rien en attente")
	var deux := modele(1, "p1", "2026-09-02", {"kind": "message"}, {"clubLife": {"clubMeetings": {"scene": {"id": "r1", "kind": "board"}, "queue": [{"id": "r2", "kind": "medical"}]}}})
	var attente: Array = Action.en_attente(deux)
	check(attente.size() == 2 and attente[0].id == "r1" and attente[1].id == "r2" and attente[0].type == "rendez_vous", "Rendez-vous obligatoires : le plus ancien d'abord (" + str(attente) + ")")
	check("conference" in Action.TYPES and Action._trouver("conference", {}).is_empty() and "conference" in Arrivee.OBLIGATOIRES and "invitation" in Arrivee.OBLIGATOIRES, "Conférence de presse : type d'action obligatoire prévu, branchable en une ligne")
	var conf := modele(1, "p1", "2026-09-02", {"kind": "conference"}, {"history": [1], "messages": ["a", "n"]})
	check(Arrivee.obligatoire(conf) and Arrivee.choisir(base, conf, "id", "").is_empty(), "Conférence de presse : jamais détournée")
	# L'état « Calendrier modifié » etc. : l'état d'une avance refusée sur le calendrier garde sa pastille, sans nom.
	check(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": false}}, null, "Calendrier").get("state") == "Avance indisponible", "Avance refusée déjà sur le calendrier : pastille d'état seule")
	await verifier_revue()
	if failures == 0: print("Arrivée de Continuer · contrôles réussis")
	quit(failures)

func verifier_revue() -> void:
	var profil := DirAccess.create_temp("rl27-continuer-arrivee-")
	check(profil != null, "Profil temporaire de la carrière Monde")
	if profil == null: return
	var ancien_profil := OS.get_environment("CD_GODOT_DATA_DIR")
	OS.set_environment("CD_GODOT_DATA_DIR", profil.get_current_dir())
	root.size = Vector2i(1280, 720)
	var app: Control = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	while app.waiting: await process_frame
	var sans_carriere: Dictionary = app.model.duplicate(true)
	var creee: bool = app.bridge.last_response_ok and app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	while app.waiting: await process_frame
	creee = creee and app.bridge.last_response_ok and app.model.get("meta", {}).get("mode") == "world" and app._has_career()
	check(creee, "Carrière world-champ créée pour le rejeu de la revue")
	if creee: await rejouer_revue(app, sans_carriere)
	app.bridge.stop()
	while app.bridge.child_pid > 0: await process_frame
	app.free()
	OS.set_environment("CD_GODOT_DATA_DIR", ancien_profil)

func rejouer_revue(app: Control, sans_carriere: Dictionary) -> void:
	# Réponses ordinaires du moteur rejouées sur un modèle Monde, sans attendre une vraie journée de championnat.
	var avant: Dictionary = app.model.duplicate(true)
	avant.meta.calendarToday = "2026-09-01"
	avant.meta.calendarCadence = {"matchReady": false, "canAdvance": true}
	avant.meta.erase("decisionsDue")
	avant.meta.advanceUntilEvent = {"stop": {"kind": "ouverture"}}
	avant.clubLife.clubMeetings = {}
	avant.clubLife.sceneInvitations = {}
	avant.clubLife.press = {"journal": {"divisions": [{"id": avant.meta.leagueId, "results": []}]}, "history": []}
	var adversaires: Array = avant.league.filter(func(c: Dictionary): return c.id != avant.club.id)
	check(not adversaires.is_empty(), "La ligue Monde fournit un adversaire pour le résultat rejoué")
	if adversaires.is_empty(): return
	var apres := avant.duplicate(true)
	apres.meta.calendarToday = "2026-09-02"
	var resultat := {"fixtureId": "revue-test", "pair": [avant.club.id, adversaires[0].id], "score": [20, 10], "leagueId": avant.meta.leagueId, "phase": "league", "date": apres.meta.calendarToday}
	apres.history = [resultat]
	apres.clubLife.press.journal.divisions[0].results.append(resultat)
	app.model = avant
	app.contextual_director.sync()
	app._navigate("Bureau")
	app.management_ui.competition = {"tab": "monde"}
	app.management_ui.competition_page = {"kind": "archives"}
	var historique_filtre := {"vue": "historique", "page": 0, "filtre": "", "recherche": "zzzz-aucun-article"}
	app.management_ui.revue = historique_filtre.duplicate()
	app.set_meta(Arrivee.META_VUS, {"presse": Arrivee.projection("presse", avant)})
	rejouer_continuer(app, apres)
	check(app.route == "Classements" and app.management_ui.get("competition", {}).get("tab") == "revue" and not app.management_ui.has("competition_page"), "Continuer : Compétitions › Revue de presse, sous-page oubliée")
	check(titre_revue_visible(app), "Continuer : la page d'arrivée montre un titre d'article de la revue")
	check(app.management_ui.revue.vue == "journal" and app.management_ui.revue.recherche == historique_filtre.recherche, "Continuer : le Journal remplace l'Historique filtré et conserve sa recherche")
	check(app.get_meta(Arrivee.META_DERNIER) == "Classements" and app.get_meta(Arrivee.META_DERNIER_ONGLET, "") == "revue", "Continuer : la dernière destination mémorise la route et l'onglet revue")
	var vus: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	check(vus.get("presse") == Arrivee.projection("presse", apres) and not vus.has("classements"), "Continuer : seule la presse de Compétitions a été vue")

	var lendemain := apres.duplicate(true)
	lendemain.meta.calendarToday = "2026-09-03"
	lendemain.clubLife.press.history.append({"id": "reponse-test", "question": "Un mot sur le match ?", "answer": "Le groupe regarde devant."})
	rejouer_continuer(app, lendemain)
	check(app.route == "Bureau" and Array(app.get_meta(Arrivee.META_CANDIDATS, [])).is_empty(), "Continuer suivant : la même presse est lue, aucun nouveau candidat")
	var vue_ancienne := {"meta": {"leagueId": apres.meta.leagueId}, "clubLife": {"press": apres.clubLife.press}}
	for memoire: Variant in [vue_ancienne, {"articles": "illisible"}, "illisible"]:
		var apres_conference := Arrivee.choisir(apres, lendemain, "", "Presse", 2, 0, 0, {"presse": memoire})
		check(apres_conference.get("route") == "Bureau" and Array(apres_conference.get("candidats", ["presse"])).is_empty(), "Une déclaration sans article inédit ne réveille pas la presse avec une ancienne mémoire")
	var avant_reprise := modele_transferts(apres, adversaires[0].id, 0)
	avant_reprise.meta.calendarToday = "2026-09-03"
	var resultat_inedit := {"fixtureId": "revue-resultat-ulterieur", "pair": resultat.pair, "score": [21, 12], "leagueId": apres.meta.leagueId, "phase": "league", "date": avant_reprise.meta.calendarToday}
	avant_reprise.history = [resultat, resultat_inedit]
	var apres_reprise := avant_reprise.duplicate(true)
	apres_reprise.meta.calendarToday = "2026-09-04"
	var resultat_lu := {"id": resultat.fixtureId, "clubIds": resultat.pair, "score": resultat.score, "divisionId": resultat.leagueId, "phase": "league", "season": apres.meta.season, "week": 0}
	var ancienne_lecture := {"meta": {"leagueId": resultat.leagueId}, "clubLife": {"press": {"journal": {"divisions": [{"id": resultat.leagueId, "results": [resultat_lu]}]}}}}
	var cle_lue := "res:revue-test:victoire-serree"
	var cle_inedite := "res:revue-resultat-ulterieur:victoire-serree"
	var titres_avant := RevueDonnees.cles_du_journal(avant_reprise)
	check(cle_lue in titres_avant and cle_inedite in titres_avant, "Les deux résultats sont déjà parus avant le clic qui suit la reprise")
	var choix_reprise := Arrivee.choisir(avant_reprise, apres_reprise, "", "Bureau", 2, 0, 0, {"presse": ancienne_lecture})
	check(choix_reprise.get("onglet") == "revue" and choix_reprise.get("articles") == [cle_inedite], "Ancienne mémoire : seul le résultat paru après la lecture motive la visite du Journal")

	# Un arrêt informatif historique contourne _navigate et passe également par le rendu de la coque.
	app.management_ui.competition_page = {"kind": "archives"}
	app.management_ui.revue = historique_filtre.duplicate()
	var ancien_arret := lendemain.duplicate(true)
	ancien_arret.meta.advanceUntilEvent.stop = {"kind": "info", "ecran": "Presse"}
	rejouer_continuer(app, ancien_arret)
	check(app.route == "Classements" and titre_revue_visible(app), "Arrêt informatif hérité Presse : la revue contient un article")
	check(app.get_meta(Arrivee.META_DERNIER) == "Classements" and app.get_meta(Arrivee.META_DERNIER_ONGLET, "") == "revue", "Arrêt hérité Presse : la dernière destination est Classements/revue")
	verifier_onglet(app, "Section_Classements", "classements", "presse")
	verifier_onglet(app, "CompetitionRevue", "presse", "classements")
	var phases := app.root_content.find_child("CompetitionPlayoffs", true, false) as Button
	if phases != null: phases.pressed.emit()
	var vus_phases: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	check(phases != null and app.root_content.find_child("CompetitionPlayoffsPanel", true, false) != null and not vus_phases.has("classements"), "Depuis la revue, ouvrir Phases finales laisse le classement complet à lire")

	app.management_ui.revue = historique_filtre.duplicate()
	var edition_precedente := {"articles": ["ancienne-edition"]}
	app.set_meta(Arrivee.META_VUS, {"presse": edition_precedente})
	var revue := app.root_content.find_child("CompetitionRevue", true, false) as Button
	if revue != null: revue.pressed.emit()
	var recherche := app.root_content.find_child("RevueRecherche", true, false) as LineEdit
	check(revue != null and recherche != null and recherche.text == historique_filtre.recherche and not titre_revue_visible(app), "Navigation manuelle : l'Historique et sa recherche sont conservés")
	check(app.get_meta(Arrivee.META_VUS, {}).get("presse") == edition_precedente, "L'Historique ne marque pas les articles du Journal comme lus")
	await rejouer_recherche_revue(app)
	ClubMail.open_screen(app, "Presse", "")
	check(app.route == "Classements" and titre_revue_visible(app) and app.management_ui.revue.recherche == "saisie avant la recherche globale", "Lien Presse d'un courrier : le Journal remplace l'Historique filtré et conserve sa recherche")

	rejouer_classement(app, adversaires[0].id)
	var presse_lue: Dictionary = app.get_meta(Arrivee.META_VUS, {}).get("presse", {})
	check(not Array(presse_lue.get("articles", [])).is_empty(), "La lecture est mémorisée après l'affichage du Journal")
	var modele_monde: Dictionary = app.model.duplicate(true)
	app.model.clubLife.press = {}
	app._navigate("Presse")
	check(not titre_revue_visible(app) and app.get_meta(Arrivee.META_VUS, {}).get("presse") == presse_lue, "Ancienne route Presse sans contenu : la dernière lecture reste intacte")
	rejouer_breve(app, modele_monde, adversaires[0].id)
	rejouer_expiration_revue(app, modele_monde, adversaires[0].id)
	rejouer_resultat_provisoire(avant, adversaires[0].id)
	rejouer_blessures_distinctes(avant)
	await rejouer_changement_carriere(app, avant, apres, sans_carriere)

func rejouer_changement_carriere(app: Control, avant: Dictionary, premier: Dictionary, sans_carriere: Dictionary) -> void:
	var cle := "res:revue-test:victoire-serree"
	var autre_carriere := avant.duplicate(true)
	var variation: Dictionary = autre_carriere.meta.careerVariation
	variation.seed = int(variation.seed) ^ 1
	var second := premier.duplicate(true)
	second.meta.careerVariation = variation
	second.history[0].score = [23, 12]
	second.clubLife.press.journal.divisions[0].results[0].score = [23, 12]
	check(premier.club.id == second.club.id and premier.history[0].fixtureId == second.history[0].fixtureId and premier.history[0].score == [20, 10] and second.history[0].score == [23, 12], "Deux carrières Monde du même club : même rencontre, scores 20–10 et 23–12")
	check(cle in RevueDonnees.cles_du_journal(premier) and cle in RevueDonnees.cles_du_journal(second), "Les deux résultats produisent la même clé de lecture")
	app.model = avant
	app._navigate("Bureau")
	app.set_meta(Arrivee.META_VUS, {})
	rejouer_continuer(app, premier)
	var lecture: Dictionary = app.get_meta(Arrivee.META_VUS, {}).duplicate(true)
	check(titre_revue_visible(app) and cle in lecture.get("presse", {}).get("articles", []), "Le 20–10 de la première carrière est lu")
	app._navigate("Bureau")
	check(app.get_meta(Arrivee.META_VUS, {}) == lecture, "Naviguer conserve la lecture du 20–10")
	var identique := premier.duplicate(true)
	identique.meta.careerReloadUnchanged = true
	for commande: String in ["snapshot", "career_slots", "import", "restore_checkpoint"]:
		var reponse := identique if commande in ["import", "restore_checkpoint"] else premier
		rejouer_reponse_carriere(app, commande, reponse)
		check(app.get_meta(Arrivee.META_VUS, {}) == lecture, "La consultation ou la reprise à l'identique conserve la lecture : " + commande)
	rejouer_reponse_carriere(app, "import", premier, false)
	check(app.get_meta(Arrivee.META_VUS, {}) == lecture, "L'import refusé conserve la lecture")
	app._clear_dialogs()
	rejouer_reponse_carriere(app, "career_slots", sans_carriere, true, true, "Accueil")
	check(app.get_meta(Arrivee.META_VUS, {}) == lecture, "Le moteur redémarre sans carrière : la lecture reste en mémoire")
	rejouer_reponse_carriere(app, "career_slots", identique, true, true, "Bureau")
	check(app.get_meta(Arrivee.META_VUS, {}) == lecture, "Annuler la création puis rouvrir la même carrière conserve la lecture")
	var lendemain := premier.duplicate(true)
	lendemain.meta.calendarToday = "2026-09-03"
	rejouer_continuer(app, lendemain)
	check(app.route == "Bureau" and not Array(app.get_meta(Arrivee.META_CANDIDATS, [])).has("Classements/presse"), "Après la reprise à l'identique, Continuer ne repropose pas le 20–10")

	var memoire := {Arrivee.META_VUS: lecture, Arrivee.META_DERNIER: "Classements", Arrivee.META_DERNIER_ONGLET: "revue",
		Arrivee.META_RAISON: "libre", Arrivee.META_SERIE_BUREAU: 1, Arrivee.META_OCC_TOTAL: 3,
		Arrivee.META_OCC_RECEPTION: 1, Arrivee.META_CANDIDATS: ["Classements/presse"]}
	for commande: String in ["new_career", "recover_profile", "restore_checkpoint", "career_slots", "import"]:
		app.model = premier
		for cle_memoire: String in memoire: app.set_meta(cle_memoire, memoire[cle_memoire])
		app.management_ui.revue = {"vue": "journal", "articles_arrivee": [cle], "date_arrivee": premier.meta.calendarToday}
		var recupere := commande == "recover_profile"
		rejouer_reponse_carriere(app, commande, sans_carriere if recupere else autre_carriere, true, commande == "career_slots", "Accueil" if recupere else "Réception")
		for cle_memoire: String in memoire:
			check(not app.has_meta(cle_memoire), "Mémoire vidée après remplacement par %s : %s" % [commande, cle_memoire])
		var revue: Dictionary = app.management_ui.get("revue", {})
		check(not revue.has("articles_arrivee") and not revue.has("date_arrivee"), "Aucun article épinglé par Continuer après remplacement : " + commande)
	app._navigate("Bureau")
	rejouer_continuer(app, second)
	var chapo := app.root_content.find_child("UneChapo", true, false) as Label
	var une: Dictionary = RevueDonnees.numero(second, [cle]).une
	check(app.route == "Classements" and app.management_ui.competition.tab == "revue" and titre_revue_visible(app), "Continuer ouvre la Revue de presse de la seconde carrière")
	check(une.get("cle") == cle and une.get("resultat", {}).get("score") == [23, 12] and chapo != null and chapo.is_visible_in_tree() and chapo.text == une.get("chapo"), "Le compte rendu du 23–12 est affiché après l'import")
	check(cle in app.get_meta(Arrivee.META_VUS, {}).get("presse", {}).get("articles", []), "Le compte rendu de la seconde carrière est marqué comme lu")
	await process_frame
	app._navigate("Bureau")
	await process_frame
	check(app.navigation_controller.history.any(func(etape): return etape.route == "Classements"), "Avant « Mes carrières », l'historique contient la lecture de la presse")
	rejouer_reponse_carriere(app, "career_slots", premier, true, true, "Réception")
	await process_frame
	check(not app.navigation_controller.history.any(func(etape): return etape.route == "Classements"), "Après « Mes carrières », « Précédent » ne ramène pas les pages de l'autre carrière")

func rejouer_reponse_carriere(app: Control, commande: String, modele_recu: Dictionary, ok := true, reopened := false, route := "") -> void:
	app.last_command = commande
	app.pending_route = route
	app.bridge._accept({"ok": ok, "model": modele_recu, "reopened": reopened, "error": "Import refusé pour le rejeu."})

func rejouer_recherche_revue(app: Control) -> void:
	var saisie := "saisie avant la recherche globale"
	var recherche := app.root_content.find_child("RevueRecherche", true, false) as LineEdit
	check(recherche != null, "Recherche d'archives disponible avant la recherche globale")
	if recherche == null: return
	recherche.text = saisie
	recherche.text_changed.emit(saisie)
	var navigation: Node = app.navigation_controller
	navigation.submit_search("Revue de presse")
	# L'écran Recherche donne le focus au premier résultat en différé : une image avant de le quitter.
	await process_frame
	var resultats: Dictionary = navigation.search_results("Revue de presse")
	var cible: Array = resultats.get("matches", []).filter(func(c: Dictionary): return c.get("route") == "Presse")
	var ouvert: bool = cible.size() == 1 and navigation.open_search_result(cible[0])
	check(ouvert and app.route == "Classements" and titre_revue_visible(app), "Recherche globale : le résultat Revue de presse ouvre le Journal")
	var historique := app.root_content.find_child("RevueVueHistorique", true, false) as Button
	if historique != null: historique.pressed.emit()
	var retrouve := app.root_content.find_child("RevueRecherche", true, false) as LineEdit
	check(historique != null and retrouve != null and retrouve.text == saisie and not titre_revue_visible(app), "Retour dans l'Historique : la recherche saisie est visible dans le champ")

func rejouer_classement(app: Control, adversaire: Variant) -> void:
	var avant: Dictionary = app.model.duplicate(true)
	var division_club := str(avant.meta.leagueId)
	var autres: Array = avant.leagues.filter(func(d: Dictionary): return str(d.id) != division_club and not d.rows.is_empty() and d.get("pools", []).is_empty())
	check(not autres.is_empty(), "La carrière Monde fournit une autre division consultable")
	if autres.is_empty(): return
	var autre: Dictionary = autres[0]
	# Le passage de zéro à un match peut aussi faire paraître un article sur le leader.
	var joues_avant := maxi(1, int(avant.league.filter(func(c: Dictionary): return c.id == adversaire)[0].get("played", 0)))
	check(fixer_joues(avant, adversaire, joues_avant), "Les deux projections du championnat contiennent le même adversaire")
	app.model = avant
	var bouton_classements := app.root_content.find_child("Section_Classements", true, false) as Button
	check(bouton_classements != null, "Onglet Classements accessible avant le changement de division")
	if bouton_classements == null: return
	bouton_classements.pressed.emit()
	var vus_club: Dictionary = app.get_meta(Arrivee.META_VUS, {}).get("classements", {})
	check(colonne_j(app, adversaire) == str(joues_avant), "La colonne J montre le nombre initial sur la ligne de l'adversaire")
	var menu := app.root_content.find_child("StandingsDivisionMenu", true, false) as Button
	if menu != null: menu.pressed.emit()
	var bouton_autre := app.root_content.find_child("StandingsDivision_" + str(autre.id), true, false) as Button
	if bouton_autre != null: bouton_autre.pressed.emit()
	var cle_autre := "classements/" + str(autre.id)
	var vus_autre: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	var lecture_autre: Variant = vus_autre.get(cle_autre)
	var autre_ligne := app.root_content.find_child(("StandingsRow_" + str(autre.rows[0].id)).validate_node_name(), true, false) as Control
	check(menu != null and bouton_autre != null and autre_ligne != null and autre_ligne.is_visible_in_tree() and vus_autre.get("classements") == vus_club and vus_autre.get(cle_autre, {}).get("league") == autre.rows, "Consulter une autre division mémorise son tableau et préserve la lecture du championnat du club")
	var bouton_revue := app.root_content.find_child("CompetitionRevue", true, false) as Button
	if bouton_revue != null: bouton_revue.pressed.emit()
	check(bouton_revue != null and titre_revue_visible(app) and app.table_division == str(autre.id), "Avant Continuer : la Revue est ouverte et l'autre division reste sélectionnée")

	# Modifier seulement le nombre de matchs joués d'un adversaire ne change ni les rangs ni les articles.
	var classement := avant.duplicate(true)
	classement.meta.advanceUntilEvent.stop = {"kind": "ouverture"}
	classement.club.standingsOpen = true
	var joues := joues_avant + 1
	check(fixer_joues(classement, adversaire, joues), "Le modèle rejoué modifie J dans les deux projections du championnat du club")
	rejouer_continuer(app, classement)
	var tableau := app.root_content.find_child("StandingsTableFrame", true, false) as Control
	check(Array(app.get_meta(Arrivee.META_CANDIDATS, [])) == ["Classements"] and app.route == "Classements" and app.management_ui.competition.tab == "league" and tableau != null and tableau.is_visible_in_tree() and not titre_revue_visible(app), "Seul le classement change : Continuer ouvre le tableau de l'onglet Classements depuis la revue")
	check(app.table_division == division_club and colonne_j(app, adversaire) == str(joues), "Continuer revient au championnat du club et affiche la nouvelle valeur de J sur la bonne ligne")
	var lus: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	check(lus.get("classements") == Arrivee.projection("classements", classement) and lus.get(cle_autre) == lecture_autre, "Continuer mémorise le championnat affiché et conserve la lecture de l'autre division")

func fixer_joues(modele: Dictionary, adversaire: Variant, joues: int) -> bool:
	var divisions: Array = modele.leagues.filter(func(d: Dictionary): return str(d.id) == str(modele.meta.leagueId))
	if divisions.size() != 1: return false
	for lignes: Array in [modele.league, divisions[0].rows]:
		var clubs: Array = lignes.filter(func(c: Dictionary): return c.id == adversaire)
		if clubs.size() != 1: return false
		clubs[0]["played"] = joues
	return true

func colonne_j(app: Control, club: Variant) -> String:
	var ligne := app.root_content.find_child(("StandingsRow_" + str(club)).validate_node_name(), true, false) as Control
	if ligne == null: return ""
	var cellule := ligne.find_child("StandingCount_played", false, false) as Label
	return cellule.text if cellule != null and cellule.is_visible_in_tree() else ""

func modele_transferts(monde: Dictionary, adversaire: Variant, nombre: int) -> Dictionary:
	var modele: Dictionary = monde.duplicate(true)
	modele.meta.calendarToday = "2026-09-01"
	modele.history = []
	modele.calendar = []
	modele.clubNext = {}
	modele.monde.blessures = []
	modele.monde.transferts = []
	for division: Dictionary in modele.leagues:
		for i in division.rows.size():
			var club: Dictionary = division.rows[i]
			club.played = 0
			club.form = []
			club.points = division.rows.size() - i
	for i in nombre:
		modele.monde.transferts.append({"playerId": "presse-transfert-%d" % i, "nom": "Joueur Démo%d" % i, "acheteurId": modele.club.id, "vendeurId": adversaire, "montant": 0, "pos": "pilier", "date": "2026-09-01"})
	return modele

func rejouer_breve(app: Control, monde: Dictionary, adversaire: Variant) -> void:
	var modele := modele_transferts(monde, adversaire, 6)
	var edition := RevueDonnees.numero(modele)
	check(edition.breves.size() >= 2, "Le numéro du rejeu contient au moins deux brèves")
	if edition.breves.size() < 2: return
	var breve: Dictionary = edition.breves[1]
	var connues := RevueDonnees.cles_articles(edition.ordre)
	connues.erase(breve.cle)
	app.model = modele.duplicate(true)
	app._navigate("Bureau")
	# Allonger la colonne du milieu dans ce numéro de test force le manque de place.
	var numero_serre := edition.duplicate(true)
	numero_serre.une.corps = ["Court.", "Court.", "Le texte remplit la colonne du Journal. ".repeat(120)]
	var page: Control = load("res://ui/immersive08/competition_canvas.gd").new()
	page.app = app
	app.root_content.add_child(page)
	app.set_meta(Arrivee.META_VUS, {})
	Revue._journal(page, {"app": app, "page": page, "numero": numero_serre, "gens": numero_serre.signatures})
	check(page.find_child("RevueClub_*", true, false) != null, "Le Journal du rejeu dessine les liens de club dans la vraie page Compétitions")
	var lecture: Array = app.get_meta(Arrivee.META_VUS, {}).get("presse", {}).get("articles", [])
	check(page.find_child("Breve0", true, false) != null and page.find_child("Breve1", true, false) == null and edition.breves[0].cle in lecture and breve.cle not in lecture, "Le Journal plein mémorise la première brève affichée et laisse la deuxième à lire")
	var derniere_breve: Dictionary = numero_serre.ordre.back()
	var une := page.find_child("RevueUne", true, false) as Button
	if une != null: une.pressed.emit()
	var precedent := page.find_child("ArticlePrecedent", true, false) as Button
	if precedent != null: precedent.pressed.emit()
	var article := page.find_child("RevueArticle", true, false)
	var titre_precedent: Label = article.find_child("ArticleTitre", true, false) as Label if article != null else null
	check(precedent != null and titre_precedent != null and titre_precedent.text == str(derniere_breve.titre).to_upper() and derniere_breve.cle not in lecture, "Article précédent depuis la une ouvre la dernière brève, masquée dans le Journal")
	var lecture_precedent: Array = app.get_meta(Arrivee.META_VUS, {}).get("presse", {}).get("articles", []).duplicate()
	var attendus := lecture.duplicate()
	attendus.append(derniere_breve.cle)
	attendus.sort()
	lecture_precedent.sort()
	check(lecture_precedent == attendus, "Article précédent mémorise la seule clé de la brève ouverte")
	page.free()
	app.set_meta(Arrivee.META_VUS, {"presse": {"articles": connues}})
	rejouer_continuer(app, modele)
	var titre := app.root_content.find_child("Breve0", true, false) as Label
	check(app.route == "Classements" and app.management_ui.competition.tab == "revue" and titre != null and titre.is_visible_in_tree() and titre.text == "%s  %s" % [str(breve.date_courte).to_upper(), str(breve.titre)], "Seule nouvelle, la deuxième brève est affichée dans le premier emplacement garanti")
	var lus: Array = app.get_meta(Arrivee.META_VUS, {}).get("presse", {}).get("articles", [])
	check(breve.cle in lus, "La brève inédite affichée est mémorisée comme lue")

func rejouer_expiration_revue(app: Control, monde: Dictionary, adversaire: Variant) -> void:
	var transfert := modele_transferts(monde, adversaire, 1)
	var cle := "transfert:presse-transfert-0:2026-09-01"
	app.set_meta(Arrivee.META_VUS, {})
	app.model = transfert
	app._navigate("Presse")
	var lus: Array = app.get_meta(Arrivee.META_VUS, {}).get("presse", {}).get("articles", [])
	check(titre_revue_visible(app) and cle in lus, "Le transfert est affiché et lu dans le premier numéro")

	var resultats := transfert.duplicate(true)
	resultats.meta.calendarToday = "2026-09-02"
	# Sept sujets différents passent devant le transfert libre dans le numéro.
	var autres: Array = monde.league.filter(func(c: Dictionary): return c.id != monde.club.id)
	check(autres.size() >= 2, "Deux autres clubs Monde pour les angles techniques du numéro")
	if autres.size() < 2: return
	var scores := [[30, 10], [20, 10], [10, 30], [10, 20], [20, 10], [15, 15], [35, 35]]
	for i in scores.size():
		var paire := [monde.club.id, adversaire] if i < 4 else [autres[0].id, autres[1].id]
		var match_rejoue := {"fixtureId": "presse-expiration-%d" % i, "pair": paire, "score": scores[i], "leagueId": monde.meta.leagueId, "phase": "league", "date": "2026-09-02"}
		if i == 5: match_rejoue["stats"] = [{"lineouts": 10, "lineoutsWon": 10}, {"lineouts": 10, "lineoutsWon": 5}]
		if i == 6: match_rejoue["tries"] = [5, 5]
		resultats.history.append(match_rejoue)
	check(cle not in RevueDonnees.cles_du_journal(resultats), "Les comptes rendus évincent le transfert lu du deuxième numéro")
	app.model = resultats
	app._navigate("Presse")
	var lus_apres: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	check(titre_revue_visible(app) and cle in lus_apres.get("presse", {}).get("articles", []), "La lecture du transfert est conservée pendant son éviction du Journal")
	var apres_expiration := resultats.duplicate(true)
	apres_expiration.meta.calendarToday = "2026-09-13"
	check(RevueDonnees.cles_du_journal(apres_expiration) == [cle], "Après expiration des comptes rendus, le même transfert redevient le seul titre")
	rejouer_continuer(app, apres_expiration)
	check(app.route == "Bureau" and not Array(app.get_meta(Arrivee.META_CANDIDATS, [])).has("Classements/presse"), "Un transfert déjà lu ne relance pas la presse après expiration des résultats")

## Relecture finale du 04/12 : un compte rendu provisoire jamais affiché n'est pas lu, sans mémoire de lecture, à son archivage.
func rejouer_resultat_provisoire(base: Dictionary, adversaire: Variant) -> void:
	var soir: Dictionary = base.duplicate(true)
	soir.meta.calendarToday = "2026-09-02"
	soir.history = []
	soir.calendar = [{"id": "presse-provisoire", "date": "2026-09-02", "home": {"id": soir.club.id}, "away": {"id": adversaire}, "leagueId": soir.meta.leagueId, "competitionId": soir.meta.leagueId, "phase": "league"}]
	soir.decisions = {"report": {"pair": [soir.club.id, adversaire], "score": [20, 10], "essais": []}}
	var archive: Dictionary = soir.duplicate(true)
	archive.meta.calendarToday = "2026-09-03"
	archive.history = [{"fixtureId": "presse-provisoire", "pair": [soir.club.id, adversaire], "score": [20, 10], "tries": [0, 0], "essais": [], "leagueId": soir.meta.leagueId, "competitionId": soir.meta.leagueId, "phase": "league", "date": "2026-09-02", "season": soir.meta.get("season", 1)}]
	var cles_soir: Array = RevueDonnees.cles_du_journal(soir).filter(func(cle: String): return cle.begins_with("res:presse-provisoire:"))
	var cles_archive: Array = RevueDonnees.cles_du_journal(archive).filter(func(cle: String): return cle.begins_with("res:presse-provisoire:"))
	check(cles_soir.size() == 1 and cles_soir == cles_archive, "Précondition : le résultat provisoire et le résultat archivé partagent la même clé")
	if cles_soir.is_empty(): return
	check(cles_soir[0] not in Arrivee._articles_lus(null, archive, soir), "Sans lecture enregistrée, le compte rendu provisoire jamais affiché reste à lire à son archivage")

## Relecture finale du 04/12 : deux blessures distinctes du même joueur, de même durée, ne partagent pas la même lecture.
func rejouer_blessures_distinctes(base: Dictionary) -> void:
	var joueur: Dictionary = base.squad[0]
	var premiere: Dictionary = base.duplicate(true)
	premiere.meta.calendarToday = "2026-09-08"
	premiere.history = []
	premiere.clubLife.press = {"journal": {"divisions": [{"id": premiere.meta.leagueId, "results": [], "injuries": [{"clubId": premiere.club.id, "playerId": joueur.id, "playerName": "Blessé", "weeks": 2, "divisionId": premiere.meta.leagueId}]}]}, "history": []}
	premiere.squad[0].injury = 2
	premiere.squad[0].injuryType = "cuisse"
	premiere.squad[0].injuryDate = "2026-09-07"
	var rechute: Dictionary = premiere.duplicate(true)
	rechute.meta.calendarToday = "2026-10-13"
	rechute.squad[0].injuryDate = "2026-10-12"
	var blessure := func(modele: Dictionary) -> Array: return RevueDonnees.numero(modele).eligibles.filter(func(cle: String): return cle.begins_with("blessure-club:"))
	var lues: Array = blessure.call(premiere)
	var nouvelles: Array = blessure.call(rechute)
	check(lues.size() == 1 and nouvelles.size() == 1, "Précondition : une absence du club par numéro")
	check(lues != nouvelles, "Deux blessures distinctes de même durée : deux clés de lecture")
	check(blessure.call(premiere.duplicate(true)) == lues, "La même blessure garde la même clé de lecture")
	var guerison: Dictionary = premiere.duplicate(true)
	guerison.meta.calendarToday = "2026-09-15"
	guerison.clubLife.press.journal.divisions[0].injuries[0].weeks = 1
	guerison.squad[0].injury = 1
	var en_soins: Array = blessure.call(guerison)
	check(en_soins.size() == 1 and en_soins[0] in Arrivee._articles_lus({"articles": lues}, guerison), "Même date, durée diminuée : l'absence reste lue")
	check(not nouvelles.is_empty() and nouvelles[0] not in Arrivee._articles_lus({"articles": lues}, rechute), "La nouvelle absence n'est pas tenue pour lue")

func rejouer_continuer(app: Control, reponse: Dictionary) -> void:
	# Après deux Bureau, le choix du candidat unique est forcé. Cela neutralise aussi l'anti-répétition au second clic.
	app.set_meta(Arrivee.META_SERIE_BUREAU, 2)
	app.last_command = Progression.CONTINUE_COMMAND
	app._receive_model(reponse)

func titre_revue_visible(app: Control) -> bool:
	var titre := app.root_content.find_child("UneTitre", true, false) as Label
	return titre != null and titre.is_visible_in_tree() and not titre.text.strip_edges().is_empty()

func verifier_onglet(app: Control, bouton_id: String, lu: String, autre: String) -> void:
	var bouton := app.root_content.find_child(bouton_id, true, false) as Button
	app.set_meta(Arrivee.META_VUS, {})
	if bouton != null: bouton.pressed.emit()
	var vus: Dictionary = app.get_meta(Arrivee.META_VUS, {})
	check(bouton != null and vus.get(lu) == Arrivee.projection(lu, app.model) and not vus.has(autre), "Clic d'onglet : seule la lecture %s est mémorisée" % lu)
