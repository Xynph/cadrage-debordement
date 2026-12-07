extends SceneTree
# Fiche joueur › Développement › vue « Niveau » : l'échelle (choix 22 A, 07/12/2026). Lancé par godot-progression-echelle.cjs.
const Flow = preload("helpers/contextual_flow.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Progression = preload("res://ui/immersive08/progression_fiche.gd")
const Academy = preload("res://ui/immersive08/academy_canvas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var failures: Array[String] = []
var checks := 0
var dossier := OS.get_environment("CD_PROGRESSION_CAPTURES")

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame

func wait_idle() -> void:
	var until := Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func node(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func finish() -> void:
	print("PROGRESSION ECHELLE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Gabi masquerait l'écran sur la capture : coupé avant la photo.
func capture(nom: String) -> void:
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	if is_instance_valid(app.coach):
		app.coach.fermer_bulle()
		app.coach.close()
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture " + nom)

## Aucun défilement global, panneaux entiers, aucun texte coupé.
func lisible(taille: String) -> void:
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value <= barre.page + 1, "%s : aucun défilement" % taille)
	var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size).grow(1)
	for id in ["ProgressionCourbeCarte", "ProgressionGrille"]:
		var carte := node(id)
		check(carte != null and ecran.encloses(carte.get_global_rect()), "%s : %s entier à l'écran" % [taille, id])
		if carte == null: continue
		var coupes: Array[String] = []
		var dehors: Array[String] = []
		for l: Label in carte.find_children("*", "Label", true, false):
			if l.text.is_empty() or not l.is_visible_in_tree(): continue
			if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: coupes.append(l.text)
			if not carte.get_global_rect().grow(2).encloses(l.get_global_rect()): dehors.append(l.text)
		check(coupes.is_empty(), "%s : %s sans texte coupé %s" % [taille, id, str(coupes)])
		check(dehors.is_empty(), "%s : %s sans texte hors du panneau %s" % [taille, id, str(dehors)])

func controles(joueur: Dictionary, taille: String) -> void:
	var note := Notation.resume(app.model, joueur, true)
	var noms: Array = []
	var courants: Array = []
	var bas := 0
	for f in 6:
		var nom := node("ProgressionPalier%d" % f) as Label
		if nom == null: continue
		noms.append(nom.text)
		var m: Vector2i = nom.get_meta("marches")
		check(m.x == bas and m.y > m.x, "%s : niveau %d à sa place, une marche au moins %s" % [taille, f, str(m)])
		bas = m.y
		if nom.get_meta("courant", false):
			courants.append(nom.text)
			check(int(note.niveau) >= m.x and int(note.niveau) < m.y, "%s : le joueur est en face de son niveau" % taille)
	check(noms == Notation.PALIERS.map(func(n: String) -> String: return n.to_upper()) and bas == 18, "%s : les six niveaux nommés %s" % [taille, str(noms)])
	check(courants == [str(note.palier.texte).to_upper()], "%s : niveau du bandeau mis en avant %s" % [taille, str(courants)])
	var visage := node("ProgressionEchelleAuj")
	var bandeau := node("PlayerGlobalRating")
	check(visage != null and bandeau != null and str(visage.get_meta("lettre")) == str(bandeau.get_meta("lettre")), "%s : le visage est à la lettre du bandeau" % taille)
	var potentiel := node("ProgressionEchellePotentiel")
	check(potentiel != null and str(potentiel.get_meta("lettre")) == Notation.texte_lettre(int(note.potentiel)), "%s : potentiel en une seule lettre" % taille)
	var grille := node("ProgressionGrille")
	check(grille.find_children("ProgressionCoche_*", "Button", true, false).size() == 36, "%s : 36 qualités à suivre" % taille)
	check(grille.find_children("ProgressionNote_*", "Label", true, false).size() == 36, "%s : 36 notes" % taille)

func run() -> void:
	root.size = TAILLES[1]
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()

	# Marches des niveaux : quel que soit le club, six noms, dans l'ordre, le joueur en face du sien.
	for ref in [45.0, 62.0, 75.0, 86.0, 95.0]:
		for valeur in [20.0, 55.0, 60.0, 70.0, 80.0, 86.0, 92.0]:
			var marche := Notation.indice(valeur, ref)
			var famille: int = Notation.palier({"niveau": valeur}).bas
			var b := Progression.bornes_paliers(ref, marche, famille)
			var croissantes := b.size() == 7 and b[0] == 0 and b[6] == 18
			for k in 6: croissantes = croissantes and b[k + 1] > b[k]
			# Aux deux bouts de l'échelle des lettres, les six noms gardent leur marche : le joueur extrême peut en sortir.
			var possible := marche >= famille and marche <= 12 + famille
			check(croissantes and (not possible or (marche >= b[famille] and marche < b[famille + 1])), "Marches %s/%s : %s" % [ref, valeur, str(b)])
	check([2.0, 1.0, 0.0, -1.0, -3.0].map(func(v: float) -> String: return Progression.signe(v)) == ["▲▲", "▲", "=", "▼", "▼▼"], "Langage des flèches")

	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.disable()
	await settle()

	var joueur: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if Progression.valeurs(p).is_empty() or int(p.get("age", 99)) > 22: continue
		var r := Notation.resume(app.model, p, true)
		if int(r.potentiel) - int(r.niveau) >= 3:
			joueur = p
			break
	if joueur.is_empty(): joueur = app.model.squad[0]
	var id := str(joueur.id)
	app.management_ui.immersive_player_tab = 4
	app._navigate("Effectif")
	await settle()
	check(app.navigation_controller.open_entity({"kind": "player", "id": id}), "Fiche du joueur ouverte")
	await settle()
	if is_instance_valid(app.coach): app.coach.close()
	var bouton := node("ProgressionVue_niveau") as Button
	check(bouton != null, "Bascule Niveau")
	if bouton == null: return finish()
	bouton.pressed.emit()
	await settle()
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		app._render()
		await settle(12)
		var t := "%dx%d" % [taille.x, taille.y]
		controles(joueur, t)
		lisible(t)
		check(node("ProgressionFocus") != null, t + " : spécialisation toujours réglable")
		await capture("niveau-" + t)

	# Un clic sur une qualité ouvre sa courbe (action de la vue précédente conservée).
	root.size = TAILLES[1]
	await settle()
	app._render()
	await settle()
	var suivies: Array = app.management_ui.progression.coches.duplicate()
	var autre := ""
	for cle: String in joueur.attributesV2:
		if not cle in suivies:
			autre = cle
			break
	(node("ProgressionCoche_" + autre) as Button).pressed.emit()
	await settle()
	check(app.management_ui.progression.vue == "qualites" and autre in app.management_ui.progression.coches and node("ProgressionCourbe") != null, "Clic sur une qualité : courbe affichée")
	(node("ProgressionVue_niveau") as Button).pressed.emit()
	await settle()

	# Saisons passées (données de test injectées) : deux points au plus, en lettres, saison courante en face du visage.
	var record: Dictionary = Academy.professional_progress(app, id)
	check(record.get("development") is Dictionary, "Suivi individuel du joueur")
	if not record.get("development") is Dictionary: return finish()
	var n := float(joueur.rating)
	record.development.history = [{"season": 1, "start": n - 12, "end": n - 8}, {"season": 2, "start": n - 8, "end": n - 4}, {"season": 3, "start": n - 4, "end": n - 2}]
	app.model.meta.season = 4
	app._render()
	await settle(12)
	check(node("ProgressionSaison0") != null and node("ProgressionSaison1") != null and node("ProgressionSaison2") == null, "Deux dernières saisons en points")
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		app._render()
		await settle(12)
		lisible("saisons %dx%d" % [taille.x, taille.y])
		await capture("niveau-saisons-%dx%d" % [taille.x, taille.y])
	app.model.meta.season = 1

	# Option « En fourchette » : la fourchette seule, ni courbe ni sens.
	var plages := {}
	for cle: String in joueur.attributesV2:
		var v := roundi(float(joueur.attributesV2[cle]))
		plages[cle] = {"min": maxi(1, v - 3), "max": mini(99, v + 3)}
	for p: Dictionary in app.model.squad:
		if str(p.id) == id: p.attributesV2Range = plages
	root.size = TAILLES[1]
	await settle()
	app._render()
	await settle(12)
	var grille := node("ProgressionGrille")
	var notes: Array = grille.find_children("ProgressionNote_*", "Label", true, false)
	check(notes.size() == 36 and notes.all(func(l: Label) -> bool: return bool(l.get_meta("fourchette", false))), "Fourchettes : 36 qualités en fourchette")
	check(grille.find_children("ProgressionSens_*", "Label", true, false).is_empty() and grille.find_children("ProgressionTrace_*", "", true, false).is_empty(), "Fourchettes : ni sens ni petite courbe")
	lisible("fourchettes")
	await capture("niveau-fourchettes-1920x1080")
	finish()
