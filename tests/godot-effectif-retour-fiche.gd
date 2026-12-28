extends SceneTree
const Flow = preload("helpers/contextual_flow.gd")
## Effectif : on règle filtre, poste, tri, recherche et défilement, on ouvre une fiche, on revient (bouton « Retour à
## l'effectif » puis flèche Précédent) : tout est retrouvé tel quel. Un changement de club remet la liste à zéro.
var app: Control
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)
func settle(n := 12) -> void:
	for i in n: await process_frame
func wait_idle() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func ids_visibles() -> Array:
	var ids: Array = []
	for ligne: Node in app.find_children("*", "Button", true, false):
		if ligne.has_meta("player_id") and ligne.is_visible_in_tree(): ids.append(str(ligne.get_meta("player_id")))
	return ids
func lecture() -> Dictionary:
	var r: Dictionary = app.management_ui.roster
	var sc := app.find_child("SquadScroll", true, false) as ScrollContainer
	var rech := app.find_child("RosterSearch", true, false) as LineEdit
	return {"family": r.family, "position": r.position, "sort": r.sort, "descending": r.descending, "search": r.search,
		"scroll": sc.scroll_vertical if sc != null else -1, "champ": rech.text if rech != null else "?",
		"roster_filter": app.roster_filter, "roster_sort": app.roster_sort, "ids": ids_visibles()}
func run() -> void:
	# 1280 × 720 : la liste filtrée y dépasse, le défilement à retrouver reste réel (en 1080p elle tient désormais entière).
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await wait_idle()
	app._command("new_career", {"mode": "world-champ", "club": 29, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app.timer.stop()
	app._navigate("Effectif"); await settle(20)
	# Réglages de lecture : puce Avants, tri Niveau, recherche vide, poste, défilement.
	var puce := app.find_child("RosterChip_avants", true, false) as Button
	check(puce != null, "puce Avants présente")
	if puce != null: puce.pressed.emit(); await settle()
	var tri := app.find_child("Sort_Niveau", true, false) as Button
	check(tri != null, "en-tête Niveau présent")
	if tri != null: tri.pressed.emit(); await settle()
	var champ := app.find_child("RosterSearch", true, false) as LineEdit
	check(champ != null, "recherche présente")
	if champ != null:
		champ.text = "a"; champ.text_changed.emit("a"); await settle()
	var sc := app.find_child("SquadScroll", true, false) as ScrollContainer
	check(sc != null, "défilement de la liste présent")
	if sc != null:
		sc.scroll_vertical = 120; await settle()
	var avant := lecture()
	print("AVANT ", JSON.stringify(avant))
	check(avant.family == "Avants" and avant.sort == "Niveau" and avant.search == "a", "réglage posé")
	check(avant.scroll > 0 or avant.ids.size() <= 10, "défilement posé (%s)" % str(avant.scroll))
	var id := str(avant.ids[min(avant.ids.size() - 1, 6)]) if not avant.ids.is_empty() else ""
	app.navigation_controller.open_entity({"kind": "player", "id": id}); await settle(20)
	check(app.get_meta("immersive08_full_player", false), "fiche ouverte")
	var retour := app.find_child("PlayerBackToSquad", true, false) as Button
	check(retour != null, "bouton retour de la fiche présent")
	if retour != null: retour.pressed.emit(); await settle(30)
	var apres := lecture()
	print("APRES-BOUTON ", JSON.stringify(apres))
	for cle in ["family", "position", "sort", "descending", "search", "roster_filter", "roster_sort"]:
		check(str(apres[cle]) == str(avant[cle]), "bouton retour : %s retrouvé (%s → %s)" % [cle, str(avant[cle]), str(apres[cle])])
	check(apres.ids == avant.ids, "bouton retour : mêmes lignes dans le même ordre")
	check(abs(int(apres.scroll) - int(avant.scroll)) <= 2, "bouton retour : défilement retrouvé (%s → %s)" % [str(avant.scroll), str(apres.scroll)])
	# Flèche Précédent du jeu.
	app.navigation_controller.open_entity({"kind": "player", "id": id}); await settle(20)
	app.navigation_controller._travel(-1); await settle(30)
	var apres2 := lecture()
	print("APRES-PRECEDENT ", JSON.stringify(apres2))
	for cle in ["family", "sort", "descending", "search"]:
		check(str(apres2[cle]) == str(avant[cle]), "Précédent : %s retrouvé" % cle)
	check(apres2.ids == avant.ids, "Précédent : mêmes lignes")
	check(abs(int(apres2.scroll) - int(avant.scroll)) <= 2, "Précédent : défilement retrouvé (%s → %s)" % [str(avant.scroll), str(apres2.scroll)])
	# Autre écran puis retour sur l'Effectif : l'état persiste.
	app._navigate("Bureau"); await settle(10)
	app._navigate("Effectif"); await settle(20)
	var apres3 := lecture()
	check(apres3.family == avant.family and apres3.sort == avant.sort, "autre écran puis Effectif : filtre et tri gardés")
	# Changement de club : remise à zéro.
	app._command("new_career", {"mode": "world-champ", "club": 5, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app.timer.stop()
	app._navigate("Effectif"); await settle(0)
	await settle(20)
	var neuf := lecture()
	print("NOUVEAU-CLUB ", JSON.stringify(neuf))
	check(neuf.family == "Tous" and neuf.sort == "Poste" and neuf.search == "" and int(neuf.scroll) <= 0, "nouveau club : liste remise à zéro")
	print("EFFECTIF RETOUR FICHE checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
