extends SceneTree
## Vérifie les vues Godot avec la projection de recette d'un titulaire suspendu.
const Flow = preload("helpers/contextual_flow.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
var app: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func settle() -> void:
	for frame in 8:
		await process_frame

func finish() -> void:
	app.bridge.stop()
	print("SUSPENDU PASTILLE : ", failures, " échec(s)")
	quit(0 if failures == 0 else 1)

func named(id: String) -> Node:
	return app.root_content.find_child(id, true, false)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	app.timer.stop()
	if app.model.is_empty():
		check(false, "Le moteur répond")
		finish()
		return
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	until = Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until:
		await process_frame
	app.timer.stop()
	if app.waiting or app.model.get("lineup", []).is_empty():
		check(false, "La carrière Monde fournit un XV")
		finish()
		return
	if not await Flow.settle_club_meetings(app, self, check):
		finish()
		return
	if is_instance_valid(app.coach): app.coach.close()
	var id := str(app.model.lineup[0])
	var joueur: Dictionary = Selection.player(app.model, id)
	if joueur.is_empty():
		check(false, "Le titulaire est dans l'effectif")
		finish()
		return
	joueur.injury = 0
	joueur.suspension = 1
	joueur.status = "Suspendu"
	joueur.shirtNumber = null
	for slot: Dictionary in app.model.selection.slots:
		slot.eligibleIds.erase(id)

	app._navigate("Effectif")
	await settle()
	var rows: Node = named("CarnetSquad")
	var badge: Button
	if rows != null:
		for row: Node in rows.find_children("*", "Button", true, false):
			if row.get_meta("player_id", "") == id:
				badge = row.find_child("SanteInfo_" + str(id).validate_node_name(), true, false) as Button
				if badge != null: break
	check(badge != null, "Effectif : pastille Suspendu sur la ligne du joueur")
	if badge != null:
		badge.pressed.emit()
		await settle()
		check(app.find_child("SanteMatchs", true, false) != null and app.find_child("SanteFiche", true, false) != null, "Effectif : petite fenêtre du suspendu (matchs restants)")
		if app.find_child("SanteFiche", true, false) != null: (app.find_child("SanteFiche", true, false) as Button).pressed.emit()
		await settle()
		var hero := named("PlayerHeroAvailability") as Label
		check(hero != null and "Suspendu" in hero.text, "Fiche : statut Suspendu dans le bandeau")
		var performances := named("FullPlayerTab2") as Button
		check(performances != null, "Fiche : onglet Performances")
		if performances != null:
			performances.pressed.emit()
			await settle()
			var availability := named("PlayerAvailability") as Label
			check(availability != null and "Suspendu" in availability.text, "Performances : statut Suspendu")

	app.selected_slot = 0
	app._navigate("Composition")
	await settle()
	(named("TacticsVue_doublures") as Button).pressed.emit() # candidats du poste (maquette A, 07/12/2026)
	await settle()
	var candidat := named("TacticsCandidate_" + id.validate_node_name())
	var statut := candidat.find_child("TacticsCandidateStatus", true, false) as Label if candidat != null else null
	check(statut != null and "Suspendu" in statut.text, "Composition : suspendu même sur sa place actuelle")
	check(candidat != null and candidat.find_child("LineupRemove", true, false) != null, "Composition : la place peut être libérée")
	finish()
