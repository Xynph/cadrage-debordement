extends SceneTree
# Captures du bloc « traits » de la fiche joueur (vrai écran Godot, carrière Monde) : trois états (vide, normal, plein)
# à 1920x1080, 2560x1440, 1280x720. CD_TRAITS_CAPT=<dossier> ; CD_TRAITS_VARIANTE=A|B|C ; CD_TRAITS_PREFIXE=<nom>.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control

func settle(frames := 6) -> void:
	for frame in frames: await process_frame
	if is_instance_valid(app) and is_instance_valid(app.coach): app.coach.visible = false
	if is_instance_valid(app):
		for g: Node in app.find_children("GabiGuidage", "", true, false): (g as CanvasItem).visible = false

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func taille(v: Vector2i) -> void:
	root.size = v
	await settle(12)
	app._render(false)
	await settle(16)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, func(_o, _m): pass)
	if is_instance_valid(app.coach): app.coach.close()
	var dossier := OS.get_environment("CD_TRAITS_CAPT")
	var prefixe := OS.get_environment("CD_TRAITS_PREFIXE")
	var bloc: Variant = app.model.get("clubLife", {}).get("traitsSinguliers")
	print("TRAITS bloc modèle : ", bloc != null, " ; joueurs : ", (bloc as Dictionary).get("joueurs", {}).size() if bloc is Dictionary else -1)
	var joueurs: Array = app.model.squad
	var cible: Dictionary = joueurs[3]
	var id := str(cible.id)
	var partenaire: Dictionary = joueurs[9]
	var etats := {
		"vide": {"traits": [], "restants": 2},
		"normal": {"traits": [{"id": "g01", "genre": "gout", "texte": "Fan de musique des années 80"}, {"id": "m01", "genre": "manie", "texte": "Arrive toujours le premier à l’entraînement"}], "restants": 1},
		"plein": {"traits": [{"id": "r09", "genre": "rituel", "texte": "Ferme les yeux pendant l’hymne"}, {"id": "m09", "genre": "maniere", "texte": "Parle peu, très écouté"}, {"id": "l1", "genre": "lien", "texte": "Inséparable de " + str(partenaire.name), "lien": str(partenaire.id), "nouveau": true}], "restants": 0},
	}
	app.management_ui.immersive_player_tab = 0
	app._navigate("Effectif")
	await settle(10)
	var link := app.find_child("SquadOpenPlayer_" + id.validate_node_name(), true, false) as Button
	var scroll := app.find_child("SquadScroll", true, false) as ScrollContainer
	for frame in 30:
		if link != null: break
		await process_frame
		link = app.find_child("SquadOpenPlayer_" + id.validate_node_name(), true, false) as Button
	if scroll != null and link != null: scroll.ensure_control_visible(link)
	await settle()
	link.pressed.emit()
	await settle(8)
	await wait_idle()
	if is_instance_valid(app.coach): app.coach.close()
	for v: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		for etat: String in etats:
			if not app.model.clubLife.has("traitsSinguliers"): app.model.clubLife["traitsSinguliers"] = {"version": 1, "joueurs": {}}
			app.model.clubLife.traitsSinguliers.joueurs[id] = etats[etat]
			await taille(v)
			var scr := app.find_child("PlayerTraits", true, false)
			print("TRAITS ", etat, " ", v, " bloc présent : ", scr != null, " image ", root.get_viewport().get_texture().get_image().get_size())
			if not dossier.is_empty():
				await create_timer(0.8).timeout
				var g := app.get_node_or_null("GabiGuidage")
				if g != null: g.visible = false
				for c: Node in app.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false if str(c.name).contains("Guid") else (c as CanvasLayer).visible
				await RenderingServer.frame_post_draw
				root.get_viewport().get_texture().get_image().save_png(dossier.path_join("%s-%s-%d.png" % [prefixe, etat, v.x]))
	app.model.clubLife.traitsSinguliers.joueurs[id] = etats["plein"]
	await taille(Vector2i(1280, 720))
	var zone_traits := app.find_child("PlayerTraits", true, false) as Control
	var defil: Node = zone_traits
	while defil != null and not (defil is ScrollContainer): defil = defil.get_parent()
	if defil != null:
		(defil as ScrollContainer).scroll_vertical = 100000
		await settle(6)
	for l: Node in zone_traits.find_children("*", "Label", true, false):
		print("TRAITS 720 police ", (l as Label).text, " ", (l as Label).get_theme_font_size("font_size"), " px")
	print("TRAITS 720 bloc ", zone_traits.get_global_rect(), " fenêtre ", app.get_viewport_rect().size, " défilement ", defil != null)
	await taille(Vector2i(1920, 1080))
	var lien := app.find_child("PlayerTraitLien", true, false) as Button
	print("TRAITS lien présent : ", lien != null)
	if lien != null:
		lien.pressed.emit()
		await settle(10)
		await wait_idle()
		var page := app.find_child("ImmersivePlayerFull", true, false)
		print("TRAITS lien ouvre la fiche du coéquipier : ", page != null and str(page.get_meta("player_id", "")) == str(partenaire.id))
	app.bridge.stop()
	quit(0)
