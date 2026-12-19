extends SceneTree
## Courrier « Il y a un an » : Godot réel + worker réel, partie préparée par tests/godot-souvenir-an.cjs. La Réception montre le
## courrier ; le bouton ouvre Club › Histoire (plus large victoire) ou la fiche du joueur (essai d'un jeune), sans phrase d'aide.
## À 1280×720 et 1920×1080. CD_SOUVENIR_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Mail = preload("res://ui/club_mail.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_SOUVENIR_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func ouvrir_courrier(id: String) -> void:
	app._reset_reception(id)
	app._navigate("Réception")
	await settle(20)

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var courriers: Array = Mail.mails(app.model).filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "souvenir")
	check(courriers.size() == 2, "Deux courriers « Il y a un an » reçus")
	if courriers.size() != 2: finish(); return
	var fiche: Dictionary = courriers.filter(func(m: Dictionary) -> bool: return str(m.ecran) == "parcours")[0] if courriers.any(func(m: Dictionary) -> bool: return str(m.ecran) == "parcours") else {}
	var histoire: Dictionary = courriers.filter(func(m: Dictionary) -> bool: return str(m.ecran) == "histoire")[0] if courriers.any(func(m: Dictionary) -> bool: return str(m.ecran) == "histoire") else {}
	check(not fiche.is_empty() and not histoire.is_empty(), "Un lien vers la fiche, un lien vers l'Histoire")
	if fiche.is_empty() or histoire.is_empty(): finish(); return
	check(str(histoire.corps).contains("45-7") and not str(histoire.corps).contains("{"), "Texte de la victoire : score réel")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		# Plus large victoire : le bouton mène à Club › Histoire.
		await ouvrir_courrier(str(histoire.id))
		check(found("InboxSouvenir") != null, cle + " : carte-photo « Il y a un an » affichée")
		var bouton := found("InboxClubMailOpen") as Button
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, cle + " : bouton du courrier de victoire")
		if bouton == null: continue
		check(bouton.text.contains("Histoire"), cle + " : « Ouvrir · Histoire du club » (%s)" % bouton.text)
		check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(bouton.get_global_rect()), cle + " : bouton dans la fenêtre")
		await capture("souvenir-victoire-" + cle)
		bouton.pressed.emit()
		await settle(30)
		check(app.route == "Club" and found("ClubHistoryVisual") != null, cle + " : le bouton ouvre Club › Histoire")
		await capture("souvenir-histoire-" + cle)
		# Essai d'un jeune du club : le bouton mène à sa fiche.
		await ouvrir_courrier(str(fiche.id))
		var lien := found("InboxClubMailOpen") as Button
		check(lien != null and lien.text.contains("Parcours"), cle + " : « Ouvrir · Parcours du joueur »")
		await capture("souvenir-joueur-" + cle)
	check(Mail.prepare(app, "histoire", "", false) == "Club", "Ouverture directe : route Club")
	finish()

func finish() -> void:
	print("SOUVENIR AN : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
