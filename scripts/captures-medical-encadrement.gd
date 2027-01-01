extends SceneTree
## Captures et clics de la Cellule médicale et de Formation › Encadrement (scripts/captures-medical-encadrement.cjs).
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_MEDENC_OUTPUT")
var textes := OS.get_environment("CD_MEDENC_TEXTES")
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	print("MEDENC-OK : " if ok else "MEDENC-ALERTE : ", message)

func discret(ok: bool, message: String) -> void:
	if not ok: dire(false, message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(motif: String) -> Control:
	for n: Node in app.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(motif: String) -> bool:
	var b := noeud(motif) as BaseButton
	dire(b != null and not b.disabled, "bouton " + motif)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func relever(nom: String, racine: Control) -> void:
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).strip_edges().is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.7: dire(false, "%s %s petit « %s » %.1f" % [nom, root.size, c.text, reel])
		var style := c.get_theme_stylebox("normal")
		var large := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + (style.get_minimum_size().x if c is Button else 0.0)
		if large > c.size.x + 1.5: print("MEDENC-COUPE [%s %s] %s « %s » %.0f > %.0f" % [nom, root.size, c.name, c.text, large, c.size.x])

func planche(nom: String, ouvrir: Callable, motif: String) -> void:
	for t: Vector2i in TAILLES:
		DisplayServer.window_set_size(t)
		root.size = t
		await settle(12)
		await ouvrir.call()
		await attendre()
		gabi()
		await settle(40)
		var page := noeud(motif)
		dire(page != null, "%s %s : page" % [nom, t])
		if page != null: relever(nom, page)
		for passe in 2: RenderingServer.force_draw(false)
		if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, t.y]), .92) == OK: prises += 1

func passerelles() -> void:
	app._navigate("Formation")
	await settle()
	app.management_ui.immersive_academy.tab = 2
	app._render()

func histoire(sous: String) -> Callable:
	return func() -> void:
		app.management_ui.erase("club_page")
		app.management_ui["immersive_club_tab"] = "history"
		app.management_ui[load("res://ui/immersive08/club_canvas.gd").KEY] = "history"
		app.management_ui["club_history_sub"] = sous
		app._navigate("Club")
		app._render()

func staff(onglet: int, vue: String) -> Callable:
	return func() -> void:
		app.management_ui["staff_services_vue"] = "tous"
		app.management_ui.staff = {"tab": onglet, "vue": vue}
		app._navigate("Staff")
		app._render()

func montrer(cle: String, v: Variant) -> void:
	print("MEDENC-DONNEE ", cle, " ", JSON.stringify(v).left(6000))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	RenderingServer.render_loop_enabled = false
	await Flow.command_wait(app, self, discret, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, discret)
	await planche("passerelles-inactif", passerelles, "AcademyPathwayPane")
	var ctx: Dictionary = app.model.clubLife.academyPathways.context.duplicate()
	ctx["confirmed"] = true
	await Flow.command_wait(app, self, discret, "academy_activate", ctx)
	await attendre()
	await planche("passerelles-juillet", passerelles, "AcademyPathwayPane")
	var pw: Dictionary = app.model.clubLife.academyPathways
	pw.erase("players_")
	var sq: Array = app.model.squad
	pw.loans = [{"id": "pret:1", "name": "Morgan Tasker", "to": 113, "from": 102, "season": 1}, {"id": "pret:2", "name": "Ellis Wadham", "to": 110, "from": 102, "season": 1}]
	pw.promotions = [{"playerId": sq[4].id, "name": sq[4].name, "pos": sq[4].pos, "season": 1, "age": sq[4].age}, {"playerId": sq[9].id, "name": sq[9].name, "pos": sq[9].pos, "season": 1, "age": sq[9].age}]
	pw.juniorRound = 9
	pw.results = [{"round": 4, "score": [24, 17], "home": 102, "away": 113}, {"round": 5, "score": [31, 12], "home": 110, "away": 102}, {"round": 6, "score": [20, 20], "home": 102, "away": 111}, {"round": 7, "score": [15, 27], "home": 112, "away": 102}, {"round": 8, "score": [33, 10], "home": 102, "away": 109}]
	await planche("passerelles-rempli", passerelles, "AcademyPathwayPane")
	await planche("histoire-devenus-neuve", histoire("devenus"), "ClubFormer")
	await planche("histoire-records-neuve", histoire("records"), "ClubRecords")
	# Records après quelques matchs, posés dans la lecture seulement.
	var rc: Dictionary = app.model.recordsClub
	rc.compteurs = {"aPortee": 2, "tombes": 0}
	for r: Dictionary in rc.records:
		var t := {}
		match str(r.id):
			"matchs": r.approche = {"id": sq[6].id, "nom": sq[6].name, "valeur": 160, "ecart": 24, "ratio": .87, "aPortee": true}
			"essais", "essaisSaison":
				t = {"id": sq[20].id, "nom": sq[20].name, "valeur": 9, "periode": "2026-"}
				r.approche = {"id": sq[21].id, "nom": "Maximilien-Alexandre VANDERSCHELDEN", "valeur": 4, "ecart": 5, "ratio": .44, "aPortee": false}
			"points", "pointsSaison": t = {"id": sq[17].id, "nom": sq[17].name, "valeur": 112, "periode": "2026-27"}
			"largeVictoire": t = {"valeur": 41, "pour": 48, "contre": 7, "periode": "2026-27", "adversaire": {"id": 113, "nom": "Meadowbridge Rovers"}}
			"affluence": t = {"valeur": 3320, "periode": "2026-27"}
			"pointsMarques": t = {"valeur": 287, "periode": "2026-27"}
			"victoires": t = {"valeur": 8, "periode": "2026-27"}
		if not t.is_empty():
			r.aujourdhui = t
			r.etat = "avecToi"
	await planche("histoire-records-rempli", histoire("records"), "ClubRecords")
	await planche("staff-equipe", staff(0, ""), "ClubStaffTable")
	await staff(0, "").call()
	await settle(30)
	var carte := noeud("StaffRow_*")
	carte.grab_focus()
	print("MEDENC-DONNEE vue-attributs ", noeud("StaffVueAttributs"))
	await settle(20)
	for passe in 2: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(sortie.path_join("staff-gestes-1080.jpg"), .92)
	await planche("staff-candidats", staff(1, ""), "ClubStaffTable")
	await planche("staff-attributs", staff(1, "attributs"), "ClubStaffTable")
	suite()

func suite() -> void:
	print("MEDENC : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
