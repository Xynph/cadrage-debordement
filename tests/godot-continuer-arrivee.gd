extends SceneTree
## Arrivée de « Continuer » (ui/continuer_arrivee.gd) : règles pures, sans moteur ni écran.
##  - les arrêts obligatoires ne sont jamais détournés ;
##  - rien de neuf : on reste où l'on est ; jamais un écran sans nouveauté ;
##  - choix déterministe (même sauvegarde, même date, même mémoire : même écran), sur 3 sauvegardes ;
##  - mémoire : pas deux fois de suite au même endroit si un autre candidat existe ;
##  - le libellé du bouton ne dit jamais où il mène.
## Accord de Léo via le directeur, 30/11/2026.

var failures := 0
const Arrivee = preload("res://ui/continuer_arrivee.gd")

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

func _initialize() -> void:
	var progression = load("res://ui/career_progression.gd")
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
	var presse_neuve := {"clubLife": {"press": {"journal": {"divisions": [{"results": [{"score": "20-10"}]}]}, "history": [], "lastOutcome": null}}}
	var classement_ouvert := {"club": {"id": 1, "standingsOpen": true}, "league": [{"id": 1, "rank": 1, "points": 4, "played": 1}]}
	var cas := {
		"Réception": modele(1, "p1", "2026-09-02", {"kind": "message"}),
		"Presse": modele(1, "p1", "2026-09-02", {"kind": "ouverture"}, presse_neuve),
		"Effectif": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"squad": [{"id": "p1", "injury": 3}]}),
		"Recrutement": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"sales": {"offers": [{"id": "o1"}], "window": {"open": false}}}),
		"Finances": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"finance": {"ledger": [{"id": 1}]}}),
		"Classements": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, classement_ouvert),
		"Centre": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "youthMatches": {"results": {"a": 1}}}}),
		"Calendrier": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"next": {"id": "f2", "date": "2026-09-09"}}),
		"Club": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "clubSupport": {"medical": {"players": [{"id": "p1"}]}}}}),
	}
	var cas_monde := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"monde": {"transferts": [{"id": "t1"}]}})
	check(Array(Arrivee.choisir(base, cas_monde, "", "").get("candidats", [])).any(func(c: Dictionary): return c.cle == "monde" and c.route == "Classements" and c.onglet == "monde"), "Transfert entre clubs adverses : Compétitions › Dans le monde candidate")
	var cas_courrier := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "clubMail": {"mails": [{"id": "mail-77", "status": "pending", "ecran": "Réception"}]}}})
	check(Array(Arrivee.choisir(base, cas_courrier, "", "").get("candidats", [])).any(func(c: Dictionary): return c.route == "Réception"), "Courrier du club neuf non lu : Réception candidate")
	for route: String in cas:
		var choix: Dictionary = Arrivee.choisir(base, cas[route], "", "")
		var routes: Array = Array(choix.get("candidats", [])).map(func(c: Dictionary): return c.route)
		check(not choix.is_empty() and route in routes, "Nouveauté « %s » : écran candidat (%s)" % [route, str(routes)])
		check(choix.get("route", "") in routes or choix.get("route", "") == "Bureau", "L'arrivée est le Bureau ou un écran qui montre du neuf (%s)" % str(choix.get("route", "")))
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
	var tout_neuf := {"finance": {"ledger": [1]}, "squad": [{"id": "p1", "injury": 2}], "sales": {"offers": [{"id": "o"}], "window": {"open": true}}, "messages": ["a", "n"], "club": {"id": 1, "standingsOpen": true}, "league": [{"id": 1, "rank": 1, "points": 4, "played": 1}], "clubLife": {"press": {"journal": {"divisions": [{"results": [1]}]}, "history": [1], "lastOutcome": "r"}, "youthMatches": {"results": {"a": 2}}, "clubSupport": {"medical": {"players": [1]}}}}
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
			var apres := modele(sauvegarde[0], sauvegarde[1], date, {"kind": "info", "type": "lendemain"}, extra)
			var a: Dictionary = Arrivee.choisir(base, apres, "", dernier_occasionnel)
			var b: Dictionary = Arrivee.choisir(base, apres, "", dernier_occasionnel)
			if a.get("route", "") != b.get("route", "") or a.is_empty(): stable = false
			essais += 1
			if a.get("route", "") == "Bureau": bureau_total += 1
			else:
				occasionnels_vus[str(a.get("route", ""))] = true
				check(a.get("route", "") != dernier_occasionnel, "Mémoire : jamais deux fois de suite le même écran occasionnel (%s, %s)" % [date, str(a.get("route", ""))])
			dernier_occasionnel = str(a.get("route", "")) if a.get("route", "") != "Bureau" else dernier_occasionnel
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
	if failures == 0: print("Arrivée de Continuer · contrôles réussis")
	quit(failures)
