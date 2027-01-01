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

func medical() -> void:
	app.management_ui["immersive08_support_tab"] = 1
	app._navigate("Travail du club")

func encadrement() -> void:
	app._navigate("Formation")
	await settle()
	app.management_ui.immersive_academy.tab = 3
	app._render()

func importer(fichier: String) -> void:
	await Flow.command_wait(app, self, discret, "import", {"text": FileAccess.get_file_as_string(textes.path_join(fichier))})
	await attendre()
	await Flow.settle_club_meetings(app, self, discret)
	gabi()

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
	await planche("medical-juillet", medical, "MedicalGroupe")
	await planche("encadrement-avant", encadrement, "AcademyStaffPane")
	await appuyer("academy_activate_action")
	dire(app.model.clubLife.academyPathways.active, "parcours activés depuis l’Encadrement")
	await planche("encadrement-apres", encadrement, "AcademyStaffPane")
	await appuyer("AcademyProtege0")
	dire(app.route == "Centre", "un jeune mène au Centre")
	await encadrement()
	await settle()
	await appuyer("AcademyManageCentre")
	dire(app.route == "Centre", "Gérer le centre")
	# Deux mentors posés dans la lecture seulement : l'affichage des paires.
	var jeunes: Array = app.model.clubLife.academyPathways.players
	for i in 2: jeunes[i].mentor = app.model.squad[i + 3].id
	await planche("encadrement-mentors", encadrement, "AcademyStaffPane")
	await importer("sain.txt")
	await planche("medical-sain", medical, "MedicalVide")
	await importer("blesses.txt")
	await planche("medical-blesses", medical, "MedicalInfirmerie")
	await medical()
	await settle()
	await appuyer("MedicalProtocol_*_prudent")
	dire(app.model.clubLife.clubSupport.medical.players.any(func(p: Dictionary): return p.protocol == "prudent"), "suivi choisi d’un clic")
	await Flow.settle_club_meetings(app, self, discret)
	# Ouverture depuis la semaine, puis retour.
	app.management_ui["immersive08_support_tab"] = 0
	app._navigate("Travail du club")
	await settle()
	dire(noeud("MedicalGroupe") == null, "page dessinée à l’ouverture seulement")
	await appuyer("SemaineCellule")
	dire(noeud("MedicalGroupe") != null, "ouverte depuis la semaine")
	await appuyer("SupportRetourMedical")
	dire(noeud("SemaineGestes") != null, "retour à la semaine")
	# Infirmerie pleine, commotions et antécédents, suivi fermé : posés dans la lecture seulement.
	var m: Dictionary = app.model.clubLife.clubSupport.medical
	var gens: Array = app.model.squad
	m.available = false
	m.commotions = [{"id": gens[7].id, "date": "2026-09-05", "retour": "2026-09-17", "jours": 12, "joursRestants": 9, "critere": 2, "motif": "évaluation HIA non concluante pendant le match", "exception": "possible", "antecedent": false, "commotions": 1},
		{"id": gens[9].id, "date": "2026-09-05", "retour": "2026-09-17", "jours": 12, "joursRestants": 1, "critere": 1, "motif": "signes évidents de commotion, sortie définitive", "exception": "non", "antecedent": true, "commotions": 2}]
	m.antecedents = [{"id": gens[7].id, "commotions": 1, "derniere": "2026-09-05", "enCours": true}, {"id": gens[9].id, "commotions": 2, "derniere": "2026-09-05", "enCours": true}]
	for i in [14, 15, 16]: m.players.append({"id": gens[i].id, "injury": i - 12, "condition": 61.0, "fatigue": 48.0, "protocol": "standard", "stage": "blesse", "chosen": false})
	await planche("medical-plein", medical, "MedicalInfirmerie")
	await medical()
	await settle()
	await appuyer("MedicalCharges")
	dire(app.route == "Préparation", "Régler les charges")
	print("MEDENC : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
