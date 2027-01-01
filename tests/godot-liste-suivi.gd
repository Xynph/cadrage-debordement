extends SceneTree
## Liste de suivi (maquette A du 14/12/2026) : Godot réel + worker réel, carrière Monde. Entrée « Suivi » du rail, page vide,
## joueurs épinglés (les siens, d'autres clubs), onglets par catégorie, filtre de poste, tri, barre d'actions, retrait au
## clic et à Suppr, étoile du Recrutement lue par la liste, texte ≥ 11 px, rien de coupé à 1280×720 et 1920×1080.
## Ligne SUIVI {checks, failures}. Captures : CD_SUIVI_CAPTURES=<dossier> (hors --headless).
const Flow = preload("helpers/contextual_flow.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_SUIVI_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty() or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func node(name: String) -> Control:
	return app.find_child(name, true, false) as Control
func press(name: String) -> bool:
	var b := node(name) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton " + name)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle(12)
	await wait_engine()
	return true
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	app.coach.close()
	await settle(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(sortie)
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
	app._render(false)
	await settle(12)
func suivi() -> Dictionary: return app.model.get("clubLife", {}).get("listeSuivi", {})

## Boutons de la page : dans la fenêtre, texte ≥ 11 px, aucun chevauchement entre pastilles de la barre et du bandeau.
func controles(cle: String) -> void:
	var page := node("SuiviPage")
	check(page != null, cle + " : page présente")
	if page == null: return
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var boutons: Array = page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.is_visible_in_tree() and (str(b.name).begins_with("SuiviPoste") or str(b.name).begins_with("SuiviOnglet") or str(b.name).begins_with("SuiviTri") or str(b.name).begins_with("SuiviAppro") or str(b.name).begins_with("SuiviFiche") or str(b.name).begins_with("SuiviRetirer") or str(b.name).begins_with("SuiviCategorie")))
	check(boutons.size() >= 10, cle + " : onglets, postes, tris et actions (%d)" % boutons.size())
	for b: Button in boutons:
		var a := b.get_global_rect()
		check(fenetre.encloses(a), "%s : %s dans la fenêtre (%s)" % [cle, b.name, str(a)])
		check(a.size.y >= 20.0, "%s : %s assez haut (%s)" % [cle, b.name, str(a.size)])
		check(b.tooltip_text.is_empty(), cle + " : pas de bulle sur " + str(b.name))
		if not str(b.text).is_empty(): check(b.get_theme_font_size("font_size") >= 11, "%s : %s texte ≥ 11 px" % [cle, b.name])
	var i := 0
	for a: Button in boutons:
		i += 1
		for j in range(i, boutons.size()):
			var b: Button = boutons[j]
			if str(a.name).begins_with("SuiviTri") or str(b.name).begins_with("SuiviTri"): continue
			check(not a.get_global_rect().grow(-1).intersects(b.get_global_rect().grow(-1)), "%s : %s ne chevauche pas %s" % [cle, a.name, b.name])
	var table := node("SuiviTableau")
	if table != null: check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(table.get_global_rect().grow(-1)), cle + " : tableau dans la fenêtre")
	var barre := node("SuiviBarre")
	if barre != null: check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(barre.get_global_rect()), cle + " : barre d'actions dans la fenêtre (%s)" % str(barre.get_global_rect()))
	for l: Label in page.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and not str(l.text).is_empty() and l.get_theme_font_size("font_size") > 0: check(l.get_theme_font_size("font_size") >= 11, "%s : texte « %s » ≥ 11 px" % [cle, l.text])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	await wait_engine()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	app.coach.close()
	# Rail : « Suivi » entre Recrutement et Club.
	var noms: Array = app.root_content.find_children("Nav_*", "Button", true, false).map(func(b: Button): return str(b.name))
	var i_rec := noms.find("Nav_Recrutement")
	check(i_rec >= 0 and noms.size() > i_rec + 1 and noms[i_rec + 1] == "Nav_Suivi", "Rail : Suivi juste après Recrutement (%s)" % str(noms))
	app._navigate("Suivi", false)
	await settle(15)
	check(app.route == "Suivi" and node("SuiviPage") != null, "Entrée Suivi : page ouverte")
	check(node("SuiviVide") != null and node("SuiviLigne_" + "x") == null, "Liste vide au départ")
	await capture("suivi-vide-1920")
	# Liste vide : des joueurs à suivre par catégorie, suivis d'un clic dans la bonne catégorie, puis rendus.
	for cat: String in Etoile.CATEGORIES: check(node("SuiviPropositions_" + cat) != null, "Liste vide : colonne " + cat)
	check(node("SuiviTableau") == null and node("SuiviBase") != null, "Liste vide : pas de tableau vide, la Base des joueurs à portée")
	var ventes := node("SuiviPropositions_a_vendre")
	var suivre := ventes.find_children("SuiviSuivre_*", "Button", true, false) if ventes != null else []
	check(not suivre.is_empty(), "Liste vide : au moins un des nôtres en fin de contrat à suivre")
	if not suivre.is_empty():
		var propose := str(suivre[0].get_meta("player_id"))
		await press(str(suivre[0].name))
		check(Etoile.ids(app) == [propose] and str(Etoile.lignes(app)[0].categorie) == "a_vendre", "« Suivre » : joueur rangé dans « À vendre »")
		check(node("SuiviLigne_" + propose.replace(":", "_")) != null and node("SuiviSuite") != null and node("SuiviPiste_" + propose.replace(":", "_")) == null, "Liste courte : sa ligne, d'autres joueurs dessous, lui n'est plus proposé")
		Etoile.basculer(app, propose, "a_vendre")
		await wait_engine()
		check(Etoile.ids(app).is_empty() and node("SuiviVide") != null, "Retiré : liste vide de nouveau")
	# Épingler : trois des nôtres, trois joueurs d'autres clubs, dans des catégories différentes.
	var siens: Array = app.model.squad.slice(0, 3).map(func(p: Dictionary): return str(p.id))
	var autres: Array = (app.model.clubLife.interclubMarket.candidates as Array).slice(0, 3).map(func(p: Dictionary): return str(p.id))
	var cats := ["a_vendre", "jeunes", "a_vendre", "cibles", "adversaires", "cibles"]
	var ids: Array = siens + autres
	for k in ids.size():
		check(app._command("suivi_epingler", {"playerId": ids[k], "categorie": cats[k]}), "Épingler " + str(ids[k]))
		await wait_engine()
	check(Etoile.ids(app).size() == 6 and Etoile.lignes(app).size() == 6, "Moteur : six joueurs suivis")
	app._navigate("Suivi", false)
	await settle(15)
	for id: String in ids: check(node("SuiviLigne_" + id.replace(":", "_")) != null, "Ligne de " + id)
	check(node("SuiviOnglet_a_vendre") != null and node("SuiviOnglet_a_vendre").text.ends_with(" 2"), "Onglet À vendre : 2 joueurs (%s)" % (node("SuiviOnglet_a_vendre").text if node("SuiviOnglet_a_vendre") != null else ""))
	check(node("SuiviFiche") != null and node("SuiviRetirer") != null and node("SuiviCategorie_Suivante") != null and node("SuiviApprocher") == null, "Barre d'actions d'un de nos joueurs : fiche, catégorie, retrait, pas d'approche")
	app.management_ui.suivi.choisi = autres[0]
	app._render(false)
	await settle(12)
	check(node("SuiviApprocher") != null, "Barre d'actions d'un joueur d'un autre club : Approcher le joueur")
	await controles("1920")
	await capture("suivi-liste-1920")
	# Onglet, filtre de poste, tri.
	await press("SuiviOnglet_a_vendre")
	check(app.root_content.find_children("SuiviLigne_*", "Button", true, false).size() == 2, "Onglet À vendre : deux lignes")
	await press("SuiviOnglet_tous")
	await press("SuiviTri_age")
	var ages: Array = []
	for l: Button in app.root_content.find_children("SuiviLigne_*", "Button", true, false): ages.append(int(Etoile.lignes(app).filter(func(r: Dictionary): return str(r.id) == str(l.get_meta("player_id")))[0].age))
	var croissant := true
	for k in range(1, ages.size()): if ages[k] < ages[k - 1]: croissant = false
	check(croissant, "Tri par âge croissant %s" % str(ages))
	await press("SuiviPoste_1")
	await press("SuiviPoste_0")
	# Changer de catégorie, puis retirer.
	var choisi := str(app.management_ui.suivi.choisi)
	var avant := str(Etoile.lignes(app).filter(func(r: Dictionary): return str(r.id) == choisi)[0].categorie)
	await press("SuiviCategorie_Suivante")
	var apres := str(Etoile.lignes(app).filter(func(r: Dictionary): return str(r.id) == choisi)[0].categorie)
	check(apres != avant and Etoile.ids(app).size() == 6, "Changer de catégorie : %s → %s, sans doublon" % [avant, apres])
	await press("SuiviRetirer")
	check(Etoile.ids(app).size() == 5 and not Etoile.suivi(app, choisi), "Retirer du suivi : cinq joueurs")
	# Suppr sur une ligne retire aussi.
	app._navigate("Suivi", false)
	await settle(15)
	var ligne := app.root_content.find_children("SuiviLigne_*", "Button", true, false)[0] as Button
	var cible := str(ligne.get_meta("player_id"))
	var ev := InputEventKey.new()
	ev.keycode = KEY_DELETE
	ev.pressed = true
	ligne.grab_focus()
	ligne.gui_input.emit(ev)
	await wait_engine()
	await settle(10)
	check(not Etoile.suivi(app, cible) and Etoile.ids(app).size() == 4, "Suppr : joueur retiré")
	var f := app.get_viewport().gui_get_focus_owner()
	check(f != null and f is Button and f.has_meta("player_id") and str(f.get_meta("player_id")) != cible and str(f.name).begins_with("SuiviLigne_"), "Suppr : le focus passe à la ligne voisine (%s)" % (str(f.name) if f != null else "aucun"))
	# L'étoile du Recrutement (ancienne liste) apparaît dans la liste, catégorie Cibles.
	var ctx: Variant = app.model.clubLife.managerCareer.context
	var pool: Variant = app.model.clubLife.managerCareer.recruitment[0].playerId if (app.model.clubLife.managerCareer.recruitment as Array).size() > 0 else null
	if pool != null:
		check(app._command("manager_recruitment_watch", {"context": (ctx as Dictionary).duplicate(true), "playerId": pool}), "Étoile du Recrutement")
		await wait_engine()
		check(Etoile.suivi(app, str(pool)), "Ancien suivi du Recrutement dans la liste")
	app._navigate("Suivi", false)
	await settle(15)
	await taille(Vector2i(1280, 720))
	await controles("1280")
	await capture("suivi-liste-1280")
	# Étoiles des autres écrans (captures à 1280×720) : Effectif, Recrutement, Statistiques, fiche.
	app._navigate("Effectif", false)
	await settle(20)
	check(app.root_content.find_children("Suivi_*", "Button", true, false).size() >= 5, "Effectif : étoiles de suivi en tête de ligne")
	await capture("effectif-1280")
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(20)
	await wait_engine()
	check(app.root_content.find_children("Star_*", "Button", true, false).size() >= 3, "Recrutement : étoiles toujours là")
	await capture("recrutement-1280")
	app.management_ui.erase("competition_page")
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "stats"
	app._navigate("Classements")
	await settle(20)
	await wait_engine()
	await capture("statistiques-1280")
	app.navigation_controller.open_entity({"kind": "player", "id": str(app.model.squad[0].id)})
	await settle(20)
	await wait_engine()
	check(node("FicheSuivi") != null, "Fiche joueur : pastille « Suivre »")
	await capture("fiche-1280")
	await taille(Vector2i(1920, 1080))
	print("SUIVI ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
