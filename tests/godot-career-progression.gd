extends SceneTree

var failures := 0

func check(condition: bool, description: String) -> void:
	if condition: return
	failures += 1
	printerr(description)

func _initialize() -> void:
	var progression = load("res://ui/career_progression.gd")
	if progression == null:
		quit(1)
		return
	var fixture := {"date": "2026-09-05"}
	var date := "2026-09-04"
	var meta := {"calendarToday": date, "calendarCadence": {"matchReady": false, "canAdvance": true}}
	check(progression.daily({}, fixture, "Bureau").is_empty(), "Le parcours hebdomadaire n’est pas modifié.")
	var advance: Dictionary = progression.daily(meta, fixture, "Bureau")
	check(advance.get("command") == "advance_until_event" and advance.get("payload") == {"fromDate": date} and advance.get("short") == "Continuer" and advance.get("label") == "CONTINUER" and not advance.has("nom"), "Le bouton principal est « CONTINUER » jusqu’au prochain événement, depuis la date affichée, sans flèche ni destination.")
	# Info-bulle : plus de « prochain arrêt prévu » ni de destination (accord de Léo via le directeur, 30/11/2026).
	var planned := {"calendarToday": date, "calendarCadence": {"matchReady": false, "canAdvance": true}, "continuePlan": {"kind": "match", "date": "2026-09-05", "opponent": "Meadowbridge Rovers"}}
	var tip := str(progression.daily(planned, fixture, "Bureau").get("tooltip", ""))
	check(tip.is_empty() and not tip.contains("Prochain arrêt") and not tip.contains("Meadowbridge"), "Info-bulle : aucun arrêt ni destination annoncé (" + tip + ")")
	check(not progression.daily(planned, fixture, "Bureau").has("tooltip") and not progression.has_method("continue_tooltip"), "Plus de texte d’info-bulle bâti sur le prochain arrêt.")
	planned.continuePlan = {"kind": "reprise", "date": "2026-09-14"}
	check(str(progression.daily(planned, fixture, "Bureau").get("tooltip", "")).is_empty(), "Info-bulle : la reprise de l’entraînement n’est plus annoncée.")
	check(not str(advance.get("tooltip", "")).contains("Prochain arrêt"), "Sans prévision du moteur, l’info-bulle n’invente pas d’arrêt.")
	var single: Dictionary = progression.next_day(meta, fixture)
	check(single.get("command") == "advance_day" and single.get("payload") == {"fromDate": date}, "« Jour suivant » reste disponible : un seul pas.")
	var preseason := {"calendarToday": "2026-07-13", "calendarCadence": {"matchReady": false, "canAdvance": true, "preseason": true}}
	check(progression.daily(preseason, null, "Bureau").get("command") == "advance_until_event", "L’avant-saison avance aussi jusqu’au prochain événement (plus de « + 7 jours »).")
	check(progression.continue_stops({}) == {"messages": "importants", "blessures": "titulaires"}, "Arrêts par défaut : messages importants, blessures des titulaires.")
	check(progression.continue_stops({"continue_messages": "aucun", "continue_injuries": "effectif", "continue_flow": "complet"}) == {"messages": "importants", "blessures": "effectif"}, "Réglages d’arrêt du joueur (les messages ne se règlent plus) transmis au moteur ; l’ancien flux n’est plus envoyé (pas de niveaux).")
	check(progression.continue_stops({"continue_rythme": "equilibre"}) == {"messages": "importants", "blessures": "titulaires"} and progression.continue_stops({"continue_rythme": "express"}).get("rythme") == "express" and progression.continue_stops({"continue_rythme": "complet"}).get("rythme") == "complet", "Rythme d’avancée : Équilibré garde le dictionnaire d’avant, Express et Complet ajoutent la clé rythme.")
	# « Doit répondre » : une décision due change le bouton, qui ouvre « La reprise » au lieu d'avancer.
	var due := {"calendarToday": date, "calendarCadence": {"matchReady": false, "canAdvance": true}, "decisionsDue": ["amicaux"]}
	var answer: Dictionary = progression.daily(due, fixture, "Bureau")
	check(answer.get("open") == "reprise" and answer.get("label") == "LA REPRISE  →" and not answer.has("state") and not answer.has("command"), "Décision attendue : le bouton nomme « La reprise » (plus de pastille redondante) et n’avance pas.")
	planned.continuePlan = {"kind": "a_noter", "date": "2026-09-14", "detail": "bilan du stage"}
	check(str(progression.daily(planned, fixture, "Bureau").get("tooltip", "")).is_empty(), "Info-bulle : le prochain élément à noter n’est plus annoncé.")
	check(progression.continue_stops({"continue_messages": "x"}).messages == "importants", "Ancien réglage des messages ignoré.")
	check(not progression.kickoff_allowed(meta), "Le coup d’envoi est fermé avant le jour du match.")
	meta.calendarCadence = {"matchReady": true, "canAdvance": false}
	check(progression.daily(meta, fixture, "Bureau").get("route") == "Préparation" and progression.daily(meta, fixture, "Bureau").get("label") == "PRÉPARATION  →", "Le jour du match ouvre la préparation depuis le Bureau, et le bouton la nomme.")
	check(progression.daily(meta, fixture, "Préparation").get("route") == "Match" and progression.daily(meta, fixture, "Préparation").get("label") == "AVANT-MATCH  →", "La préparation mène à l’avant-match le jour prévu, et le bouton le nomme.")
	check(progression.next_day(meta, fixture).is_empty(), "Le jour du match, « Jour suivant » ne saute pas la rencontre.")
	check(progression.kickoff_allowed(meta), "Le coup d’envoi est ouvert le jour prévu.")
	meta.calendarCadence.resultConfirmed = true
	meta.calendarCadence.canAdvance = true
	check(progression.daily(meta, fixture, "Match").get("command") == "advance_until_event", "La confirmation du résultat permet d’avancer sans rejouer la rencontre.")
	check(not progression.kickoff_allowed(meta), "Le résultat confirmé ferme le coup d’envoi.")
	meta.calendarCadence = {"matchReady": false, "canAdvance": false}
	check(progression.daily(meta, null, "Match").get("disabled") == true and progression.daily(meta, null, "Match").get("label") == "CALENDRIER  →" and progression.daily(meta, null, "Calendrier").get("label") == "CONTINUER" and progression.daily(meta, null, "Calendrier").get("state") == "Avance indisponible", "Une avance refusée par le moteur reste inactive : le bouton nomme le calendrier qu’il ouvre, sauf déjà dessus (pastille d’état).")
	check(not progression.has_method("press_required"), "Plus d'obligation presse à détecter dans le parcours quotidien.")
	# Jour d'amical : « Jour suivant » le confie au staff, sauf feuille du manager à faire (jamais jouée à sa place).
	var amical := {"date": date, "competitionId": "amical"}
	var jour_amical := {"calendarToday": date, "calendarCadence": {"matchReady": true, "canAdvance": true}, "feuille": {"complete": true, "compte": 23, "requis": 23}}
	check(progression.next_day(jour_amical, amical).get("command") == "advance_day", "Jour d’amical, feuille faite : « Jour suivant » reste permis.")
	jour_amical.feuille = {"complete": false, "compte": 0, "requis": 23}
	check(progression.next_day(jour_amical, amical).is_empty(), "Jour d’amical, feuille vide : « Jour suivant » ne joue pas l’amical à la place du manager.")
	check(progression.daily(jour_amical, amical, "Bureau").get("route") == "Composition", "Jour d’amical, feuille vide : Continuer mène à la Composition.")
	jour_amical.calendarCadence.matchReady = false
	check(progression.next_day(jour_amical, amical).get("command") == "advance_day", "Veille de l’amical, feuille vide : « Jour suivant » reste permis.")
	if failures == 0: print("Parcours quotidien Godot · 28 contrôles réussis")
	quit(failures)
