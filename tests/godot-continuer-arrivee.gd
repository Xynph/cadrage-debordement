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
	check(Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {}), "", "").get("route", "") == "Bureau", "Reprise sans autre nouveauté : seulement le Bureau")
	check(Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": "inconnu"}, {}), "", "").is_empty(), "Rien de neuf : on reste où l'on est")
	check(Arrivee.choisir(base, modele(1, "p1", "2026-09-02", {"kind": "limite"}), "", "").is_empty(), "Sans arrêt ordinaire : rien")
	# 3. Chaque détecteur n'envoie que là où il y a du neuf.
	var cas := {
		"Réception": modele(1, "p1", "2026-09-02", info),
		"Presse": modele(1, "p1", "2026-09-02", {"kind": "ouverture"}, {"clubLife": {"press": {"journal": {"x": 1}, "history": [], "lastOutcome": null}}}),
		"Effectif": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"squad": [{"id": "p1", "injury": 3}]}),
		"Recrutement": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"sales": {"offers": [{"id": "o1"}], "window": {"open": false}}}),
		"Finances": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"finance": {"ledger": [{"id": 1}]}}),
		"Classements": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"history": [{"id": 1}]}),
		"Formation": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"clubLife": {"press": {"journal": {"x": 0}, "history": [], "lastOutcome": null}, "youthMatches": {"n": 1}}}),
		"Club": modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"staff": {"coach": "x"}}),
	}
	for route: String in cas:
		var choix: Dictionary = Arrivee.choisir(base, cas[route], "", "")
		var routes: Array = Array(choix.get("candidats", [])).map(func(c: Dictionary): return c.route)
		check(not choix.is_empty() and route in routes, "Nouveauté « %s » : écran candidat (%s)" % [route, str(routes)])
		check(choix.get("route", "") in routes, "Le choix est toujours un candidat neuf (%s)" % str(choix.get("route", "")))
	# Un seul neuf : l'écran n'est jamais un autre.
	var seul := modele(1, "p1", "2026-09-02", {"kind": "reprise"}, {"finance": {"ledger": [{"id": 1}]}})
	var tour: Dictionary = Arrivee.choisir(base, seul, "", "")
	check(tour.get("route", "") in ["Finances", "Bureau"], "Seule nouveauté (finances) : jamais un écran sans neuf (" + str(tour.get("route", "")) + ")")
	# 4. Déterminisme sur 3 sauvegardes : même entrée, même sortie ; plusieurs destinations selon la date.
	var tout_neuf := {"history": [1], "finance": {"ledger": [1]}, "squad": [{"id": "p1", "injury": 2}], "sales": {"offers": [{"id": "o"}], "window": {"open": true}}, "staff": {"c": 1}, "messages": ["a", "n"], "clubLife": {"press": {"journal": {"x": 5}, "history": [1], "lastOutcome": "r"}, "youthMatches": {"n": 2}, "clubSupport": {"s": 1}}}
	for sauvegarde: Array in [[11, "p-a"], [22, "p-b"], [33, "p-c"]]:
		var vus := {}
		var stable := true
		for jour in 28:
			var date := "2026-10-%02d" % (jour + 1)
			var apres := modele(sauvegarde[0], sauvegarde[1], date, {"kind": "reprise"}, tout_neuf)
			var a: Dictionary = Arrivee.choisir(base, apres, "", "")
			var b: Dictionary = Arrivee.choisir(base, apres, "", "")
			if a.get("route", "") != b.get("route", "") or a.is_empty(): stable = false
			vus[str(a.get("route", ""))] = true
			var suivant: Dictionary = Arrivee.choisir(base, apres, "", str(a.get("route", "")))
			check(suivant.get("route", "") != a.get("route", ""), "Mémoire : jamais deux fois de suite au même endroit (%s, %s)" % [date, str(a.get("route", ""))])
		check(stable, "Sauvegarde %s : même jour, même mémoire, même destination" % str(sauvegarde[0]))
		check(vus.size() >= 4, "Sauvegarde %s : Continuer varie (%d destinations en 28 jours : %s)" % [str(sauvegarde[0]), vus.size(), str(vus.keys())])
	# 5. Le libellé ne dit jamais où il mène : fixe, sans flèche, pour tous les états.
	var etats: Array[Dictionary] = []
	var fixture := {"date": "2026-09-05"}
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": true}}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": true, "canAdvance": false}}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": true, "canAdvance": false}}, fixture, "Préparation"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": true}, "decisionsDue": ["amicaux"]}, fixture, "Bureau"))
	etats.append(progression.daily({"calendarToday": "2026-09-04", "calendarCadence": {"matchReady": false, "canAdvance": false, "reason": "x"}}, null, "Bureau"))
	for etat: Dictionary in etats:
		check(etat.get("label") == "CONTINUER" and not str(etat.get("tooltip", "")).contains("Prochain arrêt"), "Libellé fixe « CONTINUER » : " + str(etat))
	if failures == 0: print("Arrivée de Continuer · contrôles réussis")
	quit(failures)
