extends SceneTree
## Parcours de captures des écrans peu revus (scripts/captures-ecrans-oublies.cjs) : Accueil, Paramètres, création « Sélection
## seule », Réglages, Sélections, calendrier et fenêtre d'un match, compte rendu de presse. Imprime aussi, par vue, les textes
## sous 12 px réels et l'historique Précédent / Suivant de Sélections. Outil à la demande, pas une suite.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_BE_OUTPUT")
var parties := OS.get_environment("CD_BE_X").split(",", false)
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("BE-ALERTE : ", message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(nom: String) -> bool:
	var b := noeud(nom) as BaseButton
	if b == null or b.disabled:
		print("BE-ALERTE : bouton absent ou fermé ", nom)
		return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func echap() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e, true)
	await settle()

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	# Premiers pas masqués : le spot de Gabi assombrit l'écran photographié.
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func tailler(t: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	root.size = t
	await settle(12)

func petits(nom: String, racine: Node) -> void:
	var vus := {}
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit): continue
		var texte := str(c.get("text")).strip_edges()
		if texte.is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.95: vus["%s « %s » %.1f" % [c.name, texte.left(30), reel]] = true
	if not vus.is_empty(): print("BE-PETIT [", nom, " ", root.size, "] ", vus.keys().slice(0, 6))

func prendre(nom: String) -> void:
	gabi()
	await settle(14)
	petits(nom, root)
	if DisplayServer.get_name() == "headless": return
	# Rendu logiciel : seules les images enregistrées sont dessinées (deux fois : textes et polices de la page neuve).
	for passe in 2: RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .92) == OK: prises += 1

## `ouvrir` rejoué à chaque taille : aucune page gardée d'une taille à l'autre.
func planche(nom: String, ouvrir: Callable) -> void:
	for t: Vector2i in TAILLES:
		await tailler(t)
		await ouvrir.call()
		await attendre()
		await prendre(nom)

const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
const Roles = preload("res://ui/immersive08/tactics_roles.gd")
const Sous = preload("res://ui/immersive08/tactics_sous_pages.gd")

func commande(nom: String, charge: Dictionary) -> void:
	if not app._command(nom, charge): print("BE-ALERTE : refus ", nom, " ", charge)
	await attendre()
	if not str(app.last_error).is_empty(): print("BE-ALERTE : ", nom, " ", app.last_error)

## Textes coupés : plus larges que leur cadre.
func coupes(nom: String) -> void:
	for l: Label in app.root_content.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.size.x <= 0: continue
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if w > l.size.x + 2: print("BE-COUPE [", nom, " ", root.size, "] ", l.name, " « ", l.text, " » ", w, " > ", l.size.x)

func vue(nom: String, ouvrir: Callable) -> void:
	await planche(nom, func():
		await ouvrir.call()
		await settle(6)
		coupes(nom))

func suivi(cat: String) -> void:
	if app.management_ui.get("suivi") is Dictionary: app.management_ui.suivi.cat = cat
	app._navigate("Suivi", false)

func sous(page: String) -> void:
	Sous.ouvrir(app, page)

func vestiaire(onglet: String) -> void:
	app.management_ui["immersive08_locker_tab"] = onglet
	app._navigate("Vestiaire", false)

func court(v: Variant) -> String: return JSON.stringify(v).left(900)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 29})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	await attendre()
	var rel: Dictionary = app.model.clubLife.relationships
	print("BE rel joueurs ", court(rel.players.slice(0, 2)))
	print("BE rel event ", court(rel.get("event")), " tensions ", court(rel.get("tensions")), " options ", court(rel.get("promiseOptions")), " limite ", rel.get("promiseLastJourney"))
	print("BE candidat ", court(app.model.clubLife.interclubMarket.candidates.slice(0, 1)))
	print("BE rotation ", court(app.model.selection.frontRowRotation))
	await vue("suivi-vide", func(): suivi(""))
	await vue("suivi-vide-jeunes", func(): suivi("jeunes"))
	await vue("tireurs-staff", func(): sous("roles"))
	await vue("rotation-debut", func(): sous("rotation"))
	app.management_ui.erase("composition_page")
	await vue("vestiaire-vide", func(): vestiaire("history"))
	await vue("vestiaire-entretiens", func(): vestiaire("people"))
	app._navigate("Suivi", false)
	await settle()
	var bouton: Node = null
	for b: Node in app.root_content.find_children("SuiviSuivre_*", "Button", true, false):
		if bouton == null: bouton = b
	if bouton != null:
		(bouton as Button).pressed.emit()
		await attendre()
		print("BE suivis ", Etoile.ids(app).size(), " focus ", root.gui_get_focus_owner())
	await vue("suivi-un", func(): suivi(""))
	var ids: Array = app.model.squad.slice(0, 5).map(func(p): return str(p.id)) + app.model.clubLife.interclubMarket.candidates.slice(0, 9).map(func(p): return str(p.id))
	for i in ids.size():
		await commande("suivi_epingler", {"playerId": ids[i], "categorie": Etoile.CATEGORIES[i % 4]})
		if i == 2: await vue("suivi-quatre", func(): suivi(""))
	await vue("suivi-plein", func(): suivi(""))
	# Tireurs désignés : un clic sur un concurrent, puis un mauvais buteur (mise en garde).
	sous("roles")
	await settle()
	await appuyer("TacticsRoleRival_lanceur_0")
	var role: Dictionary = Roles.view(app.model).roles[0]
	await commande("set_tactics", Roles.payload(app.model, "buteur", str(role.candidates[-1].id)))
	await vue("tireurs-choisis", func(): sous("roles"))
	app.management_ui.erase("composition_page")
	# Vestiaire : une promesse faite depuis la carte, puis la décision de la semaine s'il y en a une.
	vestiaire("history")
	await settle()
	await appuyer("LockerDebutPromettre_0")
	print("BE onglet ", app.management_ui.get("immersive08_locker_tab"), " joueur ", app.management_ui.relationships.get("playerId"), " focus ", root.gui_get_focus_owner())
	for o: Dictionary in rel.promiseOptions:
		if noeud("Promise_" + str(o.id)) != null:
			await commande("relationship_promise", {"context": app.model.clubLife.relationships.context, "playerId": app.management_ui.relationships.playerId, "target": o.id})
			break
	await vue("vestiaire-promesse", func(): vestiaire("history"))
	# En saison, avec blessés et fatigués en première ligne.
	var fichier := OS.get_environment("CD_BE_TEXTES").path_join("saison.txt")
	if FileAccess.file_exists(fichier):
		await commande("import", {"text": FileAccess.get_file_as_string(fichier)})
		await Flow.settle_club_meetings(app, self, dire)
		await attendre()
		print("BE rotation saison ", court(app.model.selection.frontRowRotation))
		await vue("rotation-saison", func(): sous("rotation"))
		# Dessin seul : une sélection et une place non couverte posées dans le modèle affiché.
		var rot: Dictionary = app.model.selection.frontRowRotation
		for k in [1, 2]:
			var l: Dictionary = rot.games[k].positions[1]
			rot.releases = [{"id": l.starter, "returnDate": "2026-09-15", "dates": ["2026-09-04", "2026-09-11"]}]
			l.starter = l.reserve
			l.reserve = null
		rot.advice = {"position": 2, "kind": "depth"}
		await vue("rotation-change", func(): sous("rotation"))
		await vue("tireurs-saison", func(): sous("roles"))
		app.management_ui.erase("composition_page")
		await vue("suivi-saison", func(): suivi(""))
		await vue("vestiaire-saison", func(): vestiaire("history"))
	await vue("carriere-plan", func():
		app._navigate("Carrière", false)
		await settle()
		await appuyer("CareerTab_plan"))
	print("BE : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
