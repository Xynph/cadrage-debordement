extends SceneTree
## Fenêtre de dilemme (ui/dilemme_fenetre.gd, trois variantes A/B/C) dans le vrai jeu, worker réel, carrière reprise avec un
## dilemme ouvert (tests/helpers/dilemme-en-attente.cjs). États : normal (dilemme ouvert), plein (marge de revirement et
## cinq décisions de la saison), vide (aucun). Tailles 1280×720, 1920×1080, 2560×1440 : tout tient, rien de coupé, aucun défilement.
## CD_DILEMME_CAPTURES=<dossier> : captures <variante>-<état>-<largeur>.png (rendu fenêtré requis).
const Fenetre = preload("res://ui/dilemme_fenetre.gd")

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

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_DILEMME_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png("%s/%s.png" % [dossier, nom]) == OK, "Capture " + nom)

func n(nom: String) -> Control:
	var f := Fenetre.ouvert(app)
	return f.find_child(nom, true, false) as Control if f != null else null

func etat_modele(nom: String, reel: Dictionary) -> void:
	var d: Dictionary = reel.duplicate(true)
	var suivi := [
		{"id": "a", "titre": "Alerte médicale", "etat": "clos", "choisi": "Le ménager", "parDefaut": false, "date": "2026-09-14"},
		{"id": "b", "titre": "Offre de maillot", "etat": "clos", "choisi": "Garder le maillot", "parDefaut": false, "date": "2026-10-09"},
		{"id": "c", "titre": "Un jeune réclame sa place", "etat": "engage", "choisi": "Lui demander d’attendre", "parDefaut": true, "date": "2026-11-02"},
		{"id": "e", "titre": "Tribunes vides", "etat": "clos", "choisi": "Offre familles et jeunes", "parDefaut": false, "date": "2026-11-30"},
		{"id": "f", "titre": "Prime de série", "etat": "engage", "choisi": "Primes aux joueurs", "parDefaut": false, "date": "2026-12-12"},
	]
	var visages := [3, 11]
	for i in range(d.ouvert.acteurs.size() if d.ouvert != null else 0):
		d.ouvert.acteurs[i].id = "visage-test-%d" % i
		d.ouvert.acteurs[i].portraitIndex = visages[i % 2]
	if nom == "plein":
		var o: Dictionary = d.ouvert
		o.etat = "grace"
		o.finGrace = o.echeance
		o.revirement = true
		o.revirementCout = [{"axe": "vestiaire", "axeLibelle": "Vestiaire"}, {"axe": "presse", "axeLibelle": "Presse"}]
		o.options[0].choisi = true
		d.suivi = suivi
	elif nom == "vide":
		d.ouvert = null
		d.suivi = []
	else:
		d.suivi = suivi.slice(0, 2)
	app.model.clubLife.dilemmes = d

func mesurer(taille: Vector2i, quand: String) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await create_timer(0.6).timeout
	await settle(6)
	var f := Fenetre.ouvert(app)
	check(f != null, quand + " : fenêtre présente")
	if f == null: return
	var carte := n("DilemmeFenetreCarte")
	var vue := f.get_viewport_rect().grow(1.0)
	check(carte != null and vue.encloses(carte.get_global_rect()), "%s : carte entière à l'écran (%s dans %s)" % [quand, carte.get_global_rect() if carte != null else Rect2(), vue])
	check(f.find_children("*", "ScrollContainer", true, false).is_empty(), quand + " : aucun défilement")
	for b: Button in f.find_children("DilemmeFenetreChoix_*", "Button", true, false):
		check(vue.encloses(b.get_global_rect()), "%s : %s visible" % [quand, b.name])
	for l: Label in f.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		check(vue.encloses(l.get_global_rect()), "%s : texte hors écran « %s »" % [quand, l.text])
		check(l.get_minimum_size().x <= l.size.x + 2.0 or l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.clip_text, "%s : texte coupé « %s » (%s pour %s)" % [quand, l.text, l.get_minimum_size().x, l.size.x])

func run() -> void:
	create_timer(420.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 420 s")
		finish())
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while Fenetre.attente(app.model).is_empty() and Time.get_ticks_msec() < until: await process_frame
	var reel: Dictionary = Fenetre.bloc(app.model)
	check(not Fenetre.attente(app.model).is_empty(), "Carrière reprise avec un dilemme ouvert")
	if Fenetre.attente(app.model).is_empty():
		finish()
		return
	app.timer.stop()
	app._navigate("Bureau")
	await settle(8)
	if is_instance_valid(app.coach):
		app.coach.disable()
		app.coach.visible = false
		await settle(4)
	var variantes: Array = Array(OS.get_environment("CD_DILEMME_VARIANTES").split(",")) if not OS.get_environment("CD_DILEMME_VARIANTES").is_empty() else ["A", "B", "C"]
	for v: String in variantes:
		for etat: String in ["normal", "plein"]:
			etat_modele(etat, reel)
			var f := Fenetre.ouvert(app)
			if f != null:
				app.remove_child(f)
				f.queue_free()
				await settle(2)
			Fenetre.ouvrir(app, v, true)
			await settle(4)
			for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
				await mesurer(taille, "%s %s %d" % [v, etat, taille.x])
				await capture("%s-%s-%d" % [v, etat, taille.x])
	# Un clic décide : option sans marge du dilemme réel.
	app.model.clubLife.dilemmes = reel
	var f2 := Fenetre.ouvert(app)
	if f2 != null:
		app.remove_child(f2)
		f2.queue_free()
		await settle(2)
	Fenetre.ouvrir(app, "A")
	await settle(4)
	var choix: Array = Fenetre.attente(app.model).options
	var cible: Dictionary = choix[choix.size() - 1]
	var bouton := n("DilemmeFenetreChoix_" + str(cible.id)) as Button
	check(bouton != null and not bouton.disabled, "Choix cliquable")
	if bouton != null: bouton.pressed.emit()
	await settle(2)
	var fin := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < fin: await process_frame
	await settle(8)
	check(app.bridge.last_response_ok, "Décision acceptée par le moteur · " + app.last_error)
	check(Fenetre.attente(app.model).is_empty() or str(Fenetre.attente(app.model).get("etat", "")) == "grace", "Le dilemme n'attend plus de choix")
	finish()

var fini := false
func finish() -> void:
	if fini: return
	fini = true
	if failures.is_empty(): print("Fenêtre de dilemme Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre de dilemme Godot · %d échec(s) sur %d" % [failures.size(), checks])
	if is_instance_valid(app): app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
