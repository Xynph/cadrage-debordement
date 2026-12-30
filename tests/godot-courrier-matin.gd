extends SceneTree
## Page « courrier du matin » et note d'arrivée (godot-courrier-matin.cjs) : ouvertes par le vrai bouton « Continuer », textes
## entiers et d'au moins 12 px réels aux trois tailles, rien d'important dans la page.
const Flow = preload("helpers/contextual_flow.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const Matin = preload("res://ui/immersive08/reception_matin.gd")
const TAILLES := {"720p": Vector2i(1280, 720), "1080p": Vector2i(1920, 1080), "1440p": Vector2i(2560, 1440)}
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_MATIN_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func attendre(limite := 240000) -> void:
	var fin := Time.get_ticks_msec() + limite
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await settle()
func trouver(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	root.content_scale_size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(16)
	await create_timer(1.0).timeout
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(captures.path_join(nom + ".png")) == OK, "Capture " + nom)

## Appuis sur « Continuer » jusqu'à la page ; rend les lettres qu'elle lit, ou [] si elle ne vient pas.
func ouvrir_page() -> Array:
	for appui in 20:
		if Regle.compte(app) == 0: return []
		app.primary_action()
		await settle()
		var state: Dictionary = app.management_ui.reception
		if Matin.ouverte(state): return state.matin.ids
	return []

func controler(nom: String, attendues: int) -> void:
	for cle: String in ["1080p", "1440p", "720p"]:
		await taille(TAILLES[cle])
		var titre := trouver("InboxMatinTitre")
		var zone := trouver("InboxMatinScroll")
		check(titre != null and zone != null, "%s %s : page à l'écran" % [nom, cle])
		if titre == null or zone == null: continue
		var lignes: Array = app.root_content.find_children("InboxMatinLigne_*", "Button", true, false)
		check(lignes.size() == attendues, "%s %s : %d lignes sur %d" % [nom, cle, lignes.size(), attendues])
		var bas := 0.0
		for ligne: Button in lignes:
			var r := ligne.get_global_rect()
			check(r.position.y >= bas - 1.0, "%s %s : lignes l'une sous l'autre" % [nom, cle])
			bas = r.end.y
			check(zone.get_global_rect().grow(2).encloses(r), "%s %s : ligne entière sans défiler (%s dans %s)" % [nom, cle, r, zone.get_global_rect()])
		var fin_label := {}
		for noeud: Node in trouver("InboxDetail").find_children("*", "Label", true, false):
			var label := noeud as Label
			if not label.is_visible_in_tree() or label.text.strip_edges().is_empty(): continue
			var corps := label.get_theme_font_size("font_size") * label.get_global_transform().get_scale().x
			check(corps >= 11.9, "%s %s : texte ≥ 12 px (%.1f : %s)" % [nom, cle, corps, label.text.left(40)])
			if not str(label.name).begins_with("InboxMatin"): continue
			check(label.get_visible_line_count() >= label.get_line_count(), "%s %s : rien de coupé (%s)" % [nom, cle, label.text.left(60)])
			check(not label.text.contains("{") and not label.text.contains("(s)"), "%s %s : texte fini (%s)" % [nom, cle, label.text])
			if label.get_parent() is Button:
				var parent := label.get_parent()
				check(label.position.y >= float(fin_label.get(parent, 0.0)) - 1.0, "%s %s : textes non superposés (%s)" % [nom, cle, label.text.left(40)])
				fin_label[parent] = label.position.y + label.size.y
		await capture(nom + "-" + cle)
	print("MATIN ", nom, " · ", " | ".join(PackedStringArray(app.root_content.find_children("InboxMatin*", "Label", true, false).map(func(l: Node): return (l as Label).text))))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	await attendre()
	for force: Signal in [root.size_changed, root.focus_entered]:
		if force.is_connected(app._keep_filled_display): force.disconnect(app._keep_filled_display)
	if is_instance_valid(app.coach):
		app.coach.close()
		if app.coach.profile != null: app.coach.profile.data.enabled = false
	# Veille de match à domicile : la règle vaut depuis le jour où cette carrière la rencontre (aujourd'hui).
	var page := await ouvrir_page()
	var types: Array = Reception._messages(app).filter(func(m: Dictionary): return str(m.id) in page).map(func(m: Dictionary): return Matin._type(m))
	check("meteo" in types and "pelouse" in types and types.all(func(t: String): return t in Matin.ROUTINE), "Page de la veille : la routine seulement (%s)" % str(types))
	if not page.is_empty(): await controler("matin", page.size())
	await taille(TAILLES["1080p"])
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Carrière neuve")
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle()
	var avant := Regle.compte(app)
	page = await ouvrir_page()
	var lus: Array = Reception._messages(app).filter(func(m: Dictionary): return str(m.id) in page)
	check(page.size() >= 3 and lus.all(func(m: Dictionary): return Matin.installation(m)), "Note d'arrivée : %d messages d'installation" % page.size())
	check(not lus.any(func(m: Dictionary): return str(m.text).contains("conseil") or str(m.text).contains("président")), "Ni le conseil ni le président dans la note")
	if not page.is_empty():
		check((trouver("InboxMatinTitre") as Label).text == "NOTE D’ARRIVÉE", "Titre de la note")
		await controler("arrivee", page.size())
	var reste := 0
	while Regle.compte(app) > 0 and reste < 20:
		app.primary_action()
		await settle()
		reste += 1
	print("MATIN premier jour : %d lettres" % avant)
	print("MATIN %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
