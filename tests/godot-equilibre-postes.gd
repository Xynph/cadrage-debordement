extends SceneTree
## Fenêtre « Équilibre par poste » (maquette C « Les visages », 07/12/2026) : vrai jeu, carrière Monde. Ouverte par la
## tuile APTES, une ligne par poste (visages, places libres, « aptes / minimum »), clic sur une ligne = liste filtrée,
## sur un visage = fiche, sur le compte = aptes seuls ; Échap et la croix ferment ; ni coupe ni débordement aux trois
## tailles. CD_EQUILIBRE_CAPTURES=<dossier> : captures equilibre-<nom>-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const Equilibre = preload("res://ui/immersive08/equilibre_postes.gd")
const U = preload("res://ui/management_state.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_EQUILIBRE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_worker(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func press(id: String) -> bool:
	var bouton := found(id) as Button
	check(bouton != null and bouton.is_visible_in_tree(), "Bouton présent · " + id)
	if bouton == null: return false
	bouton.pressed.emit()
	await settle(12)
	return true

## Choix dans le menu « Poste » de la bande de filtres (postes et groupes, comme au clic).
func choisir_poste(valeur: String) -> bool:
	var menu := app.find_child("RosterPosition", true, false) as OptionButton
	check(menu != null and menu.is_visible_in_tree(), "Menu Poste présent")
	if menu == null: return false
	for i in menu.item_count:
		if str(menu.get_item_metadata(i)) != valeur: continue
		menu.select(i)
		menu.item_selected.emit(i)
		await settle(12)
		return true
	check(false, "Entrée du menu Poste : " + valeur)
	return false

func poste_choisi() -> bool:
	var menu := found("RosterPosition") as OptionButton
	return menu != null and range(menu.item_count).any(func(i: int): return str(menu.get_item_metadata(i)).begins_with("groupe=poste:"))

func page() -> Control: return app.find_child("CarnetSquad", true, false)

func lignes_joueurs() -> Array:
	return page().rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id")).map(func(n: Node): return str(n.get_meta("player_id")))

func effectif() -> void:
	app._clear_dialogs()
	app.management_ui.erase("roster")
	app.management_ui.roster = U.defaults()
	app.roster_filter = "Tous"
	app.roster_sort = "Poste"
	app._navigate("Effectif", false)
	app._render(false)
	await settle(16)

func ouvrir() -> bool:
	if not await press("EffectifTuileAptes"): return false
	var ouverte := found("EquilibreFiche")
	check(ouverte != null and ouverte.is_visible_in_tree(), "Tuile APTES : la fenêtre s'ouvre")
	return ouverte != null

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach): app.coach.close()
	await settle(20)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(captures.path_join("equilibre-%s-%d.png" % [nom, root.size.x]))
		print("CAPTURE ", nom, " ", root.size, " ", image.get_size())

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_worker()
	await Flow.settle_club_meetings(app, self, check)
	await wait_worker()
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()

	var saison := int(app.model.meta.get("season", 1))
	var squad: Array = app.model.squad
	var donnees: Array = Equilibre.lignes(squad, saison)
	check(donnees.size() == 11, "Onze postes")
	for d: Dictionary in donnees:
		var aptes: int = d.joueurs.filter(func(e: Dictionary): return str(e.motif).is_empty()).size()
		check(d.aptes == aptes and d.minimum == d.numeros.size() * 2, "%s : aptes et minimum" % d.nom)
		check((d.couleur == Equilibre.ROUGE) == (d.aptes < d.minimum), "%s : rouge seulement sous le minimum" % d.nom)

	for v: Vector2i in TAILLES:
		await taille(v)
		await effectif()
		if not await ouvrir(): continue
		var fiche := found("EquilibreFiche")
		var cadre := Rect2(Vector2.ZERO, app.size).grow(1.0)
		check(cadre.encloses(Rect2(fiche.position, fiche.size)), "%d : fenêtre entière à l'écran (%s dans %s)" % [v.x, Rect2(fiche.position, fiche.size), app.size])
		check(coupes(fiche).is_empty(), "%d : aucun texte coupé %s" % [v.x, coupes(fiche)])
		for i in donnees.size():
			var d: Dictionary = donnees[i]
			var visages := 0
			while found("EquilibreVisage%d_%dOuvrir" % [i, visages]) != null: visages += 1
			var manques := 0
			while found("EquilibreManque%d_%d" % [i, manques]) != null: manques += 1
			check(visages == d.joueurs.size() and manques == maxi(0, d.minimum - d.aptes), "%d · %s : %d visages, %d places libres" % [v.x, d.nom, visages, manques])
			var x_compte := (found("EquilibreCompte%d" % i) as Control).position.x
			var droite := 0.0
			if visages > 0: droite = found("EquilibreVisage%d_%dOuvrir" % [i, visages - 1]).get_rect().end.x
			check(droite <= x_compte, "%d · %s : les visages ne passent pas sous le compte" % [v.x, d.nom])
		await capture("fenetre")
		await press("EquilibreFermer")
		check(found("EquilibrePostes") == null, "%d : la croix ferme" % v.x)

	# Échap ferme la fenêtre et rien d'autre ; le voile aussi.
	await effectif()
	await ouvrir()
	check(PetiteFenetre.fermer_derniere(self), "Échap : la fenêtre est la petite fenêtre ouverte")
	await settle()
	check(found("EquilibrePostes") == null and page() != null, "Échap : fenêtre fermée, écran gardé")
	await ouvrir()
	await press("EquilibreVoile")
	check(found("EquilibrePostes") == null, "Clic hors de la fenêtre : fermée")

	# Ligne : la liste ne garde que ce poste, et la pastille du poste la rend entière.
	await ouvrir()
	await press("EquilibreLigne3")
	var attendus: Array = donnees[3].joueurs.map(func(e: Dictionary): return str(e.p.id))
	var affiches := lignes_joueurs()
	attendus.sort()
	affiches.sort()
	check(found("EquilibrePostes") == null and affiches == attendus, "Ligne « %s » : liste filtrée (%d/%d)" % [donnees[3].nom, affiches.size(), attendus.size()])
	await capture("filtre")
	check(poste_choisi() and (found("RosterPosition") as OptionButton).text.begins_with("Poste : "), "Menu Poste : le poste choisi est écrit")
	await choisir_poste("Tous")
	check(lignes_joueurs().size() == squad.size() and not poste_choisi(), "Menu Poste, Tous : tout le groupe revient")

	# Compte en tête : les aptes seuls (action de l'ancienne tuile).
	await ouvrir()
	await press("EquilibreAptes")
	var aptes_total := squad.filter(func(p: Dictionary): return U.indisponibilite(p).is_empty()).size()
	check(lignes_joueurs().size() == aptes_total, "Compte en tête : %d aptes dans la liste" % aptes_total)

	# Depuis un onglet sans tableau, une ligne revient à la liste filtrée.
	await effectif()
	await press("RosterTab2")
	await ouvrir()
	await press("EquilibreLigne0")
	check(page().rows != null and lignes_joueurs().size() == donnees[0].joueurs.size(), "Depuis Contrats : liste du poste")

	# Visage : fiche complète du joueur.
	await effectif()
	await ouvrir()
	var visage := found("EquilibreVisage1_0Ouvrir") as Button
	if visage != null:
		var id := str(visage.get_meta("player_id"))
		await press("EquilibreVisage1_0Ouvrir")
		await wait_worker()
		check(found("EquilibrePostes") == null and page() == null and app.selected_player == id, "Visage : fiche complète ouverte")
		await capture("fiche")
	else: check(false, "Un talonneur au moins")

	print("EQUILIBRE_POSTES %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
