extends SceneTree
## Retraite d'un joueur marquant : parcours complet au clic et au clavier, coupure, réouverture, « Ses chiffres », animations réduites ;
## aucun texte coupé ni hors de la fenêtre à quatre tailles, pour cinq histoires. Scènes : CD_HOMMAGE_SCENES.
const Flow = preload("helpers/contextual_flow.gd")
const Hommage = preload("res://ui/immersive08/hommage_retraite.gd")
const Haie = preload("res://ui/immersive08/hommage_haie.gd")
const Adieux = preload("res://ui/immersive08/histoire_adieux.gd")
const Mail = preload("res://ui/club_mail.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var images := OS.get_environment("CD_HOMMAGE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 4) -> void:
	for i in n: await process_frame
func scene() -> Control: return app.get_node_or_null("ClubFarewellStage") as Control
func trouver(id: String) -> Control: return scene().find_child(id, true, false) as Control if scene() != null else null
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(4)
func touche(code: Key) -> void:
	for bas: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code; e.physical_keycode = code; e.pressed = bas
		root.push_input(e)
	await settle(2)
func clic(p: Vector2) -> void:
	for bas: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = bas
		root.push_input(e)
	await settle(2)
func attendre(condition: Callable, secondes: float) -> bool:
	var fin := Time.get_ticks_msec() + int(secondes * 1000)
	while Time.get_ticks_msec() < fin:
		if condition.call(): return true
		await process_frame
	return condition.call()

func run() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre(func(): return not app.waiting and not app.model.is_empty(), 60)
	app.timer.stop()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var cas: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_HOMMAGE_SCENES")))
	check(cas.size() == 5, "cinq histoires")
	if images.is_empty(): await controler(cas)
	else: await filmer(cas)
	finish()

func donner(c: Dictionary) -> Dictionary:
	app.model.legendesClub = c.legendes
	return c.legendes.scenes[0]

func _mains(rig: Skeleton3D) -> float:
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone("Palm.L")).origin).distance_to(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Palm.R")).origin))

func lisible(cle: String) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	for n: Node in scene().find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or scene()._atelier.is_ancestor_of(l): continue
		var police := l.get_theme_font("font")
		var corps := l.get_theme_font_size("font_size")
		check(corps >= 12, "%s : « %s » sous 12 px (%d)" % [cle, l.text, corps])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= l.size.x + 2.0, "%s : « %s » coupé" % [cle, l.text])
		check(fenetre.encloses(l.get_global_rect()), "%s : « %s » hors fenêtre" % [cle, l.text])
	# Le mot ne descend pas sur les boutons, et aucune phrase n'en recouvre une autre.
	var bas := 0.0
	for i in 2:
		var g := trouver("HommageMot_%d" % i)
		if g == null: continue
		var l := g.get_node("HommagePhrase") as Label
		check(l.get_global_rect().position.y >= bas - 1, cle + " : phrases séparées")
		bas = l.get_global_rect().end.y
	check(bas < trouver("ClubFarewellSalute").get_global_rect().position.y, cle + " : mot au-dessus des boutons")

func controler(cas: Array) -> void:
	# Lancé par une suite, tout est posé d'emblée.
	for t: Vector2i in TAILLES:
		await taille(t)
		for c: Dictionary in cas:
			var donnees := donner(c)
			var cle := "%s %d" % [c.nom, t.x]
			Adieux.ouvrir(app, donnees)
			await settle(3)
			check(scene() != null and scene().etat == Hommage.POSE, cle + " : scène posée")
			if scene() == null: continue
			check(scene().find_children("HommageSouvenir_*", "", true, false).size() == donnees.hommage.souvenirs.size(), cle + " : un cadre par souvenir")
			lisible(cle)
			await touche(KEY_ESCAPE)
			check(scene() == null, cle + " : Échap referme")
	await taille(Vector2i(1280, 720))
	# Ouverture depuis le courrier d'adieux, puis le parcours animé, au clic.
	var premier := donner(cas[0])
	Hommage.forcer = true
	Hommage._vus.clear()
	var depart := Time.get_ticks_msec()
	check(Mail.prepare(app, "adieux", str(premier.joueur.id), false) == "" and scene() != null, "le courrier d'adieux ouvre la scène")
	check(Haie.possible(), "corps 3D du match présents")
	check(scene().etat == Hommage.HAIE, "d'abord la haie d'honneur")
	check(await attendre(func(): return scene()._haie.pret() and scene().temps > .2, 40), "la haie s'anime")
	print("haie prête en %d ms" % (Time.get_ticks_msec() - depart))
	check(scene()._haie._haie.size() == Haie.PAIRES * 2, "seize coéquipiers : %d" % scene()._haie._haie.size())
	check(scene()._haie._monde.find_child("Dos", true, false).get_child_count() == 2, "nom et numéro au dos")
	check(scene()._haie._haie.all(func(e: Dictionary) -> bool: return e.lecteur != null and str(e.lecteur.current_animation).ends_with("Man_Idle") and _mains(e.rig) < .5), "ils applaudissent, mains devant la poitrine")
	await clic(Vector2(500, 300))
	check(scene().etat == Hommage.ATTENTE, "un clic passe au vestiaire")
	check(scene()._haie == null, "la haie est rendue à la mémoire")
	var avant: Vector2 = scene()._maillot.position
	check(trouver("HommageHang").is_visible_in_tree() and not trouver("HommageSouvenir_0").visible, "maillot plié, souvenirs dans l'ombre")
	await clic(trouver("HommageMaillotZone").get_global_rect().get_center())
	check(scene().etat == Hommage.ACCROCHE, "le maillot répond au clic")
	check(await attendre(func(): return scene().etat == Hommage.ACCROCHE and scene().temps > .3, 10), "il monte")
	check(scene()._maillot.position.y < avant.y - 20, "le maillot a quitté le banc")
	await clic(Vector2(1000, 200))
	check(scene().etat == Hommage.POSE and trouver("HommageMot_1").visible and trouver("HommageActions").visible, "un second clic pose tout")
	lisible("après coupure")
	# « Ses chiffres » : la scène d'adieux habituelle, puis retour.
	(trouver("HommageFigures") as Button).pressed.emit()
	await settle(4)
	check(trouver("ClubFarewellStats") != null, "« Ses chiffres » : la scène d'adieux")
	(trouver("ClubFarewellSalute") as Button).pressed.emit()
	await settle(3)
	check(scene() == null, "« Saluer » referme")
	# Rouverte : directement le mur ; « Revoir » rejoue.
	Adieux.ouvrir(app, premier)
	await settle(3)
	check(scene().etat == Hommage.POSE, "déjà vue : pas d'animation imposée")
	(trouver("HommageReplay") as Button).pressed.emit()
	check(scene().etat == Hommage.HAIE, "« Revoir » reprend à la haie")
	# Au clavier : Entrée passe, Entrée accroche, Espace coupe, Entrée salue.
	await settle(3)
	await touche(KEY_ENTER)
	check(scene().etat == Hommage.ATTENTE, "Entrée passe la haie")
	await touche(KEY_ENTER)
	check(scene().etat == Hommage.ACCROCHE, "Entrée accroche le maillot")
	await attendre(func(): return scene().temps > .2, 5)
	await touche(KEY_SPACE)
	check(scene().etat == Hommage.POSE, "Espace coupe")
	await settle(3)
	await touche(KEY_ENTER)
	check(scene() == null, "Entrée salue")
	# Sans toucher à rien après le clic, la scène va seule à son terme.
	Hommage._vus.clear()
	Adieux.ouvrir(app, donner(cas[4]))
	scene().geste(); scene().geste()
	check(await attendre(func(): return scene().etat == Hommage.POSE, 40), "la scène finit seule")
	await touche(KEY_ESCAPE)
	# Animations réduites : image fixe de la haie, puis tout de suite le mur.
	Hommage._vus.clear()
	app.user_preferences.data.reduced_motion = true
	Adieux.ouvrir(app, donner(cas[1]))
	check(await attendre(func(): return scene()._haie.pret() and scene().temps > .6, 40), "réduites : haie fixe")
	await settle(20)
	check(scene().etat == Hommage.HAIE, "réduites : elle attend un geste")
	await touche(KEY_ENTER); await touche(KEY_ENTER)
	check(scene().etat == Hommage.POSE, "réduites : le maillot est accroché sans mouvement")
	await touche(KEY_ESCAPE)
	app.user_preferences.data.reduced_motion = false
	# Partant sans hommage : rien ne change.
	var simple := premier.duplicate(); simple.erase("hommage")
	Adieux.ouvrir(app, simple)
	await settle(3)
	check(scene() != null and trouver("ClubFarewellStats") != null and trouver("HommageMur") == null, "sans hommage : scène d'adieux d'avant")
	await touche(KEY_ESCAPE)
	check(Hommage.nom_de_famille("Jean DE LA TOUR") == "DE LA TOUR" and Hommage.nom_de_famille("Semi Radradra") == "RADRADRA", "nom au dos")

func photographier(nom: String, large := 0) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var i := root.get_texture().get_image()
	if large > 0: i.resize(large, large * 9 / 16, Image.INTERPOLATE_LANCZOS)
	i.save_jpg(images.path_join(nom + ".jpg"), .9)

func aller(etat: int, t: float) -> void:
	scene().etat = etat
	scene().temps = t
	scene().poser()
	await settle(2)

func filmer(cas: Array) -> void:
	DirAccess.make_dir_recursive_absolute(images)
	Hommage.forcer = true
	var gabi: Node = app.get_node_or_null("GabiGuidage")
	if gabi != null: gabi.free()
	var quoi := OS.get_environment("CD_HOMMAGE_QUOI")
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(t)
		for k in cas.size():
			if t.x == 1280 and k > 1: continue
			Hommage._vus.clear()
			Adieux.ouvrir(app, donner(cas[k]))
			scene().manuel = true
			while not scene()._haie.avancer(): await process_frame
			var cle := "%d-%s-%d" % [k, cas[k].nom, t.y]
			for s: float in ([1.0, 3.2, 5.2] if t.x == 1920 and k < 3 else [3.2]):
				await aller(Hommage.HAIE, s)
				await photographier("%s-haie-%.1f" % [cle, s])
			await aller(Hommage.ATTENTE, 2.0)
			await photographier(cle + "-plie")
			if k == 0 and t.x == 1920:
				for s: float in [.3, .6, .85, 1.0, 1.2, 1.5, 2.3, 3.2]:
					await aller(Hommage.ACCROCHE, s)
					await photographier("%s-geste-%.2f" % [cle, s])
			await aller(Hommage.POSE, 0)
			await photographier(cle + "-pose")
			scene().fermer()
			await settle(2)
	if quoi.contains("film"):
		await taille(Vector2i(1280, 720))
		Hommage._vus.clear()
		Adieux.ouvrir(app, donner(cas[int(OS.get_environment("CD_HOMMAGE_CAS"))]))
		scene().manuel = true
		while not scene()._haie.avancer(): await process_frame
		var n := 0
		var ips := 16.0
		for partie: Array in [[Hommage.HAIE, Haie.DUREE], [Hommage.ATTENTE, 2.2], [Hommage.ACCROCHE, scene().fin_accroche()], [Hommage.POSE, 2.4]]:
			var pas: float = (Hommage.RYTHME if partie[0] == Hommage.ACCROCHE else 1.0) / ips
			for i in int(float(partie[1]) / pas):
				await aller(partie[0], i * pas)
				await photographier("film-%04d" % n, 1280)
				n += 1
	check(true, "images")

func finish() -> void:
	print("HOMMAGE RETRAITE : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
