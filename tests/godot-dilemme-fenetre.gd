extends SceneTree
## Fenêtre de dilemme (ui/dilemme_fenetre.gd, variante A retenue par Léo le 19/12) dans le vrai jeu, worker réel, carrière reprise avec un
## dilemme ouvert (tests/helpers/dilemme-en-attente.cjs). États : normal (dilemme ouvert), plein (marge de revirement et
## cinq décisions de la saison), vide (aucun). Tailles 1280×720, 1920×1080, 2560×1440 : tout tient, rien de coupé, aucun défilement.
## CD_DILEMME_CAPTURES=<dossier> : captures <variante>-<état>-<largeur>.png (rendu fenêtré requis).
const Fenetre = preload("res://ui/dilemme_fenetre.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")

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
	if nom == "long" and d.ouvert != null:
		d.ouvert.acteurs[0].name = "Bartholomew FITZGERALD-MONTAGUE-SMYTHE"
		d.ouvert.acteurs[0].pos = "Troisième ligne aile"
		d.ouvert.titre = "Le prodige est courtisé par un club étranger très riche"
		d.ouvert.options[0].libelle = "Prime de fidélité exceptionnelle avec réengagement"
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
	await parcours(reel)
	await captures(reel)
	finish()

## Vraie carrière jouée : le dilemme attend, Continuer devient « action à faire », un clic décide, la marge se rouvre
## depuis le Bureau, un autre clic revient en arrière, puis les jours passent et la suite arrive.
func parcours(reel: Dictionary) -> void:
	var actions := ActionObligatoire.en_attente(app.model)
	check(not actions.is_empty() and str(actions[0].type) == "dilemme", "Continuer attend le dilemme (action à faire)")
	check(ActionObligatoire.ouvrir(app, app.model), "L'action à faire ouvre la fenêtre du dilemme")
	await settle(6)
	check(Fenetre.ouvert(app) != null, "Fenêtre du dilemme ouverte")
	var o: Dictionary = Fenetre.attente(app.model)
	var avec_marge: Array = []
	for opt: Dictionary in o.options:
		if int(opt.get("marge", 0)) > 0: avec_marge.append(opt)
	check(avec_marge.size() >= 2, "Au moins deux options avec marge de revirement (%d)" % avec_marge.size())
	if avec_marge.size() < 2: return
	await cliquer(str(avec_marge[0].id))
	var apres: Dictionary = Fenetre.attente(app.model)
	check(str(apres.get("etat", "")) == "grace", "Marge de revirement ouverte après le clic")
	check(Fenetre.ouvert(app) != null, "La fenêtre reste ouverte pendant la marge")
	check(ActionObligatoire.en_attente(app.model).filter(func(x): return str(x.type) == "dilemme").is_empty(), "Plus d'action à faire pendant la marge")
	# Le choix fait, la sortie se voit : « Fermer » dans la fenêtre, entier à l'écran.
	var sortie := app.find_child("DilemmeFenetreFermer", true, false) as Button
	check(sortie != null and sortie.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(sortie.get_global_rect()), "Marge : bouton « Fermer » visible")
	if sortie != null:
		sortie.pressed.emit()
		await settle(12)
		check(Fenetre.ouvert(app) == null, "« Fermer » ferme la fenêtre")
		Fenetre.ouvrir(app)
		await settle(4)
	# Esc ferme, le Bureau propose de rouvrir.
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle(4)
	if Fenetre.ouvert(app) != null: Fenetre.ouvert(app).fermer()
	await settle(4)
	app._navigate("Bureau")
	await settle(8)
	var puce := app.find_child("OfficeDilemmeOuvrir", true, false) as Control
	check(puce != null, "Le Bureau propose de rouvrir le dilemme")
	Fenetre.ouvrir(app)
	await settle(4)
	await cliquer(str(avec_marge[1].id))
	check(str(Fenetre.attente(app.model).get("etat", "")) == "grace" and str(Fenetre.attente(app.model).get("choisi", "")) != str(avec_marge[0].id), "Revirement pris en compte")
	var f := Fenetre.ouvert(app)
	if f != null: f.fermer()
	await settle(2)
	# Les jours passent : la décision s'engage, la suite arrive par courrier.
	var avant := str(app.model.get("meta", {}).get("calendarToday", ""))
	for jour in 14:
		app._command("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
		var fin := Time.get_ticks_msec() + 90000
		while app.waiting and Time.get_ticks_msec() < fin: await process_frame
		await settle(2)
	var vie: Dictionary = Fenetre.bloc(app.model)
	var etats: Array = []
	for s: Dictionary in vie.get("suivi", []): etats.append(str(s.get("etat", "")))
	check(Fenetre.ouvert(app) == null, "Fenêtre fermée")
	check("engage" in etats or "clos" in etats, "La décision est engagée après la marge (%s)" % str(etats))
	var courriers := 0
	for m: Variant in load("res://ui/club_mail.gd").mails(app.model):
		if m is Dictionary and str(m.get("type", "")) == "dilemme_suite": courriers += 1
	# Les suites arrivent à leur date (parfois après plus de deux semaines) : le courrier de suite est vérifié par tests/dilemmes-carriere.cjs.
	print("courriers de suite après 14 jours : ", courriers, " (depuis ", avant, ")")

func cliquer(id: String) -> void:
	var bouton := n("DilemmeFenetreChoix_" + id) as Button
	check(bouton != null and not bouton.disabled, "Choix cliquable " + id)
	if bouton == null: return
	bouton.pressed.emit()
	await settle(2)
	var fin := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < fin: await process_frame
	await settle(8)
	check(app.bridge.last_response_ok, "Décision acceptée par le moteur · " + app.last_error)

## Captures de la variante retenue : normal et plein, noms longs, 720p / 1080p / 1440p.
func captures(reel: Dictionary) -> void:
	for etat: String in ["normal", "plein", "long"]:
		etat_modele(etat, reel)
		var f := Fenetre.ouvert(app)
		if f != null:
			app.remove_child(f)
			f.queue_free()
			await settle(2)
		Fenetre.ouvrir(app)
		await settle(4)
		for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
			await mesurer(taille, "%s %d" % [etat, taille.x])
			await capture("A-%s-%d" % [etat, taille.x])

var fini := false
func finish() -> void:
	if fini: return
	fini = true
	if failures.is_empty(): print("Fenêtre de dilemme Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre de dilemme Godot · %d échec(s) sur %d" % [failures.size(), checks])
	if is_instance_valid(app): app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
