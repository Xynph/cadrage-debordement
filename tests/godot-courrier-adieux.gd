extends SceneTree
## Courrier « Les adieux de … » : Godot réel + worker réel, partie préparée par tests/godot-courrier-adieux.cjs.
## La Réception montre le courrier ; un clic ouvre la scène par-dessus ; « Saluer » y revient, « Au Panthéon » mène à
## Club › Histoire › Légendes. À 1280×720 et 1920×1080. CD_ADIEUX_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Mail = preload("res://ui/club_mail.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_ADIEUX_CAPTURES")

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
func scene() -> Control: return app.get_node_or_null("ClubFarewellStage") as Control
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
func presser(id: String, racine: Node) -> bool:
	var b: Button = racine.find_child(id, true, false) as Button if racine != null else null
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton " + id)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle(12)
	return true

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
	var courriers: Array = Mail.mails(app.model).filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "adieux")
	check(not courriers.is_empty(), "Courrier d'adieux reçu")
	if courriers.is_empty(): finish(); return
	var courrier: Dictionary = courriers[0]
	var joueur := str(courrier.joueur)
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		await ouvrir_courrier(str(courrier.id))
		var bouton := found("InboxClubMailOpen") as Button
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, cle + " : bouton du courrier")
		if bouton == null: continue
		check(bouton.text.contains("adieux"), cle + " : « Les adieux » (%s)" % bouton.text)
		check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(bouton.get_global_rect()), cle + " : bouton dans la fenêtre")
		await capture("adieux-courrier-" + cle)
		await presser("InboxClubMailOpen", app.root_content)
		check(scene() != null and app.route == "Réception", cle + " : un clic ouvre la scène")
		if scene() == null: continue
		var nom := scene().find_child("ClubFarewellName", true, false) as Label
		check(nom != null and str(courrier.sujet).to_upper().contains(nom.text), cle + " : le joueur du courrier")
		await capture("adieux-scene-" + cle)
		await presser("ClubFarewellSalute", scene())
		check(scene() == null and app.route == "Réception", cle + " : « Saluer » revient au courrier")
	# « Au Panthéon » depuis le courrier : Club › Histoire › Légendes.
	await ouvrir_courrier(str(courrier.id))
	await presser("InboxClubMailOpen", app.root_content)
	if scene() != null and scene().find_child("ClubFarewellHall", true, false) != null:
		await presser("ClubFarewellHall", scene())
		await settle(20)
		check(scene() == null and app.route == "Club" and found("ClubLegends") != null, "« Au Panthéon » mène aux Légendes")
	elif scene() != null:
		await presser("ClubFarewellSalute", scene())
	# Saison passée : plus de scène, le bouton mène aux Légendes du club.
	var vraies: Array = app.model.legendesClub.scenes
	app.model.legendesClub.scenes = []
	app.management_ui[Records.KEY] = "saisons"
	await ouvrir_courrier(str(courrier.id))
	var apres := found("InboxClubMailOpen") as Button
	check(apres != null and apres.text.contains("Légendes"), "Sans scène : « Voir les Légendes »")
	if apres != null:
		await presser("InboxClubMailOpen", app.root_content)
		await settle(20)
		check(scene() == null and app.route == "Club" and found("ClubLegends") != null, "Sans scène : Club › Histoire › Légendes")
	app.model.legendesClub.scenes = vraies
	check(Mail.prepare(app, "adieux", joueur, false) == "" and scene() != null, "Ouverture directe (arrêt, fil) : la scène")
	finish()

func finish() -> void:
	print("COURRIER ADIEUX : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
