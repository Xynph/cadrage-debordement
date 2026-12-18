extends SceneTree

# Recherche ciblée : la lettre POT n'est jamais sous la lettre de la note au poste (accord du directeur, 04/12/2026).
const Recherche = preload("res://ui/immersive08/recherche_ciblee.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")

var app: Control
var controles := 0
var echecs := 0
var captures := OS.get_environment("CD_PLANCHER_POT_CAPTURES")
var resolution := Vector2i(1920, 1080)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func presser(id: String) -> void:
	var b := found(id) as Button
	check(b != null and not b.disabled, "Bouton utilisable · " + id)
	if b != null: b.pressed.emit()
	await settle()

func piste(id: String, e: Dictionary) -> Dictionary:
	for t: Dictionary in Recherche.pistes(app, e):
		if str(t.x.get("id", "")) == id: return t
	return {}

func run() -> void:
	root.size = resolution
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	check(app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_PLANCHER_POT_EXPORT"))}), "Carrière Monde importée")
	limite = Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	check(not app.waiting and not app.model.get("squad", []).is_empty(), "Effectif chargé")
	app.coach.close()
	# Le Recrutement s'ouvre sur la Base des joueurs : le tableau (et son entrée « Recherche ciblée ») est un cran plus loin.
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle()
	await presser("RechercheCibleeOuvrir")
	await presser("RecherchePosteChoisir_8")
	var e := Recherche._etat(app)
	var numero := Recherche._numero(e)
	# Joueur observé construit pour le cas : très bon au poste, potentiel estimé bien plus bas que sa note au poste.
	var fam: Array = []
	for i in 15: fam.append(Familiarite.NATUREL)
	var cas := {"id": "plancher-pot", "nom": "Test Plancher", "age": 24, "indemnite": 0, "salaire": 90000, "club": {"nom": "Club d'essai"},
		"familiarite": fam, "estime": {"postes": {str(numero): 95.0}, "potentiel": 62.0, "roles": {}}}
	var d: Dictionary = app.model.clubLife.rechercheCiblee
	var connus: Array = d.get("connus", [])
	connus.append(cas)
	d["connus"] = connus
	e.note_l = -1
	e.pot_l = -1
	e.age = 0
	e.indemnite = 4
	var t := piste("plancher-pot", e)
	check(not t.is_empty(), "Joueur du cas dans les pistes")
	if not t.is_empty():
		var lettre := Notation.rang_lettre(t.lettre)
		var pot := Notation.rang_lettre(t.lettre_pot)
		check(lettre >= 0.0 and pot >= lettre, "Lettre POT (%s) au moins égale à la note au poste (%s)" % [Notation.texte_note(t.lettre_pot), Notation.texte_note(t.lettre)])
		# Filtre POT = la lettre de la note au poste : le joueur reste proposé.
		e.pot_l = int(lettre)
		check(not piste("plancher-pot", e).is_empty(), "Filtre POT à la lettre de la note au poste : joueur conservé")
		e.pot_l = -1
	Recherche._rendre(app, app.root_content)
	await settle()
	var lignes := app.find_children("RecherchePiste_*", "Control", true, false)
	check(not lignes.is_empty() and found("RecherchePistePot_0") != null, "Pastille POT affichée sur la première ligne")
	if not captures.is_empty():
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img != null and Vector2i(img.get_size()) == resolution, "Capture 1920x1080")
		if img != null: check(img.save_png(captures.path_join("recherche-ciblee-plancher-pot-1920.png")) == OK, "Image enregistrée")
	print("PLANCHER_POT %d contrôles, %d échec" % [controles, echecs])
	quit(1 if echecs > 0 else 0)
