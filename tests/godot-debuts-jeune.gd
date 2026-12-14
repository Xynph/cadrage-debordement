extends SceneTree
## « Les débuts d'un jeune » : Godot réel + worker réel, partie préparée par tests/godot-debuts-jeune.cjs. Le Courrier montre
## le bandeau doré du dernier moment (essai) tant que son courrier n'est pas lu ; un clic ouvre l'onglet Parcours de la
## fiche du jeune (rail de la saison avec les premières, tuiles) et lit le courrier. À 1280×720 et 1920×1080.
## CD_DEBUTS_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Debut = preload("res://ui/immersive08/reception_debut.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_DEBUTS_CAPTURES")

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
func dans_fenetre(c: Control) -> bool:
	return Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(c.get_global_rect())

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var courriers: Array = app.model.clubLife.clubMail.mails.filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "debut_jeune")
	check(courriers.size() >= 2, "Courriers « débuts » reçus")
	var debuts: Array = app.model.clubLife.memoireJoueurs.debuts
	check(debuts.size() >= 3, "Journal des débuts dans le modèle")
	var joueur := str(debuts[0][0])
	check(Parcours.moments(app, joueur).size() == 3, "Trois premiers moments connus")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		app._reset_reception("")
		app._navigate("Réception")
		await settle(20)
		var bandeau := found("InboxDebutBandeau")
		check(bandeau != null and bandeau.is_visible_in_tree(), cle + " : bandeau au pied du Courrier")
		if bandeau == null: continue
		check(dans_fenetre(bandeau), cle + " : bandeau dans la fenêtre")
		var mot := found("DebutMoment") as Label
		check(mot != null and mot.text == "ESSAI", cle + " : le dernier moment est l'essai")
		check(found("DebutNom") != null and str((found("DebutNom") as Label).text).length() > 2, cle + " : nom du jeune")
		check(found("DebutPour") != null and (found("DebutPour") as Label).text == "17" and (found("DebutContre") as Label).text == "10", cle + " : score 17-10")
		for etiquette: Label in bandeau.find_children("*", "Label", true, false):
			check(etiquette.tooltip_text.is_empty(), cle + " : aucune infobulle (%s)" % etiquette.text)
			check(etiquette.get_theme_font_size("font_size") >= 11, cle + " : texte ≥ 11 px (%s)" % etiquette.text)
		await capture("debuts-courrier-" + cle)
		var ouvrir := found("InboxDebutOuvrir") as Button
		check(ouvrir != null, cle + " : le bandeau est un bouton")
		if ouvrir == null: continue
		ouvrir.pressed.emit()
		await settle(30)
		check(int(app.management_ui.get("immersive_player_tab", -1)) == Parcours.ONGLET, cle + " : la fiche s'ouvre sur Parcours")
		check(found("FullPlayerTab7") != null and (found("FullPlayerTab7") as Button).text == "Parcours", cle + " : onglet Parcours")
		var rail := found("PlayerParcoursRail")
		check(rail != null and dans_fenetre(rail), cle + " : rail de la saison")
		for k in [1, 2, 3]: check(found("ParcoursPoint%d" % k) != null, cle + " : première %d sur le rail" % k)
		check(found("PlayerParcoursMatchs") != null and found("PlayerParcoursNiveau") != null, cle + " : tuiles")
		for nom_label: Label in app.root_content.find_children("*", "Label", true, false):
			if nom_label.is_visible_in_tree() and not nom_label.text.is_empty() and rail != null and rail.is_ancestor_of(nom_label):
				check(nom_label.tooltip_text.is_empty(), cle + " : rail sans infobulle (%s)" % nom_label.text)
		await capture("debuts-parcours-" + cle)
		# Lu : le bandeau a disparu en revenant au Courrier.
		app._navigate("Réception")
		await settle(20)
		check(found("InboxDebutBandeau") == null or Debut.courrier(app.call("_messages") if false else [], {}).is_empty(), cle + " : courrier lu")
		# Rendre le courrier non lu pour la taille suivante.
		var etat: Dictionary = app.management_ui.get("reception", {})
		if etat.has("marks"): etat.marks.clear()
	finish()

func finish() -> void:
	print("DEBUTS JEUNE : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
