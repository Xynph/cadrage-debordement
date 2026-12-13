extends SceneTree
## Fenêtre d'imprévu (ui/imprevu_fenetre.gd, maquette B) dans le vrai jeu, worker réel, carrière reprise avec un imprévu
## en attente (CD_IMPREVU_TYPE = car | gel | polemique) : ouverte d'elle-même, tient dans 1280×720, 1920×1080 et
## 2560×1440 sans défilement, scène obligatoire (Échap), bouton « ACTION À FAIRE », un clic décide et la ferme.
const Fenetre = preload("res://ui/imprevu_fenetre.gd")
const Obligatoire = preload("res://ui/action_obligatoire.gd")

var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting, "Réponse du moteur reçue")
	app.timer.stop()
	await settle()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_IMPREVU_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png("%s/%s.png" % [dossier, nom]) == OK, "Capture " + nom)

func n(nom: String) -> Control:
	var f := Fenetre.ouvert(app)
	return f.find_child(nom, true, false) as Control if f != null else null

func mesurer(taille: Vector2i, type: String) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await create_timer(0.8).timeout
	await settle(6)
	var quand := "%s %d" % [type, taille.x]
	var f := Fenetre.ouvert(app)
	check(f != null, quand + " : fenêtre présente")
	if f == null: return
	var carte := n("ImprevuFenetreCarte")
	var vue := f.get_viewport_rect().grow(1.0)
	check(carte != null and vue.encloses(carte.get_global_rect()), "%s : carte entière à l'écran (%s dans %s)" % [quand, carte.get_global_rect() if carte != null else Rect2(), vue])
	check(f.find_children("*", "ScrollContainer", true, false).is_empty(), quand + " : aucun défilement")
	var choix := f.find_children("ImprevuFenetreChoix_*", "Button", true, false)
	check(choix.size() == (Fenetre.attente(app.model).choix as Array).size(), quand + " : une ligne par choix du moteur")
	for b: Button in choix:
		check(vue.encloses(b.get_global_rect()), "%s : %s visible" % [quand, b.name])
	for l: Label in f.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var cellule := l.get_parent()
		while cellule != null and cellule != f and not (cellule is Control and (cellule as Control).clip_contents): cellule = cellule.get_parent()
		if cellule != null and cellule != f:
			var bord := (cellule as Control).get_global_rect().grow(1.5)
			check(bord.encloses(l.get_global_rect()), "%s : texte coupé « %s » (%s dans %s)" % [quand, l.text, l.get_global_rect(), bord])
	await capture("imprevu-%s-%d" % [type, taille.x])

func run() -> void:
	var type := OS.get_environment("CD_IMPREVU_TYPE")
	create_timer(210.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 210 s")
		finish())
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while Fenetre.attente(app.model).is_empty() and Time.get_ticks_msec() < until: await process_frame
	var a := Fenetre.attente(app.model)
	check(str(a.get("type", "")) == type, "Carrière reprise avec l'imprévu « %s »" % type)
	if a.is_empty():
		finish()
		return
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle(8)
	check(Fenetre.ouvert(app) != null, "La fenêtre s'ouvre d'elle-même")
	var actions: Array = Obligatoire.en_attente(app.model)
	check(not actions.is_empty() and str(actions[0].get("type", "")) == "imprevu", "Action obligatoire « imprévu » (%s)" % str(actions))
	for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await mesurer(taille, type)
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.physical_keycode = KEY_ESCAPE
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle(6)
	check(Fenetre.ouvert(app) != null, "Échap ne ferme pas la fenêtre")
	var choix: Array = a.choix
	var pris: Dictionary = choix[choix.size() - 1]
	var bouton := n("ImprevuFenetreChoix_" + str(pris.id)) as Button
	check(bouton != null and not bouton.disabled, "Choix cliquable")
	if bouton != null: bouton.pressed.emit()
	await settle(2)
	await wait_idle()
	await settle(6)
	check(app.bridge.last_response_ok, "Décision acceptée par le moteur · " + app.last_error)
	check(Fenetre.attente(app.model).is_empty(), "Plus d'imprévu en attente")
	check(Fenetre.ouvert(app) == null, "La fenêtre se ferme")
	await capture("imprevu-%s-apres" % type)
	finish()

var fini := false
func finish() -> void:
	if fini: return
	fini = true
	if failures.is_empty(): print("Fenêtre d’imprévu Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre d’imprévu Godot · %d échec(s) sur %d" % [failures.size(), checks])
	if is_instance_valid(app): app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
